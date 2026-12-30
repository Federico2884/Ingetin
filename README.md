# Ingetin

Ingetin merupakan aplikasi Android yang digunakan untuk mencatat informasi perkuliahan, mengatur jadwal kelas dan mengingatkan kita mengenai tugas yang belum selesai.

Misal kita mendapat informasi dari dosen bahwa laporan praktikum dikumpulkan hari Jumat pukul 16.00. Jika informasi tersebut hanya dicatat, maka kita perlu membuka kembali catatannya untuk mengetahui kapan laporan dikumpulkan. Pada Ingetin kita dapat memilih **Jadikan tugas** pada catatan tersebut, kemudian menentukan tanggal dan jam pengumpulannya. Catatan awal tetap tersimpan sehingga informasi dari dosen dapat dibaca kembali.

| Beranda | Jadwal | Tugas | Catatan |
| --- | --- | --- | --- |
| ![Kelas dan tugas terdekat](docs/Beranda.png) | ![Jadwal per hari](docs/Jadwal.png) | ![Daftar tugas](docs/Tugas.png) | ![Catatan yang disematkan](docs/Catatan.png) |

Tampilan di atas diambil dari widget Flutter dengan data contoh. Saat aplikasi pertama kali dijalankan, daftar tersebut masih kosong.

## 1. Bagaimana Cara Kerja Ingetin?

- **Catatan** dapat dibuat tanpa judul. Kita dapat mencari catatan berdasarkan isi / mata kuliah dan menyematkannya pada beranda.
- **Jadwal** disusun berdasarkan hari dan jam mulai kelas. Jika dua kelas pada hari yang sama memiliki jam yang beririsan, maka akan muncul keterangan bahwa jadwalnya bentrok.
- **Tugas** diurutkan berdasarkan deadline. Tugas yang belum selesai ditampilkan terlebih dahulu, sehingga tugas yang sudah melewati deadline tetap terlihat.
- **Pengingat** dijadwalkan pada HP. Jika suatu tugas sudah ditandai selesai, maka pengingat berikutnya dari tugas tersebut dibatalkan.

Misal deadline tugas yaitu Jumat pukul 16.00 dan kita baru meng-input tugas pada Kamis pukul 15.00. Apakah keempat pengingat masih dijadwalkan?

| Selisih dengan deadline | Waktu pengingat | Keterangan |
| --- | --- | --- |
| 3 hari | Selasa, 16.00 | Sudah lewat |
| 1 hari | Kamis, 16.00 | Dijadwalkan |
| 6 jam | Jumat, 10.00 | Dijadwalkan |
| 1 jam | Jumat, 15.00 | Dijadwalkan |

Jika pengingat diaktifkan, maka hanya tiga waktu terakhir yang dijadwalkan. Untuk kelas, pengingat dijadwalkan 15 menit sebelum jam mulai dan diulang setiap minggu. Android memerlukan izin notifikasi. Waktu munculnya notifikasi dapat bergeser karena aplikasi menggunakan inexact alarm.

## 2. Di Mana Data Disimpan?

Data yang di-input melalui Flutter disimpan pada SQLite di HP sehingga kita masih dapat menambah tugas dan melihat jadwal saat laptop dalam keadaan mati.

Saat kita memilih **Buat backup**, Flutter mengirimkan seluruh catatan, tugas dan jadwal dalam bentuk JSON menggunakan Dio. Backend Go melakukan validasi data menggunakan handler Gin, kemudian menyimpannya ke PostgreSQL menggunakan GORM.

```text
Android                                   Laptop
Flutter + SQLite     →    HTTP / JSON    →    Go + Gin    →    PostgreSQL
                     ←     restore       ←               ←
```

Setiap backup merupakan salinan data pada saat backup dibuat. Jika kita mengubah suatu tugas setelah melakukan backup, maka perubahan tersebut baru tersimpan di laptop saat kita melakukan backup kembali. **Pulihkan** mengganti seluruh data pada HP dengan isi backup yang dipilih. Jika masih memerlukan data terbaru di HP, buat backup terlebih dahulu.

## 3. Bagaimana Cara Menjalankan Aplikasi?

Perintah berikut menggunakan Command Prompt (CMD) pada Windows. Contoh lokasi project yaitu `D:\Federico\Project\ingetin`. Sesuaikan lokasi tersebut dengan folder hasil clone.

### 3.1. Menjalankan Flutter

