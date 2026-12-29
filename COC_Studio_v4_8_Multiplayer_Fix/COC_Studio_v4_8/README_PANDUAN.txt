COC STUDIO v4.8 — PERBAIKAN LAYAR MULTIPLAYER

Masalah pada v4.7:
- Pada tampilan Multiplayer, OCR sering membaca "Practice 119" tetapi gagal membaca "Find a Match".
- Karena hanya satu cara deteksi, status UNKNOWN terus berulang (120+, 180+) tanpa klik.

Perbaikan v4.8:
- Menambahkan deteksi visual 5 sampel warna oranye pada tombol Find a Match kiri (1920x1080).
- Minimal 4 sampel harus sesuai; tidak menggunakan kata Practice saja sebagai alasan klik.
- Tetap memakai OCR Find a Match sebagai fallback.
- Saat MATCH dikonfirmasi, tombol kiri yang lama (270,755) tetap digunakan.
- Semua fungsi lain (loot OR, editor unit, 24 langkah, hero, Return Home, dan F2) dipertahankan.
- Diagnosa menambahkan DIAG MATCH_VISUAL=1/0.

CARA PAKAI:
1. Tutup semua versi lama COC Studio.
2. Ekstrak ZIP ini ke folder terpisah. Jangan jalankan langsung di ZIP.
3. Cadangkan folder profiles dari versi sebelumnya; salin profile yang aktif ke folder profiles versi baru.
4. Jalankan COC_Studio_v4_8.ahk pada AutoHotkey v2 64-bit.
5. Tekan F8 saat game aktif; tes DRY RUN pada layar Multiplayer. Harus muncul STATE MATCH.
6. Baru lakukan pengujian tindakan apabila semua state utama terdeteksi.

PENTING:
- Titik warna mengikuti tampilan 1920x1080 user pada 10 Nov 2026.
- GUI overlay harus tersembunyi saat OCR dan pemilihan tombol.
- Jika tema/resolusi berubah, sampel warna harus dikalibrasi lagi.
- Tidak diuji secara runtime pada Windows/emulator. Jangan klaim bebas error.
- Klik bot otomatis dapat bertentangan dengan ketentuan layanan game.
