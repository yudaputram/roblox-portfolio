-- Tes telur, pet, dan bonus koin. Semua sesi di sini memakai Store.memory() dan pemain tiruan:
-- DataStore asli tidak disentuh. Cara jalan: `rojo build tests.project.json -o tes.rbxl`, buka,
-- tekan Play, lalu di command bar sisi server: require(game.ServerStorage.Tests.pet)()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local EGG = "MeadowEgg"

-- modules: folder berisi modul server. Bawaan = modul game yang sedang jalan.
return function(modules: any?): string
	modules = modules or (ServerScriptService:FindFirstChild("PlayerData", true) :: any).Parent
	local Config = require(ReplicatedStorage.Shared.Config)
	local CoinPickup = require(modules.CoinPickup) :: any
	local Monetization = require(modules.Monetization) :: any
	local Pets = require(modules.Pets) :: any
	local PlayerData = require(modules.PlayerData) :: any
	local StatsMirror = require(modules.StatsMirror) :: any
	local Store = require(modules.Store) :: any
	local egg = Config.Eggs[EGG]
	local passed, failed = 0, {}

	local function eq(name: string, got: any, want: any)
		if got == want then
			passed += 1
		else
			table.insert(failed, `{name}: {got}, seharusnya {want}`)
		end
	end

	-- Angka undian yang menghasilkan pet tertentu, dicari dari modulnya sendiri.
	local pickFor = {} :: { [string]: number }
	local tally = {} :: { [string]: number }
	local counter = 0
	local prober = Pets.new({}, function(max)
		eq("rentang undian", max, 100)
		counter += 1
		return counter
	end)
	for pick = 1, 100 do
		local petId = prober:_roll(egg.Odds)
		pickFor[petId] = pick
		tally[petId] = (tally[petId] or 0) + 1
	end

	local clock = 1000
	local function newServer(id: string, store: any)
		local server = { changes = 0, status = {}, pick = 1 }
		server.data = PlayerData.new({
			store = store,
			sessionId = id,
			now = function()
				return clock
			end,
			wait = function() end,
			log = function() end,
			onChanged = function()
				server.changes += 1
			end,
			onStatus = function(player, status)
				server.status[player] = status
			end,
		})
		server.pets = Pets.new(server.data, function()
			return server.pick
		end)
		return server
	end
	local nextId = 0
	local function join(server, coins: number): any
		nextId += 1
		local player = { UserId = nextId }
		server.data:load(player)
		server.data:addCoins(player, coins)
		return player
	end
	local function owned(server, player): string
		local ids = {}
		for id in server.data:get(player).Pets do
			table.insert(ids, id)
		end
		table.sort(ids)
		return table.concat(ids, ",")
	end
	-- Menetaskan pet tertentu. Limiter dilewati supaya tidak mengganggu tes yang bukan soal spam.
	local function give(server, player, petId: string): string
		server.pick = pickFor[petId]
		server.pets:removePlayer(player)
		return (select(2, server.pets:hatch(player, EGG)))
	end

	-- Peluang: tiap angka 1 sampai 100 dicoba sekali, jadi jumlahnya harus persis sama dengan Config
	local total = 0
	for petId, chance in egg.Odds do
		total += chance
		eq("peluang persis " .. petId, tally[petId], chance)
		eq("pet ada di Config " .. petId, Config.Pets[petId] ~= nil, true)
	end
	eq("jumlah peluang", total, 100)
	-- Undian asli (Random milik modul), 100.000 kali. Batas 1 poin persen lebih dari 6 simpangan baku.
	local real, counts, rolls = Pets.new({}), {}, 100_000
	for _ = 1, rolls do
		local petId = real:_roll(egg.Odds)
		counts[petId] = (counts[petId] or 0) + 1
	end
	for petId, chance in egg.Odds do
		eq("sebaran undian " .. petId, math.abs(counts[petId] / rolls * 100 - chance) < 1, true)
	end

	local store = Store.memory()
	local a = newServer("A", store)

	-- Koin kurang, termasuk kurang satu
	local p = join(a, egg.Price - 1)
	local ok, reason, petId = a.pets:hatch(p, EGG)
	eq("koin kurang satu", reason, "NotEnoughCoins")
	eq("koin kurang ditolak", ok, false)
	eq("hasil undian tidak bocor saat ditolak", petId, nil)
	eq("koin kurang tidak dipotong", a.data:get(p).Coins, egg.Price - 1)
	eq("koin kurang tidak dapat pet", owned(a, p), "")
	a.data:addCoins(p, 1)
	eq("koin pas", give(a, p, "Sprout"), "Ok")
	eq("koin pas habis", a.data:get(p).Coins, 0)
	eq("dapat pet undian", owned(a, p), "Sprout")
	eq("menetas tidak langsung memasang", a.data:get(p).EquippedPet, nil)

	-- Client menyelipkan harga atau pet yang diinginkan: argumen lebihan tidak pernah dibaca
	p = join(a, egg.Price - 1)
	eq("harga palsu", select(2, a.pets:hatch(p, EGG, 0, "BellOwl")), "NotEnoughCoins")
	a.data:addCoins(p, 1)
	a.pick = pickFor.PebbleCrab
	eq("pet pilihan sendiri", select(3, a.pets:hatch(p, EGG, 0, "BellOwl")), "PebbleCrab")

	-- Id telur palsu dan tipe yang salah. Pemain baru per kasus supaya tidak kena rate limit.
	local before = a.changes
	for name, bad in { teks = "GoldenEgg", kosong = "", huruf = "meadowegg", pet = "BellOwl", metatabel = "__index" } do
		p = join(a, 100)
		eq("telur tidak dikenal " .. name, select(2, a.pets:hatch(p, bad)), "UnknownEgg")
	end
	for name, bad in
		{ angka = 5, nan = 0 / 0, benar = true, tabel = { EGG }, instance = workspace } :: { [string]: any }
	do
		p = join(a, 100)
		eq("telur tipe salah " .. name, select(2, a.pets:hatch(p, bad)), "BadType")
		eq("pasang tipe salah " .. name, select(2, a.pets:equip(p, bad)), "BadType")
	end
	p = join(a, 100)
	eq("telur nil", select(2, a.pets:hatch(p, nil)), "BadType")
	eq("tidak ada data yang berubah", a.changes - before, 11 * 2) -- hanya load dan addCoins tiap pemain

	-- Spam: hanya Burst pertama yang diproses, dan tiap telur dibayar
	p = join(a, 1000)
	local count = {}
	a.pick = pickFor.PebbleCrab
	for _ = 1, 200 do
		local _, result = a.pets:hatch(p, EGG)
		count[result] = (count[result] or 0) + 1
	end
	local burst = Config.PetRequests.Burst
	eq("spam pet pertama", count.Ok, 1)
	eq("spam duplikat", count.Duplicate, burst - 1)
	eq("spam dibuang", count.RateLimited, 200 - burst)
	eq("spam tetap bayar", a.data:get(p).Coins, 1000 - egg.Price - (burst - 1) * (egg.Price - egg.DuplicateRefund))
	eq("spam pasang ikut dibatasi", select(2, a.pets:equip(p, "PebbleCrab")), "RateLimited")
	a.pets:removePlayer(p)
	eq("jatah dibersihkan saat keluar", select(2, a.pets:equip(p, "PebbleCrab")), "Ok")

	-- Duplikat: uang kembali, dan harga penuh tetap harus ada di dompet
	p = join(a, egg.Price * 2 - 1)
	give(a, p, "Sprout")
	eq("duplikat tetap butuh harga penuh", give(a, p, "Sprout"), "NotEnoughCoins")
	a.data:addCoins(p, 1)
	eq("duplikat", give(a, p, "Sprout"), "Duplicate")
	eq("duplikat kembali sebagian", a.data:get(p).Coins, egg.DuplicateRefund)
	eq("duplikat tetap satu", owned(a, p), "Sprout")

	-- Semua pet sudah dimiliki: telur ditolak, koin tidak hilang
	p = join(a, 1000)
	for id in egg.Odds do
		give(a, p, id)
	end
	eq("koleksi lengkap", owned(a, p), "BellOwl,LanternMoth,PebbleCrab,Sprout")
	local coins = a.data:get(p).Coins
	eq("koleksi lengkap ditolak", give(a, p, "Sprout"), "AllPetsOwned")
	eq("koleksi lengkap koin tetap", a.data:get(p).Coins, coins)

	-- Pasang dan lepas
	p = join(a, 100)
	eq("pasang yang tidak dimiliki", select(2, a.pets:equip(p, "BellOwl")), "NotOwned")
	eq("pasang id karangan", select(2, a.pets:equip(p, "DragonGod")), "NotOwned")
	eq("tetap tanpa pet", a.data:get(p).EquippedPet, nil)
	give(a, p, "PebbleCrab")
	give(a, p, "LanternMoth")
	eq("pasang", select(2, a.pets:equip(p, "PebbleCrab")), "Ok")
	eq("ganti", select(2, a.pets:equip(p, "LanternMoth")), "Ok")
	eq("hanya satu terpasang", a.data:get(p).EquippedPet, "LanternMoth")
	eq("gagal tidak melepas yang lama", select(2, a.pets:equip(p, "BellOwl")), "NotOwned")
	eq("masih terpasang", a.data:get(p).EquippedPet, "LanternMoth")
	eq("lepas", select(2, a.pets:equip(p, nil)), "Ok")
	eq("sudah lepas", a.data:get(p).EquippedPet, nil)

	-- Bonus koin lewat CoinPickup yang sama dengan game, termasuk digabung gamepass
	local monetization = Monetization.new(a.data, { doubleCoinsPass = 77 })
	local function pickup(player): number
		local start = a.data:get(player).Coins
		CoinPickup.new(a.data, function(who)
			return monetization:coinMultiplier(who) * a.pets:coinMultiplier(who)
		end):collect(player)
		return a.data:get(player).Coins - start
	end
	p = join(a, 1000)
	eq("koin tanpa pet", pickup(p), Config.Coin.Reward)
	for id, pet in Config.Pets do
		give(a, p, id)
		eq("belum dipasang belum ada bonus " .. id, pickup(p), Config.Coin.Reward)
		a.pets:equip(p, id)
		eq("bonus " .. id, pickup(p), Config.Coin.Reward * pet.CoinMultiplier)
		eq("bonus bilangan bulat " .. id, pet.CoinMultiplier % 1, 0)
		a.pets:equip(p, nil)
	end
	eq("lepas pet bonus hilang", pickup(p), Config.Coin.Reward)
	a.pets:removePlayer(p)
	a.pets:equip(p, "BellOwl")
	monetization:onPassPurchased(p, 77, true)
	eq("bonus digabung gamepass", pickup(p), Config.Coin.Reward * Config.Pets.BellOwl.CoinMultiplier * 2)
	coins = a.data:get(p).Coins
	a.data:addCoins(p, Config.Round.WinnerReward)
	eq("hadiah tetap tidak ikut pengali", a.data:get(p).Coins - coins, Config.Round.WinnerReward)
	eq("bonus pemain yang sudah keluar", a.pets:coinMultiplier({ UserId = 0 }), 1)

	-- Dua pembelian hampir bersamaan dengan koin untuk satu telur, saat save sedang berjalan
	p = join(a, egg.Price)
	store.onUpdate = function()
		task.wait()
	end
	local results = {}
	a.pick = pickFor.Sprout
	task.spawn(a.data.save, a.data, p)
	for _ = 1, 2 do
		task.spawn(function()
			table.insert(results, (select(2, a.pets:hatch(p, EGG))))
		end)
	end
	task.wait(0.1)
	store.onUpdate = nil
	eq("bersamaan", table.concat(results, ","), "Ok,NotEnoughCoins")
	eq("bersamaan koin tidak minus", a.data:get(p).Coins, 0)

	-- Simpan, keluar, lalu dimuat server lain
	p = join(a, 100)
	give(a, p, "PebbleCrab")
	give(a, p, "BellOwl")
	a.pets:equip(p, "BellOwl")
	a.data:unload(p)
	eq("telur sesudah keluar", give(a, p, "Sprout"), "NotLoaded")
	eq("pasang sesudah keluar", select(2, a.pets:equip(p, "BellOwl")), "NotLoaded")
	local record = store:peek("Player_" .. p.UserId)
	eq("schema tersimpan", record.schema, 3)
	eq("pet tersimpan", record.data.Pets.BellOwl, true)
	local b = newServer("B", store)
	local again: any = { UserId = p.UserId }
	b.data:load(again)
	eq("masuk lagi status", b.status[again], "Ok")
	eq("masuk lagi pet", owned(b, again), "BellOwl,PebbleCrab")
	eq("masuk lagi terpasang", b.data:get(again).EquippedPet, "BellOwl")
	eq("masuk lagi koin", b.data:get(again).Coins, 100 - egg.Price * 2)
	eq("masuk lagi bonus", b.pets:coinMultiplier(again), Config.Pets.BellOwl.CoinMultiplier)

	-- Gagal simpan: koin dan pet ada di satu rekaman, jadi keduanya mundur bersama
	p = join(a, 20)
	a.data:save(p)
	give(a, p, "LanternMoth")
	store:failNext(99, "gangguan")
	a.data:unload(p)
	store._failures = {}
	clock += 301 -- lock lama kedaluwarsa karena pelepasannya ikut gagal
	again = { UserId = p.UserId }
	b.data:load(again)
	eq("simpan gagal, koin utuh", b.data:get(again).Coins, 20)
	eq("simpan gagal, pet tidak ada", owned(b, again), "")

	-- Data lama (sebelum ada pet) dan data yang bentuknya rusak
	local function loadRecord(schema: number, data: any): any
		nextId += 1
		local player: any = { UserId = nextId }
		store:update("Player_" .. nextId, function()
			return { schema = schema, data = data }
		end)
		a.data:load(player)
		return player
	end
	p = loadRecord(2, { Coins = 42, Inventory = { SpeedBoots = true }, Receipts = { r1 = true } })
	eq("data v2 status", a.status[p], "Ok")
	eq("data v2 koin", a.data:get(p).Coins, 42)
	eq("data v2 item", a.data:get(p).Inventory.SpeedBoots, true)
	eq("data v2 receipt", a.data:get(p).Receipts.r1, true)
	eq("data v2 tanpa pet", owned(a, p), "")
	eq("data v2 bisa beli telur", give(a, p, "Sprout"), "Ok")
	a.data:save(p)
	record = store:peek("Player_" .. p.UserId)
	eq("data v2 naik schema", record.schema, 3)
	eq("data v2 item tidak hilang", record.data.Inventory.SpeedBoots, true)
	p = loadRecord(1, { Coins = 7, Inventory = {} })
	eq("data v1 koin", a.data:get(p).Coins, 7)
	p = loadRecord(3, { Coins = 1, Pets = { Sprout = true }, EquippedPet = "BellOwl" })
	eq("terpasang tapi tidak dimiliki dilepas", a.data:get(p).EquippedPet, nil)
	p = loadRecord(3, { Coins = 1, Pets = { Sprout = "ya", [1] = true }, EquippedPet = 5 })
	eq("bentuk pet rusak dibuang", owned(a, p), "")
	eq("bentuk terpasang rusak dibuang", a.data:get(p).EquippedPet, nil)
	p = loadRecord(3, { Coins = 1, Pets = { PetLama = true }, EquippedPet = "PetLama" })
	eq("pet yang dihapus dari Config disimpan", owned(a, p), "PetLama")
	eq("pet yang dihapus dari Config tanpa bonus", a.pets:coinMultiplier(p), 1)
	p = loadRecord(4, { Coins = 9 })
	eq("schema lebih baru tidak ditimpa", a.status[p], "Error")

	-- Cermin untuk client
	local holder = Instance.new("Folder") :: any
	StatsMirror.sync(holder, { Coins = 3, Inventory = {}, Pets = { Sprout = true }, EquippedPet = "Sprout" })
	eq("cermin pet", holder.Pets:FindFirstChild("Sprout") ~= nil, true)
	eq("cermin terpasang", holder:GetAttribute("EquippedPet"), "Sprout")
	StatsMirror.sync(holder, { Coins = 3, Inventory = {}, Pets = { Sprout = true } })
	eq("cermin lepas", holder:GetAttribute("EquippedPet"), nil)
	eq("cermin tidak dobel", #holder.Pets:GetChildren(), 1)
	holder:Destroy()

	local summary = `{passed} lulus, {#failed} gagal`
	if #failed > 0 then
		summary ..= "\n" .. table.concat(failed, "\n")
	end
	print("[tes pet] " .. summary)
	return summary
end
