-- ============================================================================
-- 003 · MODUL 2: ADMINISTRASI & PERSURATAN DIGITAL
-- ============================================================================
create table if not exists public.surat_arsip (          -- LEGACY, diperkaya
  id uuid primary key default gen_random_uuid(),
  nomor_surat text not null unique,
  tanggal date not null default current_date,
  jenis text not null,
  perihal text not null,
  pihak text not null,
  status text not null default 'Terbit / Sah',
  isi_detail text
);

-- LENGKAPI-surat_arsip: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.surat_arsip
  add column if not exists nomor_surat text, add column if not exists tanggal date default current_date,
  add column if not exists jenis text, add column if not exists perihal text, add column if not exists pihak text,
  add column if not exists status text default 'Terbit / Sah', add column if not exists isi_detail text;
alter table public.surat_arsip
  add column if not exists arah text not null default 'keluar' check (arah in ('masuk','keluar')),
  add column if not exists pengajuan_id uuid,
  add column if not exists qr_token text unique default encode(gen_random_bytes(12),'hex'),
  add column if not exists file_path text,
  add column if not exists ditandatangani_at timestamptz,
  add column if not exists ditandatangani_oleh uuid,
  add column if not exists created_at timestamptz not null default now();

create table if not exists public.pengajuan_surat (
  id uuid primary key default gen_random_uuid(),
  kode_tiket text not null unique default ('SRT-' || upper(substr(encode(gen_random_bytes(4),'hex'),1,6))),
  warga_id uuid not null references public.warga(id) on delete cascade,
  jenis text not null check (jenis in
    ('pengantar_ktp_kk','sktm','domisili','izin_keramaian','pengantar_nikah','lainnya')),
  keperluan text,
  data_form jsonb not null default '{}'::jsonb,
  lampiran_path text[] not null default '{}',            -- path di bucket surat-lampiran
  status text not null default 'menunggu_verifikasi'
    check (status in ('menunggu_verifikasi','diproses','siap','ditolak')),
  catatan text,
  diverifikasi_oleh uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
do $$ begin
  alter table public.surat_arsip add constraint surat_pengajuan_fk
    foreign key (pengajuan_id) references public.pengajuan_surat(id) on delete set null;
exception when duplicate_object then null; end $$;

-- Penomoran: 001/RT04-RW08/XI/2026
create table if not exists public.nomor_surat_counter (
  tahun int not null, jenis text not null, terakhir int not null default 0,
  primary key (tahun, jenis)
);
create or replace function public.next_nomor_surat(_jenis text) returns text
language plpgsql security definer set search_path = public as $$
declare _n int; _romawi text[] := array['I','II','III','IV','V','VI','VII','VIII','IX','X','XI','XII'];
begin
  if not public.is_sekretaris() then raise exception 'Tidak berwenang'; end if;
  insert into public.nomor_surat_counter(tahun, jenis, terakhir)
  values (extract(year from current_date)::int, _jenis, 1)
  on conflict (tahun, jenis) do update set terakhir = nomor_surat_counter.terakhir + 1
  returning terakhir into _n;
  return lpad(_n::text,3,'0') || '/RT04-RW08/' || _romawi[extract(month from current_date)::int] || '/' || extract(year from current_date)::int;
end $$;

-- Verifikasi publik via QR (hanya data minimal; boleh dipanggil tamu).
create or replace function public.verifikasi_surat(_token text)
returns table(nomor_surat text, tanggal date, jenis text, perihal text, status text)
language sql stable security definer set search_path = public as $$
  select nomor_surat, tanggal, jenis, perihal, status from public.surat_arsip
  where qr_token = _token and ditandatangani_at is not null;
$$;
grant execute on function public.verifikasi_surat(text) to anon, authenticated;

drop trigger if exists trg_pengajuan_upd on public.pengajuan_surat;
create trigger trg_pengajuan_upd before update on public.pengajuan_surat for each row execute function public.set_updated_at();
drop trigger if exists trg_audit_surat on public.surat_arsip;
create trigger trg_audit_surat after insert or update or delete on public.surat_arsip for each row execute function public.log_audit();
