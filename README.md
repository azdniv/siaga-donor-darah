# SiagaDarah

Aplikasi mobile untuk mempertemukan orang yang butuh darah dengan pendonor sukarela di sekitarnya.

Permintaan darah mendesak biasanya disebar lewat grup WhatsApp atau media sosial. Balasannya lambat, dan belum tentu sampai ke orang yang golongan darahnya cocok. SiagaDarah memilih pendonor yang memang cocok dan paling dekat dari lokasi pasien, lalu memberi tahu mereka langsung. Kalau kantong darah belum terpenuhi, pencarian diperluas ke radius berikutnya.

## Fitur

**Pemohon**
- Membuat permintaan darah: golongan, rhesus, jumlah kantong, tingkat urgensi, rumah sakit, dan lokasi di peta.
- Memantau status permintaan dan jumlah pendonor yang sudah menyanggupi.
- Mengonfirmasi donor yang sudah terjadi, atau membatalkan permintaan.

**Pendonor**
- Mengisi profil donor (golongan darah, rhesus, tanggal donor terakhir, lokasi). Kalau belum tahu golongan darahnya, bisa dikosongkan dulu dan dilengkapi setelah cek di PMI atau laboratorium.
- Menerima undangan donor, lalu menyanggupi atau menolak.
- Mengatur ketersediaan, melihat riwayat donor, lencana, dan papan peringkat.
- Cek kelayakan donor, halaman edukasi, dan daftar lokasi donor serta acara donor darah terdekat.

**Admin**
- Beranda ringkas: permintaan yang menunggu, yang paling lama menunggu, aktivitas terbaru.
- Verifikasi permintaan (menunggu, disetujui, ditolak) dengan pencarian dan filter urgensi.
- Statistik: tren harian, tingkat pemenuhan, waktu respons, golongan darah yang kekurangan, sebaran menurut urgensi dan status.
- Kelola pengguna: cari, lihat detail, blokir/buka blokir dengan alasan, lihat log aktivitas, dan ekspor CSV.

**Umum**
- Tema terang/gelap dan bahasa Indonesia/Inggris, bisa diganti dari halaman login.
- Ganti email dan kata sandi, serta mode offline saat koneksi putus.

## Cara kerja pencocokan

1. Pemohon membuat permintaan. Statusnya `pending_verification`.
2. Admin memverifikasi. Kalau disetujui, status menjadi `active` dan penyebaran tahap pertama dimulai (radius 3 km).
3. Sistem memilih pendonor yang memenuhi tiga syarat: golongan darah kompatibel, jeda donor 90 hari sudah lewat, dan berada dalam radius. Urutannya dari yang terdekat. Pendonor yang belum mengisi golongan darah tidak ikut dipilih.
4. Pendonor menyanggupi atau menolak. Pemohon melihat jumlah yang menyanggupi.
5. Kalau kantong belum terpenuhi sampai batas waktu tahap (default 10 menit), radius diperluas: 3, 5, 10, 25, lalu 50 km. Setelah radius terakhir habis, permintaan kedaluwarsa.
6. Donor yang sudah terjadi dikonfirmasi. Jeda donor pendonor dihitung ulang, dan permintaan ditandai `fulfilled` kalau jumlahnya cukup.

Logika pencocokan ada di `api/src/services/matching.js` dan penyebarannya di `api/src/services/dispatch.js`. Notifikasi disimpan di tabel `notifications` dan diambil aplikasi lewat polling (`GET /notifications?after_id=`), jadi tidak butuh layanan push pihak ketiga.

## Teknologi dan struktur

| Folder | Isi | Teknologi |
|---|---|---|
| `frontend/` | Aplikasi mobile | Flutter |
| `api/` | REST API dengan autentikasi JWT | Node.js + Express |
| `database/` | Skema, data contoh, migrasi | MySQL |

Aplikasi tidak mengakses database langsung, semuanya lewat API.

## Menjalankan

### 1. Database
Pastikan MySQL menyala (user `root`, password kosong; MariaDB juga kompatibel), lalu dari folder repo:

