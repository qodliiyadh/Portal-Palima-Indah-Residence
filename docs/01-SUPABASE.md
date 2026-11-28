# 01 · Panduan Supabase

## 1. Membuat proyek
1. supabase.com → **New project**. Region: **Southeast Asia (Singapore)** (terdekat dari Serang). Simpan *Database password* di pengelola kata sandi.
2. Buat **dua proyek**: `palima-indah-staging` (uji) dan `palima-indah-prod`. Jalankan skrip di staging dulu.
3. **Settings → API:** catat `Project URL` dan `anon public key`. **`service_role` key tidak boleh masuk repo/HTML/Pages.**

## 2. Menjalankan migrasi (SQL Editor, urut)
| # | File | Fungsi |
|---|---|---|
| 1 | `001_core_roles.sql` | enum peran, `profiles`, `user_roles`, fungsi pemeriksa akses, `audit_log` |
| 2 | `002_kependudukan.sql` | `warga`, `anggota_keluarga`, `mutasi_warga`, `bansos`, view lansia/balita/bumil |
| 3 | `003_persuratan.sql` | `pengajuan_surat`, `surat_arsip`, penomoran, verifikasi QR |
| 4 | `004_keuangan_rt.sql` | `jenis_iuran`, `tagihan`, `pembayaran`, `buku_kas`, RPC verifikasi |
| 5 | `005_informasi_komunikasi.sql` | pengumuman, agenda+RSVP, polling, pengaduan |
| 6 | `006_keamanan_inventaris.sql` | panic button, ronda, buku tamu, kontak, inventaris & peminjaman |
| 7 | `007_dkm_musholla.sql` | dompet DKM, ZISWAF, wakaf, qurban+kupon, petugas, kajian, kedukaan |
| 8 | `008_rls_policies.sql` | **RLS semua tabel** (hapus policy lama yang longgar) |
| 9 | `009_storage.sql` | bucket + policy unggahan |
| – | `seed.sql` | iuran, dompet DKM, kontak darurat |

Semua skrip *idempotent* (aman diulang) dan **memperkaya tabel lama** (`warga`, `iuran_keuangan`, `pengumuman`, dst.) tanpa menghapus data, sehingga `index.html` versi sekarang tetap berjalan.

**Via CLI (opsional):** `supabase link --project-ref <ref>` lalu `supabase db push`, atau gunakan workflow `supabase-migrate.yml`.

## 3. Super Admin pertama
1. **Authentication → Users → Add user** (email + sandi kuat 14+ karakter).
2. Jalankan potongan *bootstrap* di bagian bawah `seed.sql` (ganti email).
3. Mulai sekarang peran lain hanya bisa diberikan oleh Super Admin (lihat `04-AKSES-ADMIN.md`).

## 4. Pengaturan Auth (Authentication → Providers / URL Configuration)
- **Email provider:** aktif. *Confirm email:* aktif jika memakai email asli; nonaktif jika memakai email sintetis (`a01@palimaindah.id`) yang dibuat admin.
- **Disable sign ups:** **ON.** Akun hanya dibuat Admin; mencegah orang luar mendaftar sendiri.
- **Site URL:** `https://<user>.github.io/<repo>/`; tambahkan ke *Redirect URLs*.
- **Password:** minimal 10 karakter; aktifkan *leaked password protection* bila tersedia.
- **MFA (TOTP):** wajibkan untuk Super Admin, Ketua RT, Bendahara, Ketua DKM (halaman Auth → MFA).
- **Rate limits:** biarkan default; jangan dinaikkan.

## 5. Cara kerja keamanan (inti)
```
Browser (anon key, publik) ──JWT user──► PostgREST ──► RLS policy ──► data
                                                     ▲
                       has_any_role(), my_warga_id() membaca user_roles & profiles
```
- Anon key *memang publik*; yang melindungi data adalah **RLS**. Karena itu `008` mengaktifkan RLS di **setiap** tabel dan mencabut akses `anon` kecuali: pengumuman, agenda, ronda, kontak penting, petugas & kajian DKM, pengaturan publik.
- Operasi sensitif **dipaksa lewat RPC** (`SECURITY DEFINER`) yang memeriksa peran: `ajukan_pembayaran`, `verifikasi_pembayaran`, `generate_tagihan_bulanan`, `next_nomor_surat`, `tukar_kupon`, `hasil_polling`.
- Setiap perubahan pada data uang, surat, role, NIK dicatat otomatis di `audit_log` (dibaca Ketua).

