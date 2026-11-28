-- ============================================================================
-- 006 · MODUL 5 (KEAMANAN & LINGKUNGAN) + MODUL 6 (INVENTARIS)
-- ============================================================================
create table if not exists public.panic_alert (
  id uuid primary key default gen_random_uuid(),
  warga_id uuid not null references public.warga(id),
  jenis text not null check (jenis in ('pencurian','kebakaran','medis','lainnya')),
  lat double precision, lng double precision,
  catatan text,
  status text not null default 'aktif' check (status in ('aktif','ditangani','selesai')),
  ditangani_oleh uuid,
  created_at timestamptz not null default now()
);
create index if not exists idx_panic_status on public.panic_alert(status, created_at desc);

create table if not exists public.jadwal_ronda (          -- LEGACY
  id uuid primary key default gen_random_uuid(),
  hari text not null, regu text not null, komandan text not null,
  anggota text[] not null default '{}', status text not null default 'Terjadwal'
);

-- LENGKAPI-jadwal_ronda: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.jadwal_ronda
  add column if not exists hari text, add column if not exists regu text, add column if not exists komandan text,
  add column if not exists anggota text[] default '{}', add column if not exists status text default 'Terjadwal';

create table if not exists public.buku_tamu (
  id uuid primary key default gen_random_uuid(),
  tipe text not null check (tipe in ('tamu_menginap','tamu','kurir')),
  nama text not null,
  tujuan_warga_id uuid references public.warga(id) on delete set null,
  no_identitas text,
  keterangan text,                                        -- plat kendaraan / ekspedisi
  waktu_masuk timestamptz not null default now(),
  waktu_keluar timestamptz,
  dicatat_oleh uuid default auth.uid()
);

create table if not exists public.kontak_penting (
  id uuid primary key default gen_random_uuid(),
  kategori text not null check (kategori in
    ('ambulans','pemadam','polisi','babinsa','bhabinkamtibmas','pengurus_rt','rukun_kematian','lainnya')),
  nama text not null, no_telp text not null, urutan int not null default 0
);

CREATE TABLE IF NOT EXISTS public.inventaris (
  id uuid primary key default gen_random_uuid(),
  lingkup text not null default 'rt' check (lingkup in ('rt','dkm')),
  nama text not null,
  kategori text,
  jumlah_total int not null default 1 check (jumlah_total >= 0),
  kondisi text not null default 'baik' check (kondisi in ('baik','rusak_ringan','rusak_berat','hilang')),
  lokasi_simpan text,
  dapat_dipinjam boolean not null default true,
  catatan text,
  created_at timestamptz not null default now()
);
create table if not exists public.peminjaman_inventaris (
  id uuid primary key default gen_random_uuid(),
  inventaris_id uuid not null references public.inventaris(id) on delete cascade,
  warga_id uuid not null references public.warga(id),
  jumlah int not null default 1 check (jumlah > 0),
  tgl_pinjam date not null,
  tgl_kembali date not null,
  keperluan text,
  status text not null default 'diajukan'
    check (status in ('diajukan','disetujui','dipinjam','dikembalikan','ditolak')),
  disetujui_oleh uuid,
  created_at timestamptz not null default now(),
  check (tgl_kembali >= tgl_pinjam)
);
-- Sisa stok pada tanggal tertentu (untuk kalender ketersediaan).
create or replace function public.stok_tersedia(_inventaris_id uuid, _tgl date)
returns int language sql stable security definer set search_path = public as $$
  select i.jumlah_total - coalesce((
    select sum(p.jumlah) from public.peminjaman_inventaris p
    where p.inventaris_id = i.id and p.status in ('disetujui','dipinjam')
      and _tgl between p.tgl_pinjam and p.tgl_kembali), 0)
  from public.inventaris i where i.id = _inventaris_id;
$$;
grant execute on function public.stok_tersedia(uuid, date) to authenticated;

-- Realtime untuk tombol darurat (notifikasi instan ke pengurus).
do $$ begin
  alter publication supabase_realtime add table public.panic_alert;
exception when duplicate_object then null; when undefined_object then null; end $$;
