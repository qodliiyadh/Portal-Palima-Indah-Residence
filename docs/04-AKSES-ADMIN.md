# 04 · Akses Admin & Hak Pengguna

Sumber kebenaran peran = tabel `user_roles` di database, ditegakkan oleh **RLS** (`008_rls_policies.sql`). Tampilan menu di JavaScript hanya kosmetik.

## 1. Peran
| Peran (`app_role`) | Pemegang | Ringkasan |
|---|---|---|
| `super_admin` | Pengembang/Ketua (maks. 2 orang) | Semua data + kelola peran. Lolos semua pemeriksaan peran |
| `ketua_rt` | Ketua RT | Semua data RT, tanda tangan surat, pengumuman, polling, pengaturan, baca keuangan & audit |
| `sekretaris` | Sekretaris | Kependudukan, surat, agenda, ronda, inventaris RT, kontak |
| `bendahara` | Bendahara RT | Tagihan, verifikasi pembayaran, buku kas RT |
| `pengurus_dkm` | Ketua/Bendahara DKM (`jabatan_dkm`) | Seluruh modul DKM, independen dari kas RT |
| `warga` | Kepala Keluarga | Data rumahnya sendiri + layanan warga |
Seseorang boleh memegang beberapa peran (mis. Bendahara RT + `pengurus_dkm`). Akun tanpa baris di `user_roles` diperlakukan sebagai **warga** hanya jika `profiles.warga_id` terisi.

## 2. Matriks hak akses
C=buat, R=baca, U=ubah, D=hapus, **own**=hanya milik rumahnya, —=ditolak. `SA` (Super Admin) = penuh di semua baris.

### Modul 1–2 Kependudukan & Persuratan
| Data | Ketua | Sekretaris | Bendahara | DKM | Warga |
|---|---|---|---|---|---|
| `warga` (rumah/KK) | CRUD | CRUD | R | R | R own |
| `anggota_keluarga` (NIK) | CRUD | CRUD | — | — | CRUD own |
| `mutasi_warga` | CRU | CRU | — | — | C own, R own |
| `bansos` | CRUD | CRUD | — | — | R own |
| `pengajuan_surat` | RU | RU | — | — | C own, R own |
| `surat_arsip` (+ terbit/QR) | CRUD | CRUD | R | — | R (surat miliknya) |

### Modul 3 Keuangan RT
| Data | Ketua | Sekretaris | Bendahara | DKM | Warga |
|---|---|---|---|---|---|
| `jenis_iuran` | R | R | CRUD | R | R |
| `tagihan` | R | — | CRUD | — | R own |
| `pembayaran` | R | — | CRUD | — | R own; ajukan via RPC |
| `buku_kas` (transparan) | R | R | CRUD | R | **R semua** |
| `iuran_keuangan` (lama) | R | — | CRUD | — | — |

### Modul 4–6 Informasi, Keamanan, Inventaris
| Data | Ketua | Sekretaris | Bendahara | DKM | Warga | Tamu |
|---|---|---|---|---|---|---|
| `pengumuman` lingkup RT | CRUD | R | R | R | R | R |
| `pengumuman` lingkup DKM | R | R | R | CRUD | R | R |
| `agenda_kegiatan` RT / DKM | CRUD / R | CRUD / R | R | R / CRUD | R | R |
| `agenda_rsvp` | R | R | R | R | CRU own | — |
| `polling` & opsi | CRUD | R | R | R | R (non-draft) | — |
| `polling_suara` | — | — | — | — | C satu kali, R own | — |
| `pengaduan` | RU | RU | RU | — | C own, R own | — |
| `panic_alert` | RU | RU | RU | — | C own, R own | — |
| `jadwal_ronda`, `kontak_penting` | CRUD | CRUD | R | R | R | R |
| `buku_tamu` | CRUD | CRUD | CRUD | — | R (tamu rumahnya) | — |
| `inventaris` RT / DKM | CRUD / R | CRUD / R | R | R / CRUD | R | — |
| `peminjaman_inventaris` | RU | RU | — | RU | C own, R own | — |

