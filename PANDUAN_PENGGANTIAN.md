# Panduan mengganti kode lama dengan zip baru

1. Hentikan aplikasi: di terminal tempat `flutter run`, tekan `q`.
2. (Disarankan) cadangkan dulu folder `lib` project kamu, misalnya jadi `lib_cadangan`.
3. Ekstrak zip. Di dalamnya ada folder `temuin` berisi: lib, test, assets, web, docs, firestore.rules.
4. Salin folder `lib` dari zip ke project kamu, pilih "Replace the files in the destination".
   JANGAN hapus `lib/firebase_options.dart` milikmu (zip ini tidak berisi file itu).
5. Salin folder `test` (menimpa test/widget_test.dart bawaan Flutter yang menyebabkan error merah).
6. Salin folder `assets` ke root project (sejajar dengan pubspec.yaml).
7. Salin `web/favicon.png` dan folder `web/icons` ke folder `web` project, timpa file lama.
   (index.html tidak ikut dan tidak perlu diubah.)
8. pubspec.yaml: di bagian paling bawah sudah ada `flutter:` (satu saja, rata kiri) berisi
   `uses-material-design: true`. Cukup pastikan di bawahnya ada blok assets ini, TANPA menulis
   ulang `flutter:` atau `uses-material-design`:

       flutter:
         uses-material-design: true

         assets:
           - assets/images/

9. Terminal: `flutter pub get`
10. Firebase Console > Firestore Database > Rules: tempel isi `firestore.rules` > Publish.
11. Simpan semua file di VS Code (Ctrl+K lalu S), lalu jalankan ulang penuh:
    `flutter run -d chrome`. Setelah terbuka, tekan Ctrl+Shift+R di Chrome.
