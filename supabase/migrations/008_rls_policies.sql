-- ============================================================================
-- 008 · ROW LEVEL SECURITY — INTI KEAMANAN
-- Prinsip: tolak semua secara default; buka seminimal mungkin per peran.
-- Matriks lengkap: docs/04-AKSES-ADMIN.md
-- ============================================================================
-- 1) Aktifkan RLS di SEMUA tabel public
do $$ declare r record; begin
  for r in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', r.tablename);
  end loop; end $$;

-- 2) Hapus policy lama yang terlalu longgar (using (true) untuk semua user login)
do $$ declare r record; begin
  for r in select policyname, tablename from pg_policies where schemaname='public' loop
    execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
  end loop; end $$;

-- 3) Helper pembuat policy singkat
create or replace procedure public._pol(_tbl text, _name text, _cmd text, _to text, _using text, _check text default null)
language plpgsql as $$
begin
  execute format('create policy %I on public.%I for %s to %s %s %s', _name, _tbl, _cmd, _to,
     case when _using is not null and lower(_cmd) <> 'insert' then 'using ('||_using||')' else '' end,
     case when _check is not null then 'with check ('||_check||')' else '' end);
end $$;

-- ===== CORE =====
-- nilai 'aktif' asli profil (tanpa filter aktif) agar akun nonaktif tidak bisa mengaktifkan diri sendiri
create or replace function public.profile_aktif() returns boolean
language sql stable security definer set search_path = public as $$ select aktif from public.profiles where id = auth.uid() $$;
grant execute on function public.profile_aktif() to authenticated;
call public._pol('profiles','profil_sendiri_baca','select','authenticated','id = auth.uid() or public.is_staff_rt()');
call public._pol('profiles','profil_sendiri_ubah','update','authenticated','id = auth.uid()','id = auth.uid() and aktif is not distinct from public.profile_aktif() and warga_id is not distinct from (select p.warga_id from public.profiles p where p.id = auth.uid())');
call public._pol('profiles','profil_admin_kelola','all','authenticated','public.is_sekretaris()','public.is_sekretaris()');
call public._pol('user_roles','role_baca_sendiri','select','authenticated','user_id = auth.uid() or public.is_ketua()');
call public._pol('user_roles','role_super_admin_kelola','all','authenticated','public.is_super()','public.is_super()');
call public._pol('app_settings','setting_publik','select','anon, authenticated','is_public');
call public._pol('app_settings','setting_staf_baca','select','authenticated','public.is_staff_rt() or public.is_dkm()');
call public._pol('app_settings','setting_ketua_kelola','all','authenticated','public.is_ketua()','public.is_ketua()');
call public._pol('audit_log','audit_ketua_baca','select','authenticated','public.is_ketua()');

-- ===== MODUL 1 KEPENDUDUKAN =====
call public._pol('warga','warga_sendiri_baca','select','authenticated','id = public.my_warga_id() or public.is_staff_rt() or public.is_dkm()');
call public._pol('warga','warga_sekretaris_kelola','all','authenticated','public.is_sekretaris()','public.is_sekretaris()');
call public._pol('anggota_keluarga','anggota_sendiri_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_sekretaris()');
call public._pol('anggota_keluarga','anggota_sendiri_tulis','all','authenticated','warga_id = public.my_warga_id() or public.is_sekretaris()','warga_id = public.my_warga_id() or public.is_sekretaris()');
call public._pol('mutasi_warga','mutasi_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_sekretaris()');
call public._pol('mutasi_warga','mutasi_ajukan','insert','authenticated','true','(warga_id = public.my_warga_id() and status = ''diajukan'') or public.is_sekretaris()');
call public._pol('mutasi_warga','mutasi_proses','update','authenticated','public.is_sekretaris()','public.is_sekretaris()');
call public._pol('bansos','bansos_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_sekretaris()');
call public._pol('bansos','bansos_kelola','all','authenticated','public.is_sekretaris()','public.is_sekretaris()');

-- ===== MODUL 2 PERSURATAN =====
call public._pol('pengajuan_surat','pengajuan_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_sekretaris()');
call public._pol('pengajuan_surat','pengajuan_buat','insert','authenticated','true','warga_id = public.my_warga_id() and status = ''menunggu_verifikasi''');
call public._pol('pengajuan_surat','pengajuan_proses','update','authenticated','public.is_sekretaris()','public.is_sekretaris()');
call public._pol('surat_arsip','arsip_baca_staf','select','authenticated','public.is_staff_rt()');
call public._pol('surat_arsip','arsip_baca_pemohon','select','authenticated',
  'pengajuan_id in (select id from public.pengajuan_surat where warga_id = public.my_warga_id())');