### Modul 7 DKM
| Data | Ketua RT | Sekretaris | Bendahara | Pengurus DKM | Warga |
|---|---|---|---|---|---|
| `dkm_dompet`, `dkm_transaksi` | R | R | R | CRUD | R (transparansi) |
| `mustahik` (sensitif) | — | — | — | CRUD | — |
| `zakat_masuk` | — | — | — | CRUD | R own |
| `zakat_distribusi` | — | — | — | CRUD | — |
| `program_wakaf` | R | R | R | CRUD | R |
| `donasi_wakaf` | — | — | — | RU | C own, R own |
| `qurban_periode` | R | R | R | CRUD | R |
| `qurban_peserta`, `qurban_kupon` | — | — | — | CRUD | C/R own |
| `dkm_petugas`, `dkm_kajian` | R | R | R | CRUD | R (tamu juga) |
| `kedukaan` | R | CRUD | R | CRUD | R |

### Sistem
| Data | Hak |
|---|---|
| `user_roles` | CRUD: **hanya Super Admin**; Ketua: R; lainnya: R miliknya |
| `profiles` | warga: ubah `nama`/`no_hp` sendiri (tidak bisa mengubah `warga_id`/`aktif`); Sekretaris: kelola |
| `audit_log` | R: Ketua & Super Admin; tidak ada yang bisa menulis/menghapus langsung |
| `app_settings` | CRUD Ketua; baca pengurus; baris `is_public` boleh dibaca tamu |

## 3. Menu → peran (kontrol tampilan UI)
| Menu | Tampil untuk |
|---|---|
| Dashboard | semua yang login |
| Data Warga / Mutasi / Bansos | Ketua, Sekretaris (warga: “Keluarga Saya”) |
| Surat | Ketua, Sekretaris (warga: “Ajukan Surat”) |
| Keuangan | Ketua, Bendahara (warga: “Iuran Saya” + “Buku Kas”) |
| Pengumuman / Agenda / Polling | semua (kelola: sesuai matriks) |
| Pengaduan | semua (warga: milik sendiri) |
| Keamanan (panic, ronda, tamu) | semua; tombol panic hanya warga |
| Inventaris | semua (kelola: Sekretaris / DKM) |
| DKM | semua (kelola: Pengurus DKM) |
| Pengaturan & Peran | Ketua (Peran: Super Admin) |
Aturan emas: sembunyikan menu demi kenyamanan, tetapi **jangan percaya UI** — database tetap menolak.

## 4. Onboarding akun
**Pengurus:** Super Admin buat user di Dashboard → `insert into user_roles` (contoh di `seed.sql`) → aktifkan MFA.
**Warga (per rumah):**
1. Sekretaris memastikan data rumah ada di `warga`.
2. Akun dibuat Admin dengan email asli kepala keluarga, atau email sintetis `<unit>@palimaindah.id` (mis. `a01@palimaindah.id`) + kata sandi sementara.
3. `profiles.warga_id` ditautkan ke rumah (Sekretaris, atau SQL di `seed.sql`).
4. Warga login pertama → wajib ganti sandi (`auth.updateUser`).
*Pembuatan massal 100+ rumah* memerlukan Admin API → bangun **Edge Function `invite-warga`** (hanya bisa dipanggil Sekretaris/Super Admin; `service_role` hanya ada di sisi server). Prioritas Fase 1.
Satu rumah = satu akun login; anggota lain tidak punya akun (menjaga kesederhanaan & satu suara per KK).

## 5. Pergantian pengurus (offboarding)
1. `delete from user_roles where user_id = … and role = …` (atau `update profiles set aktif=false` untuk menonaktifkan total — `has_any_role` & `my_warga_id` langsung menolaknya).
2. Cabut akses GitHub & Supabase Dashboard (jika ada).
3. Ganti kata sandi/rotasi bila pernah memegang kunci.
4. Catat di `audit_log` otomatis (perubahan `user_roles`).
Selalu sisakan **2 Super Admin** agar tidak terkunci.

