# Skenario video combat (33 detik)

Video untuk lamaran combat scripter: combo, tangkisan, dorongan, lalu dua percobaan curang yang ditolak server. Semua adegan sudah dijalankan dan direkam di Studio, Play solo. Angka di bawah berasal dari rekaman itu.

Caption berbahasa Inggris dan menyebut angka yang dibaca dari game (nyawa boneka, koin) saat adegan berjalan.

## Daftar adegan

| Waktu | Adegan | Yang terlihat | Caption (Inggris) |
|---|---|---|---|
| 0:00 | Pembuka | Pemain berlari ke arena | Sword combat in Luau. The server decides every hit. |
| 0:03 | Combo di boneka diam | Tebas kanan, tebas kiri, hantam dari atas. Angka 25, 25, 40. Boneka terlempar lalu berjalan pulang | 3-hit combo: 25, 25, 40. The third hit launches the target. |
| 0:09 | Pukulan keempat | Boneka mati, koin 0 menjadi 5 | A kill pays the reward exactly once. Coins: 5 |
| 0:12 | Boneka penyerang, tanpa tangkisan | Angka 15, pemain terdorong | Without a block: 15 damage and knockback. |
| 0:15 | Menangkis dari depan | Tulisan BLOCK dua kali, pemain tidak bergeser | Blocking: no damage and no knockback. |
| 0:19 | Menangkis membelakangi boneka | Angka 15, pemain terdorong | Blocking only covers the front. A hit from behind lands. |
| 0:22 | Curang 1: 300 request dari 24 stud | Nyawa boneka tetap 100 | Exploit test: 300 attack requests from 24 studs. Dummy health: 100. |
| 0:27 | Curang 2: 300 request dari dekat | Client mengirim langkah 3 dan 9999 damage | Up close, claiming combo step 3 and 9999 damage, 300 times. |
| 0:30 | Hasil | Satu angka 25 | The server accepts one normal hit. Dummy health: 75. |

## Cara merekam ulang

Rekaman dibuat lewat MCP Roblox Studio, tanpa perekam layar:

1. `rojo build` ke folder di luar repo, buka file itu di Studio, lalu Play.
2. Tunggu pelindung spawn hilang (3 detik), sembunyikan HUD, mulai `video_capture` di datamodel Client.
3. Jalankan adegan dari script di datamodel Client: gerakkan karakter dengan `Humanoid:MoveTo`, serang dengan `Tool:Activate()`, tangkis dengan `InputAction:Fire(true)`, dan curang dengan `Attack:FireServer(...)`.
4. Satu rekaman berhenti di 30 detik. Rekam adegan 0:00 sampai 0:22 dan 0:22 sampai selesai secara terpisah, lalu sambung dengan ffmpeg.

Kalau direkam manual, pakai urutan yang sama. Beri jeda minimal 0,6 detik antar klik; lewat dari 1,3 detik combo kembali ke langkah 1.

## Yang tidak boleh ditulis di caption

- PvP. Sudah diuji dengan dua client, tetapi tidak ada di video ini.
- Dukungan gamepad atau layar sentuh. Binding-nya ada, belum dicoba di perangkat sungguhan.