call public._pol('surat_arsip','arsip_sekretaris_kelola','all','authenticated','public.is_sekretaris()','public.is_sekretaris()');
call public._pol('nomor_surat_counter','counter_tutup','select','authenticated','false');

-- ===== MODUL 3 KEUANGAN =====
call public._pol('jenis_iuran','jenis_iuran_baca','select','authenticated','true');
call public._pol('jenis_iuran','jenis_iuran_bendahara','all','authenticated','public.is_bendahara()','public.is_bendahara()');
call public._pol('tagihan','tagihan_baca','select','authenticated','warga_id = public.my_warga_id() or public.can_read_keuangan()');
call public._pol('tagihan','tagihan_bendahara','all','authenticated','public.is_bendahara()','public.is_bendahara()');
call public._pol('pembayaran','bayar_baca','select','authenticated','warga_id = public.my_warga_id() or public.can_read_keuangan()');
call public._pol('pembayaran','bayar_bendahara','all','authenticated','public.is_bendahara()','public.is_bendahara()');
-- Warga mengajukan pembayaran HANYA lewat RPC ajukan_pembayaran() (tidak ada policy insert langsung).
call public._pol('buku_kas','kas_transparan_baca','select','authenticated','true');      -- transparansi ke semua warga login
call public._pol('buku_kas','kas_bendahara','all','authenticated','public.is_bendahara()','public.is_bendahara()');
call public._pol('iuran_keuangan','iuran_legacy_baca','select','authenticated','public.can_read_keuangan()');
call public._pol('iuran_keuangan','iuran_legacy_bendahara','all','authenticated','public.is_bendahara()','public.is_bendahara()');

-- ===== MODUL 4 INFORMASI =====
call public._pol('pengumuman','pengumuman_publik','select','anon, authenticated','true');
call public._pol('pengumuman','pengumuman_rt_kelola','all','authenticated',
  '(lingkup = ''rt'' and public.is_ketua()) or (lingkup = ''dkm'' and public.is_dkm())',
  '(lingkup = ''rt'' and public.is_ketua()) or (lingkup = ''dkm'' and public.is_dkm())');
call public._pol('agenda_kegiatan','agenda_publik','select','anon, authenticated','true');
call public._pol('agenda_kegiatan','agenda_kelola','all','authenticated',
  '(lingkup = ''rt'' and public.is_sekretaris()) or (lingkup = ''dkm'' and public.is_dkm())',
  '(lingkup = ''rt'' and public.is_sekretaris()) or (lingkup = ''dkm'' and public.is_dkm())');
call public._pol('agenda_rsvp','rsvp_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_staff_rt() or public.is_dkm()');
call public._pol('agenda_rsvp','rsvp_tulis','all','authenticated','warga_id = public.my_warga_id()','warga_id = public.my_warga_id()');
call public._pol('polling','polling_baca','select','authenticated','status <> ''draft'' or public.is_ketua()');
call public._pol('polling','polling_ketua','all','authenticated','public.is_ketua()','public.is_ketua()');
call public._pol('polling_opsi','opsi_baca','select','authenticated','true');
call public._pol('polling_opsi','opsi_ketua','all','authenticated','public.is_ketua()','public.is_ketua()');
call public._pol('polling_suara','suara_milik_sendiri','select','authenticated','warga_id = public.my_warga_id()');
call public._pol('polling_suara','suara_beri','insert','authenticated','true',
  'warga_id = public.my_warga_id() and exists (select 1 from public.polling p where p.id = polling_id and p.status = ''buka'' and now() between p.mulai and p.selesai)');
call public._pol('pengaduan','pengaduan_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_staff_rt()');
call public._pol('pengaduan','pengaduan_buat','insert','authenticated','true','warga_id = public.my_warga_id() and status = ''Menunggu''');
call public._pol('pengaduan','pengaduan_tanggapi','update','authenticated','public.is_staff_rt()','public.is_staff_rt()');

