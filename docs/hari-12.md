# Hari 12: Item yang dibeli terpasang di karakter

File baru: `src/server/Equipment.luau`, `src/server/ShopDisplay.luau`, `src/assets/{SpeedBoot,JumpCoil,GoldCrown,ShopKiosk}.json`, `tests/shop.luau`, `tests.project.json`, [rekam-demo-toko.md](rekam-demo-toko.md). Diubah: `src/client/ShopView.luau`, `src/client/init.client.luau`, `src/client/RoundStatus.luau`, `src/server/Visuals.luau`, `src/server/CoinPickup.luau`, `src/server/init.server.luau`, `src/shared/Config.luau`, `tools/blender/aset.py`.

Yang tidak diubah: `Shop`, `PlayerData`, `Store`, dan `Inventory`. Aturan beli dari [Hari 2](hari-02.md) dan [Hari 3](hari-03.md) serta penyimpanan dari [Hari 4](hari-04.md) tetap dipakai apa adanya.

## 1. Tujuan

1. Item yang dibeli kelihatan dan terasa: Speed Boots membuat lari 50 persen lebih cepat, Jump Coil membuat lompatan sekitar dua kali lebih tinggi, Gold Crown hanya hiasan.
2. Item tetap terpasang sesudah respawn dan sesudah masuk lagi.
3. Ada kios di dunia untuk membuka toko, dan pratinjau 3D di panel.
4. Penyimpanan diuji dengan DataStore asli Roblox, bukan hanya store tiruan.
5. Tes toko disimpan di repo supaya bisa dijalankan orang lain.

Sebelum hari ini toko sudah bisa memotong koin dan mencatat item, tetapi item itu tidak melakukan apa pun.

## 2. Konsep inti

### Efek dipasang dari data, bukan dari kejadian beli

`Equipment.apply(player, inventory)` membaca seluruh Inventory lalu memasang yang belum terpasang. Fungsi ini tidak tahu apakah pemain baru membeli, baru respawn, atau baru masuk. Tiga keadaan itu cukup memanggil fungsi yang sama:

| Keadaan | Yang memanggil |
|---|---|
| data selesai dimuat | `PlayerData` lewat `onChanged` |
| baru membeli | `PlayerData` lewat `onChanged` |
| karakter baru muncul | `CharacterAdded` di `Equipment:addPlayer` |

Data dan karakter bisa siap dengan urutan apa pun. Kalau karakter muncul dulu, `addPlayer` belum menemukan data dan `onChanged` yang memasangnya. Kalau data siap dulu, `apply` belum menemukan karakter dan `CharacterAdded` yang memasangnya.

`onChanged` juga terpicu setiap kali koin bertambah, jadi `apply` harus aman dipanggil berulang. Item yang aksesorinya sudah ada di karakter dilewati.

### Client tidak pernah meminta item dipasang

Tidak ada remote baru. Server memasang item dari Inventory miliknya sendiri, sesudah `PlayerData:purchase` berhasil. Aksesori yang dibuat client di layarnya sendiri tidak tersalin ke server.

### Accessory menempel lewat Attachment

`Humanoid:AddAccessory` mencari Attachment dengan nama yang sama di badan karakter, lalu menyambungkannya. `HatAttachment`, `BodyBackAttachment`, `LeftFootAttachment`, dan `RightFootAttachment` ada di R15 dan R6, jadi satu kode berlaku untuk dua jenis badan. Speed Boots memakai dua titik, satu mesh per kaki.

### Tinggi lompatan sebanding dengan kuadrat JumpPower

JumpPower adalah kecepatan awal ke atas. Tinggi puncaknya v² / (2g), sehingga dua kali lebih tinggi butuh 50 x √2, dibulatkan 71. Hasil ukur di game: 7,27 stud pada JumpPower 50 dan 14,54 stud pada 71.

## 3. Penjelasan kode

### `Config.Items`

Semua yang membedakan satu item dari yang lain ada di sini: harga, mesh, titik pasang, dan properti Humanoid yang diubah. `Equipment` tidak berisi nama item. Menambah item dengan efek Humanoid cukup menambah satu entri dan satu mesh.

Kunci tabelnya (`SpeedBoots`, `JumpCoil`, `GoldCrown`) tersimpan di DataStore pemain. Nama yang tampil boleh diganti, kuncinya tidak.

### `ShopDisplay`: kios hanya tampilan

Kios berisi contoh item dan satu `ProximityPrompt` bernama `OpenShop`. Prompt itu membuka panel yang sama dengan tombol HUD, dan pembelian tetap lewat `BuyItem`. Server tidak mengecek jarak pemain ke kios karena toko memang boleh dibuka dari mana saja.

