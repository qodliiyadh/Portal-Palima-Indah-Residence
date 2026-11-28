# 03 · Spesifikasi Modul

Legenda status: ✅ ada di kode sekarang · 🟡 ada sebagian · ⬜ baru (belum ada). Tabel diberi nama persis seperti di `supabase/migrations`.

---
## Modul 1 — Data Kependudukan & Rumah Tangga  *(migrasi 002)*
**Tujuan:** menggantikan buku induk warga manual. **Pengguna utama:** Sekretaris; Warga memperbarui data keluarganya sendiri.

| Sub-fitur | Tabel / objek DB | Layar UI | Status |
|---|---|---|---|
| Profil KK & anggota (NIK, hubungan, TTL, gol. darah, status kawin) | `warga`, `anggota_keluarga` | Detail Rumah → tab Anggota | 🟡 hanya KK |
| Status hunian + tanggal masuk/keluar penyewa | `warga.status_hunian/tgl_masuk/tgl_keluar` | Form Warga | 🟡 status saja |
| Mutasi (pindah masuk/keluar, lahir, wafat) + persetujuan | `mutasi_warga` | Mutasi → Ajukan / Setujui | ⬜ |
| Pendataan khusus (lansia, balita, bumil, disabilitas, bansos) | view `v_warga_khusus`, `bansos` | Filter cepat | ⬜ |

**Aturan bisnis**
- NIK 16 digit & unik; `jumlah_anggota` dihitung otomatis dari anggota (trigger).
- Mutasi yang *disetujui* → Sekretaris memperbarui anggota (Fase 2: otomatis via RPC).
- Warga hanya melihat/mengubah rumahnya sendiri; NIK **tidak** tampil ke warga lain.

**Alur mutasi:** Warga/Sekretaris ajukan → status `diajukan` → Sekretaris `disetujui/ditolak` → arsip.

---
## Modul 2 — Administrasi & Persuratan Digital  *(migrasi 003)*
| Sub-fitur | Objek DB | Status |
|---|---|---|
| Pengajuan surat online (KTP/KK, SKTM, domisili, izin keramaian, nikah) + unggah foto KTP/KK | `pengajuan_surat`, bucket `surat-lampiran` | 🟡 form ada, tanpa unggah/tracking |
| Tracking status (Menunggu Verifikasi → Diproses → Siap) | `pengajuan_surat.status` + Realtime | ⬜ |
| Surat PDF + QR validasi tanda tangan Ketua | `surat_arsip.qr_token`, RPC `verifikasi_surat`, bucket `surat-terbit` | ⬜ |
| Arsip surat masuk & keluar | `surat_arsip.arah` | ✅ |
| Penomoran otomatis `001/RT04-RW08/XI/2026` | RPC `next_nomor_surat` | ⬜ |

**Alur:** Warga ajukan (+lampiran) → Sekretaris verifikasi (`diproses`) → draf PDF + nomor → Ketua tandatangan (`ditandatangani_at` terisi, QR aktif) → `siap` → warga unduh.
**QR:** isi `https://<situs>/#verifikasi=<qr_token>`; halaman publik memanggil `verifikasi_surat(token)` yang hanya mengembalikan nomor, tanggal, jenis, perihal, status (tanpa data pribadi).
**Catatan hukum:** surat pengantar RT dengan QR bukan tanda tangan elektronik tersertifikasi; konfirmasi penerimaannya ke kelurahan setempat.

---
## Modul 3 — Keuangan & Iuran (Kas RT)  *(migrasi 004)*
| Sub-fitur | Objek DB | Status |
|---|---|---|
| Tagihan rutin otomatis per rumah (kebersihan, keamanan, kas, sosial) | `jenis_iuran`, `tagihan`, RPC `generate_tagihan_bulanan` | 🟡 pencatatan manual `iuran_keuangan` |
| Konfirmasi pembayaran (upload bukti) | `pembayaran`, RPC `ajukan_pembayaran` / `verifikasi_pembayaran` | ⬜ |
| Payment Gateway QRIS/VA | Edge Function + webhook | ⬜ (Fase 4) |
| Buku Kas Umum transparan + foto nota | `buku_kas`, bucket `nota-kas`, view `v_saldo_kas` | 🟡 |
| Rekap tunggakan + pengingat WA | view `v_tunggakan`, Edge Function | ⬜ |

