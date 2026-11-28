# Palima Indah Residence — Paket Dokumentasi Teknis WebApp RT 04 / RW 08

Disusun dari: `palima-indah-supabase-github-lengkap.zip` (kode saat ini) + dokumen "Rincian menu dan fitur WebApp RT" (7 modul + 6 peran).

## Peta berkas
| Berkas | Isi |
|---|---|
| `01-SUPABASE.md` | Setup proyek, urutan migrasi, Auth, Storage, Realtime, backup, snippet klien JS |
| `02-GITHUB.md` | Struktur repo, branch, Pages, CI, secrets, alur kerja pengurus |
| `03-MODUL.md` | 7 modul: tabel, layar, alur, status (sudah ada / baru) |
| `04-AKSES-ADMIN.md` | 6 peran, matriks hak akses, onboarding akun, keamanan |
| `05-FITUR.md` | Katalog 60+ fitur: ID, prioritas, fase, kriteria selesai |
| `../supabase/migrations/001–009` | SQL siap jalan (skema, RLS, storage) |
| `../supabase/seed.sql` | Data awal + bootstrap Super Admin |
| `../.github/workflows/` | Deploy Pages, CI keamanan, migrasi manual |

## Hasil audit kode saat ini (WAJIB dibaca sebelum go-live)
**Yang sudah ada:** 8 tampilan (dashboard, warga, keuangan, kalender+ronda, pengumuman, pengaduan, surat, pengaturan), 8 tema, landing page, 7 tabel Supabase, workflow Pages.

**Temuan keamanan & arsitektur:**
1. **Login Admin bisa ditembus.** Di `index.html`, jika Supabase Auth gagal/tidak aktif, kode *tetap* menetapkan `role: 'admin'` asalkan kata sandi ≥ 6 karakter. Siapa pun bisa jadi "Admin" di browsernya.
2. **Login Warga tidak memakai kata sandi.** Hanya mencocokkan nama/unit; PIN tidak diverifikasi.
3. **Peran hanya disimpan di `localStorage`** (`pir_v3_user`) → bisa diubah lewat DevTools. Keamanan sejati harus di **RLS database**, bukan di JavaScript.
4. **Policy RLS lama terlalu longgar:** `for all to authenticated using (true)` = semua akun login (termasuk warga) bisa baca/ubah/hapus semua data. Tabel `warga` memuat nomor HP.
5. **Sinkronisasi Supabase belum ada.** Klien hanya dibuat (`createClient`); data dibaca/tulis ke `localStorage`. Data tidak dibagi antar perangkat.
6. `pengumuman.tanggal_publikasi` bertipe `text` (sulit diurutkan/difilter).
7. Pustaka CDN `supabase-js@2` & Tailwind CDN tidak di-pin versi; Tailwind CDN tidak untuk produksi.
8. Cakupan fitur: baru ±35% dari dokumen (belum ada: KK/NIK anggota, mutasi, bansos, tracking surat, QR TTE, tagihan otomatis, polling, panic button, buku tamu, inventaris, seluruh modul DKM).

**Perbaikan yang sudah disiapkan di paket ini:** migrasi 001–009 (peran + RLS ketat + audit), workflow CI pemindai rahasia, deploy hanya berkas web.

## Urutan kerja yang disarankan
1. **Hari 1 – Fondasi:** buat proyek Supabase → jalankan 001–009 → `seed.sql` → buat Super Admin (`01-SUPABASE.md` §2).
2. **Hari 2 – Repo:** unggah ke GitHub → aktifkan Pages → pasang CI (`02-GITHUB.md`).
3. **Minggu 1 – Tutup celah login:** ganti login lokal dengan Supabase Auth penuh (`04-AKSES-ADMIN.md` §6).
4. **Minggu 2–4 – Fase 1 (MVP):** Modul 1–4 sesuai `05-FITUR.md`.
5. **Bulan 2 – Fase 2:** Keamanan, Inventaris. **Bulan 3 – Fase 3:** DKM (siapkan sebelum Ramadan/Idul Adha).

## Asumsi yang saya ambil (mohon dikonfirmasi)
- Satu akun = satu rumah/KK (Kepala Keluarga), sesuai tabel peran di dokumen.
- Ketua RT: baca-saja pada keuangan DKM (dokumen menyebut DKM "independen").
- Pembayaran iuran fase awal: unggah bukti transfer + verifikasi Bendahara; Payment Gateway ditunda ke Fase 4.
- Hanya Super Admin yang boleh memberi/mencabut peran.
- Peran "Keamanan/Satpam" belum ada di dokumen; direkomendasikan ditambah (`04-AKSES-ADMIN.md` §7).
- **Skrip SQL belum saya jalankan di database sungguhan** (tidak ada Postgres di lingkungan ini). Jalankan dulu di proyek Supabase percobaan.
