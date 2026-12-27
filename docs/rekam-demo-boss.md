# Skenario video boss (40 detik)

Video untuk lamaran combat scripter: serangan dengan tanda, tangkis dan combo, stance habis, EXECUTE, cutscene, lalu dua percobaan curang yang ditolak server. Semua adegan dijalankan dan direkam di Studio. Angka di caption dibaca dari game saat adegan berjalan. Suaranya hanya suara game.

## Daftar adegan

| Waktu | Adegan | Yang terlihat | Caption (Inggris) |
|---|---|---|---|
| 0:00 | Pembuka | Boss dan pemain di arena | Boss fight in Luau. The server runs the boss and decides every hit. |
| 0:02 | Sweep | Kipas emas BLOCK, pemain menangkis | Gold warning: block it. A block also drains the boss's stance. |
| 0:04 | Slam | Lingkaran merah DODGE, pemain keluar | Red warning: cannot be blocked. Move out of it. |
| 0:06 | Combo, lalu Toll | Stance turun, pemain menghindari lingkaran besar | Combo hits drain stance too. |
| 0:12 | Boss lemah | Boss terhuyung, tombol EXECUTE muncul | Stance empty: the boss is staggered for 6 seconds. |
| 0:14 | EXECUTE | Tombol ditekan dari dekat | Close enough: EXECUTE. The server checks state, range and weapon. |
| 0:16 | Cutscene | Langit merah, tiga tebasan, ledakan, langit oranye, kalimat penutup | (tanpa caption, hanya "The last bell is silent.") |
| 0:24 | Boss kalah | Koin menjadi 25 | Boss defeated. The reward is paid once: 25 coins. |
| 0:27 | Curang 1 | 200 permintaan saat boss belum lemah | Cheat 1: 200 EXECUTE requests while the boss still has stance. / Refused. The boss is still in state Fight, coins 0. |
| 0:35 | Curang 2 | Permintaan dari 20 stud | Cheat 2: the boss is staggered. EXECUTE from 20 studs, range is 12. / Refused. Server: Weak, boss health 460 of 600, coins 0. |

Bagian curang direkam di sesi Play baru, jadi koinnya mulai dari 0 lagi.

## Cara merekam ulang

Rekaman dibuat lewat MCP Roblox Studio, tanpa perekam layar:

1. Buat place sementara dari `default.project.json` ditambah satu LocalScript adegan di `StarterPlayerScripts`. Script itu menunggu atribut `Film` di Workspace dan menulis `FilmDone` di akhir.
2. Ukur fps di client dan mulai kalau sudah di atas 45.
3. Mulai `video_capture`, ubah atribut `Film`, tunggu `FilmDone`, lalu hentikan rekaman.
4. Rekam bagian 2 (dua percobaan curang) di sesi Play baru.
5. Satu rekaman `video_capture` berhenti di 30 detik. Potong dan sambung dua bagian dengan ffmpeg.

Cara script adegan memainkan pemain: `Pedang:Activate()` untuk memukul, `InputAction:Fire(true)` untuk menangkis dan EXECUTE, `Humanoid:MoveTo` untuk berjalan. Permintaannya tetap lewat remote yang sama dengan pemain biasa.

Yang sempat membuat rekaman gagal:

- Kamera adegan harus dilepas selama state `Executing`. Kalau tidak, dua script berebut kamera dengan cutscene.
- Cutscene menyembunyikan ScreenGui lain, termasuk caption. Caption dinyalakan lagi sesudahnya.
- Billboard dengan `AlwaysOnTop` tidak muncul di hasil rekaman Studio.
- Pemain yang terdorong keluar arena diabaikan boss, jadi adegan berhenti. Mulai dari posisi yang lebih ke tengah.

Script adegan hanya ada di place sementara. Tidak ada yang masuk repo.

## Yang tidak boleh ditulis di caption

- "Tested with real players", "co-op", atau "multiplayer boss". Boss belum pernah diuji dengan dua client sungguhan.
- "Cannot be cheated". Yang ditunjukkan hanya dua percobaan. Teleport ke dekat boss yang lemah masih mungkin.
- Dukungan ponsel atau gamepad. Baru dicoba dengan simulator, belum di perangkat sungguhan.
