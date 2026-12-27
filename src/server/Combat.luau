-- Pedang: server memutuskan setiap serangan, langkah combo, dan tangkisan. Client hanya
-- mengusulkan target (remote Attack) dan niat menangkis (remote Block).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local RateLimit = require(script.Parent.RateLimit)
local Visuals = require(script.Parent.Visuals)

local SWORD = "Pedang"
local DUMMY_TAG = "CombatDummy"
-- Ditulis server di karakter, dibaca client untuk pose. Atribut yang diubah client tidak
-- tersalin ke server, jadi aman dibaca lagi di sini.
local BLOCKING = "Blocking"
local KNOCKBACK = "Knockback"
local FLAT = Vector3.new(1, 0, 1)

export type Hit = { Damage: number, Knockback: number, Lift: number, Unblockable: boolean?, Stance: number? }
-- Bentuk payload ada di src/client/CombatFx.luau.
export type Fx = (kind: string, model: Model, ...any) -> ()

local Combat = {}
Combat.__index = Combat
Combat.SWORD = SWORD
Combat.DUMMY_TAG = DUMMY_TAG

-- Tanpa efek samping: tes bisa membuat instance baru tanpa pedang kedua atau boneka kedua.
function Combat.new(playerData, fx: Fx)
	local self = setmetatable({}, Combat)
	self._playerData = playerData
	self.fx = fx
	self._lastSwing = {} :: { [Player]: number }
	self._landed = {} :: { [Player]: number } -- pukulan combo yang sudah kena berturut-turut
	self._characterAdded = {} :: { [Player]: RBXScriptConnection }
	-- Kunci lemah: karakter yang sudah hancur tidak tertahan di sini.
	self._locked = setmetatable({}, { __mode = "k" }) :: { [Model]: boolean }
	self._guards = {} :: { [Model]: (hit: Hit, now: number) -> () }
	self._requests = RateLimit.new(Config.Combat.RequestBurst, Config.Combat.RequestsPerSecond)
	self._blockRequests = RateLimit.new(Config.Combat.RequestBurst, Config.Combat.RequestsPerSecond)
	return self
end

local function heldSword(character: Model): Tool?
	local sword = character:FindFirstChild(SWORD)
	return if sword and sword:IsA("Tool") then sword else nil -- nil: masih di Backpack
end

function Combat.isArmed(character: Model): boolean
	return heldSword(character) ~= nil
end

-- Terkunci = tidak bisa menyerang, menangkis, atau dilukai. Dipasang per karakter, jadi respawn
-- selalu mulai bebas.
function Combat:setLocked(character: Model, locked: boolean)
	self._locked[character] = locked or nil
	if locked then
		character:SetAttribute(BLOCKING, nil)
	end
end

-- Untuk boss: pukulan tidak mendorongnya dan nyawanya berhenti di 1. onHit dipanggil sesudah
-- nyawanya berkurang.
function Combat:setGuard(model: Model, onHit: (hit: Hit, now: number) -> ())
	self._guards[model] = onHit
end

-- Fisika karakter pemain milik client-nya, jadi impulse dari server tidak berpengaruh. Constraint
-- buatan server tersalin ke pemilik fisika dan disimulasikan di sana.
local function knockBack(attackerRoot: BasePart, targetRoot: BasePart, hit: Hit)
	local previous = targetRoot:FindFirstChild(KNOCKBACK)
	if previous then
		previous:Destroy()
	end
	local away = (targetRoot.Position - attackerRoot.Position) * FLAT
	if away.Magnitude < 0.01 then
		away = attackerRoot.CFrame.LookVector * FLAT -- berdiri di titik yang sama
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = KNOCKBACK
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.ForceLimitsEnabled = false
	push.VectorVelocity = away.Unit * hit.Knockback + Vector3.yAxis * hit.Lift
	push.Parent = attachment
	attachment.Parent = targetRoot
	task.delay(Config.Combat.KnockbackSeconds, attachment.Destroy, attachment)
end

