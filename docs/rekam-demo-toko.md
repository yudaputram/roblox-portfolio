# Skenario video toko (41 detik)

Video untuk lamaran shop scripter: kumpulkan koin, beli dua item, masuk lagi dengan data dari DataStore, lalu tiga percobaan curang yang ditolak server. Semua adegan dijalankan dan direkam di Studio, di experience privat dengan DataStore asli. Angka di caption berasal dari game saat adegan berjalan.

## Daftar adegan

| Waktu | Adegan | Yang terlihat | Caption (Inggris) |
|---|---|---|---|
| 0:00 | Pembuka | Pemain di arena, kios di samping | Coin shop in Luau. The server decides every purchase. |
| 0:02 | Kumpulkan koin | Koin di HUD naik dari 36 ke 39 | Players earn coins in the world. |
| 0:07 | Buka toko | Panel dengan pratinjau tiga item | They spend them here. Balance: 39 coins. |
| 0:10 | Beli Speed Boots | Tombol menjadi Owned, koin 34 | Speed Boots bought and equipped by the server. Balance: 34. |
| 0:14 | Beli Jump Coil | Koin 19, tombol mahkota mati | Jump Coil too. Balance: 19. The crown costs 50, so its button is off. |
| 0:17 | Item di karakter | Sepatu dan pegas menempel | Bought items show on the character and work. |
| 0:19 | Masuk lagi | Sesi baru, 19 koin, dua item terpasang | Left and rejoined. 19 coins and both items loaded from Roblox DataStore. |
| 0:23 | Efek item | Lari dan lompat | They still work: walk speed 16 to 24, and jumps twice as high. |
| 0:25 | Panel | Dua item bertuliskan Owned | Owned items cannot be bought twice. |
| 0:27 | Curang 1 | Harga palsu 0, lalu balasan server | Cheat 1: request the 50-coin crown with a price of 0. / Server reply: NotEnoughCoins. Real balance: 19. |
| 0:31 | Curang 2 | HUD menulis 999999, klik Buy, ditolak | Cheat 2: the client sets its own coins to 999999, then clicks Buy. / Server reply: NotEnoughCoins. Real balance: 19. |
| 0:35 | Curang 3 | 200 request sekaligus | Cheat 3: 200 buy requests at once. / The rate limit lets 5 of 200 through, and all 5 are refused. Real balance: 19. |

Dari 0:19 sampai 0:27 ada baris kecil di layar: "Rejoin here is a new play session. Tested from Studio in a private experience, not with live players." Jangan dipotong, karena tanpa baris itu caption rejoin terbaca seperti tes dengan pemain live.

## Cara merekam ulang

Rekaman dibuat lewat MCP Roblox Studio, tanpa perekam layar:

1. Buka experience privat di Studio. "Enable Studio Access to API Services" dan "Allow Mesh / Image APIs" harus menyala.
2. Ganti sementara nama store di `init.server.luau` place itu, misalnya `Store.datastore("PlayerData_Film")`, supaya data latihan tidak muncul di rekaman. Kembalikan sebelum menyimpan place.
3. Bagian 1 (sampai 0:19): kumpulkan koin sampai 36, tunggu ronde baru berjalan supaya hadiah ronde tidak masuk di tengah adegan, lalu rekam. Klik beli dikirim lewat `user_mouse_input`.
4. Hentikan Play supaya data tersimpan, lalu Play lagi untuk bagian 2. Di antara keduanya boleh ada sesi lain selama koin dan item tidak berubah.
5. Satu rekaman `video_capture` berhenti di 30 detik. Potong dan sambung dua bagian dengan ffmpeg.

Yang sempat membuat rekaman gagal:

- PC yang sibuk memberi 6 sampai 14 fps. Ukur dulu fps di client dan mulai kalau sudah di atas 40.
- MCP mengembalikan kamera ke `Custom` saat panggilannya selesai. Script adegan harus menunggu 0,8 detik sesudah dipicu sebelum mengatur kamera.
- `Humanoid.Jump = true` dari script ditimpa script kontrol bawaan. Pakai `Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)`. Tingginya sama dengan tombol Space: 14,57 dan 14,54 stud.

Script adegan, caption, dan titik mouse hanya ada di place selama merekam. Tidak ada yang masuk repo.

## Yang tidak boleh ditulis di caption

- "Tested with real players" atau "live game". Semua tes berjalan dari Studio.
- Pembelian Robux. Toko ini memakai koin dalam game.
- Dukungan ponsel atau gamepad. Baru dicoba dengan simulator, belum di perangkat sungguhan.