```bash
mysql -u root < database/schema.sql
mysql -u root < database/seed.sql
mysql -u root < database/seed_events.sql
```

Opsional, supaya statistik admin dan beranda tidak kosong saat demo, isi juga riwayat contoh (jalankan paling akhir, dan jangan sebelum `npm run test:e2e`):
```bash
mysql -u root < database/seed_history.sql
mysql -u root < database/seed_demo.sql
```
`seed_demo.sql` menambah dua acara donor mendatang beserta pesertanya. Tanggalnya dihitung dari hari seed dijalankan, dan permintaan yang berstatus aktif di riwayat akan kedaluwarsa dalam kurang dari satu jam, jadi jalankan ulang seed ini sebelum demo.

`schema.sql` membuat database `siaga_donor` dan menghapus tabel lama dengan nama yang sama, jadi jangan dijalankan ulang kalau datanya masih penting. Untuk database yang sudah berjalan, pakai file di `database/migrations/` secara berurutan.

### 2. API
```bash
cd api
cp .env.example .env
npm install
npm start
```
Isi `.env` sesuai database (`DATABASE_URL`) dan ganti `JWT_SECRET`. API jalan di `http://localhost:3000`.

### 3. Aplikasi
```bash
cd frontend
flutter pub get
flutter run
```
Alamat API diatur di `frontend/lib/config.dart`. Emulator Android mengakses komputer lewat `10.0.2.2`.

### Akun contoh
| Peran | Email | Password |
|---|---|---|
| Admin | `admin@siagadarah.id` | `admin123` |
| Pengguna | `raka@siagadarah.id`, `nayla@siagadarah.id`, `arya@siagadarah.id`, `keysha@siagadarah.id`, dan lainnya | `12345678` |

## Pengujian

```bash
cd api
npm test            # uji logika pencocokan dan ekspor CSV
npm run test:e2e    # uji alur lengkap, butuh database terisi data contoh
```
Uji e2e mengubah data, jadi isi ulang database (`schema.sql`, `seed.sql`, `seed_events.sql`) sebelum menjalankannya lagi.

## Endpoint API

| Metode | Path | Akses | Fungsi |
|---|---|---|---|
| POST | `/auth/register`, `/auth/login` | publik | daftar, masuk |
| GET | `/auth/me` | login | akun dan profil donor |
| PATCH | `/auth/me`, `/auth/email` | login | ubah nama/HP, ganti email |
| POST | `/auth/change-password`, `/auth/reset-password` | login / publik | ganti dan reset kata sandi |
| GET, PUT | `/donors/me` | login | lihat/ubah profil donor |
| PATCH | `/donors/me/availability` | login | ketersediaan donor |
| GET | `/donors/me/invitations`, `/donors/me/history` | login | undangan, riwayat |
| POST | `/requests` | login | buat permintaan |
| GET | `/requests/mine`, `/requests/:id` | login | permintaan saya, detail |
| PATCH | `/requests/:id/cancel` | pemilik | batalkan |
| POST | `/requests/:id/respond` | pendonor | sanggup/tolak |
| POST | `/requests/:id/confirm-donation` | pemilik/admin | konfirmasi donor |
| GET | `/notifications` | login | polling notifikasi |
| PATCH | `/notifications/:id/read`, `/notifications/read-all` | login | tandai dibaca |
| GET | `/admin/overview` | admin | ringkasan beranda admin |
| GET | `/admin/requests`, `/admin/requests-summary` | admin | daftar dan hitungan permintaan |
| PATCH | `/admin/requests/:id/verify` | admin | setujui/tolak |
| GET | `/admin/stats?period=7\|30\|all` | admin | statistik |
| GET | `/admin/users`, `/admin/users/:id` | admin | daftar dan detail pengguna |
| PATCH | `/admin/users/:id/block` | admin | blokir/buka blokir |
| GET | `/admin/logs`, `/admin/export/:kind` | admin | log aktivitas, ekspor CSV |
