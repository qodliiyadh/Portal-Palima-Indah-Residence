-- ============================================================================
-- 007 · MODUL 7: DKM MUSHOLLA & KEGIATAN KEAGAMAAN (dana TERPISAH dari Kas RT)
-- ============================================================================
create table if not exists public.dkm_dompet (
  id uuid primary key default gen_random_uuid(),
  kode text not null unique,                 -- operasional, pembangunan, sosial_umat, zakat
  nama text not null
);
create table if not exists public.dkm_transaksi (
  id uuid primary key default gen_random_uuid(),
  dompet_id uuid not null references public.dkm_dompet(id),
  tanggal date not null default current_date,
  tipe text not null check (tipe in ('masuk','keluar')),
  sumber text not null check (sumber in
    ('kotak_amal_jumat','kotak_amal_pengajian','qris','donasi','zakat','wakaf','qurban','operasional','lainnya')),
  uraian text not null,
  nominal numeric(14,2) not null check (nominal > 0),
  nota_path text,                            -- bucket dkm-nota
  dicatat_oleh uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create or replace view public.v_dkm_saldo with (security_invoker = true) as
select d.kode, d.nama,
       coalesce(sum(case when t.tipe='masuk' then t.nominal else -t.nominal end),0) as saldo
from public.dkm_dompet d left join public.dkm_transaksi t on t.dompet_id = d.id
group by d.id, d.kode, d.nama;

-- ZISWAF
create table if not exists public.mustahik (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  warga_id uuid references public.warga(id) on delete set null,
  asnaf text not null check (asnaf in
    ('fakir','miskin','amil','mualaf','riqab','gharim','fisabilillah','ibnu_sabil')),
  alamat text, catatan text,
  aktif boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.zakat_masuk (
  id uuid primary key default gen_random_uuid(),
  warga_id uuid references public.warga(id) on delete set null,
  nama_muzakki text not null,
  jenis text not null check (jenis in ('fitrah','mal')),
  bentuk text not null check (bentuk in ('beras','uang')),
  jumlah_jiwa int, beras_kg numeric(8,2), nominal numeric(14,2),
  tahun_hijriah int not null,
  tanggal date not null default current_date,
  dicatat_oleh uuid default auth.uid()
);
create table if not exists public.zakat_distribusi (
  id uuid primary key default gen_random_uuid(),
  mustahik_id uuid not null references public.mustahik(id),
  bentuk text not null check (bentuk in ('beras','uang')),
  beras_kg numeric(8,2), nominal numeric(14,2),
  tahun_hijriah int not null,
  tanggal date not null default current_date,
  dicatat_oleh uuid default auth.uid()
);
-- Deteksi tumpang tindih penerima Bansos RT vs mustahik DKM (agar merata).
create or replace view public.v_irisan_bansos_mustahik with (security_invoker = true) as
select m.id as mustahik_id, m.nama, w.unit, array_agg(distinct b.program) as program_bansos
from public.mustahik m
join public.warga w on w.id = m.warga_id
join public.bansos b on b.warga_id = m.warga_id and b.aktif
where m.aktif group by m.id, m.nama, w.unit;

-- Wakaf / patungan fasilitas dengan progress bar
create table if not exists public.program_wakaf (
  id uuid primary key default gen_random_uuid(),
  judul text not null, deskripsi text,
  target numeric(14,2) not null check (target > 0),
  batas_waktu date,
  status text not null default 'berjalan' check (status in ('berjalan','tercapai','ditutup')),
  created_at timestamptz not null default now()
);
create table if not exists public.donasi_wakaf (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.program_wakaf(id) on delete cascade,
  warga_id uuid references public.warga(id) on delete set null,
  nama_donatur text,
  anonim boolean not null default false,
  nominal numeric(14,2) not null check (nominal > 0),
  bukti_path text,
  status text not null default 'menunggu' check (status in ('menunggu','terverifikasi','ditolak')),
  tanggal date not null default current_date
);
create or replace view public.v_progress_wakaf with (security_invoker = false) as
select p.id, p.judul, p.target, p.status,
       coalesce(sum(d.nominal) filter (where d.status='terverifikasi'),0) as terkumpul,
       round(100 * coalesce(sum(d.nominal) filter (where d.status='terverifikasi'),0) / p.target, 1) as persen
from public.program_wakaf p left join public.donasi_wakaf d on d.program_id = p.id
group by p.id;
grant select on public.v_progress_wakaf to authenticated;

-- QURBAN
create table if not exists public.qurban_periode (
  id uuid primary key default gen_random_uuid(),
  tahun_hijriah int not null unique, tahun_masehi int not null,
  harga_sapi_per_orang numeric(12,2), harga_kambing numeric(12,2),
  status text not null default 'pendaftaran' check (status in ('pendaftaran','penyembelihan','selesai'))
);
create table if not exists public.qurban_peserta (
  id uuid primary key default gen_random_uuid(),
  periode_id uuid not null references public.qurban_periode(id) on delete cascade,
  warga_id uuid references public.warga(id) on delete set null,
  nama_shohibul text not null,
  hewan text not null check (hewan in ('sapi','kambing')),
  kelompok_sapi int check (kelompok_sapi is null or kelompok_sapi > 0),  -- 1 kelompok = maks 7 orang
  nominal_dibayar numeric(12,2) not null default 0,
  created_at timestamptz not null default now(),
  check ((hewan = 'sapi') = (kelompok_sapi is not null))
);
create or replace function public.cek_kuota_sapi() returns trigger
language plpgsql as $$
begin
  if new.hewan = 'sapi' and (select count(*) from public.qurban_peserta
      where periode_id = new.periode_id and kelompok_sapi = new.kelompok_sapi
        and id <> coalesce(new.id, gen_random_uuid())) >= 7 then
    raise exception 'Kelompok sapi % sudah penuh (maks 7 orang)', new.kelompok_sapi;
  end if;
  return new;
end $$;
drop trigger if exists trg_kuota_sapi on public.qurban_peserta;
create trigger trg_kuota_sapi before insert or update on public.qurban_peserta
  for each row execute function public.cek_kuota_sapi();

create table if not exists public.qurban_kupon (
  id uuid primary key default gen_random_uuid(),
  periode_id uuid not null references public.qurban_periode(id) on delete cascade,
  warga_id uuid not null references public.warga(id) on delete cascade,
  kode text not null unique default encode(gen_random_bytes(8),'hex'),   -- isi QR Code
  jumlah_porsi int not null default 1,
  status text not null default 'belum' check (status in ('belum','diambil')),
  diambil_at timestamptz, petugas uuid
);
create or replace function public.tukar_kupon(_kode text) returns text
language plpgsql security definer set search_path = public as $$
declare _k public.qurban_kupon;
begin
  if not public.is_dkm() then raise exception 'Hanya pengurus DKM'; end if;
  select * into _k from public.qurban_kupon where kode = _kode for update;
  if not found then return 'TIDAK_VALID'; end if;
  if _k.status = 'diambil' then return 'SUDAH_DIAMBIL'; end if;
  update public.qurban_kupon set status='diambil', diambil_at=now(), petugas=auth.uid() where id=_k.id;
  return 'OK';
end $$;

-- Jadwal ibadah, kajian, kedukaan
create table if not exists public.dkm_petugas (
  id uuid primary key default gen_random_uuid(),
  tanggal date not null,
  peran text not null check (peran in ('imam','muadzin','khatib_jumat','kebersihan')),
  waktu_sholat text check (waktu_sholat in ('subuh','dzuhur','ashar','maghrib','isya','jumat')),
  nama text not null,
  warga_id uuid references public.warga(id) on delete set null
);
create table if not exists public.dkm_kajian (
  id uuid primary key default gen_random_uuid(),
  kelompok text not null check (kelompok in ('bapak','ibu','karang_taruna','tpa_tpq','umum')),
  tema text not null, penceramah text,
  hari text, tanggal date, waktu text, lokasi text default 'Musholla',
  berulang boolean not null default false
);
create table if not exists public.kedukaan (
  id uuid primary key default gen_random_uuid(),
  nama_almarhum text not null,
  warga_id uuid references public.warga(id) on delete set null,
  waktu_wafat timestamptz, lokasi_rumah_duka text, info_pemakaman text,
  status text not null default 'aktif' check (status in ('aktif','selesai')),
  dibuat_oleh uuid default auth.uid(),
  created_at timestamptz not null default now()
);

do $$ declare t text; begin
  foreach t in array array['dkm_transaksi','zakat_masuk','zakat_distribusi','donasi_wakaf','qurban_kupon'] loop
    execute format('drop trigger if exists trg_audit_%1$s on public.%1$s', t);
    execute format('create trigger trg_audit_%1$s after insert or update or delete on public.%1$s for each row execute function public.log_audit()', t);
  end loop; end $$;
