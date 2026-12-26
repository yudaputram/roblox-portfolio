# Hari 11: Combo, tangkisan, dan dorongan

File baru: `src/server/Dummies.luau`, `src/server/Visuals.luau`, `src/server/Arena.luau`, `src/client/CombatFx.luau`, `src/assets/*.json`, `tools/blender/aset.py`, [rekam-demo-combat.md](rekam-demo-combat.md). Diubah: `src/server/Combat.luau`, `src/client/Sword.luau`, `src/shared/Config.luau` (`Config.Combat`), `src/server/init.server.luau`, `src/client/init.client.luau`, `default.project.json`.

Yang diganti dari [Hari 8](hari-08.md): damage tunggal 25, animasi `toolanim`, dan boneka yang di-anchor.

## 1. Tujuan

1. Combo 3 pukulan: 25, 25, lalu 40 dengan dorongan kuat. Langkah combo dihitung server.
2. Tangkisan: tahan tombol, pukulan dari depan tidak melukai dan tidak mendorong. Tidak bisa menyerang sambil menangkis.
3. Dorongan yang bekerja untuk pemain dan boneka.
4. Dua boneka: satu diam untuk latihan combo, satu menyerang supaya tangkisan bisa dicoba sendirian.
5. Tampilan: ayunan berbeda per langkah, angka damage, tulisan BLOCK, arena low-poly buatan Blender.

Aturan Hari 8 tetap: client hanya mengirim niat. Sekarang ada dua niat, yaitu "saya mengayun ke model ini" (`Attack`) dan "tombol tangkis saya ditekan atau dilepas" (`Block`).

## 2. Konsep inti

### Langkah combo dihitung dari pukulan yang kena

Server menyimpan dua angka per pemain: waktu ayunan terakhir (`_lastSwing`) dan jumlah pukulan berturut-turut yang kena (`_landed`). Langkah ayunan berikutnya:

| Keadaan | Langkah |
|---|---|
| ayunan terakhir lebih dari 1,3 detik lalu (`ComboWindow`) | 1 |
| ayunan terakhir meleset, ditolak, atau ditangkis | 1 |
| ayunan terakhir kena | langkah tadi + 1, dan setelah 3 kembali ke 1 |

Kalau langkah naik pada setiap ayunan, pemain bisa mengayun dua kali ke udara lalu mendaratkan pukulan 40. Karena itu yang dihitung adalah pukulan yang kena (mutan "combo naik walau meleset").

Client tidak pernah mengirim nomor langkah. Exploiter yang mengirim `FireServer(target, 3, 9999)` tetap mendapat pukulan langkah 1, karena server tidak membaca argumen kedua dan seterusnya.

### Tangkisan diputuskan saat pukulan tiba

`Block` hanya mengubah atribut `Blocking` di karakter. Pukulan ditangkis kalau empat hal ini benar pada saat pukulan tiba:

1. target adalah karakter pemain yang atribut `Blocking`-nya dipasang server;
2. pedangnya sedang dipegang;
3. sudah lewat 0,35 detik sejak ayunannya sendiri (`BlockDelay`);
4. penyerang berada di dalam kerucut 120 derajat di depannya (`BlockAngle`).

Tanpa syarat nomor 3, script bisa menahan tangkisan terus dan melepasnya hanya di frame menyerang. Pemain seperti itu praktis tidak pernah terbuka.

Atribut yang diubah client tidak tersalin ke server. Client exploit yang memasang `Blocking` sendiri tetap kena pukul (tes live).

### Melepas tangkisan tidak boleh dibatasi

Rate limit membuang request yang kebanyakan. Untuk `Attack` itu aman. Untuk "tombol dilepas", request yang dibuang membuat pemain jujur terkunci dalam posisi menangkis dan tidak bisa menyerang. Jadi hanya `true` yang dibatasi. Nilai apa pun selain `true` persis dianggap lepas.

### Dorongan dan pemilik fisika

Karakter pemain disimulasikan oleh client pemain itu. `ApplyImpulse` dari server tidak menggerakkannya. Server membuat `LinearVelocity` di dalam `Attachment` di HumanoidRootPart target. Constraint itu tersalin ke client pemilik, disimulasikan di sana, dan dihapus server setelah 0,2 detik. Cara yang sama dipakai untuk boneka, yang fisikanya dipegang server lewat `SetNetworkOwner(nil)`.

