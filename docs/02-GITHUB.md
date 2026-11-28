# 02 · Panduan GitHub

## 1. Struktur repository
```
palima-indah/
├─ index.html                      # WebApp (satu berkas, sudah berjalan)
├─ assets/                         # (opsional) logo, ikon, gambar
├─ README.md
├─ docs/                           # dokumen ini (tidak ikut dipublikasi ke Pages)
├─ supabase/
│  ├─ migrations/001…009_*.sql     # skema + RLS + storage (berurutan)
│  └─ seed.sql
└─ .github/
   ├─ workflows/deploy-pages.yml   # publikasi otomatis
   ├─ workflows/ci.yml             # pemindai rahasia & cek dasar
   ├─ workflows/supabase-migrate.yml  # migrasi manual + persetujuan
   └─ CODEOWNERS
```
Workflow Pages sekarang hanya menyalin `index.html` dan `assets/` ke `_site/`, jadi folder `supabase/` & `docs/` **tidak ikut tayang publik** (versi lama mengunggah seluruh repo `path: '.'`).

## 2. Setup awal (±15 menit)
1. GitHub → **New repository** → nama `palima-indah`. Visibilitas **Private** direkomendasikan (GitHub Pages dari repo privat butuh plan berbayar; jika memakai Free, gunakan Public — aman selama tidak ada rahasia, karena anon key memang publik).
2. Unggah seluruh isi paket ini (drag & drop di web, atau `git init && git add . && git commit -m "init" && git push`).
3. **Settings → Pages → Source: GitHub Actions.**
4. **Settings → Secrets and variables → Actions → Variables** (opsional, untuk `config.js`):
   - `SUPABASE_URL` = Project URL
   - `SUPABASE_ANON_KEY` = anon public key
5. Push ke `main` → tab **Actions** → tunggu hijau → URL muncul di ringkasan deploy.

### Membaca konfigurasi dari `config.js` (perubahan kecil di index.html)
Saat ini URL/anon key diketik manual di menu Pengaturan lalu disimpan di `localStorage` perangkat. Agar semua perangkat langsung terhubung, di `initSupabaseFromStorage()` tambahkan:
```js
const url = (window.PIR_CONFIG && PIR_CONFIG.SUPABASE_URL) || localStorage.getItem('pir_v3_sb_url') || '';
const key = (window.PIR_CONFIG && PIR_CONFIG.SUPABASE_ANON_KEY) || localStorage.getItem('pir_v3_sb_key') || '';
```
dan sebelum `</head>`: `<script src="config.js" onerror=""></script>`.

## 3. Secrets: apa yang boleh di mana
| Nilai | Boleh di repo/HTML? | Simpan di |
|---|---|---|
| Project URL, **anon key** | Ya (publik by design) | Repository *Variables* / `config.js` |
| **service_role key** | **TIDAK PERNAH** | Tidak dipakai klien. Hanya Edge Function Secrets |
| `SUPABASE_ACCESS_TOKEN`, `SUPABASE_DB_PASSWORD`, `SUPABASE_PROJECT_REF` | Tidak | GitHub *Environment secrets* `production` |
| Kunci WA gateway / payment gateway | Tidak | Supabase Edge Function Secrets |
Bila kunci rahasia pernah ter-commit: **rotasi di Supabase** dulu, baru bersihkan riwayat git.

## 4. Alur kerja cabang (sederhana untuk tim kecil)
- `main` = produksi (otomatis tayang). **Proteksi branch:** Settings → Branches → *Require a pull request before merging* + *Require status checks (ci)*.
- Kerjakan di cabang `fitur/<nama>` atau `perbaikan/<nama>` → Pull Request → tinjau → merge.
- Perubahan DB: **file migrasi baru bernomor berikutnya** (`010_…sql`), jangan mengedit 001–009 setelah dipakai di produksi. Uji di *staging* lalu jalankan workflow **Supabase — terapkan migrasi** (butuh persetujuan reviewer pada Environment `production`).
- Commit pesan bahasa Indonesia ringkas: `keuangan: tambah rekap tunggakan`.

## 5. CI yang tersedia
| Workflow | Pemicu | Memeriksa |
|---|---|---|
| `ci.yml` | PR & push selain main | pola `service_role`/JWT/`SUPABASE_SERVICE` di html/js/sql/yml; RLS ada; nomor migrasi berurutan; index.html valid |
| `deploy-pages.yml` | push ke `main` | menyusun `_site`, publikasi Pages |
| `supabase-migrate.yml` | manual + ketik `MIGRASI` | `supabase db push` ke produksi |

## 5b. Aktifkan juga
- **Settings → Code security:** Secret scanning + Push protection (gratis untuk repo publik), Dependabot alerts.
- Ganti placeholder `@GANTI-DENGAN-USERNAME-GITHUB-KETUA` di `.github/CODEOWNERS`.
- **Two-factor authentication** wajib untuk semua akun GitHub pengurus.

## 6. Kolaborasi pengurus
| Orang | Akses repo | Catatan |
|---|---|---|
| Pengembang/relawan IT | Write | lewat PR |
| Ketua RT / Super Admin | Admin | penyetuju migrasi produksi |
| Sekretaris, Bendahara, DKM | **Tidak perlu** | cukup memakai WebApp; permintaan perubahan lewat *Issues* |

Gunakan **Issues** untuk permintaan fitur dengan label `modul:keuangan`, `modul:dkm`, `bug`, `keamanan`, dan **Projects** (papan Kanban: Backlog → Dikerjakan → Uji → Rilis) mengikuti `05-FITUR.md`.

## 7. Domain kustom (opsional)
Settings → Pages → *Custom domain* (mis. `portal.palimaindah.id`), tambahkan CNAME di DNS, aktifkan *Enforce HTTPS*. Perbarui **Site URL** & *Redirect URLs* di Supabase Auth.

## 8. Pemecahan masalah umum
| Gejala | Penyebab / solusi |
|---|---|
| Actions gagal “Pages not enabled” | Settings → Pages → Source harus **GitHub Actions** |
| Halaman putih / 404 | pastikan `index.html` di root repo; cek tab Actions |
| CI merah “kemungkinan kunci rahasia” | hapus string JWT/`service_role`; rotasi kunci |
| Data tidak sinkron antar perangkat | Supabase belum terhubung / UI masih memakai `localStorage` (lihat `00-INDEX.md` temuan 5) |
| CORS / 401 dari Supabase | Site URL/Redirect URL belum diisi domain Pages |
