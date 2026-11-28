-- ============================================================================
-- 004 · MODUL 3: KEUANGAN & IURAN WARGA (KAS RT)
-- ============================================================================
-- LEGACY (dipakai UI saat ini): buku penerimaan iuran + alokasi otomatis.
create table if not exists public.iuran_keuangan (
  id uuid primary key default gen_random_uuid(),
  collection_id text not null,
  kwitansi text not null unique,
  unit text not null,
  blok text not null,
  nama_warga text not null,
  periode text not null,
  nominal numeric(12,2) not null default 0,
  alokasi_kebersihan numeric(12,2) generated always as (round(nominal * 0.50, 2)) stored,
  alokasi_keamanan numeric(12,2) generated always as (round(nominal * 0.3333, 2)) stored,
  alokasi_sosial numeric(12,2) generated always as (nominal - round(nominal * 0.50, 2) - round(nominal * 0.3333, 2)) stored,
  kanal_bayar text default 'QRIS RT',
  status text not null default 'Lunas',
  tgl_bayar date,
  kolektor text default 'Bendahara RT 04',
  created_at timestamptz not null default now()
);

-- LENGKAPI-iuran_keuangan: jika tabel sudah ada dari versi lain, pastikan semua kolom tersedia
alter table public.iuran_keuangan
  add column if not exists collection_id text, add column if not exists kwitansi text,
  add column if not exists unit text, add column if not exists blok text, add column if not exists nama_warga text,
  add column if not exists periode text, add column if not exists nominal numeric(12,2) default 0,
  add column if not exists kanal_bayar text default 'QRIS RT', add column if not exists status text default 'Lunas',
  add column if not exists tgl_bayar date, add column if not exists kolektor text default 'Bendahara RT 04',
  add column if not exists created_at timestamptz default now();