Pada tes dua client, server membaca pemilik fisika korban adalah client korban, dan pukulan ketiga memindahkannya 14,7 stud.

Akibat dari desain ini: exploiter bisa menghapus constraint di client-nya sendiri dan menolak dorongan. Damage tetap masuk. Lihat bagian 4.

### Tampilan dikirim lewat jalur yang boleh hilang

`CombatFx` adalah `UnreliableRemoteEvent` dari server ke semua client: ayunan, angka damage, BLOCK. Kalau satu paket hilang, yang hilang hanya gambar. Nyawa dan posisi direplikasi oleh engine.

### Mesh tanpa unggah aset

`tools/blender/aset.py` membuat pedang, boneka, dan arena di Blender, lalu menulis titik, segitiga, dan warnanya ke `src/assets/*.json`. Rojo mengubah JSON menjadi ModuleScript. Saat server mulai, `Visuals.load` menyusunnya jadi `EditableMesh`, lalu `MeshPart`.

`Content.fromObject(mesh)` langsung hanya berlaku di sisi yang membuatnya. `AssetService:CreateDataModelContentAsync` membuat konten yang tersalin ke semua client. Di client terlihat 32 MeshPart dengan warna yang benar.

Mesh tidak ikut tabrakan, query, atau massa. Jarak tetap diukur antar HumanoidRootPart, jadi mengganti model tidak mengubah hasil pertarungan.

## 3. Penjelasan kode

### `Combat:strike`: satu tempat nyawa berkurang

`attack` (pemain) dan `Dummies` (boneka penyerang) sama-sama memanggil `strike`. Urutannya: cek tangkisan, `TakeDamage`, dorong, kirim tampilan. Karena jalurnya satu, tangkisan yang dilihat di depan boneka memakai kode yang sama dengan PvP.

Angka damage yang dikirim ke client adalah selisih nyawa sebelum dan sesudah. Pemain yang baru spawn dilindungi `ForceField`, sehingga `TakeDamage` tidak mengurangi apa pun dan angkanya 0.

### `Combat:attack`: yang berubah dari Hari 8

Urutan cek Hari 8 tetap. Tambahannya:

- cek `Blocking` sebelum jatah ayunan dipakai, jadi klik saat menangkis tidak menunda serangan berikutnya;
- `step` dihitung, lalu `_landed` dinolkan dulu. Hanya pukulan yang kena mengisinya lagi. Semua jalur `return` di tengah otomatis mereset combo;
- hadiah kill dibayar dari hasil `strike`, masih tanpa yield antara cek nyawa dan `TakeDamage`.

### `Dummies`: ancang-ancang, lalu pukul

Boneka penyerang memukul paling cepat sekali per 2 detik. Ia mencari pemain terdekat dalam 8 stud, mengangkat pedang 0,5 detik, lalu memukul siapa pun yang masih dalam jangkauan. Setengah detik itu waktu untuk menangkis atau mundur. Boneka yang terdorong berjalan pulang ke titik asalnya.

### `CombatFx`: ayunan lewat sendi

Animasi biasa butuh aset yang diunggah. Di sini client memutar sendi `RightShoulder` dan `Waist` langsung lewat `Transform`, di `RunService.PreSimulation`: sesudah Animator menulis pose, sebelum fisika memakainya. Sendi boneka diberi nama yang sama dengan rig R15, jadi kodenya sama untuk pemain dan boneka.

### `Sword`: Input Action System

Satu `InputAction` bernama `Block` punya tiga `InputBinding`: F, `ButtonL2`, dan tombol layar sentuh. `InputContext`-nya hanya aktif saat pedang dipegang, jadi F bebas dipakai hal lain saat pedang disimpan.

## 4. Jebakan dan celah

- Combo yang naik di setiap ayunan. Dua ayunan ke udara lalu pukulan 40 (mutan "combo naik walau meleset").
- Rate limit pada pelepasan tangkisan mengunci pemain jujur (mutan "lepas ikut dibatasi").
- Penyerang tepat di posisi target: `Vector3:Angle` dengan vektor nol menghasilkan 0 (dicek di Studio), jadi pukulannya dihitung dari depan dan bisa ditangkis.
- Dorongan yang menumpuk. Pukulan baru menghapus `Knockback` lama dulu, supaya tidak ada dua constraint yang saling tarik.
- Celah yang masih ada:
  - Teleport, sama seperti Hari 8. Posisi karakter milik client.
  - Arah hadap juga milik client. Exploiter bisa memutar karakternya supaya selalu menghadap penyerang, sehingga tangkisannya selalu dari depan. `BlockDelay` tetap berlaku.
  - Dorongan bisa ditolak di client korban dengan menghapus constraint-nya. Menutupnya butuh server yang memegang fisika karakter (Server Authority), perubahan untuk seluruh game.
  - Server tidak mengecek arah hadap penyerang atau dinding di antara keduanya (latihan 1 Hari 8).
  - Ayunan baru terlihat setelah request sampai di server dan kembali. Dengan ping tinggi, ayunan terasa terlambat. Belum diukur.
