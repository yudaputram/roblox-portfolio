# Hari 14: Telur, pet, dan bonus koin

File baru: `src/server/{Pets,PetDisplay}.luau`, `src/client/{Kit,PetView,PetMenu,PetFollow,HatchScene}.luau`, `src/assets/{EggTop,EggBottom,EggNest,PebbleCrab,Sprout,LanternMoth,BellOwl}.json`, `tests/pet.luau`, [rekam-demo-pet.md](rekam-demo-pet.md). Diubah: `src/server/PlayerData.luau`, `src/server/StatsMirror.luau`, `src/server/CoinPickup.luau` (komentar saja), `src/server/init.server.luau`, `src/client/{Controls,ShopView,init.client}.luau`, `src/shared/Config.luau`, `tools/blender/aset.py`.

Yang tidak diubah: `Store`, `Inventory`, `Shop`, `Equipment`, `RateLimit`, `Combat`, `Boss`, dan `Rounds`. Tampilan toko dipindah sebagian ke `Kit` supaya panel pet memakai tombol dan warna yang sama; 85 tes toko tetap lulus.

## 1. Tujuan

1. Telur di dunia yang dibeli dengan koin game. Peluang tiap pet terlihat sebelum membeli.
2. Server menentukan harga, saldo, dan hasil undian.
3. Empat pet dengan kelangkaan dan bonus koin berbeda. Satu yang bisa dipasang.
4. Pet mengikuti pemain, terlihat pemain lain, dan kembali sesudah respawn.
5. Pet yang dimiliki dan yang terpasang tersimpan. Data pemain lama tetap terbaca.

## 2. Konsep inti

### Angkanya

| Pet | Kelangkaan | Peluang | Koin per pickup |
|---|---|---|---|
| Pebble Crab | Common | 50% | 2x |
| Sprout | Uncommon | 30% | 3x |
| Lantern Moth | Rare | 15% | 4x |
| Bell Owl | Legendary | 5% | 6x |

Telur seharga 10 koin. Pet yang sudah dimiliki mengembalikan 5 koin. Mengumpulkan keempatnya butuh rata-rata 22 telur, sekitar 130 koin (dihitung dari peluang di atas, bukan diukur).

Server mengundi dari `Config.Eggs` dan UI menulis peluang dari tabel yang sama, jadi keduanya tidak bisa berbeda.

### Client tidak pernah tahu hasil undian lebih dulu

`HatchEgg` hanya membawa id telur. Server memotong koin, mengundi, mencatat pet, baru membalas. Animasi menetas diputar sesudah itu. Kalau pemain menutup panel atau keluar di tengah animasi, pet sudah tercatat di data server.

### Bonus dipasang di satu tempat

Semua jalur koin diperiksa:

| Jalur | Jumlah | Kena bonus pet | Alasan |
|---|---|---|---|
| Ambil koin | 1 | ya | permintaan klien: pet menambah koin yang dikumpulkan |
| Gamepass 2x | mengalikan pickup | ya, dikalikan: pet 3x dan gamepass 2x = 6 koin | keduanya pengali untuk hal yang sama |
| Hadiah ronde | 10 | tidak | hadiah lomba harus sama untuk semua |
| Kill | 5 | tidak | bonus di sini membuat berburu pemain lain lebih untung |
| Boss | 25 | tidak | sama, dan boss bisa dilawan berulang |
| Produk Robux +100 Koin | 100 | tidak | yang dibayar harus sama dengan yang tertulis |

Skor ronde menghitung jumlah pickup, bukan jumlah koin. Pet tidak membantu memenangkan ronde.

### Pet yang mengikuti digambar di tiap client

Server hanya menulis atribut `EquippedPet` di pemain. Setiap client membuat model pet untuk semua pemain dan menggerakkannya sendiri. Gerakannya mengikuti frame rate layar dan tidak memakai jaringan. Konsekuensinya: posisi pet bisa sedikit berbeda di tiap layar. Tidak ada aturan game yang membaca posisi itu.

## 3. Penjelasan kode

### `Pets:hatch`

Urutannya: rate limit, tipe argumen, id telur, data sudah dimuat, koleksi belum lengkap, undian, lalu `PlayerData:buyPet`. Tidak ada yield dari awal sampai koin dipotong, sehingga dua permintaan yang datang berdekatan diproses satu per satu.

Kalau keempat pet sudah dimiliki, telur ditolak. Membukanya hanya membuang koin.

`_roll` mengambil satu angka 1 sampai 100 lalu menguranginya dengan peluang tiap pet. Urutan `for` di tabel tidak dijamin, tetapi itu tidak mengubah peluang: setiap pet tetap mendapat angka sebanyak persennya.

### `PlayerData:buyPet` dan `equipPet`