Saat panel terbuka, client mematikan `ProximityPromptService`. Tanpa itu tombol E menembus panel.

### `ShopView`: pratinjau 3D

`ViewportFrame` menampilkan salinan model yang disiapkan server di `ReplicatedStorage.ItemModels`. Jarak kamera dihitung dari ukuran model, jadi sepatu dan mahkota sama-sama memenuhi kotak. Kalau mesh gagal dibuat, toko tetap jalan tanpa gambar.

### Bahasa

Teks yang dilihat pemain sekarang berbahasa Inggris. Dokumen dan komentar kode tetap berbahasa Indonesia. Kutipan teks UI di dokumen Hari 5 sampai 10 berasal dari versi lama.

## 4. Jebakan dan celah

- `WeldConstraint` meninggalkan mesh di titik asal. `WeldConstraint` baru mencatat jarak antar part saat masuk dunia, sedangkan `AddAccessory` memindahkan Handle lebih dulu. Akibatnya Handle menempel di kepala, tetapi mesh mahkota tertinggal jauh. `Visuals.attach` sekarang memakai `Weld` dengan `C0` yang dihitung saat part masih berdampingan. Tes "mesh ikut" gagal di versi lama dan lulus di versi baru (mutan "WeldConstraint").
- `require` dari command bar memakai cache sendiri. Modul yang sudah dimuat game akan dimuat lagi, sehingga daftar mesh di `Visuals` kosong. Karena itu tes memanggil `Visuals.load()` sendiri.
- `UseJumpPower` harus dinyalakan bersama `JumpPower`. Tanpa itu Humanoid memakai `JumpHeight` dan angka 71 diabaikan.
- Celah yang masih ada:
  - Kecepatan lari dan lompatan disimulasikan di client pemilik karakter. Client yang dimodifikasi bisa memberi dirinya kecepatan Speed Boots tanpa membeli. Koin dan daftar item tidak ikut berubah. Penyebabnya sama dengan celah teleport di [Hari 9](hari-09.md).
  - Item tidak bisa dilepas atau ditukar. Semua yang dimiliki selalu terpasang.

## 5. Bukti tes

Gate: `selene src tests` 0 error 0 warning, `stylua --check src tests` lolos, `rojo build` berhasil.

### Tes toko (`tests/shop.luau`)

```bash
rojo build tests.project.json -o tes.rbxl
```

Buka filenya, tekan Play, lalu di command bar sisi server: `require(game.ServerStorage.Tests.shop)()`. Hasil: 85 lulus, 0 gagal. Semua sesi di suite ini memakai store tiruan.

| Kelompok | Yang dibuktikan |
|---|---|
| Koin | kurang satu koin ditolak tanpa potongan; koin pas berhasil dan sisa 0 |
| Harga palsu | argumen tambahan 0 atau -1000 tidak mengubah harga |
| Sudah dimiliki | `AlreadyOwned`, tidak bayar lagi |
| Argumen salah | empat id tak dikenal `UnknownItem`; angka, NaN, boolean, tabel, Instance, `nil`: `BadType` |
| Spam | 200 request: 1 dibeli, 4 `AlreadyOwned`, 195 dibuang, bayar sekali |
| Bersamaan | dua request saat save sedang berjalan: `Ok` lalu `AlreadyOwned`, bayar sekali |
| Masuk lagi | server kedua membaca koin dan item yang sama; membeli lagi ditolak |
| Gagal simpan | koin dan item mundur bersama; gangguan sesaat berhasil lewat retry |
| Store mati | toko tetap jalan, status `Offline`, tidak ada yang tertulis |
| Pemasangan | R15 dan R6: jumlah aksesori, titik pasang, posisi mesh, WalkSpeed, JumpPower |

### Tes mutasi

18 dari 18 tertangkap, dan kontrol tanpa perubahan lulus 85:

harga dari client, tanpa batas laju, tanpa cek tipe, tanpa cek item, tanpa cek dimiliki, tanpa cek koin, koin pas ditolak, koin tidak dipotong, yield sebelum bayar, item tidak dicatat, lock tidak dilepas, gagal simpan dilaporkan sukses, item tidak dimuat, offline tidak dikenali, pasang dobel, tanpa efek, item lama merusak, WeldConstraint.

### Tes live (remote dan UI sungguhan)

