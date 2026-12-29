# Skenario video pet (39 detik)

Video untuk lamaran pet system scripter: beli telur, menetas, pasang pet, koin bertambah lebih banyak, masuk lagi dengan data dari DataStore, lalu satu percobaan curang yang ditolak server. Semua adegan dijalankan dan direkam di Studio dengan DataStore asli di experience privat. Undiannya asli: Sprout keluar dari server saat perekaman, bukan dipilih. Angka di caption berasal dari game saat adegan berjalan.

## Daftar adegan

Waktu dibulatkan ke detik terdekat.

| Waktu | Adegan | Yang terlihat | Caption (Inggris) |
|---|---|---|---|
| 0:00 | Pembuka | Pemain di dekat sarang telur | Pet system in Luau. The server rolls every egg. |
| 0:02 | Tanpa pet | Mengambil koin, HUD naik dari 8 ke 11 | Without a pet, each coin pays 1. |
| 0:05 | Panel pet | Empat pet dengan peluang dan bonusnya | Eggs cost 10 coins. The odds are shown before you buy. |
| 0:12 | Menetas | Telur bergoyang dan terbuka, Sprout muncul, koin dipotong 10 | The server takes 10 coins and picks the pet. |
| 0:16 | Pasang | Tombol Equip menjadi Equipped | Sprout equipped. |
| 0:17 | Mengikuti | Pemain berlari, Sprout melompat di belakangnya | It follows the player, and other players see it too. |
| 0:20 | Dengan pet | Mengambil koin, HUD naik dari 2 ke 8 | With Sprout, each coin pays 3. |
| 0:24 | Kartu | Teks di layar polos | Picks up one more coin, then leaves and rejoins. / 8 + 3 = 11 coins |
| 0:27 | Masuk lagi | Sesi baru, 11 koin, Sprout di samping pemain | Left and rejoined. 11 coins and Sprout loaded from Roblox DataStore. |
| 0:30 | Panel | Sprout bertombol Unequip | The pet is still owned and still equipped. |
| 0:32 | Curang | Client meminta Bell Owl lima kali | Cheat: the client asks to equip a Bell Owl it never hatched. / Refused by the server. Still equipped: Sprout. |

Kartu di 0:24 juga memuat baris: "Rejoin here is a new play session. Tested from Studio with a private DataStore, not with live players." Jangan dipotong, karena tanpa baris itu caption rejoin terbaca seperti tes dengan pemain live.

## Cara merekam ulang

Rekaman dibuat lewat MCP Roblox Studio, tanpa perekam layar:

1. Build place lokal dari repo dengan nama store lain di `init.server.luau`, misalnya `Store.datastore("PlayerData_PetFilm")`. Pakai nama baru setiap mengulang dari awal, karena pet dan koin dari percobaan sebelumnya ikut tersimpan.
2. Di mode Edit, arahkan place itu ke experience privat: `game:SetUniverseId(...)` lalu `game:SetPlaceId(...)`. Studio memakai DataStore asli tanpa place-nya diterbitkan. "Enable Studio Access to API Services" harus menyala di experience itu.
3. Bagian 1 (sampai 0:24): Play, kumpulkan 8 koin, tunggu ronde baru berjalan supaya hadiah ronde tidak masuk di tengah adegan, lalu rekam. Klik telur dan Equip dikirim lewat `user_mouse_input`.
4. Ambil satu koin lagi, hentikan Play supaya data tersimpan, lalu Play lagi untuk bagian 2.
5. Potong dua bagian dan sisipkan kartu 3 detik dengan ffmpeg.
6. Kembalikan kedua ID ke 0 sebelum menyimpan atau menutup place.

Yang sempat membuat rekaman gagal:

- `SetAsync` dari mode Edit lewat MCP ditolak dengan galat 502, jadi koin awal tidak bisa ditulis langsung. Kumpulkan di dalam game.
- Koin di akhir bagian 1 dan awal bagian 2 harus sama. Kalau ada koin yang terambil di antaranya, tulis di kartu.
- Hasil undian tidak bisa diatur, jadi caption bagian 2 menyebut pet yang benar-benar keluar.

Script adegan dan caption hanya ada di place selama merekam. Tidak ada yang masuk repo.

## Yang tidak boleh ditulis di caption

- "Tested with real players" atau "live game". Semua tes berjalan dari Studio.
- Pembelian Robux. Telur dibeli dengan koin game.
- Dukungan ponsel atau gamepad. Baru dicoba dengan simulator, belum di perangkat sungguhan.