## 6. Menutup celah login di index.html (prioritas tertinggi)
Ganti `submitLogin` agar **tidak pernah** menetapkan peran dari input pengguna:
```js
async function submitLogin(email, password) {
  const { error } = await sb.auth.signInWithPassword({ email, password });
  if (error) return showToast('Email/kata sandi salah', 'error');   // TIDAK ada fallback lokal

  const [{ data: roles }, { data: prof }] = await Promise.all([
    sb.from('user_roles').select('role, jabatan_dkm'),
    sb.from('profiles').select('nama, warga_id').single(),
  ]);
  currentUser = {
    name: prof.nama, wargaId: prof.warga_id,
    roles: roles.map(r => r.role),              // dipakai HANYA untuk menampilkan menu
  };
  if (!currentUser.roles.length && !prof.warga_id) { await sb.auth.signOut(); return showToast('Akun belum diaktifkan pengurus', 'error'); }
  // Jangan simpan peran di localStorage; sesi dikelola supabase-js (persistSession)
}
const can = (...r) => currentUser.roles.some(x => x === 'super_admin' || r.includes(x));
```
Hapus: cabang `role: 'admin'` lokal, pencocokan nama/unit untuk warga, dan penyimpanan `pir_v3_user`. Mode “tamu” tetap boleh (anon hanya membaca data publik).

## 7. Peran tambahan yang direkomendasikan
- **`keamanan` (Satpam/Seksi Keamanan):** menerima `panic_alert`, mengisi `buku_tamu`. Tambahkan dengan `alter type public.app_role add value 'keamanan';` lalu fungsi `is_keamanan()` dan perluas policy `panic_alert`/`buku_tamu`. Dokumen sumber menyebut satpam sebagai penerima notifikasi tetapi belum memiliki peran.
- **`moderator_polling` / saksi** untuk pemilihan Ketua RT.
- **`pengurus_dkm` terpisah** Ketua vs Bendahara DKM (kolom `jabatan_dkm` sudah tersedia untuk pembedaan di UI; RLS saat ini memperlakukan keduanya sama).

## 8. Keamanan & privasi data (UU PDP No. 27/2022)
- Data pribadi: NIK, KK, no. HP, status bansos, mustahik. Kumpulkan seperlunya; tampilkan topeng NIK (`3604•••••••••1234`) di tabel; penuh hanya di detail untuk Sekretaris.
- Foto KTP/KK di bucket privat + URL bertanda tangan 5 menit; hapus lampiran 90 hari setelah surat selesai (Edge Function terjadwal).
- Ekspor CSV hanya Sekretaris/Ketua dan dicatat.
- Persetujuan warga (checkbox + tanggal) saat pendataan; cantumkan tujuan penggunaan di halaman “Kebijakan Privasi”.
- Laporan kebocoran: Super Admin rotasi kunci, nonaktifkan akun terkait, beri tahu warga terdampak.

## 9. Menguji hak akses (wajib sebelum rilis)
Di SQL Editor (staging), tiruan sebagai pengguna tertentu:
```sql
begin;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"<UUID-USER>","role":"authenticated"}', true);
select count(*) from public.warga;            -- warga: 1 baris miliknya; sekretaris: semua
select count(*) from public.tagihan;          -- warga lain tidak boleh tampak
update public.buku_kas set nominal = 1;       -- non-bendahara: 0 baris / error
rollback;
```
Sebagai tamu: `set local role anon;` → hanya pengumuman, agenda, ronda, kontak, petugas/kajian DKM, pengaturan publik yang terbaca.
Skenario uji minimum: (1) warga A tidak melihat NIK warga B, (2) warga tidak bisa self-promote (`insert into user_roles` ditolak), (3) warga tidak bisa memberi suara dua kali, (4) non-DKM tidak bisa membaca `mustahik`, (5) Bendahara tidak bisa mengubah `user_roles`, (6) akun `aktif=false` kehilangan semua akses.
