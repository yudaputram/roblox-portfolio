# Hari 13: Boss, EXECUTE, dan cutscene penutup

File baru: `src/server/Boss.luau`, `src/client/{BossFx,BossHud,Controls,Cutscene,LockOn}.luau`, `src/assets/{BossArm,BossBody,BossFloor,BossHammerArm,BossHead,BossLeg,BossPillar}.json`, `tests/boss.luau`, [rekam-demo-boss.md](rekam-demo-boss.md). Diubah: `src/server/Combat.luau`, `src/server/Dummies.luau`, `src/server/Arena.luau`, `src/server/init.server.luau`, `src/client/Sword.luau`, `src/client/CombatFx.luau`, `src/client/init.client.luau`, `src/shared/Config.luau`, `tools/blender/aset.py`.

Yang tidak diubah: `PlayerData`, `Shop`, `Equipment`, `RateLimit`, dan `Rounds`. Combo, tangkisan, dan dorongan dari [Hari 11](hari-11.md) dipakai apa adanya. Boneka latihan dan PvP tidak berubah perilakunya: 90 tes combat lulus sebelum dan sesudah kode boss masuk.

## 1. Tujuan

1. Satu boss, The Bellwarden, dengan tiga serangan yang selalu memberi tanda sebelum kena.
2. Bar stance: pukulan dan tangkisan mengurasnya. Kalau habis, boss lemah selama 6 detik dan pemain yang cukup dekat bisa menekan EXECUTE.
3. Cutscene penutup 8 detik yang bisa dilewati. Kontrol, kamera, dan langit kembali di semua cara keluar.
4. Server memutuskan boleh atau tidaknya EXECUTE, damage, hadiah, dan kapan cutscene berakhir.

## 2. Konsep inti

### Boss adalah mesin state dengan empat keadaan

| State | Berakhir kalau | Berikutnya |
|---|---|---|
| `Fight` | stance mencapai 0 | `Weak` |
| `Weak` | 6 detik lewat | `Fight`, stance penuh lagi |
| `Weak` | EXECUTE diterima | `Executing` |
| `Executing` | 8 detik lewat, atau skip | `Defeated` |
| `Executing` | pemain mati, respawn, atau keluar | `Fight` kalau belum meledak, `Defeated` kalau sudah |
| `Defeated` | 12 detik lewat | `Fight`, nyawa penuh |

State dikirim sebagai atribut di model boss, bukan lewat remote. Pemain yang baru masuk langsung melihat keadaan yang benar tanpa kode tambahan, sama seperti fase ronde di [Hari 7](hari-07.md).

### Remote EXECUTE tidak membawa argumen

Client hanya berkata "saya mau". Server memeriksa sendiri state boss, jarak (12 stud), pedang di tangan, dan nyawa pemain. Tidak ada yang bisa dipalsukan karena tidak ada yang dikirim. Remote skip juga begitu.

### Cutscene hanya tampilan, jamnya milik server

Ledakan terjadi di detik 5,6 dan cutscene berakhir di detik 8. Dua angka itu dihitung server dari `StateAt`. Client yang diam, macet, atau dimodifikasi tidak bisa menahan boss selamanya. Satu-satunya jalan yang lebih cepat adalah skip, dan itu juga diputuskan server.

### Satu pintu keluar

Selama cutscene pemain dijangkar dan dikunci: tidak bisa memukul, menangkis, atau terluka. Kunci seperti ini berbahaya kalau lupa dilepas. Karena itu semua cara berakhir (selesai, skip, mati, respawn, keluar) lewat satu fungsi, `_endExecution`. Di client polanya sama: `stop()` di `Cutscene` mengembalikan kontrol, kamera, langit, dan UI sekaligus.

## 3. Penjelasan kode

### Tiga serangan

| Serangan | Tanda | Bentuk | Damage | Ditangkis |
|---|---|---|---|---|
| Sweep | 0,8 detik, emas BLOCK | kipas 140 derajat, 11 stud | 20 | bisa, dan mengurangi stance 20 |
| Slam | 1,1 detik, merah DODGE | lingkaran 8 stud di tempat pemain berdiri saat tanda muncul | 30 | tidak |
| Toll | 1,5 detik, merah DODGE | lingkaran 15 stud di sekitar boss | 25 | tidak |

Siapa yang kena dihitung saat serangan mendarat, bukan saat tanda muncul. Kalau dihitung saat tanda muncul, menghindar tidak ada gunanya. Urutannya tetap (Sweep, Slam, Sweep, Toll) supaya bisa dipelajari. Pemain yang terus menjauh lebih dari 2,5 detik mendapat Slam.

### Tambahan di `Combat`