Project ini menggunakan Flutter 3.50.4, Dart 3.14.4 dan Android SDK Platform 37. Beberapa plugin menggunakan SDK Platform 35 dan 36. Jika proses build belum dapat meng-install package tersebut, buka SDK Manager di Android Studio lalu pilih SDK Platform 35, 36, 37 dan NDK (Side by side) versi 28.2.13676358.

Siapkan Android Emulator / HP dengan USB debugging, kemudian jalankan perintah berikut dari CMD.

```bat
cd /d D:\Federico\Project\ingetin\frontend
flutter doctor -v
flutter pub get
flutter devices
flutter run
```

Jika terdapat lebih dari satu device, gunakan `flutter run -d ID_DEVICE` dengan ID yang muncul pada `flutter devices`. Fitur utama dapat dicoba tanpa menjalankan backend.

### 3.2. Menjalankan Backend untuk Backup

Backend menggunakan Go 1.25 atau lebih baru dan Docker Desktop dengan Linux containers. Untuk konfigurasi awal kita dapat mengikuti langkah berikut.

1. Jalankan Docker Desktop.
2. Buat file `.env` sejajar dengan `compose.yaml` jika belum ada. Isi satu baris `POSTGRES_PASSWORD=GANTI_DENGAN_SANDI`. Ganti nilai setelah tanda sama dengan menggunakan sandi acak khusus database lokal yang terdiri dari huruf dan angka. Pertahankan sandi tersebut jika volume PostgreSQL sudah pernah dibuat.
3. Buka CMD baru dan jalankan perintah berikut.

```bat
cd /d D:\Federico\Project\ingetin
server.cmd
```

`server.cmd` menjalankan PostgreSQL pada port 5433 dan API Go pada `127.0.0.1:8080`. Script menggunakan Go dari PATH atau `.tools\go\bin` bila tersedia. File `.env` dan folder `.tools` tidak di-commit.

Buka CMD lain untuk memeriksa koneksinya.

```bat
curl.exe http://127.0.0.1:8080/health
```

Jika hasilnya `{"status":"ok"}` maka API sudah terhubung dengan PostgreSQL. Untuk menghentikan API tekan **Ctrl+C** pada terminal server. Jalankan `docker compose stop` dari folder project untuk menghentikan database tanpa menghapus volume.

### 3.3. Menghubungkan HP dengan Laptop

- Android Emulator menggunakan alamat bawaan `http://10.0.2.2:8080`.
- Untuk HP dengan kabel USB, hentikan sesi `flutter run` sebelumnya. Sambungkan satu HP, izinkan USB debugging dan jalankan perintah berikut.

```bat
cd /d D:\Federico\Project\ingetin\frontend
set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
"%ADB%" devices
"%ADB%" reverse tcp:8080 tcp:8080
flutter run --dart-define=API_URL=http://127.0.0.1:8080
```

Pilih icon awan pada bagian atas aplikasi kemudian pilih **Buat backup**. Jika kabel dilepas dan disambungkan kembali, jalankan kembali perintah `adb reverse`. Untuk melepas pemetaan port, jalankan `"%ADB%" reverse --remove tcp:8080` di CMD yang sama.

API ini digunakan untuk satu pengguna di laptop sendiri dan belum memiliki login. Alamat HTTP lokal diizinkan pada debug build. Hindari mengekspos API tersebut ke internet.

### 3.4. Membuat APK untuk HP Android

Jika kita ingin mencoba aplikasi tanpa menjalankan `flutter run` setiap kali menggunakannya, maka kita dapat membuat APK dari folder `frontend`.

```bat
cd /d D:\Federico\Project\ingetin\frontend
flutter build apk --debug --dart-define=API_URL=http://127.0.0.1:8080
```

File hasil build terdapat pada `build\app\outputs\flutter-apk\app-debug.apk`. Setelah APK terpasang di HP, kabel USB hanya diperlukan saat menghubungkan aplikasi dengan server backup di laptop menggunakan `adb reverse`.

## 4. Apa Saja Endpoint yang Digunakan?

| Method | Endpoint | Kegunaan |
| --- | --- | --- |
| GET | `/health` | Memeriksa koneksi database |
| POST | `/backups` | Membuat salinan baru dari seluruh data di HP |
| GET | `/backups` | Mengambil ID, waktu dan jumlah data setiap backup |
| GET | `/backups/:id` | Mengambil isi salah satu backup |
| DELETE | `/backups/:id` | Menghapus backup yang dipilih di laptop |

