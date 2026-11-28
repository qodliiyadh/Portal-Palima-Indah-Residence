# 05 · Katalog Fitur, Prioritas & Peta Jalan

**Prioritas:** P0 = wajib sebelum dipakai warga · P1 = inti nilai bisnis · P2 = pelengkap/musiman.
**Fase:** F0 Fondasi (keamanan+sinkron) · F1 MVP (Modul 1–4) · F2 Keamanan & Inventaris · F3 DKM · F4 Otomasi/Gateway.
**Status:** ✅ ada · 🟡 sebagian · ⬜ baru. Kriteria selesai (KS) menjadi dasar uji penerimaan.

## F0 · Fondasi
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| SYS-01 | Login Supabase Auth tanpa fallback lokal | P0 | ⬜ | Sandi salah ⇒ ditolak; tidak ada role di localStorage |
| SYS-02 | Peran dari `user_roles` + menu dinamis | P0 | ⬜ | Matriks `04` lulus uji §9 |
| SYS-03 | Sinkron data ke Supabase (ganti `localStorage` sebagai sumber) | P0 | ⬜ | Data sama di 2 perangkat; localStorage hanya cache |
| SYS-04 | Edge Function `invite-warga` (buat akun massal) | P0 | ⬜ | 100 rumah dibuat < 2 menit |
| SYS-05 | Audit log viewer (Ketua) | P1 | ⬜ | Filter tabel/aktor/tanggal |
| SYS-06 | PWA (installable, cache offline baca-saja) | P1 | ⬜ | Lighthouse PWA lulus; buka tanpa sinyal menampilkan data terakhir |
| SYS-07 | Tema (8 tema) & mode gelap | P2 | ✅ | — |
| SYS-08 | Halaman Kebijakan Privasi + persetujuan | P1 | ⬜ | Checkbox tersimpan beserta tanggal |

## Modul 1 · Kependudukan
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| KEP-01 | CRUD rumah/KK (unit, blok, kepala keluarga, HP) | P0 | ✅ | — |
| KEP-02 | Anggota keluarga lengkap (NIK 16 digit unik, hubungan, TTL, gol. darah, status kawin) | P0 | ⬜ | NIK tidak valid/duplikat ditolak |
| KEP-03 | Warga memperbarui data keluarganya sendiri | P1 | ⬜ | Warga tak bisa lihat rumah lain |
| KEP-04 | Status hunian + tanggal masuk/keluar penyewa | P1 | 🟡 | Kontrakan wajib tgl masuk |
| KEP-05 | Mutasi: pindah masuk/keluar, kelahiran, kematian + persetujuan | P1 | ⬜ | Alur diajukan→disetujui tercatat |
| KEP-06 | Filter khusus: lansia, balita, ibu hamil, disabilitas, bansos | P1 | ⬜ | Daftar sesuai `v_warga_khusus` |
| KEP-07 | Pencarian & filter blok/status, ekspor CSV (terbatas) | P1 | ✅ | Ekspor tercatat di audit |
| KEP-08 | Statistik demografi (piramida usia, rasio hunian) | P2 | ⬜ | Dashboard Ketua |
| KEP-09 | Impor awal dari Excel buku induk | P1 | ⬜ | Validasi baris + laporan galat |

## Modul 2 · Persuratan
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| SRT-01 | Form pengajuan 5 jenis surat + jenis lainnya | P0 | 🟡 | Field dinamis per jenis |
| SRT-02 | Unggah foto KTP/KK (kompres, privat) | P0 | ⬜ | ≤ 500 KB, hanya pemilik & pengurus |
| SRT-03 | Tracking status + notifikasi (in-app, lalu WA) | P1 | ⬜ | Status berubah real-time |
| SRT-04 | Penomoran otomatis | P1 | ⬜ | Tanpa nomor ganda saat 2 sekretaris bersamaan |
| SRT-05 | Cetak/unduh PDF kop RT + QR | P1 | ⬜ | PDF A4 siap cetak |
| SRT-06 | Halaman verifikasi QR publik | P1 | ⬜ | Token salah ⇒ “tidak ditemukan” |
| SRT-07 | Persetujuan/tanda tangan Ketua (tombol “Setujui & Tanda Tangani”) | P1 | ⬜ | Hanya Ketua; tercatat waktu & aktor |
| SRT-08 | Arsip surat masuk & keluar + pencarian | P0 | ✅ | — |
| SRT-09 | Templat surat dapat diedit Sekretaris | P2 | ⬜ | Variabel `{{nama}}`, `{{unit}}` |