**Aturan bisnis**
- Satu rumah × satu jenis iuran × satu bulan = satu tagihan (unik).
- Rumah berstatus *Kosong* tidak ditagih.
- Tagihan menjadi `lunas` **hanya** lewat verifikasi Bendahara; saat itu otomatis tercatat `masuk` di `buku_kas`.
- Pengeluaran wajib uraian + (disarankan) foto nota.
- Alokasi 50% / 33,33% / sisa (kebersihan/keamanan/sosial) pada tabel lama dipertahankan; model baru memakai `jenis_iuran` sehingga nominal tiap pos dapat diatur sendiri.
- Ketua: baca-saja; Warga: lihat tagihan sendiri + seluruh Buku Kas (transparansi).

---
## Modul 4 — Informasi, Komunikasi & Partisipasi  *(migrasi 005)*
| Sub-fitur | Objek DB | Status |
|---|---|---|
| Papan pengumuman (kerja bakti, fogging, posyandu, pemadaman) | `pengumuman` (+`lingkup` rt/dkm, `disematkan`) | ✅ |
| Agenda + RSVP | `agenda_kegiatan`, `agenda_rsvp` | 🟡 agenda saja |
| Polling / e-voting (1 rumah 1 suara) | `polling`, `polling_opsi`, `polling_suara`, RPC `hasil_polling` | ⬜ |
| Kotak saran & keluhan + foto + status tindak lanjut | `pengaduan`, bucket `pengaduan-foto` | 🟡 |

**Polling:** status `draft → buka → tutup`; suara hanya valid saat `buka` dan di dalam rentang waktu; PK `(polling_id, warga_id)` mencegah ganda; pilihan individu tidak dapat dibaca orang lain, hasil agregat lewat RPC. Untuk pemilihan Ketua RT, Fase 3 tambahkan saksi/hitung ulang.

---
## Modul 5 — Keamanan & Lingkungan  *(migrasi 006)*
| Sub-fitur | Objek DB | Status |
|---|---|---|
| Tombol darurat + lokasi/nomor rumah | `panic_alert` + Realtime + `navigator.geolocation` | ⬜ |
| Jadwal ronda / shift satpam | `jadwal_ronda` | ✅ |
| Buku tamu menginap >24 jam & paket/kurir | `buku_tamu` | ⬜ |
| Direktori nomor penting | `kontak_penting` | ⬜ |

**Panic button:** tombol tahan 2 detik (cegah salah tekan) → pilih jenis → insert `panic_alert` dengan `warga_id` (dari akun) → pengurus menerima alarm Realtime + bunyi + tombol “Tangani”. Lokasi GPS opsional; nomor rumah selalu ikut. Fallback: tampilkan nomor telepon darurat jika offline.

---
## Modul 6 — Inventaris  *(migrasi 006)*
`inventaris` (lingkup `rt`/`dkm`), `peminjaman_inventaris` (diajukan → disetujui → dipinjam → dikembalikan), fungsi `stok_tersedia(id, tanggal)` untuk kalender ketersediaan. Status ⬜. Sekretaris mengelola aset RT; DKM mengelola aset musholla.

---
## Modul 7 — DKM Musholla & Kegiatan Keagamaan  *(migrasi 007)*
| Sub-modul | Objek DB | Catatan |
|---|---|---|
| Keuangan terpisah dari Kas RT | `dkm_dompet` (operasional, pembangunan, sosial_umat, zakat), `dkm_transaksi`, view `v_dkm_saldo` | laporan dibaca semua warga login |
| Kotak amal & QRIS | `dkm_transaksi.sumber`, bucket `qris` + `app_settings` | QRIS = gambar statis rekening DKM |
| Mustahik | `mustahik` (8 asnaf), view `v_irisan_bansos_mustahik` | **data sensitif: hanya DKM** |
| Zakat fitrah/mal | `zakat_masuk`, `zakat_distribusi` | kalkulator zakat di sisi klien |
| Wakaf/patungan + progress bar | `program_wakaf`, `donasi_wakaf`, view `v_progress_wakaf` | donasi baru `menunggu` sampai diverifikasi DKM |
| Qurban | `qurban_periode`, `qurban_peserta` (maks 7/kelompok sapi), `qurban_kupon`, RPC `tukar_kupon` | kupon QR; pemindai hanya DKM |
| Jadwal petugas & kajian | `dkm_petugas`, `dkm_kajian` | jadwal sholat: API pihak ketiga/hitung di klien (sudah ada offset di UI) |
| Inventaris musholla | `inventaris` (lingkup `dkm`) | |
| Rukun kematian | `kedukaan`, `kontak_penting` | info cepat ke semua warga |

**Prinsip:** dana DKM tidak pernah bercampur dengan `buku_kas` RT; tiap dompet punya saldo sendiri; zakat dicatat terpisah dari infak.