-- ===== MODUL 5 KEAMANAN =====
call public._pol('panic_alert','panic_buat','insert','authenticated','true','warga_id = public.my_warga_id() and status = ''aktif''');
call public._pol('panic_alert','panic_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_staff_rt()');
call public._pol('panic_alert','panic_tangani','update','authenticated','public.is_staff_rt()','public.is_staff_rt()');
call public._pol('jadwal_ronda','ronda_publik','select','anon, authenticated','true');
call public._pol('jadwal_ronda','ronda_kelola','all','authenticated','public.is_sekretaris()','public.is_sekretaris()');
call public._pol('buku_tamu','tamu_baca','select','authenticated','tujuan_warga_id = public.my_warga_id() or public.is_staff_rt()');
call public._pol('buku_tamu','tamu_catat','all','authenticated','public.is_staff_rt()','public.is_staff_rt()');
call public._pol('kontak_penting','kontak_publik','select','anon, authenticated','true');
call public._pol('kontak_penting','kontak_kelola','all','authenticated','public.is_sekretaris()','public.is_sekretaris()');

-- ===== MODUL 6 INVENTARIS =====
call public._pol('inventaris','inv_baca','select','authenticated','true');
call public._pol('inventaris','inv_kelola','all','authenticated',
  '(lingkup = ''rt'' and public.is_sekretaris()) or (lingkup = ''dkm'' and public.is_dkm())',
  '(lingkup = ''rt'' and public.is_sekretaris()) or (lingkup = ''dkm'' and public.is_dkm())');
call public._pol('peminjaman_inventaris','pinjam_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_sekretaris() or public.is_dkm()');
call public._pol('peminjaman_inventaris','pinjam_ajukan','insert','authenticated','true','warga_id = public.my_warga_id() and status = ''diajukan''');
call public._pol('peminjaman_inventaris','pinjam_proses','update','authenticated','public.is_sekretaris() or public.is_dkm()','public.is_sekretaris() or public.is_dkm()');

-- ===== MODUL 7 DKM =====
call public._pol('dkm_dompet','dompet_baca','select','authenticated','true');
call public._pol('dkm_dompet','dompet_kelola','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('dkm_transaksi','dkm_trx_baca','select','authenticated','true');            -- laporan transparan untuk jamaah
call public._pol('dkm_transaksi','dkm_trx_kelola','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('mustahik','mustahik_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');   -- data sensitif: DKM saja
call public._pol('zakat_masuk','zakat_masuk_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_dkm()');
call public._pol('zakat_masuk','zakat_masuk_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('zakat_distribusi','zakat_dist_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('program_wakaf','wakaf_baca','select','authenticated','true');
call public._pol('program_wakaf','wakaf_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('donasi_wakaf','donasi_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_dkm()');
call public._pol('donasi_wakaf','donasi_beri','insert','authenticated','true','warga_id = public.my_warga_id() and status = ''menunggu''');
call public._pol('donasi_wakaf','donasi_dkm','update','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('qurban_periode','qurban_periode_baca','select','authenticated','true');
call public._pol('qurban_periode','qurban_periode_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('qurban_peserta','qurban_peserta_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_dkm()');
call public._pol('qurban_peserta','qurban_peserta_daftar','insert','authenticated','true','warga_id = public.my_warga_id()');
call public._pol('qurban_peserta','qurban_peserta_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('qurban_kupon','kupon_baca','select','authenticated','warga_id = public.my_warga_id() or public.is_dkm()');
call public._pol('qurban_kupon','kupon_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('dkm_petugas','petugas_baca','select','anon, authenticated','true');
call public._pol('dkm_petugas','petugas_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('dkm_kajian','kajian_baca','select','anon, authenticated','true');
call public._pol('dkm_kajian','kajian_dkm','all','authenticated','public.is_dkm()','public.is_dkm()');
call public._pol('kedukaan','kedukaan_baca','select','authenticated','true');
call public._pol('kedukaan','kedukaan_kelola','all','authenticated','public.is_dkm() or public.is_sekretaris()','public.is_dkm() or public.is_sekretaris()');

-- 4) Kunci fungsi: function baru di Supabase otomatis boleh dipanggil anon -> cabut, lalu buka seperlunya.
revoke execute on all functions in schema public from anon;
grant execute on function public.verifikasi_surat(text) to anon;
alter default privileges in schema public revoke execute on functions from anon;
-- View: cabut akses tamu
revoke all on all tables in schema public from anon;
grant select on public.pengumuman, public.agenda_kegiatan, public.jadwal_ronda,
                public.kontak_penting, public.dkm_petugas, public.dkm_kajian, public.app_settings to anon;