- Farming naik. Satu kill tetap butuh 4 pukulan (25+25+40, lalu 25), dan kedua boneka memberi 5 koin. Batas atasnya 2 x 5 koin per 6,8 detik, sekitar 1,47 koin per detik. Itu di atas batas pickup 1 koin per detik tanpa gamepass. Pemain harus berpindah 18 stud antar boneka dan mengejar target yang terlempar, jadi angka nyatanya lebih kecil, tetapi belum diukur.
- Di game yang sudah dipublish, `EditableMesh` butuh setelan "Allow Mesh / Image APIs". Kalau mati, `Visuals` menulis peringatan, part polos tetap terlihat, dan pertarungan tetap jalan. Arena tidak muncul.

## 5. Bukti tes

Gate: `selene src` 0 error 0 warning, `stylua --check src` lolos, `rojo build` berhasil. Berbeda dari Hari 1 sampai 10, semua tes hari ini berjalan di file hasil `rojo build` (ditambah script tes) yang dibuka di Studio.

### Tes unit (datamodel Server saat Play)

`Combat.new` dengan PlayerData palsu, pencatat tampilan, pemain asli yang di-anchor, boneka buatan tes, dan jam yang disuntik. Hasil: 90 pemeriksaan lolos, 0 gagal.

| Kelompok | Yang dibuktikan |
|---|---|
| Combo | nyawa 100, 75, 50, 10, lalu kill; langkah 1, 2, 3, 1; dorongan langkah 3 lebih kuat dan ke atas |
| Jendela | 1,31 detik setelah ayunan: langkah 1; tepat sebelum 1,3 detik: langkah 2 |
| Melompati langkah | dua ayunan kosong lalu kena: tetap 25; meleset di tengah combo: kembali ke langkah 1; argumen tambahan `3, 999`: tetap 25 |
| Jarak | tepat 9 stud `Hit`; 9,05 stud `TooFar`, tanpa damage dan tanpa dorongan |
| Target | angka, teks, tabel, boolean, part, Workspace, model tanpa tag, model di luar Workspace: `BadTarget`; diri sendiri: `Self` |
| Target mati | `TargetDead`, hadiah tidak dibayar lagi |
| Spam | 200 request dalam 0,2 detik: satu pukulan, minimal 188 dibuang; 1.200 request dalam 60 detik: paling banyak 100 pukulan |
| Menyerang saat menangkis | `Blocking`, nyawa target tetap 100 |
| Arah tangkisan | di dalam kerucut kiri dan kanan `Blocked`; sedikit di luar tepi `Hit`; dari belakang `Hit` |
| Jeda tangkisan | 0,34 detik setelah ayunan sendiri `Hit`; 0,35 detik `Blocked` |
| Lepas | `1`, `"true"`, tabel, `false`: semua melepas; tidak pernah kena rate limit |
| Lain-lain | pedang dilepas, boneka beratribut `Blocking`, pelindung spawn, cooldown per pemain, state bersih setelah pemain keluar |

### Tes mutasi

Setiap mutan adalah salinan `Combat` dengan satu aturan dimatikan, lalu seluruh suite dijalankan. 19 dari 19 tertangkap:

tanpa cek jarak, tanpa cooldown, tanpa cek pedang, serang saat block, tanpa jendela combo, meleset tidak mereset, combo naik walau meleset, tanpa daftar target, tanpa cek mati, block segala arah, tanpa jeda block, block tanpa pedang, boneka bisa block, block tetap mendorong, tanpa batas laju, lepas ikut dibatasi, nilai apa pun memulai block, hadiah tiap pukulan, pendorong menumpuk.

### Tes live, satu pemain (remote sungguhan)

