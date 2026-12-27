-- Tes toko, penyimpanan, dan pemasangan item. Semua sesi di sini memakai Store.memory() dan pemain
-- tiruan: DataStore asli tidak disentuh. Cara jalan: `rojo build tests.project.json -o tes.rbxl`,
-- buka, tekan Play, lalu di command bar sisi server: require(game.ServerStorage.Tests.shop)()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- modules: folder berisi modul server. Bawaan = modul game yang sedang jalan.
return function(modules: any?): string
	modules = modules or (ServerScriptService:FindFirstChild("PlayerData", true) :: any).Parent
	local Config = require(ReplicatedStorage.Shared.Config)
	local Equipment = require(modules.Equipment) :: any
	local PlayerData = require(modules.PlayerData) :: any
	local Shop = require(modules.Shop) :: any
	local Store = require(modules.Store) :: any
	local items = Config.Items
	local passed, failed = 0, {}

	local function eq(name: string, got: any, want: any)
		if got == want then
			passed += 1
		else
			table.insert(failed, `{name}: {got}, seharusnya {want}`)
		end
	end

	local clock = 1000
	-- Satu "server": sessionId sendiri, store bisa dibagi dengan server lain.
	local function newServer(id: string, store: any)
		local server = { changes = 0, status = {} }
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
		server.shop = Shop.new(server.data)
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
		for id in server.data:get(player).Inventory do
			table.insert(ids, id)
		end
		table.sort(ids)
		return table.concat(ids, ",")
	end

	local store = Store.memory()
	local a = newServer("A", store)

	-- Koin kurang, termasuk kurang satu
	local p = join(a, items.GoldCrown.Price - 1)
	eq("koin kurang satu", select(2, a.shop:buy(p, "GoldCrown")), "NotEnoughCoins")
	eq("koin kurang tidak dipotong", a.data:get(p).Coins, items.GoldCrown.Price - 1)
	eq("koin kurang tidak dapat item", owned(a, p), "")
	a.data:addCoins(p, 1)
	eq("koin pas", select(2, a.shop:buy(p, "GoldCrown")), "Ok")
	eq("koin pas habis", a.data:get(p).Coins, 0)

	-- Harga palsu: argumen kedua dari client tidak pernah sampai ke transaksi
	p = join(a, 10)
	eq("harga palsu 0", select(2, a.shop:buy(p, "GoldCrown", 0)), "NotEnoughCoins")
	eq("harga palsu negatif", select(2, a.shop:buy(p, "GoldCrown", -1000)), "NotEnoughCoins")
	eq("harga palsu koin tetap", a.data:get(p).Coins, 10)
	eq("harga palsu pada item yang terbeli", select(2, a.shop:buy(p, "SpeedBoots", 0)), "Ok")
	eq("tetap bayar harga server", a.data:get(p).Coins, 10 - items.SpeedBoots.Price)

	-- Item sudah dimiliki
	p = join(a, 100)
	a.shop:buy(p, "SpeedBoots")
	eq("sudah dimiliki", select(2, a.shop:buy(p, "SpeedBoots")), "AlreadyOwned")
	eq("sudah dimiliki tidak bayar lagi", a.data:get(p).Coins, 100 - items.SpeedBoots.Price)

	-- Item tidak dikenal dan tipe yang salah. Pemain baru per kasus supaya tidak kena rate limit.
	local before = a.changes
	for name, bad in { teks = "Nope", kosong = "", huruf = "speedboots", metatabel = "__index" } :: { [string]: any } do
		p = join(a, 100)
		eq("tidak dikenal " .. name, select(2, a.shop:buy(p, bad)), "UnknownItem")
	end
	for name, bad in
		{ angka = 5, nan = 0 / 0, benar = true, tabel = { "SpeedBoots" }, instance = workspace } :: { [string]: any }
	do
		p = join(a, 100)
		eq("tipe salah " .. name, select(2, a.shop:buy(p, bad)), "BadType")
	end
	p = join(a, 100)
	eq("nil", select(2, a.shop:buy(p, nil)), "BadType")
	eq("tidak ada data yang berubah", a.changes - before, 10 * 2) -- hanya load dan addCoins tiap pemain

	-- Spam: hanya BurstLimit pertama yang diproses, dan tetap bayar sekali
	p = join(a, 1000)
	local count = {}
	for _ = 1, 200 do
		local _, reason = a.shop:buy(p, "SpeedBoots")
		count[reason] = (count[reason] or 0) + 1
	end
	eq("spam satu pembelian", count.Ok, 1)
	eq("spam diproses", count.AlreadyOwned, Config.Shop.BurstLimit - 1)
	eq("spam dibuang", count.RateLimited, 200 - Config.Shop.BurstLimit)
	eq("spam bayar sekali", a.data:get(p).Coins, 1000 - items.SpeedBoots.Price)

	-- Dua pembelian hampir bersamaan, dengan save yang sedang berjalan di antaranya
	p = join(a, items.JumpCoil.Price)
	store.onUpdate = function()
		task.wait()
	end
	local results = {}
	task.spawn(a.data.save, a.data, p)
	for _ = 1, 2 do
		task.spawn(function()
			table.insert(results, (select(2, a.shop:buy(p, "JumpCoil"))))
		end)
	end
	task.wait(0.1)
	store.onUpdate = nil
	eq("bersamaan", table.concat(results, ","), "Ok,AlreadyOwned")
	eq("bersamaan bayar sekali", a.data:get(p).Coins, 0)

	-- Rejoin: sesi dilepas, lalu server lain memuat pemain yang sama
	p = join(a, 100)
	a.shop:buy(p, "SpeedBoots")
	a.shop:buy(p, "GoldCrown")
	a.data:unload(p)
	eq("sesi lama hilang", a.data:get(p), nil)
	eq("beli sesudah keluar", select(2, a.shop:buy(p, "JumpCoil")), "NotLoaded")
	eq("lock dilepas", store:peek("Player_" .. p.UserId).lock, nil)
	local b = newServer("B", store)
	local again = { UserId = p.UserId }
	b.data:load(again)
	eq("rejoin status", b.status[again], "Ok")
	eq("rejoin item", owned(b, again), "GoldCrown,SpeedBoots")
	eq("rejoin koin", b.data:get(again).Coins, 100 - items.SpeedBoots.Price - items.GoldCrown.Price)
	b.data:addCoins(again, 100)
	eq("rejoin tidak bisa beli lagi", select(2, b.shop:buy(again, "GoldCrown")), "AlreadyOwned")

	-- Gagal simpan: koin dan item ada di satu rekaman, jadi keduanya mundur bersama
	p = join(a, 20)
	eq("simpan awal", a.data:save(p), true)
	a.shop:buy(p, "JumpCoil")
	store:failNext(99, "gangguan")
	eq("simpan gagal dilaporkan", a.data:save(p), false)
	eq("simpan gagal, sesi tetap punya item", owned(a, p), "JumpCoil")
	a.data:unload(p)
	store._failures = {}
	clock += 301 -- lock lama kedaluwarsa karena pelepasannya ikut gagal
	again = { UserId = p.UserId }
	b.data:load(again)
	eq("simpan gagal, koin utuh", b.data:get(again).Coins, 20)
	eq("simpan gagal, item tidak ada", owned(b, again), "")
	-- Gangguan sesaat: retry berhasil
	b.shop:buy(again, "JumpCoil")
	store:failNext(2, "gangguan")
	eq("gangguan sesaat", b.data:save(again), true)
	eq("gangguan sesaat tersimpan", store:peek("Player_" .. p.UserId).data.Inventory.JumpCoil, true)

	-- Store mati total: toko tetap jalan, status jujur, tidak ada yang tertulis
	local down = Store.memory()
	down:failNext(99, "You must publish this place to the web to access DataStore.")
	local offline = newServer("C", down)
	p = join(offline, 100)
	eq("offline status", offline.status[p], "Offline")
	eq("offline bisa beli", select(2, offline.shop:buy(p, "SpeedBoots")), "Ok")
	eq("offline tidak tersimpan", down:raw("Player_" .. p.UserId), nil)

	-- Pemasangan di karakter R15 dan R6
	require(modules.Visuals).load() -- require dari command bar memakai cache sendiri, jadi mesh belum dimuat
	for _, rig in { Enum.HumanoidRigType.R15, Enum.HumanoidRigType.R6 } do
		local character = Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), rig)
		character:PivotTo(CFrame.new(300, 50, 300));
		(character :: any).HumanoidRootPart.Anchored = true
		character.Parent = workspace
		local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
		local wearer = { Character = character } :: any
		local function worn(itemId: string): { Instance }
			local found = {}
			for _, child in character:GetChildren() do
				if child.Name == Equipment.PREFIX .. itemId then
					table.insert(found, child)
				end
			end
			return found
		end
		local tag = rig.Name .. " "
		Equipment.apply(wearer, {})
		eq(tag .. "tanpa item", #worn("SpeedBoots") + #worn("JumpCoil") + #worn("GoldCrown"), 0)
		eq(tag .. "lari bawaan", humanoid.WalkSpeed, 16)
		Equipment.apply(wearer, { SpeedBoots = true, ItemLama = true })
		Equipment.apply(wearer, { SpeedBoots = true, GoldCrown = true, JumpCoil = true })
		eq(tag .. "sepatu sepasang", #worn("SpeedBoots"), 2)
		eq(tag .. "mahkota satu", #worn("GoldCrown"), 1)
		eq(tag .. "pegas satu", #worn("JumpCoil"), 1)
		eq(tag .. "lari", humanoid.WalkSpeed, items.SpeedBoots.Humanoid.WalkSpeed)
		eq(tag .. "lompat", humanoid.JumpPower, items.JumpCoil.Humanoid.JumpPower)
		task.wait(0.1)
		for itemId, item in items do
			for i, accessory in worn(itemId) do
				local handle = accessory:FindFirstChild("Handle") :: BasePart
				local spot = handle:FindFirstChildOfClass("Attachment") :: Attachment
				local body: Attachment? = nil
				for _, other in character:GetDescendants() do
					if other:IsA("Attachment") and other.Name == spot.Name and other.Parent.Parent == character then
						body = other
					end
				end
				eq(tag .. itemId .. i .. " titik", table.find(item.Attachments, spot.Name) ~= nil, true)
				eq(
					tag .. itemId .. i .. " menempel",
					body ~= nil and (body.WorldPosition - spot.WorldPosition).Magnitude < 0.05,
					true
				)
				local mesh = handle:FindFirstChildOfClass("MeshPart")
				eq(
					tag .. itemId .. i .. " mesh ikut",
					mesh ~= nil and (mesh.Position - handle.Position).Magnitude < 3,
					true
				)
			end
		end
		character:Destroy()
	end
	local ok = pcall(Equipment.apply, { Character = nil } :: any, { SpeedBoots = true })
	eq("tanpa karakter", ok, true)

	local summary = `{passed} lulus, {#failed} gagal`
	if #failed > 0 then
		summary ..= "\n" .. table.concat(failed, "\n")
	end
	print("[tes toko] " .. summary)
	return summary
end