Request untuk membuat backup memiliki batas ukuran 4 MiB. Contoh pengiriman satu catatan melalui CMD dapat dilihat di bawah ini.

```bat
curl.exe -i -H "Content-Type: application/json" -d "{\"items\":[{\"id\":1,\"kind\":\"note\",\"title\":\"Bawa jas lab\"}]}" http://127.0.0.1:8080/backups
curl.exe http://127.0.0.1:8080/backups
```

## 5. Bagaimana Cara Menguji Project?

Pengujian Flutter dilakukan dari folder `frontend`. Pengujian tersebut meliputi perhitungan waktu pengingat, pengolahan jadwal, penyimpanan SQLite dan interaksi pada halaman aplikasi.

```bat
cd /d D:\Federico\Project\ingetin\frontend
flutter analyze
flutter test
```

Pengujian API menggunakan PostgreSQL dengan tabel sementara. Jalankan Docker Desktop terlebih dahulu.

```bat
cd /d D:\Federico\Project\ingetin
server.cmd test
```

Untuk menguji pengiriman data dari Dio sampai ke PostgreSQL, jalankan `server.cmd` di terminal pertama. Jalankan perintah berikut di terminal kedua. Test ini membuat satu backup contoh dan menghapus kembali backup tersebut setelah pengujian.

```bat
cd /d D:\Federico\Project\ingetin\frontend
flutter test --dart-define=TEST_API=true --dart-define=API_URL=http://127.0.0.1:8080
```

## 6. Bagian Kode yang Dapat Dipelajari

- [Entry](frontend/lib/entry.dart) merupakan model data yang digunakan untuk menghitung pertemuan berikutnya, jadwal yang bentrok dan waktu pengingat.
- [Editor](frontend/lib/editor.dart) digunakan untuk melakukan input dan mengubah data. [Halaman utama](frontend/lib/main.dart) menampilkan kembali data yang sudah disimpan.
- [Store](frontend/lib/store.dart) menangani operasi SQLite dan request Dio. Pemulihan data dilakukan dalam satu transaction sehingga jika salah satu proses insertion gagal, data sebelumnya tetap ada.
- [Reminders](frontend/lib/reminders.dart) mengatur pengingat di Android.
- [Backend](backend/main.go) membuka koneksi PostgreSQL dan menjalankan [handler backup](backend/backup.go).

## 7. Bagaimana Cara Kerja CI/CD pada Ingetin?

Continuous Integration (CI) merupakan proses pengujian yang dijalankan setiap kali kita melakukan push ke suatu branch atau membuat / memperbarui pull request ke `main`. [Workflow Ingetin](.github/workflows/ci-cd.yml) memeriksa format kode, menjalankan `go vet` dan `flutter analyze`, kemudian menguji Flutter dan API Go menggunakan PostgreSQL sementara di GitHub Actions.

Misal kita mengubah format data backup pada Go. Apakah data yang dikirim Flutter masih dapat dibaca kembali? Untuk memeriksanya, test mengirim data melalui Dio, mengambil kembali isi backup dan membandingkannya dengan data awal. Jika hasilnya berbeda, maka test gagal dan proses build untuk distribusi tidak dijalankan.

Continuous Delivery (CD) dijalankan setelah CI berhasil pada push ke `main`. Kita juga dapat membuka [Actions](https://github.com/Federico2884/Ingetin/actions/workflows/ci-cd.yml), memilih **Run workflow** dan menentukan branch yang ingin diuji. Setelah proses selesai, buka hasil run tersebut lalu pilih **Artifacts**. Kedua file berikut tersedia selama 14 hari.

- `Ingetin-Android-debug` berisi APK untuk pengujian di HP. Jika signature APK berbeda dengan versi yang sudah terpasang, lakukan backup sebelum menghapus versi lama karena data SQLite di HP ikut terhapus saat uninstall.
- `Ingetin-Windows-x64` berisi `ingetin-server.exe`, `server.cmd` dan `compose.yaml`. Setelah diekstrak, jalankan Docker Desktop, siapkan `.env` sesuai bagian 3.2 lalu jalankan `server.cmd`. Paket ini dapat digunakan tanpa meng-install Go.

Jika salah satu proses gagal, buka job yang bertanda silang pada halaman run, kemudian pilih langkah yang gagal untuk melihat pesan errornya. Workflow ini tidak mengunggah aplikasi ke Play Store.
