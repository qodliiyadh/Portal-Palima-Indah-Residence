-- ============================================================================
-- 002 · MODUL 1: DATA KEPENDUDUKAN & RUMAH TANGGA
-- ============================================================================
-- Tabel LEGACY (dipakai index.html saat ini) — dipertahankan, lalu diperkaya.
create table if not exists public.warga (
  id uuid primary key default gen_random_uuid(),
  unit text not null unique,
  blok text not null,
  nama_kk text not null,
  status_hunian text not null default 'Pemilik Tetap',
  jumlah_anggota int not null default 1,
  no_hp text,
  jabatan text default 'Warga',
  created_at timestamptz not null default now()
);

-- LENGKAPI-warga: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.warga
  add column if not exists unit text, add column if not exists blok text, add column if not exists nama_kk text,
  add column if not exists status_hunian text default 'Pemilik Tetap', add column if not exists jumlah_anggota int default 1,
  add column if not exists no_hp text, add column if not exists jabatan text default 'Warga',
  add column if not exists created_at timestamptz default now();
alter table public.warga
  add column if not exists no_kk text,
  add column if not exists tgl_masuk date,        -- khusus kontrakan/kos
  add column if not exists tgl_keluar date,
  add column if not exists catatan text,
  add column if not exists updated_at timestamptz not null default now();
do $$ begin
  alter table public.warga add constraint warga_status_hunian_chk
    check (status_hunian in ('Pemilik Tetap','Kontrak / Sewa','Kosong')) not valid;
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.profiles add constraint profiles_warga_fk
    foreign key (warga_id) references public.warga(id) on delete set null;
exception when duplicate_object then null; end $$;

create table if not exists public.anggota_keluarga (
  id uuid primary key default gen_random_uuid(),
  warga_id uuid not null references public.warga(id) on delete cascade,
  nik text unique check (nik ~ '^[0-9]{16}$'),
  nama text not null,
  hubungan text not null check (hubungan in
    ('Kepala Keluarga','Istri','Suami','Anak','Orang Tua','Famili Lain','Lainnya')),
  jenis_kelamin text check (jenis_kelamin in ('L','P')),
  tempat_lahir text,
  tgl_lahir date,
  gol_darah text check (gol_darah in ('A','B','AB','O','-')),
  status_kawin text check (status_kawin in ('Belum Kawin','Kawin','Cerai Hidup','Cerai Mati')),
  pekerjaan text,
  hamil boolean not null default false,
  disabilitas text,                    -- null = tidak ada; isi jenis disabilitas
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists idx_anggota_warga on public.anggota_keluarga(warga_id);

create table if not exists public.mutasi_warga (
  id uuid primary key default gen_random_uuid(),
  jenis text not null check (jenis in ('pindah_masuk','pindah_keluar','kelahiran','kematian')),
  warga_id uuid references public.warga(id) on delete set null,
  anggota_id uuid references public.anggota_keluarga(id) on delete set null,
  nama text not null,
  tanggal date not null default current_date,
  keterangan text,
  status text not null default 'diajukan' check (status in ('diajukan','disetujui','ditolak')),
  diajukan_oleh uuid default auth.uid(),
  disetujui_oleh uuid,
  created_at timestamptz not null default now()
);

create table if not exists public.bansos (
  id uuid primary key default gen_random_uuid(),
  warga_id uuid not null references public.warga(id) on delete cascade,
  program text not null,               -- PKH, BPNT, BLT, dst.
  periode text,
  aktif boolean not null default true,
  catatan text,
  created_at timestamptz not null default now()
);

-- Filter cepat "Pendataan Khusus". security_invoker = RLS pemanggil tetap berlaku.
create or replace view public.v_warga_khusus with (security_invoker = true) as
select a.id as anggota_id, a.warga_id, w.unit, a.nama,
       date_part('year', age(current_date, a.tgl_lahir))::int as umur,
       (a.tgl_lahir is not null and age(current_date, a.tgl_lahir) >= interval '60 years') as lansia,
       (a.tgl_lahir is not null and age(current_date, a.tgl_lahir) <  interval '5 years')  as balita,
       a.hamil as ibu_hamil,
       (a.disabilitas is not null) as disabilitas,
       exists (select 1 from public.bansos b where b.warga_id = a.warga_id and b.aktif) as penerima_bansos
from public.anggota_keluarga a join public.warga w on w.id = a.warga_id;

-- Sinkronkan jumlah_anggota otomatis (menggantikan input manual).
create or replace function public.sync_jumlah_anggota() returns trigger
language plpgsql security definer set search_path = public as $$
declare _w uuid := coalesce(new.warga_id, old.warga_id);
begin
  update public.warga set jumlah_anggota = greatest(1,(select count(*) from public.anggota_keluarga where warga_id = _w))
  where id = _w;
  return null;
end $$;
drop trigger if exists trg_sync_anggota on public.anggota_keluarga;
create trigger trg_sync_anggota after insert or delete on public.anggota_keluarga
  for each row execute function public.sync_jumlah_anggota();

drop trigger if exists trg_warga_upd on public.warga;
create trigger trg_warga_upd before update on public.warga for each row execute function public.set_updated_at();
drop trigger if exists trg_anggota_upd on public.anggota_keluarga;
create trigger trg_anggota_upd before update on public.anggota_keluarga for each row execute function public.set_updated_at();
drop trigger if exists trg_audit_anggota on public.anggota_keluarga;
create trigger trg_audit_anggota after insert or update or delete on public.anggota_keluarga for each row execute function public.log_audit();
