-- ============================================================================
-- SEED · data awal. Jalankan SETELAH 001–009.
-- ============================================================================
insert into public.jenis_iuran(kode, nama, nominal) values
  ('kebersihan','Iuran Kebersihan', 50000),
  ('keamanan','Iuran Keamanan / Satpam', 33330),
  ('sosial','Dana Sosial & Kematian', 16670)
on conflict (kode) do nothing;      -- SESUAIKAN nominal dengan keputusan rapat RT

insert into public.dkm_dompet(kode, nama) values
  ('operasional','Operasional Musholla (listrik, air, marbot, kebersihan)'),
  ('pembangunan','Pembangunan / Renovasi'),
  ('sosial_umat','Sosial Umat'),
  ('zakat','Zakat, Infak & Sedekah')
on conflict (kode) do nothing;

insert into public.kontak_penting(kategori, nama, no_telp, urutan) values
  ('ambulans','Ambulans','118',1),
  ('pemadam','Pemadam Kebakaran','113',2),
  ('polisi','Polisi','110',3)
on conflict do nothing;

insert into public.app_settings(key, value, is_public) values
  ('identitas_rt', '{"nama":"RT 04 / RW 08 Palima Indah Residence","kota":"Serang"}', true)
on conflict (key) do nothing;

-- ---------- BOOTSTRAP SUPER ADMIN PERTAMA ----------
-- 1) Buat user di Dashboard > Authentication > Users (email + password kuat).
-- 2) Ganti email di bawah lalu jalankan:
-- insert into public.user_roles(user_id, role)
--   select id, 'super_admin' from auth.users where email = 'admin@palimaindah.id'
--   on conflict do nothing;
--
-- Beri role pengurus lain (contoh):
-- insert into public.user_roles(user_id, role) select id,'bendahara' from auth.users where email='bendahara@palimaindah.id';
-- insert into public.user_roles(user_id, role, jabatan_dkm) select id,'pengurus_dkm','ketua' from auth.users where email='ketua.dkm@palimaindah.id';
--
-- Tautkan akun warga ke rumahnya:
-- update public.profiles set warga_id = (select id from public.warga where unit='Blok A No. 01')
--  where id = (select id from auth.users where email='warga.a01@palimaindah.id');