-- BARU: tagihan per rumah per jenis iuran per bulan.
create table if not exists public.jenis_iuran (
  id uuid primary key default gen_random_uuid(),
  kode text not null unique,                  -- kebersihan, keamanan, kas_rt, sosial
  nama text not null,
  nominal numeric(12,2) not null check (nominal >= 0),
  aktif boolean not null default true
);
create table if not exists public.tagihan (
  id uuid primary key default gen_random_uuid(),
  warga_id uuid not null references public.warga(id) on delete cascade,
  jenis_iuran_id uuid not null references public.jenis_iuran(id),
  periode date not null check (periode = date_trunc('month', periode)::date),  -- tanggal 1
  nominal numeric(12,2) not null,
  status text not null default 'belum'
    check (status in ('belum','menunggu_verifikasi','lunas','dibatalkan')),
  created_at timestamptz not null default now(),
  unique (warga_id, jenis_iuran_id, periode)
);
create table if not exists public.pembayaran (
  id uuid primary key default gen_random_uuid(),
  warga_id uuid not null references public.warga(id),
  tagihan_ids uuid[] not null,                -- 1 transfer boleh melunasi beberapa tagihan
  nominal numeric(12,2) not null check (nominal > 0),
  kanal text not null default 'transfer' check (kanal in ('transfer','tunai','qris','gateway')),
  bukti_path text,                            -- bucket bukti-bayar
  status text not null default 'menunggu' check (status in ('menunggu','terverifikasi','ditolak')),
  catatan text,
  diverifikasi_oleh uuid,
  tgl_bayar date not null default current_date,
  created_at timestamptz not null default now()
);
create table if not exists public.buku_kas (
  id uuid primary key default gen_random_uuid(),
  tanggal date not null default current_date,
  tipe text not null check (tipe in ('masuk','keluar')),
  kategori text not null,                     -- iuran, kebersihan, keamanan, lampu_jalan, rapat, dll.
  uraian text not null,
  nominal numeric(12,2) not null check (nominal > 0),
  nota_path text,                             -- bucket nota-kas (foto kuitansi)
  pembayaran_id uuid references public.pembayaran(id),
  dicatat_oleh uuid default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists idx_kas_tanggal on public.buku_kas(tanggal desc);

-- Buat tagihan satu bulan untuk semua rumah berpenghuni.
create or replace function public.generate_tagihan_bulanan(_periode date default date_trunc('month', current_date)::date)
returns int language plpgsql security definer set search_path = public as $$
declare _n int;
begin
  if not public.is_bendahara() then raise exception 'Hanya Bendahara'; end if;
  insert into public.tagihan(warga_id, jenis_iuran_id, periode, nominal)
  select w.id, j.id, date_trunc('month', _periode)::date, j.nominal
  from public.warga w cross join public.jenis_iuran j
  where j.aktif and w.status_hunian <> 'Kosong'
  on conflict do nothing;
  get diagnostics _n = row_count;
  return _n;
end $$;

-- Warga mengajukan pembayaran (bukti transfer) -> tagihan 'menunggu_verifikasi'.
create or replace function public.ajukan_pembayaran(_tagihan_ids uuid[], _bukti text, _kanal text default 'transfer')
returns uuid language plpgsql security definer set search_path = public as $$
declare _w uuid := public.my_warga_id(); _tot numeric; _id uuid; _ids uuid[];
begin
  -- hanya tagihan MILIK rumah ini yang masih 'belum' yang diproses (id asing diabaikan)
  select array_agg(id), sum(nominal) into _ids, _tot from public.tagihan
   where id = any(_tagihan_ids) and warga_id = _w and status = 'belum';
  if _tot is null then raise exception 'Tagihan tidak valid'; end if;
  insert into public.pembayaran(warga_id, tagihan_ids, nominal, kanal, bukti_path)
  values (_w, _ids, _tot, _kanal, _bukti) returning id into _id;
  update public.tagihan set status = 'menunggu_verifikasi' where id = any(_ids);
  return _id;
end $$;

-- Bendahara memverifikasi: tagihan lunas + otomatis tercatat di buku kas.
create or replace function public.verifikasi_pembayaran(_id uuid, _setuju boolean, _catatan text default null)
returns void language plpgsql security definer set search_path = public as $$
declare _p public.pembayaran;
begin
  if not public.is_bendahara() then raise exception 'Hanya Bendahara'; end if;
  select * into _p from public.pembayaran where id = _id and status = 'menunggu' for update;
  if not found then raise exception 'Pembayaran tidak ditemukan / sudah diproses'; end if;
  update public.pembayaran set status = case when _setuju then 'terverifikasi' else 'ditolak' end,
         catatan = _catatan, diverifikasi_oleh = auth.uid() where id = _id;
  update public.tagihan set status = case when _setuju then 'lunas' else 'belum' end
   where id = any(_p.tagihan_ids) and status = 'menunggu_verifikasi';
  if _setuju then
    insert into public.buku_kas(tipe, kategori, uraian, nominal, pembayaran_id)
    values ('masuk','iuran','Iuran warga (pembayaran '||_id||')', _p.nominal, _id);
  end if;
end $$;

create or replace view public.v_tunggakan with (security_invoker = true) as
select w.id as warga_id, w.unit, w.nama_kk, w.no_hp,
       count(*) as jumlah_tagihan, sum(t.nominal) as total_tunggakan, min(t.periode) as sejak
from public.tagihan t join public.warga w on w.id = t.warga_id
where t.status = 'belum' and t.periode < date_trunc('month', current_date)
group by w.id, w.unit, w.nama_kk, w.no_hp;

create or replace view public.v_saldo_kas with (security_invoker = true) as
select coalesce(sum(case when tipe='masuk' then nominal else -nominal end),0) as saldo,
       coalesce(sum(nominal) filter (where tipe='masuk'),0) as total_masuk,
       coalesce(sum(nominal) filter (where tipe='keluar'),0) as total_keluar
from public.buku_kas;

do $$ declare t text; begin
  foreach t in array array['iuran_keuangan','tagihan','pembayaran','buku_kas','jenis_iuran'] loop
    execute format('drop trigger if exists trg_audit_%1$s on public.%1$s', t);
    execute format('create trigger trg_audit_%1$s after insert or update or delete on public.%1$s for each row execute function public.log_audit()', t);
  end loop; end $$;