Koin dan pet ada di satu rekaman, jadi keduanya tersimpan bersama atau tidak sama sekali. `equipPet` menolak pet yang tidak dimiliki. `nil` berarti lepas.

### Data lama

`SCHEMA` naik dari 2 ke 3 dengan field `Pets` dan `EquippedPet`. Rekaman lama dibaca dengan daftar pet kosong. Server versi lama yang masih berjalan menolak menulis rekaman versi 3 (status `TooNew`), jadi pet tidak terhapus saat server diperbarui bertahap.

### Panel pet

`Kit` berisi warna, tombol, dan panel yang tadinya ada di `ShopView`. `PetView` hanya menggambar, `PetMenu` mengirim permintaan. Panel dibuka dari tombol HUD, P, DPad kiri, atau telur di dunia. Toko dan panel pet tidak pernah terbuka bersamaan.

Kalau pemain menyalakan Reduced Motion di setelan Roblox, animasi menetas dilewati dan hasilnya langsung tampil.

### `PetFollow`

Pet menuju titik di kanan belakang pemain dengan `1 - exp(-rate * dt)`, jadi kecepatannya sama di 30 dan 120 fps. Lebih dari 45 stud (respawn, teleport) pet langsung pindah. Selama pemain mati pet disembunyikan.

### Aset

Tujuh mesh dibuat `tools/blender/aset.py` dan dibangun saat server mulai, sama seperti [Hari 11](hari-11.md). Tidak ada yang diunggah.

## 4. Jebakan dan celah

- `CoinMultiplier` harus bilangan bulat, karena `leaderstats.Coins` adalah `IntValue`. Pengali 1,5 akan tampil dibulatkan sementara data server tidak.
- `FieldOfView` diukur vertikal. Di ponsel mendatar kotak animasinya lebih tinggi daripada lebar, dan sayap Lantern Moth sempat terpotong. `HatchScene` melebarkan sudut kamera sesuai bentuk kotaknya.
- Fokus gamepad harus diam di tombol telur selama menetas. Tanpa itu, menekan A berulang kali mengenai tombol lain yang mendapat fokus.
- Celah yang masih ada:
  - Telur bisa dibeli dari panel di mana saja, bukan hanya di dekat sarang. Ini disengaja, jadi server tidak mengecek jarak.
  - **Sebelum menjual koin dengan Robux:** telur berubah menjadi "paid random item". `Pets:hatch` harus menolak pemain yang `ArePaidRandomItemsRestricted` di `PolicyService`. Sekarang ID produk masih 0, jadi belum ada koin yang bisa dibeli.
  - Pet mempercepat koin, jadi harga toko terasa lebih murah. Mahkota 50 koin butuh 50 pickup tanpa pet dan 9 pickup dengan Bell Owl.
  - Bonus ikut dipakai oleh celah koin lama: client yang memalsukan sentuhan dari jauh mendapat jumlah yang sudah dikalikan. Lihat latihan 3 di [Hari 9](hari-09.md).

## 5. Bukti tes

Gate: `selene src tests` 0 error 0 warning, `stylua --check src tests` lolos, `rojo build` berhasil.

### Tes pet (`tests/pet.luau`)

Cara menjalankannya sama dengan tes toko: `require(game.ServerStorage.Tests.pet)()`. Hasil: 213 lulus, 0 gagal. Semua sesi di suite ini memakai store tiruan di memori.

| Kelompok | Yang dibuktikan |
|---|---|
| Undian | angka 1 sampai 100 dicoba satu per satu: tepat 50, 30, 15, dan 5. 100.000 undian acak: selisih tiap pet di bawah 1 poin persen |
| Koin kurang | ditolak, termasuk kurang satu koin, dan hasil undian tidak bocor |
| Argumen palsu | id telur palsu, tipe salah, harga atau pet titipan client diabaikan |
| Spam | hanya 5 permintaan pertama yang diproses |
| Duplikat | 5 koin kembali, harga penuh tetap harus ada, koleksi lengkap ditolak |
| Pasang dan lepas | pet yang tidak dimiliki ditolak |
| Bonus | pickup dikalikan, digabung gamepass, jalur koin lain tidak berubah |
| Hampir bersamaan | dua permintaan dengan koin untuk satu telur saat save berjalan: satu berhasil |
| Simpan dan muat | pet dan yang terpasang kembali; kalau save gagal, koin dan pet mundur bersama |
| Data lama | rekaman tanpa field pet, dan rekaman yang bentuknya rusak |

### Tes mutasi

21 dari 21 versi rusak tertangkap:

tanpa rate limit, tanpa cek tipe telur, tanpa cek tipe pet, undian geser satu, undian rata, koleksi lengkap tetap bayar, bonus tanpa dipasang, tanpa bonus, jatah tidak dibersihkan, hasil bocor saat ditolak, tanpa cek saldo, saldo dicek tanpa refund, yield sebelum bayar, duplikat tanpa refund, pasang tanpa cek milik, pet tidak dimuat, terpasang tidak dimuat, terpasang tanpa cek milik, schema tetap 2, cermin tanpa atribut, dan pickup tanpa pengali.

### Tes live (remote dan UI sungguhan)

1. Dua client sungguhan di satu PC: keduanya menetaskan telur dan melihat pet masing-masing. Jarak pet ke pemain 5,0 stud saat diam dan paling jauh 6,9 saat berlari.
2. Pet hilang saat pemiliknya mati, kembali sesudah respawn, dan dihapus saat pemain keluar.
3. Satu koin memberi 6 dengan Bell Owl dan 1 tanpa pet. Hadiah ronde tetap 10.
4. Client meminta pet yang tidak dimiliki, pet palsu, dan mengubah atribut `EquippedPet` sendiri: server tidak berubah, dan perubahan atribut itu hanya terlihat di client tersebut.
5. Layout di Device Simulator: Galaxy A06 dan iPhone 16 Pro (tegak dan mendatar), iPad 10 (mendatar), dan Xbox.
6. Jalur Reduced Motion: nama dan tombol tampil 0,1 detik sesudah balasan server, tanpa animasi telur. Kondisinya dipaksa lewat kode di place tes, bukan lewat setelan Roblox.

### DataStore asli (Studio, experience privat)

1. Rekaman pemain versi 2 yang sudah ada (27 koin, dua item, tanpa field pet) disalin ke store tes lalu dimuat: status `Ok`, koin dan item utuh, belum punya pet.
2. Menetaskan telur, memasang pet, lalu berhenti. Rekaman mentahnya versi 3 dan berisi pet, yang terpasang, item lama, dan 12 koin.
3. Sesi baru: 12 koin, pet terpasang lagi, dan satu koin memberi 2 (Pebble Crab).

Yang hanya memakai store tiruan: save gagal, session lock milik server lain, rekaman rusak, dan dua permintaan saat save berjalan.

### Regresi

Dalam satu sesi Play yang sama, sesudah perubahan kode terakhir: pet 213 lulus, toko 85 lulus, combat 90 lulus, boss 173 lulus. Suite Hari 3 sampai 7, 9, dan 10 tidak dijalankan ulang, walaupun `PlayerData` berubah: suite itu tidak ada di repo. Simpan, muat, dan data lama diuji lagi di suite pet dan toko.

### Yang belum bisa dites

- Ponsel dan gamepad sungguhan. Baru lewat simulator dan aksi input dari script.
- Pemain live, server yang sudah terbit, dan lag jaringan sungguhan.
- Lebih dari dua pemain. Jumlah pet yang digambar tiap client sama dengan jumlah pemain, dan bebannya belum diukur.

Output Studio memuat peringatan "Infinite yield possible" untuk `PetModels`, `ItemModels`, dan boss. Client menunggu mesh yang dibuat server saat mulai (sekitar 1 detik, 0,3 detik di antaranya untuk aset pet). Kenapa client menunggu lebih dari 5 detik belum diketahui. Semuanya tetap muncul sesudah itu.

## 6. Latihan mandiri

1. Seorang teman mengusulkan server mengirim hasil undian lebih dulu, lalu memotong koin sesudah animasi selesai. Apa yang bisa salah?
2. Kenapa pet yang sudah dihapus dari `Config` tidak membuat server error saat pemiliknya mengambil koin?
3. Klien meminta tiga pet terpasang sekaligus. Bagian mana saja yang harus berubah?

<details>
<summary>Kunci jawaban</summary>

1. Client yang dimodifikasi bisa melihat hasilnya lalu keluar sebelum membayar, dan mengulang sampai dapat Bell Owl. Pemain jujur yang koneksinya putus di tengah animasi juga bisa kehilangan pet. Bayar, undi, dan catat harus selesai dalam satu langkah tanpa yield.

2. `Pets:coinMultiplier` mencari `Config.Pets[data.EquippedPet]` dan memakai 1 kalau tidak ada. `PetFollow` juga memeriksa `Config` sebelum membuat model. Data pemain tidak dihapus, jadi pet itu berfungsi lagi kalau dikembalikan ke `Config`.

3. `EquippedPet` menjadi daftar, jadi schema naik ke 4 dan rekaman versi 3 harus diubah saat dibaca. `equipPet` harus membatasi jumlahnya. `coinMultiplier` perlu aturan penggabungan: menjumlahkan bonus lebih aman daripada mengalikan, karena tiga Bell Owl yang dikalikan menjadi 216x. Atribut tidak bisa berisi tabel, jadi cermin dan `PetFollow` juga berubah, begitu pula tombol di panel.

</details>