1. Beli lewat klik mouse di panel: koin turun, item terpasang, WalkSpeed 24, JumpPower 71.
2. `BuyItem("GoldCrown", 0)` dan argumen berupa tabel berisi harga 0: hanya satu balasan, `NotEnoughCoins`. Tabel dibuang tanpa balasan.
3. Client mengubah koinnya sendiri menjadi 999999 lalu membeli: `NotEnoughCoins`, koin server tetap.
4. 200 request sekaligus: 5 balasan, semuanya `NotEnoughCoins`.
5. Respawn: dua item terpasang lagi, masing-masing satu kali.
6. Panel di Device Simulator: Galaxy A06, iPhone 7, iPhone 17 Pro, dan iPad (tegak dan datar), Xbox, dan 640x480. Tidak ada yang keluar layar. Di layar pendek daftar di-scroll.
7. Sentuh: di preset ponsel, klik MCP pada tombol Shop dan Buy berhasil membeli Speed Boots.
8. Gamepad: di preset Xbox `PreferredInput` sekarang `Gamepad`. Membuka panel lewat prompt kios menaruh fokus di tombol Buy pertama yang aktif, dan sesudah membeli fokus pindah ke Close. Cabang ini belum pernah jalan di [Hari 5](hari-05.md). Tombol yang terfokus ditekan dengan Return, bukan tombol A sungguhan.

### DataStore asli

Diuji dari Studio di experience privat, bukan dengan pemain live. Experience itu dibuat khusus untuk demo ini, dengan "Enable Studio Access to API Services" menyala. Isi key dibaca langsung dari DataStore di antara sesi.

| Langkah | Hasil |
|---|---|
| Sebelum sesi 1 | key belum ada |
| Sesi 1 berjalan | status `Ok`, 0 koin, `lock` tertulis di key |
| Beli Speed Boots dan Jump Coil dari client, lalu stop | tersimpan 16 koin dan dua item, `lock` sudah dilepas |
| Sesi 2 | 16 koin, dua item langsung terpasang, `lock` dengan pemilik baru |
| Beli lagi item yang sama | `AlreadyOwned` dua kali |
| Tiga percobaan curang dari daftar di atas | ditolak, koin server tetap 16 |
| Sesudah sesi 2 | `lock` dilepas, riwayat versi bertambah satu |

"Masuk lagi" di sini berarti menghentikan Play lalu memulai sesi Play baru.

### Regresi

- Suite combat Hari 11: 90 lulus, 0 gagal, karena `Visuals.attach` juga dipakai pedang dan boneka.
- Koin diambil, disembunyikan, dan muncul lagi sesudah 8 detik. Ronde dan skor berjalan.
- Suite Hari 3 sampai 7, 9, dan 10 tidak dijalankan ulang. `CoinPickup` hanya berubah bentuk partnya; logika modul lain yang diuji suite itu tidak berubah. Pemeriksaan teks UI di suite Hari 5 dan 7 memakai kalimat lama, jadi perlu disesuaikan sebelum dipakai lagi.

### Yang belum bisa dites

- Pemain live di server Roblox, termasuk apakah mesh muncul di sana. Setelan "Allow Mesh / Image APIs" sudah menyala di experience privat, tetapi yang dibuka baru lewat Studio.
- Dua server sungguhan yang berebut satu key. Kasus ini baru diuji dengan store tiruan.
- Gangguan DataStore asli dan batas jumlah request.
- Ponsel dan gamepad sungguhan.
- Pembelian Robux.

## 6. Latihan mandiri

1. Tambahkan tombol untuk melepas dan memasang item. Apa yang harus disimpan, dan apa yang boleh dikirim client?
2. Kenapa `Equipment.apply` mengecek aksesori di karakter, bukan menyimpan tabel "sudah dipasang" per pemain?
3. Item baru memberi WalkSpeed 30. Apa yang terjadi kalau pemain punya item itu dan Speed Boots sekaligus?

<details>
<summary>Kunci jawaban</summary>

1. Simpan pilihan per item di data pemain, misalnya `Equipped = { SpeedBoots = false }`, lewat `PlayerData` supaya ikut lock dan save yang sama. Client hanya mengirim id item dan mau dipasang atau dilepas. Server mengecek tipe, kepemilikan, dan rate limit. Melepas item harus menghapus aksesorinya dan mengembalikan properti Humanoid ke nilai bawaan.

2. Karakter diganti setiap respawn. Tabel per pemain harus dibersihkan di saat yang tepat, dan kalau terlewat item tidak terpasang lagi. Karakter baru otomatis belum punya aksesori, jadi keadaannya selalu benar tanpa pembukuan tambahan.

3. Hasilnya bergantung pada urutan iterasi Inventory, yang tidak dijamin. Tentukan aturannya dulu, misalnya ambil nilai terbesar, lalu hitung semua item sebelum menulis ke Humanoid.

</details>