1. 300 request `Attack` sekaligus dari dekat: nyawa boneka 100 menjadi 75, satu pukulan.
2. 300 request dari 24 stud: nyawa tetap 100.
3. 300 request dari dekat dengan argumen tambahan "langkah 3, 9999 damage": satu pukulan 25.
4. Spam 150 request dalam 5 detik: 8 ayunan.
5. Kill boneka: koin +5, satu kali. Boneka muncul lagi 5 detik kemudian.
6. Atribut `Blocking` dipasang client sendiri: boneka penyerang tetap melukai.
7. Boneka penyerang: tanpa tangkisan nyawa 100 menjadi 85 dan pemain terdorong; dengan tangkisan nyawa tidak turun; membelakangi sambil menangkis tetap kena 15.
8. Menyimpan pedang menghapus tangkisan. Respawn tiga kali sambil menangkis: setiap kali satu pedang dan tidak menangkis.
9. Input: klik mouse untuk menyerang, tahan dan lepas F, dan klik pada tombol layar (dimunculkan paksa) mengubah tangkisan di server.

### Tes live, dua pemain

`StudioTestService:ExecuteMultiplayerTestAsync(2, "pvp")` menjalankan satu server dan dua client sungguhan. A menyerang B:

| Kejadian | Hasil di server |
|---|---|
| pemilik fisika | B milik client B, A milik client A |
| combo 3 pukulan | nyawa B 75, 51, 11 (regenerasi menambah sekitar 1) |
| jarak terdorong | 1,1 lalu 1,6 lalu 14,7 stud, B tetap tegak |
| B menangkis dari depan | nyawa 100, terdorong 0 |
| B menyerang sambil menangkis | nyawa A tetap 100 |
| B menangkis membelakangi A | nyawa 75 |
| A menyerang dari 25 stud | nyawa B tetap 100 |
| A membunuh B | koin A 0 menjadi 5, koin B tetap 0 |
| B respawn | nyawa 100, punya pedang |

### Regresi (satu sesi Play)

- Lima koin diambil: +5.
- `SpeedBoots` terbeli (5 menjadi 0). `BuyItem("GoldCrown", 0)`: `NotEnoughCoins`.
- Intermission, Round, Result berjalan; pemenang dapat +10 satu kali.
- Output hanya berisi peringatan DataStore yang sudah dikenal.

Suite unit Hari 3 sampai 10 tidak dijalankan ulang. Modul yang diujinya (`PlayerData`, `Shop`, `CoinPickup`, `Rounds`, `Monetization`, `RateLimit`) tidak diubah. Suite Hari 8 digantikan oleh suite di atas.

### Yang belum bisa dites

- Gamepad sungguhan. Binding L2 ada, tapi input gamepad dari MCP datang sebagai keyboard (sama seperti Hari 5).
- Layar sentuh sungguhan.
- Lag jaringan dan lebih dari dua pemain.
- Place yang sudah dipublish, termasuk setelan Mesh API.

## 6. Latihan mandiri

1. Ubah tangkisan supaya mengurangi damage 80 persen, bukan menghapusnya. Di mana perubahannya, dan apa yang terjadi pada hadiah kill kalau target mati saat menangkis?
2. Mutan "meleset tidak mereset" menghapus `self._landed[player] = 0`. Kenapa baris itu diletakkan sebelum cek target, bukan di setiap `return`?
3. Exploiter menghapus `Knockback` di client-nya. Apa yang masih benar dan apa yang tidak?

<details>
<summary>Kunci jawaban</summary>

1. Di `strike`: hitung `damage = if blocked then hit.Damage * 0.2 else hit.Damage`, lewati `knockBack` kalau ditangkis, lalu tetap hitung hasil dari nyawa. `strike` harus mengembalikan `"Kill"` kalau nyawa habis walaupun ditangkis, karena `attack` membayar hadiah dari nilai itu. Kalau tetap mengembalikan `"Blocked"`, kill lewat tangkisan tidak dibayar.

2. Ada tujuh `return` setelah ayunan dianggap sah. Menolkan di depan membuat semuanya mereset combo, termasuk `return` yang ditambahkan nanti. Hanya jalur kena yang mengisinya lagi.

3. Damage, combo, kill, dan hadiah tetap benar karena semuanya dihitung server. Yang hilang hanya perpindahan korban: karakternya disimulasikan di client-nya sendiri, jadi ia bisa tetap berdiri di tempat dan langsung membalas.

</details>
