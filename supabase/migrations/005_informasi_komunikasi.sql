-- ============================================================================
-- 005 · MODUL 4: INFORMASI, KOMUNIKASI & PARTISIPASI
-- ============================================================================
create table if not exists public.pengumuman (            -- LEGACY
  id uuid primary key default gen_random_uuid(),
  kategori text not null,
  prioritas text not null default 'Umum',
  judul text not null,
  isi text not null,
  tanggal_publikasi text not null,          -- (teks, dipertahankan agar UI lama tetap jalan)
  created_at timestamptz not null default now()
);

-- LENGKAPI-pengumuman: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.pengumuman
  add column if not exists kategori text, add column if not exists prioritas text default 'Umum',
  add column if not exists judul text, add column if not exists isi text, add column if not exists tanggal_publikasi text,
  add column if not exists created_at timestamptz default now();
alter table public.pengumuman
  add column if not exists lingkup text not null default 'rt' check (lingkup in ('rt','dkm')),
  add column if not exists disematkan boolean not null default false,
  add column if not exists dibuat_oleh uuid default auth.uid();

create table if not exists public.agenda_kegiatan (       -- LEGACY
  id uuid primary key default gen_random_uuid(),
  jenis text not null, judul text not null, tanggal date not null,
  waktu text not null, lokasi text not null,
  created_at timestamptz not null default now()
);

-- LENGKAPI-agenda_kegiatan: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.agenda_kegiatan
  add column if not exists jenis text, add column if not exists judul text,
  add column if not exists tanggal date default current_date, add column if not exists waktu text,
  add column if not exists lokasi text, add column if not exists created_at timestamptz default now();
alter table public.agenda_kegiatan
  add column if not exists lingkup text not null default 'rt' check (lingkup in ('rt','dkm')),
  add column if not exists butuh_rsvp boolean not null default false,
  add column if not exists dibuat_oleh uuid default auth.uid();

create table if not exists public.agenda_rsvp (
  agenda_id uuid not null references public.agenda_kegiatan(id) on delete cascade,
  warga_id uuid not null references public.warga(id) on delete cascade,
  status text not null check (status in ('hadir','tidak','ragu')),
  jumlah_orang int not null default 1 check (jumlah_orang between 1 and 20),
  updated_at timestamptz not null default now(),
  primary key (agenda_id, warga_id)
);

-- POLLING / E-VOTING: 1 suara per rumah (KK). Pilihan individu tidak terlihat orang lain.
create table if not exists public.polling (
  id uuid primary key default gen_random_uuid(),
  judul text not null, deskripsi text,
  mulai timestamptz not null default now(),
  selesai timestamptz not null,
  status text not null default 'draft' check (status in ('draft','buka','tutup')),
  dibuat_oleh uuid default auth.uid(),
  created_at timestamptz not null default now(),
  check (selesai > mulai)
);
create table if not exists public.polling_opsi (
  id uuid primary key default gen_random_uuid(),
  polling_id uuid not null references public.polling(id) on delete cascade,
  label text not null, urutan int not null default 0
);
create table if not exists public.polling_suara (
  polling_id uuid not null references public.polling(id) on delete cascade,
  opsi_id uuid not null references public.polling_opsi(id) on delete cascade,
  warga_id uuid not null references public.warga(id) on delete cascade,
  waktu timestamptz not null default now(),
  primary key (polling_id, warga_id)                       -- cegah suara ganda
);
create or replace function public.hasil_polling(_polling_id uuid)
returns table(opsi_id uuid, label text, jumlah bigint)
language sql stable security definer set search_path = public as $$
  select o.id, o.label, count(s.*) from public.polling_opsi o
  left join public.polling_suara s on s.opsi_id = o.id
  where o.polling_id = _polling_id group by o.id, o.label, o.urutan order by o.urutan;
$$;
grant execute on function public.hasil_polling(uuid) to authenticated;

create table if not exists public.pengaduan (             -- LEGACY
  id uuid primary key default gen_random_uuid(),
  kode_tiket text not null unique, kategori text not null, judul text not null,
  pelapor text not null, tanggal date not null default current_date,
  status text not null default 'Menunggu', tanggapan text
);

-- LENGKAPI-pengaduan: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.pengaduan
  add column if not exists kode_tiket text, add column if not exists kategori text, add column if not exists judul text,
  add column if not exists pelapor text, add column if not exists tanggal date default current_date,
  add column if not exists status text default 'Menunggu', add column if not exists tanggapan text;
alter table public.pengaduan
  add column if not exists warga_id uuid references public.warga(id) on delete set null,
  add column if not exists deskripsi text,
  add column if not exists lokasi text,
  add column if not exists foto_path text,
  add column if not exists updated_at timestamptz not null default now();
drop trigger if exists trg_pengaduan_upd on public.pengaduan;
create trigger trg_pengaduan_upd before update on public.pengaduan for each row execute function public.set_updated_at();
