# Portal Palima Indah Residence (RT 04 / RW 08 Serang)

WebApp RT + landing page berbasis **Supabase** & **GitHub Pages**.
Mulai dari **`docs/00-INDEX.md`** — berisi hasil audit, peta dokumen, dan urutan kerja.

| Dokumen | Topik |
|---|---|
| [docs/01-SUPABASE.md](docs/01-SUPABASE.md) | Database, Auth, Storage, RLS |
| [docs/02-GITHUB.md](docs/02-GITHUB.md) | Repo, Pages, CI, alur kerja |
| [docs/03-MODUL.md](docs/03-MODUL.md) | 7 modul & skema |
| [docs/04-AKSES-ADMIN.md](docs/04-AKSES-ADMIN.md) | 6 peran & matriks akses |
| [docs/05-FITUR.md](docs/05-FITUR.md) | Katalog fitur & roadmap |

## Penerapan cepat
1. Supabase: buat proyek → SQL Editor → jalankan `supabase/migrations/001…009` berurutan → `supabase/seed.sql` → buat Super Admin.
2. GitHub: unggah repo → Settings → Pages → Source **GitHub Actions** → push ke `main`.
3. Tutup celah login lokal di `index.html` (lihat `docs/04-AKSES-ADMIN.md` §6) **sebelum** dipakai warga.

> Jangan pernah menaruh `service_role` key di repo atau HTML.
