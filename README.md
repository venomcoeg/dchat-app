# DChat — Flutter + Firebase

Aplikasi chat realtime dengan Flutter dan Firebase (Auth, Firestore, Storage).
Tema gelap, banyak ruang chat, chat langsung antar pengguna, serta kirim foto dan dokumen.

## Fitur

- 🔐 Login/daftar email–password, reset kata sandi, lihat/sembunyikan password
- 👤 Profil pengguna tersimpan di Firestore (`users/{uid}`), ubah nama, status online
- 💬 Beberapa ruang chat + chat langsung (DM) antar pengguna
- 🔎 Pencarian ruang/kontak, buat ruang, gabung ruang lewat ID
- ⌨️ Indikator "sedang mengetik", tanggal pesan, auto-scroll ke pesan terbaru
- 🖼️ Kirim foto dari galeri/kamera dan dokumen — disimpan di **Firebase Storage**
- 📂 Buka lampiran langsung dari aplikasi, pratinjau gambar penuh
- 🛡️ Aturan Firestore/Storage: hanya anggota ruang yang bisa membaca pesan

## Struktur kode

| File | Fungsi |
|---|---|
| `lib/main.dart` | Inisialisasi Firebase, tema, routing auth |
| `lib/models/` | `AppUser`, `ChatRoom`, `Message` |
| `lib/services/` | `user_service`, `chat_service`, `storage_service` |
| `lib/screens/login_screen.dart` | Masuk, daftar, reset password |
| `lib/screens/home_screen.dart` | Daftar ruang, kontak, profil |
| `lib/screens/chat_screen.dart` | Percakapan, lampiran, typing indicator |
| `firebase/firestore.rules` | Aturan akses Firestore |
| `firebase/storage.rules` | Aturan akses Firebase Storage |
| `lib/firebase_options.dart` | Konfigurasi FlutterFire (dari `flutterfire configure`) |

## Menjalankan

1. Pasang [Flutter](https://docs.flutter.dev/get-started/install) dan [Firebase CLI](https://firebase.google.com/docs/cli).
2. Login ke Firebase CLI:

   ```bash
   firebase login
   ```

3. Di [Firebase Console](https://console.firebase.google.com/project/dchats-app), aktifkan:
   - **Authentication → Sign-in method → Email/Password**
   - **Firestore Database**
   - **Storage → Get Started** (wajib, untuk upload foto/dokumen)
4. Hubungkan aplikasi ke Firebase (jalankan di folder ini):

   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=dchats-app
   ```

5. Pasang aturan keamanan:

   ```bash
   firebase deploy --only firestore:rules,storage --project dchats-app
   ```

   File `firestore.rules` dan `storage.rules` di root sudah disamakan dengan versi di folder `firebase/`.

6. Jalankan aplikasi:

   ```bash
   flutter pub get
   flutter run
   ```

> Tidak perlu file `.env`. Upload lampiran memakai Firebase Storage, jadi tidak ada API secret yang disimpan di aplikasi.

## Model data

```text
users/{uid}                     uid, name, email, phone, lastSeen, createdAt
rooms/{roomId}                  name, members[], createdBy, lastMessage, lastTime, typing[]
rooms/{roomId}/messages/{id}    uid, members[], senderName, text, type, fileUrl, fileName, createdAt
chat_files/{roomId}/{uid}/...   foto & dokumen di Firebase Storage
```

Field `members` juga disalin ke setiap pesan agar aturan Firestore tidak perlu memanggil
`get()` untuk setiap dokumen saat membaca daftar pesan.

## Batas saat ini

- Belum ada push notification (FCM), panggilan suara/video, atau status story.
- Tanda centang pesan belum berarti "dibaca" (belum ada read receipt).
- Status online memakai `lastSeen` (interval 2 menit), bukan presence realtime.
