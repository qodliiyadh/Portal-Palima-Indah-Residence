-- ============================================================================
-- 009 · STORAGE (upload bukti, lampiran, nota, QRIS)
-- Konvensi path: <warga_id>/<nama-file>  untuk unggahan warga
-- ============================================================================
-- Idempotent: hapus policy lama bernama sama (nama policy di file ini bersifat unik milik proyek ini)
do $$ declare r record; begin
  for r in select policyname from pg_policies where schemaname='storage' and tablename='objects'
           and policyname ~ '(_warga_insert|_baca|_tulis)$' loop
    execute format('drop policy if exists %I on storage.objects', r.policyname);
  end loop; end $$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('surat-lampiran','surat-lampiran', false, 3145728, array['image/jpeg','image/png','application/pdf']),
  ('bukti-bayar',   'bukti-bayar',    false, 3145728, array['image/jpeg','image/png','application/pdf']),
  ('pengaduan-foto','pengaduan-foto', false, 3145728, array['image/jpeg','image/png','image/webp']),
  ('nota-kas',      'nota-kas',       false, 3145728, array['image/jpeg','image/png','application/pdf']),
  ('dkm-nota',      'dkm-nota',       false, 3145728, array['image/jpeg','image/png','application/pdf']),
  ('surat-terbit',  'surat-terbit',   false, 5242880, array['application/pdf']),
  ('qris',          'qris',           true,  1048576, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

-- Unggahan milik warga: folder pertama = warga_id miliknya
do $$ declare b text; begin
  foreach b in array array['surat-lampiran','bukti-bayar','pengaduan-foto'] loop
    execute format($f$create policy "%1$s_warga_insert" on storage.objects for insert to authenticated
      with check (bucket_id = %1$L and (storage.foldername(name))[1] = public.my_warga_id()::text)$f$, b);
    execute format($f$create policy "%1$s_baca" on storage.objects for select to authenticated
      using (bucket_id = %1$L and ((storage.foldername(name))[1] = public.my_warga_id()::text or public.is_staff_rt()))$f$, b);
  end loop;
end $$;
-- Nota kas RT: terbuka untuk warga login (transparansi), tulis oleh Bendahara
create policy "nota_kas_baca"  on storage.objects for select to authenticated using (bucket_id = 'nota-kas');
create policy "nota_kas_tulis" on storage.objects for all    to authenticated
  using (bucket_id = 'nota-kas' and public.is_bendahara()) with check (bucket_id = 'nota-kas' and public.is_bendahara());
-- DKM
create policy "dkm_nota_baca"  on storage.objects for select to authenticated using (bucket_id = 'dkm-nota');
create policy "dkm_nota_tulis" on storage.objects for all    to authenticated
  using (bucket_id = 'dkm-nota' and public.is_dkm()) with check (bucket_id = 'dkm-nota' and public.is_dkm());
create policy "qris_tulis"     on storage.objects for all    to authenticated
  using (bucket_id = 'qris' and public.is_dkm()) with check (bucket_id = 'qris' and public.is_dkm());
-- Surat terbit (PDF bertanda tangan): Sekretaris/Ketua tulis; pemohon membaca lewat signed URL
create policy "surat_terbit_tulis" on storage.objects for all to authenticated
  using (bucket_id = 'surat-terbit' and public.is_sekretaris()) with check (bucket_id = 'surat-terbit' and public.is_sekretaris());
create policy "surat_terbit_baca"  on storage.objects for select to authenticated
  using (bucket_id = 'surat-terbit' and (public.is_staff_rt() or (storage.foldername(name))[1] = public.my_warga_id()::text));
