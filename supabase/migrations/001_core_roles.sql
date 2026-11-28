-- ============================================================================
-- 001 · CORE: ROLE, PROFIL, AUDIT, FUNGSI AKSES
-- Jalankan PERTAMA. Idempotent (aman dijalankan ulang).
-- ============================================================================
create extension if not exists pgcrypto;

do $$ begin
  create type public.app_role as enum
    ('super_admin','ketua_rt','sekretaris','bendahara','pengurus_dkm','warga');
exception when duplicate_object then null; end $$;

create or replace function public.set_updated_at() returns trigger
language plpgsql as $$ begin new.updated_at = now(); return new; end $$;

-- PROFIL: 1 baris per akun Supabase Auth. warga_id menghubungkan akun ke rumah/KK.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nama text,
  no_hp text,
  warga_id uuid,                       -- FK ditambahkan di 002 (setelah tabel warga ada)
  aktif boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);


-- Jika tabel sudah ada dari template lain, lengkapi kolom yang dibutuhkan.
alter table public.profiles
  add column if not exists nama text,
  add column if not exists no_hp text,
  add column if not exists warga_id uuid,
  add column if not exists aktif boolean not null default true,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

-- ROLE: satu akun boleh punya >1 role (mis. Bendahara RT + Warga).
create table if not exists public.user_roles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.app_role not null,
  jabatan_dkm text check (jabatan_dkm in ('ketua','bendahara','sekretaris')),
  created_at timestamptz not null default now(),
  unique (user_id, role)
);


alter table public.user_roles
  add column if not exists jabatan_dkm text,
  add column if not exists created_at timestamptz not null default now();

-- Pengaturan aplikasi (QRIS RT, nama RT, dst). is_public=true boleh dibaca tamu.
create table if not exists public.app_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  is_public boolean not null default false,
  updated_at timestamptz not null default now()
);

-- Buat profil otomatis saat akun baru terdaftar. TIDAK memberi role apa pun.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, nama) values (new.id, coalesce(new.raw_user_meta_data->>'nama', split_part(new.email,'@',1)))
  on conflict do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- FUNGSI PEMERIKSA AKSES (dipakai semua policy RLS) ----------
create or replace function public.has_any_role(_roles public.app_role[]) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.user_roles ur
    join public.profiles p on p.id = ur.user_id and p.aktif
    where ur.user_id = auth.uid()
      and (ur.role = 'super_admin' or ur.role = any(_roles)));
$$;
create or replace function public.is_staff_rt()  returns boolean language sql stable as
$$ select public.has_any_role(array['ketua_rt','sekretaris','bendahara']::public.app_role[]) $$;
create or replace function public.is_ketua()     returns boolean language sql stable as
$$ select public.has_any_role(array['ketua_rt']::public.app_role[]) $$;
create or replace function public.is_sekretaris() returns boolean language sql stable as
$$ select public.has_any_role(array['ketua_rt','sekretaris']::public.app_role[]) $$;
create or replace function public.is_bendahara() returns boolean language sql stable as
$$ select public.has_any_role(array['bendahara']::public.app_role[]) $$;
create or replace function public.can_read_keuangan() returns boolean language sql stable as
$$ select public.has_any_role(array['ketua_rt','bendahara']::public.app_role[]) $$;
create or replace function public.is_dkm()       returns boolean language sql stable as
$$ select public.has_any_role(array['pengurus_dkm']::public.app_role[]) $$;
create or replace function public.is_super()     returns boolean language sql stable as
$$ select public.has_any_role(array[]::public.app_role[]) $$;
create or replace function public.my_warga_id()   returns uuid
language sql stable security definer set search_path = public as
$$ select warga_id from public.profiles where id = auth.uid() and aktif $$;

revoke execute on all functions in schema public from anon;
grant execute on all functions in schema public to authenticated;

-- ---------- AUDIT LOG (siapa mengubah apa) ----------
create table if not exists public.audit_log (
  id bigint generated always as identity primary key,
  waktu timestamptz not null default now(),
  aktor uuid default auth.uid(),
  tabel text not null,
  aksi text not null,
  row_id text,
  data_lama jsonb,
  data_baru jsonb
);
create or replace function public.log_audit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_log(tabel, aksi, row_id, data_lama, data_baru)
  values (tg_table_name, tg_op,
          coalesce(to_jsonb(new)->>'id', to_jsonb(old)->>'id'),
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end);
  return coalesce(new, old);
end $$;

drop trigger if exists trg_profiles_upd on public.profiles;
create trigger trg_profiles_upd before update on public.profiles
  for each row execute function public.set_updated_at();
drop trigger if exists trg_audit_user_roles on public.user_roles;
create trigger trg_audit_user_roles after insert or update or delete on public.user_roles
  for each row execute function public.log_audit();
