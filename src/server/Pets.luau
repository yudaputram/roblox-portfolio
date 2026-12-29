-- Telur dan pet: memvalidasi permintaan client dan mengundi hasilnya. Harga, peluang, dan pengali
-- dari Config; koin dan kepemilikan hanya berubah di PlayerData.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RateLimit = require(script.Parent.RateLimit)

-- Hanya hasil yang wajar dialami pemain jujur yang dibalas ke client.
local REPLY_REASONS = { Ok = true, Duplicate = true, NotEnoughCoins = true, AllPetsOwned = true }

local Pets = {}
Pets.__index = Pets

-- nextInteger(max) mengembalikan bilangan 1 sampai max; disuntik supaya undian bisa dites.
function Pets.new(playerData, nextInteger: ((max: number) -> number)?)
	local self = setmetatable({}, Pets)
	local random = Random.new()
	self._playerData = playerData
	self._nextInteger = nextInteger or function(max: number): number
		return random:NextInteger(1, max)
	end
	self._limit = RateLimit.new(Config.PetRequests.Burst, Config.PetRequests.PerSecond)
	return self
end

function Pets:_roll(odds: { [string]: number }): string
	local total = 0
	for _, chance in odds do
		total += chance
	end
	local pick = self._nextInteger(total)
	for petId, chance in odds do
		pick -= chance
		if pick <= 0 then
			return petId
		end
	end
	error("undian di luar rentang")
end

-- Mengembalikan (berhasil, alasan, petId). Tidak yield dari pengecekan sampai koin dipotong.
function Pets:hatch(player: Player, eggId: unknown): (boolean, string, string?)
	if not self._limit:allow(player, os.clock()) then
		return false, "RateLimited"
	end
	if type(eggId) ~= "string" then
		return false, "BadType"
	end
	local egg = Config.Eggs[eggId]
	if not egg then
		return false, "UnknownEgg"
	end
	local data = self._playerData:get(player)
	if not data then
		return false, "NotLoaded"
	end
	local complete = true
	for petId in egg.Odds do
		complete = complete and data.Pets[petId] == true
	end
	if complete then
		return false, "AllPetsOwned" -- telur ini tinggal membuang koin pemain
	end
	local petId = self:_roll(egg.Odds)
	local ok, reason = self._playerData:buyPet(player, petId, egg.Price, egg.DuplicateRefund)
	return ok, reason, if ok then petId else nil
end

-- petId nil = lepas pet.
function Pets:equip(player: Player, petId: unknown): (boolean, string)
	if not self._limit:allow(player, os.clock()) then
		return false, "RateLimited"
	end
	if petId ~= nil and type(petId) ~= "string" then
		return false, "BadType"
	end
	return self._playerData:equipPet(player, petId :: string?)
end

-- Dibaca saat koin diambil. Pet yang sudah dihapus dari Config tidak memberi bonus.
function Pets:coinMultiplier(player: Player): number
	local data = self._playerData:get(player)
	local pet = data and data.EquippedPet and Config.Pets[data.EquippedPet]
	return if pet then pet.CoinMultiplier else 1
end

function Pets:connect(hatchEgg: RemoteEvent, hatchResult: RemoteEvent, equipPet: RemoteEvent)
	hatchEgg.OnServerEvent:Connect(function(player: Player, eggId: unknown)
		local _, reason, petId = self:hatch(player, eggId)
		if REPLY_REASONS[reason] then
			hatchResult:FireClient(player, reason, petId)
		end
	end)
	equipPet.OnServerEvent:Connect(function(player: Player, petId: unknown)
		self:equip(player, petId)
	end)
end

function Pets:removePlayer(player: Player)
	self._limit:removePlayer(player)
end

return Pets