## Modul 3 · Keuangan
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| KEU-01 | Master jenis iuran & nominal | P0 | ⬜ | Hanya Bendahara |
| KEU-02 | Generate tagihan bulanan per rumah | P0 | ⬜ | Idempoten (klik 2× tidak ganda) |
| KEU-03 | Warga lihat tagihan & riwayat | P0 | ⬜ | Hanya rumah sendiri |
| KEU-04 | Unggah bukti transfer | P0 | ⬜ | Via `ajukan_pembayaran` |
| KEU-05 | Verifikasi Bendahara (setuju/tolak + catatan) | P0 | ⬜ | Setuju ⇒ lunas + masuk buku kas otomatis |
| KEU-06 | Buku Kas Umum publik untuk warga, filter bulan, saldo | P0 | 🟡 | Saldo = Σ masuk − Σ keluar |
| KEU-07 | Pencatatan pengeluaran + foto nota | P0 | ⬜ | Nota tampil di buku kas |
| KEU-08 | Rekap tunggakan | P1 | ⬜ | `v_tunggakan` urut terlama |
| KEU-09 | Pengingat WhatsApp otomatis (tgl 10) | P2 | ⬜ | Log terkirim/gagal |
| KEU-10 | Kwitansi PDF otomatis | P1 | 🟡 | Nomor kwitansi unik |
| KEU-11 | Payment Gateway QRIS/VA + webhook | P2 | ⬜ | F4; verifikasi otomatis; biaya admin dijelaskan |
| KEU-12 | Laporan bulanan (PDF/Excel) & grafik | P1 | ⬜ | Cocok dengan buku kas |
| KEU-13 | Penutupan bulan (kunci transaksi) | P2 | ⬜ | Edit setelah tutup butuh Ketua |

## Modul 4 · Informasi & Partisipasi
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| INF-01 | Papan pengumuman + kategori + prioritas + sematkan | P0 | ✅ | — |
| INF-02 | Agenda & kalender | P0 | ✅ | — |
| INF-03 | RSVP kehadiran + jumlah orang | P1 | ⬜ | Rekap hadir/tidak per agenda |
| INF-04 | Polling/e-voting 1 rumah 1 suara | P1 | ⬜ | Tak bisa ganda; hasil real-time setelah ditutup |
| INF-05 | Kotak saran & keluhan + foto + lokasi | P0 | 🟡 | Tiket `kode_tiket` unik |
| INF-06 | Status tindak lanjut keluhan + tanggapan | P1 | 🟡 | Riwayat status |
| INF-07 | Notifikasi push/WA untuk pengumuman penting | P2 | ⬜ | Opt-in warga |

## Modul 5 · Keamanan
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| AMN-01 | Tombol darurat tahan 2 detik + jenis + GPS | P1 | ⬜ | Alarm di perangkat pengurus < 3 detik |
| AMN-02 | Penanganan alarm (diterima/ditangani/selesai) | P1 | ⬜ | Riwayat lengkap |
| AMN-03 | Jadwal ronda per regu | P0 | ✅ | — |
| AMN-04 | Tukar jadwal ronda antar warga | P2 | ⬜ | Persetujuan komandan |
| AMN-05 | Buku tamu menginap > 1×24 jam | P1 | ⬜ | Lapor otomatis ke Ketua bila > 24 jam tanpa keluar |
| AMN-06 | Pencatatan kurir/paket di pos | P2 | ⬜ | Notifikasi ke rumah tujuan |
| AMN-07 | Direktori nomor penting (tap-to-call) | P0 | ⬜ | Dapat dibuka tanpa login |

