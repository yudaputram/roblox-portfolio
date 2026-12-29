-- Dibaca server dan client. table.freeze membuat salah tulis jadi error,
-- bukan perbedaan diam-diam antara salinan server dan client.
local Config = {
	-- Harga hanya dibaca server saat transaksi; client memakainya untuk tampilan.
	-- Kunci (SpeedBoots, ...) tersimpan di DataStore pemain, jadi jangan diganti.
	Items = table.freeze({
		SpeedBoots = table.freeze({
			Name = "Speed Boots",
			Perk = "Run 50% faster",
			Price = 5,
			Order = 1,
			Mesh = "SpeedBoot", -- nama aset di src/assets
			Attachments = table.freeze({ "LeftFootAttachment", "RightFootAttachment" }), -- satu mesh per titik badan
			DisplayTurn = 35, -- derajat, arah hadap di meja kios dan di pratinjau
			Humanoid = table.freeze({ WalkSpeed = 24 }), -- bawaan Roblox 16
		}),
		JumpCoil = table.freeze({
			Name = "Jump Coil",
			Perk = "Jump twice as high",
			Price = 15,
			Order = 2,
			Mesh = "JumpCoil",
			Attachments = table.freeze({ "BodyBackAttachment" }),
			DisplayTurn = 150,
			-- Tinggi lompatan sebanding dengan kuadrat JumpPower: (71 / 50)^2 = 2,02.
			Humanoid = table.freeze({ UseJumpPower = true, JumpPower = 71 }),
		}),
		GoldCrown = table.freeze({
			Name = "Gold Crown",
			Perk = "Cosmetic only",
			Price = 50,
			Order = 3,
			Mesh = "GoldCrown",
			Attachments = table.freeze({ "HatAttachment" }),
			DisplayTurn = 0,
			Humanoid = table.freeze({}),
		}),
	}),

	-- Kunci pet juga tersimpan di DataStore pemain, jadi jangan diganti.
	-- CoinMultiplier harus bilangan bulat: leaderstats.Coins adalah IntValue.
	Pets = table.freeze({
		PebbleCrab = table.freeze({
			Name = "Pebble Crab",
			Rarity = "Common",
			CoinMultiplier = 2,
			Order = 1,
			Mesh = "PebbleCrab", -- nama aset di src/assets
			Hover = 0, -- stud di atas lantai
		}),
		Sprout = table.freeze({
			Name = "Sprout",
			Rarity = "Uncommon",
			CoinMultiplier = 3,
			Order = 2,
			Mesh = "Sprout",
			Hover = 0,
		}),
		LanternMoth = table.freeze({
			Name = "Lantern Moth",
			Rarity = "Rare",
			CoinMultiplier = 4,
			Order = 3,
			Mesh = "LanternMoth",
			Hover = 2.6,
		}),
		BellOwl = table.freeze({
			Name = "Bell Owl",
			Rarity = "Legendary",
			CoinMultiplier = 6,
			Order = 4,
			Mesh = "BellOwl",
			Hover = 1.8,
		}),
	}),

	Eggs = table.freeze({
		MeadowEgg = table.freeze({
			Name = "Meadow Egg",
			Price = 10,
			DuplicateRefund = 5, -- koin yang kembali kalau pet-nya sudah dimiliki
			-- Persen, jumlahnya 100. Server mengundi dan UI menampilkan dari tabel yang sama.
			Odds = table.freeze({ PebbleCrab = 50, Sprout = 30, LanternMoth = 15, BellOwl = 5 }),
		}),
	}),

	-- Batas request telur dan pasang pet, dihitung bersama per pemain.
	PetRequests = table.freeze({ Burst = 5, PerSecond = 2 }),

	Coin = table.freeze({
		Reward = 1,
		Cooldown = 1, -- detik, per pemain, berlaku untuk semua koin sekaligus
		RespawnSeconds = 8, -- koin yang diambil muncul lagi setelah ini
		-- Satu part bertag "Koin" per posisi. Jauh dari titik spawn dan boneka latihan.
		Positions = table.freeze({
			Vector3.new(0, 3, 10),
			Vector3.new(20, 3, 10),
			Vector3.new(-20, 3, 10),
			Vector3.new(20, 3, 30),
			Vector3.new(-20, 3, 30),
		}),
	}),

	Shop = table.freeze({
		-- Token bucket per pemain: boleh beruntun 5 request, lalu 1 request per detik.
		BurstLimit = 5,
		RefillPerSecond = 1,
	}),

	Round = table.freeze({
		IntermissionSeconds = 15,
		RoundSeconds = 45,
		ResultSeconds = 6,
		-- shortcut: 1 supaya bisa dites sendirian di Studio, naikkan ke 2 sebelum publish.
		MinPlayers = 1,
		WinnerReward = 10, -- koin untuk tiap pemenang
	}),

	Combat = table.freeze({
		-- Satu entri per langkah combo. Knockback dan Lift dalam stud per detik. Dua langkah
		-- pertama mendorong pelan supaya target masih dalam Range untuk langkah berikutnya.
		Combo = table.freeze({
			-- Stance hanya berlaku untuk boss: keseimbangan yang hilang per pukulan.
			table.freeze({ Damage = 25, Knockback = 8, Lift = 0, Stance = 10 }),
			table.freeze({ Damage = 25, Knockback = 8, Lift = 0, Stance = 10 }),
			table.freeze({ Damage = 40, Knockback = 42, Lift = 16, Stance = 20 }),
		}),
		Cooldown = 0.6, -- detik antar ayunan, per pemain
		-- Detik sejak ayunan terakhir. Lewat dari ini combo kembali ke langkah 1. Harus lebih
		-- besar dari Cooldown.
		ComboWindow = 1.3,
		KnockbackSeconds = 0.2, -- lama dorongan; target masih meluncur sedikit sesudahnya
		-- Derajat, lebar total kerucut di depan pemain yang menangkis.
		BlockAngle = 120,
		-- Detik sejak ayunan sendiri sebelum tangkisan berlaku. Tanpa jeda ini, script bisa
		-- melepas block hanya pada frame menyerang dan praktis tidak pernah terbuka.
		BlockDelay = 0.35,
		-- Stud antara HumanoidRootPart penyerang dan target, diukur di server. Pedang sekitar
		-- 5 stud; sisanya kelonggaran karena target sudah bergerak saat request tiba.
		Range = 9,
		KillReward = 5, -- koin; tidak digandakan gamepass 2x Koin, sama seperti hadiah ronde
		DummyRespawn = 5, -- detik setelah boneka latihan mati
		-- Jarak antar boneka lebih besar dari DummyAttack.Range, jadi boneka penyerang tidak
		-- mengganggu pemain yang berlatih di boneka diam.
		Dummies = table.freeze({
			table.freeze({ Name = "Boneka Latihan", Position = Vector3.new(-9, 3, -32), Attacks = false }),
			table.freeze({ Name = "Boneka Penyerang", Position = Vector3.new(9, 3, -32), Attacks = true }),
		}),
		DummyAttack = table.freeze({
			Damage = 15,
			Knockback = 25,
			Lift = 0,
			Range = 8,
			Every = 2, -- detik antar serangan
			Windup = 0.5, -- detik ancang-ancang, waktu pemain untuk menangkis
		}),
		-- Batas request Attack, dan terpisah untuk Block, per pemain. Di atas laju klik pemain
		-- jujur (cooldown 0,6 detik).
		RequestBurst = 10,
		RequestsPerSecond = 5,
	}),

	Boss = table.freeze({
		Name = "The Bellwarden",
		Position = Vector3.new(0, 4.5, -95), -- titik tengah arena boss
		ArenaRadius = 28, -- pemain di luar ini diabaikan boss
		Leash = 12, -- boss tidak berjalan lebih jauh dari ini, supaya cutscene selalu punya ruang
		MaxHealth = 600,
		WalkSpeed = 9,
		Stance = 100, -- habis = boss lemah
		BlockedStance = 20, -- hilang setiap kali serangannya ditangkis
		WeakSeconds = 6,
		ExecuteRange = 12, -- stud antar HumanoidRootPart, diukur di server
		StandDistance = 9, -- jarak pemain dari boss selama cutscene
		-- Detik sejak EXECUTE diterima. Server yang menghitung; client hanya menggambar.
		BlowAt = 5.6,
		CutsceneSeconds = 8,
		DefeatedSeconds = 12, -- sebelum boss bangkit lagi
		Reward = 25, -- koin, sekali per EXECUTE yang selesai
		-- Lewat dari ini tanpa bisa mendekat, boss memakai Slam yang jangkauannya paling jauh.
		ChaseSeconds = 2.5,
		Sequence = table.freeze({ "Sweep", "Slam", "Sweep", "Toll" }),
		-- Reach: jarak boss mulai menyerang. Radius dan Angle: daerah yang kena. Windup: lama tanda
		-- terlihat sebelum serangan tiba.
		Attacks = table.freeze({
			Sweep = table.freeze({
				Windup = 0.8,
				Recover = 1,
				Reach = 7,
				Radius = 11,
				Angle = 140,
				Damage = 20,
				Knockback = 22,
				Lift = 0,
			}),
			-- Daerahnya di tempat target berdiri saat tanda muncul, bukan di sekitar boss.
			Slam = table.freeze({
				Windup = 1.1,
				Recover = 1.4,
				Reach = 24,
				Radius = 8,
				Damage = 30,
				Knockback = 26,
				Lift = 10,
				Unblockable = true,
			}),
			Toll = table.freeze({
				Windup = 1.5,
				Recover = 1.4,
				Reach = 13,
				Radius = 15,
				Damage = 25,
				Knockback = 26,
				Lift = 8,
				Unblockable = true,
			}),
		}),
		-- Batas request EXECUTE, dan terpisah untuk skip, per pemain.
		RequestBurst = 5,
		RequestsPerSecond = 2,
	}),

	-- ID dibuat di Creator Dashboard setelah place dipublish. 0 = belum ada.
	GamePasses = table.freeze({
		DoubleCoins = 0, -- "2x Koin": isi setelah publish
	}),
	-- Sebelum ID diisi: koin yang bisa dibeli dengan Robux membuat telur termasuk "paid random item".
	-- Pets.hatch wajib menolak pemain dengan ArePaidRandomItemsRestricted (PolicyService) lebih dulu.
	Products = table.freeze({
		Coins100 = table.freeze({ Id = 0, Coins = 100 }), -- "+100 Koin": isi setelah publish
	}),
}

return table.freeze(Config)