- `Hit.Unblockable`: tangkisan diabaikan.
- `setLocked(character, locked)`: karakter tidak bisa memukul, menangkis, atau terluka. Kuncinya per karakter, jadi karakter baru sesudah respawn selalu mulai bebas.
- `setGuard(model, onHit)`: pukulan ke boss tidak mendorong dan tidak bisa menurunkan nyawa di bawah 1. `onHit` menerima stance yang hilang: 10, 10, lalu 20 di pukulan ketiga.

### `Boss:execute`

Urutan pengecekan: `Busy`, `NotWeak`, `Dead`, `NotEquipped`, `TooFar`. State diubah tanpa yield di antaranya, jadi dari dua pemain yang meminta bersamaan hanya satu yang diterima.

Sesudah diterima, boss dilepas dari daftar sasaran sehingga pukulan pemain lain diabaikan. Pemain dipindah ke jarak tetap 9 stud. Tingginya dihitung dari lantai, karena EXECUTE bisa ditekan saat melompat.

### `Boss:skip`

Skip hanya berlaku dari pemain yang sedang mengeksekusi, dan hanya sekali. Hasilnya sama dengan menonton sampai selesai: boss kalah dan hadiah 25 koin dibayar sekali. Sebelum skip diproses, server memeriksa dulu apakah pemain masih hidup. Tanpa itu pemain yang sudah mati bisa menang dengan menekan skip.

### `Cutscene` dan `BossFx`

Tebasan jatuh di detik 2,02, 2,92, dan 3,82, lalu ledakan di 5,6. Animasi pemain dan boss dihitung dari jam server yang sama, sehingga keduanya serempak. Langit, kabut, dan warna hanya dibuat di client yang mengeksekusi. Pemain lain melihat gerakannya dari kamera mereka sendiri.

Kilatan layar penuh hanya satu kali, di ledakan. Kalau pemain menyalakan Reduced Motion di setelan Roblox, getaran, kilatan, dan gerak kamera di dalam tiap sudut pandang dimatikan.

### `LockOn` dan `Controls`

Kunci target (R atau DPad atas) hanya mengatur kamera dan memilih sasaran yang diusulkan. Server tetap mengecek jarak dan sasaran seperti biasa. `Controls` berisi pemasangan tombol keyboard, gamepad, dan sentuh yang tadinya ada di `Sword`, karena sekarang dipakai empat aksi.

### Suara

Semua suara adalah file bawaan Roblox (`rbxasset://sounds/...`), jadi tidak ada unggahan dan tidak ada biaya lisensi.

## 4. Jebakan dan celah

- Model boss dipakai ulang sesudah kalah. `BreakJointsOnDeath` harus dimatikan, dan state `Dead` di Humanoid juga, supaya sendinya tidak lepas saat nyawanya 0.
- Urutan atribut penting. `Executor` ditulis sebelum `State`, karena client memutuskan dari `Executor` apakah cutscene itu miliknya.
- `Atmosphere` hanya mewarnai langit kalau ada objek `Sky` di Lighting. Cutscene membuat keduanya lalu menghapusnya lagi.
- Celah yang masih ada:
  - Posisi karakter milik client. Client yang dimodifikasi bisa pindah ke dekat boss yang sudah lemah lalu EXECUTE. Hadiahnya tetap 25 koin sekali. Penyebabnya sama dengan celah teleport di [Hari 9](hari-09.md).
  - Pemain yang keluar dari lingkaran arena diabaikan boss. Kalau tidak ada pemain di dalam, nyawa dan stance kembali penuh.
  - Boss bisa dilawan terus-menerus. Batas atasnya sekitar 1,5 koin per detik: 8 pukulan (4,2 detik) ditambah jeda bangkit 12 detik untuk 25 koin.

## 5. Bukti tes

Gate: `selene src tests` 0 error 0 warning, `stylua --check src tests` lolos, `rojo build` berhasil.

### Tes boss (`tests/boss.luau`)

Cara menjalankannya sama dengan tes toko: build `tests.project.json`, buka, Play, lalu di command bar sisi server `require(game.ServerStorage.Tests.boss)()`. Hasil: 173 lulus, 0 gagal. Waktu disuntik, jadi batas detik diuji tanpa menunggu.

| Kelompok | Yang dibuktikan |
|---|---|
| Pukulan ke boss | nyawa dan stance turun, tidak terdorong, tidak bisa mati oleh pukulan biasa |
| EXECUTE ditolak | belum lemah, masa lemah lewat, 0,1 stud terlalu jauh, tanpa pedang, mati, tanpa karakter |
| EXECUTE diterima | pemain terkunci dan menghadap boss, kaki di lantai walau sedang melompat, ledakan tepat di 5,6 detik, selesai di 8, bangkit sesudah 12 |
| Dobel dan bersamaan | permintaan kedua `Busy`, dari pemain yang sama atau pemain lain |
| Kekebalan | pemain yang mengeksekusi tidak memberi dan tidak menerima damage, pukulan pemain lain ke boss diabaikan, semuanya dicabut sesudahnya |
| Client diam | server tetap menyelesaikan cutscene |
| Skip | sekali, hanya dari yang mengeksekusi, hadiah tidak dobel, ditolak kalau sudah mati |
| Berhenti di tengah | mati, respawn, karakter dihapus, keluar, mati sesudah ledakan |
| Spam dan argumen | 50 permintaan: 5 diproses, 45 dibuang; argumen sampah diabaikan |
| Serangan | tanda dulu, sudut, jarak, tangkisan, tidak bisa ditangkis, batal kalau stance habis |
| Arena | mengejar, dan mengulang dari awal kalau kosong |

