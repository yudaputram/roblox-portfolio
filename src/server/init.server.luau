-- SERVER: sumber kebenaran. Script ini hanya merakit: membuat remote dan
-- menyambungkan modul-modul di folder ini. Logikanya ada di modul.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Arena = require(script.Arena)
local Boss = require(script.Boss)
local CoinPickup = require(script.CoinPickup)
local Combat = require(script.Combat)
local Dummies = require(script.Dummies)
local Equipment = require(script.Equipment)
local Monetization = require(script.Monetization)
local PetDisplay = require(script.PetDisplay)
local Pets = require(script.Pets)
local PlayerData = require(script.PlayerData)
local Rounds = require(script.Rounds)
local Shop = require(script.Shop)
local ShopDisplay = require(script.ShopDisplay)
local StatsMirror = require(script.StatsMirror)
local Store = require(script.Store)
local Visuals = require(script.Visuals)

-- Client hanya boleh meminta lewat remote ini; keputusannya tetap di server.
local function makeRemote(parent: Instance, name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = parent
	return remote
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local buyItem = makeRemote(remotes, "BuyItem") -- client -> server: (itemId: string)
local buyResult = makeRemote(remotes, "BuyResult") -- server -> satu client: (itemId, "Ok" | "NotEnoughCoins" | "AlreadyOwned")
local hatchEgg = makeRemote(remotes, "HatchEgg") -- client -> server: (eggId: string)
local hatchResult = makeRemote(remotes, "HatchResult") -- server -> satu client: ("Ok" | "Duplicate" | "NotEnoughCoins" | "AllPetsOwned", petId?)
local equipPet = makeRemote(remotes, "EquipPet") -- client -> server: (petId: string?), nil = lepas; hasilnya lewat atribut EquippedPet
local attack = makeRemote(remotes, "Attack") -- client -> server: (target: Model?), tanpa balasan
local block = makeRemote(remotes, "Block") -- client -> server: (held: boolean), tanpa balasan
local execute = makeRemote(remotes, "Execute") -- client -> server: tanpa argumen, tanpa balasan
local skipCutscene = makeRemote(remotes, "SkipCutscene") -- client -> server: tanpa argumen, tanpa balasan
-- server -> semua client: hanya tampilan, jadi boleh hilang di jaringan. Bentuknya di CombatFx.luau.
local combatFx = Instance.new("UnreliableRemoteEvent")
combatFx.Name = "CombatFx"
combatFx.Parent = remotes
remotes.Parent = ReplicatedStorage

local playerData = PlayerData.new({
	store = Store.datastore("PlayerData"),
	onChanged = function(player: Player, data)
		StatsMirror.sync(player, data)
		Equipment.apply(player, data.Inventory)
	end,
	-- Dibaca client (UI Hari 5) untuk memberi tahu kalau progres tidak disimpan.
	onStatus = function(player: Player, status: string)
		player:SetAttribute("DataStatus", status)
	end,
})
local monetization = Monetization.new(playerData)
-- Dipasang sebelum apa pun yang bisa yield. Tanpa callback, Roblox menganggap receipt
-- sudah diproses, dan pembelian itu tidak bisa diberikan lagi.
MarketplaceService.ProcessReceipt = function(info)
	return monetization:processReceipt(info)
end
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	monetization:onPassPurchased(player, passId, wasPurchased)
end)

-- Atribut: Phase, EndsAt, Winners, WinningScore. Diisi Rounds.new sebelum folder terlihat client.
local roundState = Instance.new("Folder")
roundState.Name = "RoundState"
local rounds = Rounds.new(playerData, roundState)
roundState.Parent = ReplicatedStorage

local shop = Shop.new(playerData)
local equipment = Equipment.new(playerData)
local pets = Pets.new(playerData)
-- Satu-satunya tempat pengali koin dipasang. Hadiah ronde, kill, dan boss tidak lewat sini.
local coinPickup = CoinPickup.new(playerData, function(player: Player)
	return monetization:coinMultiplier(player) * pets:coinMultiplier(player)
end, function(player: Player)
	rounds:onCollected(player)
end)

Visuals.load() -- sebelum pedang, boneka, dan item toko pertama dibuat
Arena.build()
ShopDisplay.build()
PetDisplay.build()

local combat = Combat.new(playerData, function(...)
	combatFx:FireAllClients(...)
end)

local bossModel = Boss.makeModel()
bossModel.Parent = Workspace
local boss = Boss.new(combat, playerData, bossModel)

shop:connect(buyItem, buyResult)
pets:connect(hatchEgg, hatchResult, equipPet)
coinPickup:start()
rounds:start()
combat:start(attack, block)
Dummies.start(combat)
boss:start(execute, skipCutscene)
playerData:startAutosave()
game:BindToClose(function()
	playerData:closeAll()
end)

local function onPlayerAdded(player: Player)
	task.spawn(monetization.checkPass, monetization, player)
	combat:addPlayer(player)
	equipment:addPlayer(player)
	playerData:load(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do -- pemain yang sudah masuk sebelum script ini jalan
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	-- Tiap modul yang menyimpan data per pemain wajib dibersihkan di sini.
	-- unload terakhir karena menunggu save ke DataStore (yield).
	shop:removePlayer(player)
	pets:removePlayer(player)
	coinPickup:removePlayer(player)
	monetization:removePlayer(player)
	rounds:removePlayer(player)
	combat:removePlayer(player)
	boss:removePlayer(player, os.clock())
	equipment:removePlayer(player)
	playerData:unload(player)
end)