## 6. Storage
| Bucket | Akses | Isi |
|---|---|---|
| `surat-lampiran` | privat, folder `<warga_id>/` | foto KTP/KK untuk pengajuan surat |
| `bukti-bayar` | privat, folder `<warga_id>/` | bukti transfer iuran |
| `pengaduan-foto` | privat, folder `<warga_id>/` | foto keluhan |
| `nota-kas` | baca: warga login; tulis: Bendahara | foto kuitansi kas RT |
| `dkm-nota` | baca: warga login; tulis: DKM | nota kas musholla |
| `surat-terbit` | baca: pemilik & pengurus; tulis: Sekretaris/Ketua | PDF surat bertanda tangan |
| `qris` | **publik** baca; tulis: DKM | gambar QRIS musholla |

Batas ukuran 3 MB (5 MB untuk PDF surat). Kompres foto di browser sebelum upload (target < 500 KB).
Gunakan `createSignedUrl(path, 300)` untuk menampilkan berkas privat.

## 7. Realtime & notifikasi
- Tabel `panic_alert` sudah ditambahkan ke publikasi `supabase_realtime` (bila publikasi ada).
- Notifikasi WhatsApp untuk tunggakan/panic: gunakan **Edge Function** + penyedia WA gateway resmi (kunci disimpan di *Edge Function Secrets*, bukan di klien). Jadwalkan dengan `pg_cron` (tagihan tgl 1; pengingat tgl 10).

Fase awal: Bendahara menekan tombol **“Buat tagihan bulan ini”** (`rpc('generate_tagihan_bulanan')`). Otomatisasi `pg_cron` ditambahkan di Fase 3 setelah alur manual stabil.

## 8. Cadangan & pemulihan
- Plan Free **tidak** menyediakan backup harian terjamin. Ekspor berkala: Dashboard → Database → Backups (Pro) atau `supabase db dump -f backup.sql` tiap minggu ke penyimpanan terenkripsi.
- Data kependudukan = data pribadi. Batasi unduhan CSV hanya untuk Sekretaris/Ketua dan catat di audit.
- Free plan *pause* proyek setelah 7 hari tanpa aktivitas; untuk produksi pertimbangkan Pro.

## 9. Pola klien JavaScript (menggantikan `localStorage`)
```js
const sb = window.supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);

// Login (satu-satunya sumber peran = database)
const { error } = await sb.auth.signInWithPassword({ email, password });

// Ambil peran SETELAH login — jangan simpan sebagai kebenaran di localStorage
const { data: roles } = await sb.from('user_roles').select('role, jabatan_dkm');
const { data: prof }  = await sb.from('profiles').select('nama, warga_id').single();

// Baca data (RLS otomatis menyaring sesuai pengguna)
const { data: tagihan } = await sb.from('tagihan').select('*, jenis_iuran(nama)').eq('status','belum');

// Operasi bernilai uang → RPC
await sb.rpc('ajukan_pembayaran', { _tagihan_ids: ids, _bukti: path });
await sb.rpc('verifikasi_pembayaran', { _id: payId, _setuju: true });

// Upload bukti (folder = warga_id)
await sb.storage.from('bukti-bayar').upload(`${prof.warga_id}/${Date.now()}.jpg`, file);

// Realtime panic button (sisi pengurus)
sb.channel('panic').on('postgres_changes',
  { event: 'INSERT', schema: 'public', table: 'panic_alert' }, p => bunyikanAlarm(p.new)).subscribe();
```
**Pemetaan tabel lama → UI sekarang** (supaya migrasi UI bertahap): `wargaList→warga`, `iuranList→iuran_keuangan`, `agendaList→agenda_kegiatan`, `rondaList→jadwal_ronda`, `pengumumanList→pengumuman`, `pengaduanList→pengaduan`, `suratList→surat_arsip`. Field UI `nama`→`nama_kk`, `status`→`status_hunian`, `anggota`→`jumlah_anggota`, `hp`→`no_hp`.

## 10. Checklist sebelum go-live
- [ ] RLS aktif di semua tabel (`select tablename, rowsecurity from pg_tables where schemaname='public';` semua `true`)
- [ ] Uji sebagai tiap peran + sebagai tamu (anon): coba baca/ubah data peran lain → harus ditolak
- [ ] Disable sign-ups ON · MFA untuk 4 peran kunci · kata sandi default dihapus
- [ ] `service_role` tidak ada di repo (CI memeriksa)
- [ ] Ekspor cadangan pertama berhasil dipulihkan di staging