-- Hanya pemain yang bisa menangkis. Arah dan pedang dibaca saat pukulan tiba, bukan saat tombol
-- ditekan.
function Combat:_blocks(target: Model, targetRoot: BasePart, attackerRoot: BasePart, now: number): boolean
	local player = Players:GetPlayerFromCharacter(target)
	if not (player and target:GetAttribute(BLOCKING) and heldSword(target)) then
		return false
	end
	local last = self._lastSwing[player]
	if last and now - last < Config.Combat.BlockDelay then
		return false
	end
	local toAttacker = (attackerRoot.Position - targetRoot.Position) * FLAT
	local facing = targetRoot.CFrame.LookVector * FLAT
	return math.deg(facing:Angle(toAttacker)) <= Config.Combat.BlockAngle / 2
end

-- Satu-satunya tempat nyawa berkurang, dipakai pemain dan boneka penyerang. Pemanggil sudah
-- memastikan target hidup dan dalam jangkauan.
function Combat:strike(attackerRoot: BasePart, target: Model, hit: Hit, now: number): (boolean, string)
	local humanoid = target:FindFirstChildOfClass("Humanoid") :: Humanoid
	local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart
	if self._locked[target] then
		return false, "Locked"
	end
	if not hit.Unblockable and self:_blocks(target, targetRoot, attackerRoot, now) then
		self.fx("Blocked", target)
		return false, "Blocked"
	end
	local before = humanoid.Health
	local onHit = self._guards[target]
	if onHit then
		humanoid:TakeDamage(math.min(hit.Damage, before - 1))
	else
		humanoid:TakeDamage(hit.Damage)
		knockBack(attackerRoot, targetRoot, hit)
	end
	-- Selisih nyata: pelindung spawn (ForceField) membuat TakeDamage tidak mengurangi apa pun.
	self.fx("Hit", target, before - humanoid.Health, hit.Lift > 0)
	if onHit then
		onHit(hit, now)
	end
	return true, if humanoid.Health > 0 then "Hit" else "Kill"
end

-- held bertipe unknown. Hanya true persis yang memulai tangkisan; selain itu dianggap lepas.
function Combat:setBlock(player: Player, held: unknown): (boolean, string)
	local character = player.Character
	if held ~= true or not character then
		if character then
			character:SetAttribute(BLOCKING, nil)
		end
		return false, "Released"
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (humanoid and humanoid.Health > 0) then
		return false, "Dead"
	end
	if self._locked[character] then
		return false, "Locked"
	end
	if not heldSword(character) then
		return false, "NotEquipped"
	end
	character:SetAttribute(BLOCKING, true)
	return true, "Blocking"
end