## Modul 6 · Inventaris
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| INV-01 | Daftar aset (jumlah, kondisi, lokasi simpan) | P1 | ⬜ | — |
| INV-02 | Kalender ketersediaan per aset | P1 | ⬜ | `stok_tersedia` akurat |
| INV-03 | Pengajuan & persetujuan peminjaman | P1 | ⬜ | Tak melebihi stok |
| INV-04 | Pengembalian + catatan kondisi | P2 | ⬜ | Kondisi rusak memicu catatan |

## Modul 7 · DKM
| ID | Fitur | P | Status | KS |
|---|---|---|---|---|
| DKM-01 | 4 dompet dana terpisah + saldo | P0 | ⬜ | Tidak tercampur kas RT |
| DKM-02 | Pencatatan kotak amal (Jumat/pengajian) + laporan mingguan/bulanan publik | P0 | ⬜ | Saldo cocok |
| DKM-03 | Tampilan QRIS musholla | P0 | ⬜ | Gambar dapat diganti DKM |
| DKM-04 | Data mustahik (8 asnaf) + penanda irisan Bansos | P1 | ⬜ | Hanya DKM |
| DKM-05 | Muzakki: zakat fitrah (beras/uang) & mal | P1 | ⬜ | Total jiwa & beras terhitung |
| DKM-06 | Kalkulator zakat sederhana (fitrah, mal 2,5% bila ≥ nisab) | P2 | ⬜ | Nisab dapat diatur; tampilkan disclaimer |
| DKM-07 | Distribusi zakat ke mustahik | P1 | ⬜ | Tak melebihi saldo zakat |
| DKM-08 | Program wakaf/patungan + progress bar | P1 | ⬜ | Hanya donasi terverifikasi dihitung |
| DKM-09 | Pendaftaran shohibul qurban (sapi 7/kelompok, kambing) | P2 | ⬜ | Kelompok ke-8 ditolak |
| DKM-10 | Kupon daging QR + pemindai | P2 | ⬜ | Kupon sekali pakai |
| DKM-11 | Jadwal petugas (imam, muadzin, khatib, kebersihan) | P1 | ⬜ | — |
| DKM-12 | Jadwal sholat harian (offset lokal) | P1 | 🟡 | Ada offset menit |
| DKM-13 | Agenda pengajian/majelis taklim/TPA | P1 | ⬜ | Penceramah & tema |
| DKM-14 | Inventaris & aset musholla | P2 | ⬜ | — |
| DKM-15 | Layanan kedukaan (info cepat + kontak pemulasaraan) | P1 | ⬜ | Siaran ke seluruh warga |

## Peta jalan
| Fase | Perkiraan | Isi | Hasil yang bisa didemokan |
|---|---|---|---|
| F0 | 1–2 minggu | SYS-01…04, 08 | Login aman, data tersinkron |
| F1 | 3–5 minggu | KEP-02…09, SRT-01…08, KEU-01…08,10,12, INF-03…06 | Iuran & surat tanpa kertas |
| F2 | 2–3 minggu | AMN-01…07, INV-01…04, SYS-05,06 | Panic button, pinjam inventaris |
| F3 | 3–4 minggu | DKM-01…15 | Musholla digital, siap Idul Adha/Ramadan |
| F4 | opsional | KEU-09,11,13, INF-07 | Gateway & WhatsApp |
*Perkiraan untuk 1 pengembang paruh waktu; bukan komitmen.*

## Persyaratan non-fungsional
- **Mobile-first** (mayoritas warga memakai HP): target tap ≥ 44 px, font ≥ 14 px, kontras WCAG AA, dapat dipakai lansia (mode huruf besar).
- **Kinerja:** muat awal < 3 dtk di 4G; daftar > 100 baris memakai paginasi (`range()`).
- **Ketersediaan:** Pages + Supabase; tampilkan banner “offline” dan cache baca-saja.
- **Bahasa:** Indonesia; format Rp `Intl.NumberFormat('id-ID')`, tanggal `dd MMM yyyy`, zona WIB.
- **Keamanan:** RLS wajib, MFA pengurus kunci, audit log, tanpa rahasia di repo.
- **Pemeliharaan:** satu migrasi per perubahan skema, uji di staging, catatan rilis di GitHub Releases.
