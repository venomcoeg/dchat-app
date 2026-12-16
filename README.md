# Chat App (Flutter + Firebase)

Aplikasi chat sederhana: masuk dengan email, lalu kirim dan baca pesan di satu ruang chat bersama.

## Bagian aplikasi

| Bagian | File | Tugasnya |
|---|---|---|
| Titik mulai | `lib/main.dart` | Sambungkan ke Firebase, pilih halaman masuk atau chat |
| Halaman masuk | `lib/screens/login_screen.dart` | Daftar akun dan masuk |
| Halaman chat | `lib/screens/chat_screen.dart` | Baca dan kirim pesan |
| Aturan data | `firebase/firestore.rules` | Jaga supaya hanya pengguna masuk yang boleh menulis |
| Daftar paket | `pubspec.yaml` | Nama pustaka yang dipakai aplikasi |

## Cara menjalankan

Perlu dua alat di komputer Anda: Flutter dan Firebase CLI.

1. Pasang Flutter: <https://docs.flutter.dev/get-started/install>
2. Pasang Firebase CLI: <https://firebase.google.com/docs/cli>
3. Pasang FlutterFire CLI:

   ```bash
   dart pub global activate flutterfire_cli
   ```

4. Buat proyek baru di <https://console.firebase.google.com>, lalu aktifkan:
   - **Authentication** dengan metode Email/Password.
   - **Firestore Database** (mode produksi boleh).
5. Sambungkan aplikasi ke proyek Firebase Anda (jalankan di folder ini):

   ```bash
   flutterfire configure
   ```

   Perintah ini membuat file `lib/firebase_options.dart`. Tanpa file itu aplikasi belum bisa jalan.
6. Pasang aturan data ke Firestore (jalankan di folder ini, ganti <id-proyek-anda>):

   ```bash
   firebase deploy --only firestore:rules --project <id-proyek-anda>
   ```

   Sebelum menjalankannya, salin file `firebase/firestore.rules` ke akar folder ini dengan nama `firestore.rules`, dan buat file `firebase.json` berisi:

   ```json
   { "firestore": { "rules": "firestore.rules" } }
   ```

7. Ambil paket dan jalankan aplikasi:

   ```bash
   flutter pub get
   flutter run
   ```

## Cara kerjanya

1. Pengguna mengetik email dan sandi. Firebase Auth memeriksa akunnya.
2. Pesan baru disimpan ke Firestore di `rooms/umum/messages`.
3. Halaman chat mendengar perubahan lewat `snapshots()`. Pesan baru muncul tanpa muat ulang.
4. Aturan di Firestore menolak tulisan dari orang yang belum masuk.

## Batas aplikasi ini

Sekarang hanya ada satu ruang chat ("umum") dan login email-sandi. Bisa ditambah: banyak ruang, foto profil, dan notifikasi pesan baru.