-- target bertipe unknown: client exploit bisa mengirim apa saja. Cek dari yang paling murah.
-- Mengembalikan (kena, alasan) supaya bisa dites langsung tanpa remote; now disuntik oleh tes.
function Combat:attack(player: Player, target: unknown, now: number): (boolean, string)
	-- Request yang ditolak cooldown tidak memperbarui waktu, jadi spam tidak memperpanjang jeda.
	local last = self._lastSwing[player]
	if last and now - last < Config.Combat.Cooldown then
		return false, "Cooldown"
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart") and humanoid.Health > 0) then
		return false, "Dead"
	end
	if self._locked[character] then
		return false, "Locked"
	end
	if not heldSword(character) then
		return false, "NotEquipped"
	end
	if character:GetAttribute(BLOCKING) then
		return false, "Blocking"
	end
	-- Langkah combo dihitung dari pukulan yang benar-benar kena. Meleset atau ditangkis
	-- mengembalikan combo ke langkah 1, jadi pukulan ketiga tidak bisa disiapkan ke udara.
	local combo = Config.Combat.Combo
	local step = 1
	if last and now - last <= Config.Combat.ComboWindow then
		step = (self._landed[player] or 0) + 1
	end
	-- Mulai di sini ayunan sah: meleset atau ditolak tetap memakai jatah cooldown.
	self._lastSwing[player] = now
	self._landed[player] = 0
	self.fx("Swing", character, step)

	if target == nil then
		return false, "NoTarget"
	end
	if typeof(target) ~= "Instance" or not target:IsA("Model") or not target:IsDescendantOf(Workspace) then
		return false, "BadTarget"
	end
	-- Hanya karakter pemain yang sedang aktif atau boneka yang ditandai server.
	if not (Players:GetPlayerFromCharacter(target) or target:HasTag(DUMMY_TAG)) then
		return false, "BadTarget"
	end
	if target == character then
		return false, "Self"
	end
	local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
	local targetRoot = target:FindFirstChild("HumanoidRootPart")
	if not (targetHumanoid and targetRoot and targetRoot:IsA("BasePart")) then
		return false, "BadTarget"
	end
	if targetHumanoid.Health <= 0 then
		return false, "TargetDead"
	end
	-- Jarak dari posisi yang dilihat server, bukan dari angka kiriman client.
	if (targetRoot.Position - root.Position).Magnitude > Config.Combat.Range then
		return false, "TooFar"
	end

	local landed, result = self:strike(root, target, combo[step], now)
	if landed then
		self._landed[player] = step % #combo
	end
	-- Target hidup sebelum pukulan ini dan tidak ada yield sejak dicek, jadi hanya pukulan
	-- ini yang membunuhnya: hadiah dibayar tepat sekali per kill.
	if result == "Kill" then
		self._playerData:addCoins(player, Config.Combat.KillReward)
	end
	return landed, result
end

local function makeSword(): Tool
	local tool = Instance.new("Tool")
	tool.Name = SWORD
	tool.CanBeDropped = false
	tool.ToolTip = "Klik: serang. Tahan F: tangkis"
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.3, 1)
	handle.CanCollide = false
	handle.Massless = true
	Visuals.attachSword(handle)
	handle.Parent = tool
	return tool
end

-- Backpack diganti baru setiap spawn, jadi pedang diberikan ulang per karakter.
function Combat:giveSword(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	-- Jalur CharacterAdded dan karakter yang sudah ada bisa jalan dua-duanya.
	local character = player.Character
	if backpack:FindFirstChild(SWORD) or (character and character:FindFirstChild(SWORD)) then
		return
	end
	local sword = makeSword()
	sword.Unequipped:Connect(function()
		self:setBlock(player, false)
	end)
	sword.Parent = backpack
end

function Combat:addPlayer(player: Player)
	self._characterAdded[player] = player.CharacterAdded:Connect(function()
		self:giveSword(player)
	end)
	if player.Character then
		self:giveSword(player)
	end
end

function Combat:removePlayer(player: Player)
	self._lastSwing[player] = nil
	self._landed[player] = nil
	self._requests:removePlayer(player)
	self._blockRequests:removePlayer(player)
	local connection = self._characterAdded[player]
	if connection then
		connection:Disconnect()
		self._characterAdded[player] = nil
	end
end

-- Pintu remote: banjir request dibuang sebelum validasi apa pun. Cooldown di attack tetap
-- aturan ayunannya; batas ini hanya melindungi server dari request yang tidak perlu.
function Combat:request(player: Player, target: unknown, now: number): (boolean, string)
	if not self._requests:allow(player, now) then
		return false, "RateLimited"
	end
	return self:attack(player, target, now)
end

-- Melepas tangkisan tidak pernah dibatasi: kalau request lepas dibuang, pemain terkunci dalam
-- posisi menangkis. Yang dibatasi hanya memulai.
function Combat:requestBlock(player: Player, held: unknown, now: number): (boolean, string)
	if held == true and not self._blockRequests:allow(player, now) then
		return false, "RateLimited"
	end
	return self:setBlock(player, held)
end

function Combat:start(attack: RemoteEvent, block: RemoteEvent)
	attack.OnServerEvent:Connect(function(player: Player, target: unknown)
		self:request(player, target, os.clock())
	end)
	block.OnServerEvent:Connect(function(player: Player, held: unknown)
		self:requestBlock(player, held, os.clock())
	end)
end

return Combat