Pemain kedua di tes ini adalah karakter sungguhan di Workspace dengan objek pemain tiruan, bukan client kedua.

### Tes mutasi

35 dari 35 versi rusak tertangkap, dan kontrol tanpa perubahan lulus:

EXECUTE tanpa cek jarak, tanpa cek lemah, sesudah masa lemah lewat, dobel diterima, pemain mati, tanpa pedang, tanpa batas laju EXECUTE, tanpa batas laju skip, skip oleh pemain lain, skip tanpa hasil, skip menang walau mati, hadiah dobel, kunci tidak dilepas, jangkar tidak dilepas, pemain tidak dikunci, boss tetap bisa dipukul saat cutscene, boss tidak bisa dipukul lagi, mati di tengah tidak dikenali, respawn di tengah tidak dikenali, keluar di tengah tidak dikenali, menunggu client selamanya, ledakan terlalu cepat, menang tanpa ledakan, kena saat tanda muncul, sudut serangan diabaikan, tangkisan tidak menguras stance, lemah tidak berakhir, boss tidak bangkit, arena kosong tidak mengulang, terkunci tetap dilukai, terkunci tetap menyerang, Unblockable bisa ditangkis, pukulan biasa membunuh boss, pukulan tidak menguras stance, dan cek kunci kedua di `Combat`.

### Tes live (remote dan UI sungguhan)

1. EXECUTE sampai selesai: koin 0 menjadi 25, boss bangkit sesudah sekitar 12 detik.
2. Skip, mati, dan respawn di tengah cutscene: kontrol, kamera, langit, dan UI kembali, dan pemain bisa berjalan.
3. 200 permintaan `Execute` dengan argumen sampah ditambah 200 `SkipCutscene` saat boss masih `Fight`: state tetap `Fight`, nyawa tetap 600.
4. 5 permintaan EXECUTE dari 20 stud saat boss lemah: ditolak, koin tetap 0.
5. Pemain lain mengeksekusi (disimulasikan di satu client): kamera, langit, UI, dan kontrol client ini tidak berubah.
6. HUD di Device Simulator: iPhone 7, iPhone 13, iPhone XR, iPad, dan Xbox. Tidak ada yang bertumpuk.

### Regresi

Dalam satu sesi Play yang sama, sesudah perubahan kode terakhir: toko 85 lulus, combat 90 lulus, boss 173 lulus. Suite Hari 3 sampai 7, 9, dan 10 tidak dijalankan ulang karena modul yang diujinya tidak berubah.

### Yang belum bisa dites

- Dua client sungguhan melawan boss yang sama.
- Cutscene dengan lag jaringan sungguhan.
- Ponsel dan gamepad sungguhan. Baru lewat simulator dan aksi input dari script.
- Mesh dan suara di game yang sudah terbit. Baru dilihat dan didengar dari Studio.

## 6. Latihan mandiri

1. Dua pemain melawan boss bersama. Yang satu mengeksekusi, yang lain tidak mendapat apa-apa. Bagaimana membagi hadiah tanpa membuka celah baru?
2. Kenapa `setLocked` memakai karakter sebagai kunci, bukan `Player`?
3. Apa yang salah kalau client mengirim "cutscene selesai" dan server baru membayar hadiah sesudah menerima pesan itu?

<details>
<summary>Kunci jawaban</summary>

1. Catat di server siapa saja yang mengurangi stance atau nyawa selama pertarungan ini, lalu bayar mereka semua di `_blow`, satu kali. Kosongkan catatannya di `_fightAgain` dan hapus pemain yang keluar. Beri syarat minimal, misalnya beberapa pukulan yang kena, supaya berdiri di pinggir arena tidak dibayar.

2. Karakter diganti saat respawn. Dengan kunci `Player`, karakter baru ikut terkunci kalau pelepasannya terlewat. Dengan kunci karakter, karakter baru tidak pernah ada di tabel. Tabelnya berkunci lemah, jadi karakter lama tidak tertahan di memori.

3. Client yang tidak pernah mengirim pesan membuat boss macet untuk semua orang, dan client yang mengirimnya lebih awal dibayar sebelum waktunya. Jam server tidak punya dua masalah itu.

</details>
