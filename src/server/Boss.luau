-- Boss: serangan bertanda, keseimbangan (stance), dan EXECUTE. Server memegang seluruh keadaan
-- cutscene; client hanya meminta mulai atau skip, lalu menggambar dari atribut model ini.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Combat = require(script.Parent.Combat)
local Config = require(ReplicatedStorage.Shared.Config)
local Dummies = require(script.Parent.Dummies)
local RateLimit = require(script.Parent.RateLimit)
local Visuals = require(script.Parent.Visuals)

local C = Config.Boss
local FLAT = Vector3.new(1, 0, 1)

type State = "Fight" | "Weak" | "Executing" | "Defeated"
type Execution = { player: Player, character: Model, humanoid: Humanoid, root: BasePart, struck: boolean }

local Boss = {}
Boss.__index = Boss

function Boss.makeModel(): Model
	local home = CFrame.new(C.Position)
	local model = Instance.new("Model")
	model.Name = C.Name
	local root = Dummies.makePart("HumanoidRootPart", Vector3.new(4, 4, 3), home, model)
	root.CanCollide = true
	root.Massless = false
	root.Transparency = 1

	-- Titik sendi dalam stud dari root. Nama sendi mengikuti R15.
	local function limb(
		name: string,
		asset: string,
		jointName: string,
		to: BasePart,
		pivot: Vector3,
		size: Vector3
	): Part
		local cframe = home * CFrame.new(pivot)
		local part = Dummies.makePart(name, size, cframe, model)
		Dummies.joint(jointName, to, part, cframe)
		Visuals.attach(asset, part)
		return part
	end
	local torso = limb("UpperTorso", "BossBody", "Waist", root, Vector3.new(0, -1.7, 0), Vector3.new(4, 1, 4))
	local head = limb("Head", "BossHead", "Neck", torso, Vector3.new(0, 2.7, 0), Vector3.new(1.5, 1.5, 1.5))
	for _, side in { -1, 1 } do
		local cframe = head.CFrame * CFrame.new(side * 0.42, 0.74, -0.92)
		local eye = Dummies.makePart("Eye", Vector3.new(0.42, 0.2, 0.2), cframe, model)
		eye.Material = Enum.Material.Neon
		eye.Color = Color3.fromHex("F2C14E")
		Dummies.joint("EyeJoint", head, eye, cframe)
	end
	limb("RightUpperArm", "BossHammerArm", "RightShoulder", torso, Vector3.new(2.9, 2, 0), Vector3.one)
	limb("LeftUpperArm", "BossArm", "LeftShoulder", torso, Vector3.new(-2.9, 2, 0), Vector3.one)
	limb("RightUpperLeg", "BossLeg", "RightHip", root, Vector3.new(1.2, -1.8, 0), Vector3.one)
	limb("LeftUpperLeg", "BossLeg", "LeftHip", root, Vector3.new(-1.2, -1.8, 0), Vector3.one)

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = C.Name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- bar boss ada di HUD
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = C.Position.Y - root.Size.Y / 2
	humanoid.RequiresNeck = false
	humanoid.WalkSpeed = C.WalkSpeed
	humanoid.MaxHealth = C.MaxHealth
	humanoid.Health = C.MaxHealth
	-- Model yang sama dipakai lagi sesudah kalah, jadi nyawa 0 tidak boleh membongkarnya.
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

-- model harus sudah berada di Workspace: kepemilikan fisika baru bisa diatur di sana.
function Boss.new(combat, playerData, model: Model)
	local self = setmetatable({}, Boss)
	self._combat = combat
	self._playerData = playerData
	self.model = model
	self._humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	self._root = model.PrimaryPart :: BasePart
	self._home = self._root.CFrame
	self._state = "Fight" :: State
	self._stateAt = 0
	self._stance = 0
	self._action = nil :: string?
	self._actionAt = 0
	self._aim = Vector3.zero
	self._step = 0 -- urutan dalam Config.Boss.Sequence
	self._readyAt = 0
	self._chaseSince = nil :: number?
	self._execution = nil :: Execution?
	self._executeRequests = RateLimit.new(C.RequestBurst, C.RequestsPerSecond)
	self._skipRequests = RateLimit.new(C.RequestBurst, C.RequestsPerSecond)
	combat:setGuard(model, function(hit, now)
		self:_loseStance(hit.Stance or 0, now)
	end)
	self:_fightAgain(0)
	return self
end

function Boss:_setState(state: State, now: number)
	self._state = state
	self._stateAt = now
	-- StateAt lebih dulu: client yang bangun karena State langsung membaca waktu yang benar.
	self.model:SetAttribute("StateAt", Workspace:GetServerTimeNow())
	self.model:SetAttribute("State", state)
end

function Boss:_setStance(stance: number)
	self._stance = stance
	self.model:SetAttribute("Stance", stance)
end

function Boss:_clearAction()
	self._action = nil
	self.model:SetAttribute("Action", nil)
end

function Boss:_setTargetable(targetable: boolean)
	if targetable then
		self.model:AddTag(Combat.DUMMY_TAG)
	else
		self.model:RemoveTag(Combat.DUMMY_TAG)
	end
end

function Boss:_fightAgain(now: number)
	self:_setStance(C.Stance)
	self:_setTargetable(true)
	self._chaseSince = nil
	self._readyAt = now + 1
	self._root.Anchored = false
	-- Tanpa ini pemain terdekat mengambil alih fisika boss.
	self._root:SetNetworkOwner(nil)
	self:_setState("Fight", now)
end

function Boss:_loseStance(amount: number, now: number)
	if self._state ~= "Fight" then
		return
	end
	self:_setStance(math.max(self._stance - amount, 0))
	if self._stance > 0 then
		return
	end
	self._humanoid:MoveTo(self._root.Position)
	self._root.Anchored = true
	self:_setState("Weak", now)
	-- Sesudah State: client membedakan serangan yang batal dari serangan yang kena.
	self:_clearAction()
end

local function alive(character: Model?): (Humanoid?, BasePart?)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

-- Karakter hidup di sekitar titik center, dengan jarak mendatarnya.
local function livingWithin(center: Vector3, radius: number): { { character: Model, root: BasePart, distance: number } }
	local found = {}
	for _, player in Players:GetPlayers() do
		local _, root = alive(player.Character)
		local distance = root and ((root.Position - center) * FLAT).Magnitude
		if root and distance <= radius then
			table.insert(found, { character = player.Character :: Model, root = root, distance = distance })
		end
	end
	return found
end

function Boss:_face(point: Vector3)
	local flat = (point - self._root.Position) * FLAT
	if flat.Magnitude > 0.01 then
		self._root.CFrame = CFrame.lookAlong(self._root.Position, flat)
	end
end

function Boss:_windUp(name: string, target: BasePart, now: number)
	self._humanoid:MoveTo(self._root.Position)
	self:_face(target.Position)
	self._chaseSince = nil
	self._action = name
	self._actionAt = now
	self._aim = if name == "Slam" then target.Position else self._root.Position
	self.model:SetAttribute("ActionAim", self._aim)
	self.model:SetAttribute("ActionAt", Workspace:GetServerTimeNow())
	self.model:SetAttribute("Action", name)
end

-- Yang kena ditentukan saat serangan tiba, bukan saat tanda muncul.
function Boss:_land(now: number)
	local attack = C.Attacks[self._action]
	local blocked = 0
	for _, victim in livingWithin(self._aim, attack.Radius) do
		local toVictim = (victim.root.Position - self._root.Position) * FLAT
		local facing = self._root.CFrame.LookVector * FLAT
		local inside = not attack.Angle
			or toVictim.Magnitude < 0.01
			or math.deg(facing:Angle(toVictim)) <= attack.Angle / 2
		if inside then
			local _, result = self._combat:strike(self._root, victim.character, attack, now)
			if result == "Blocked" then
				blocked += 1
			end
		end
	end
	self._readyAt = now + attack.Recover
	self:_loseStance(blocked * C.BlockedStance, now)
	self:_clearAction()
end

function Boss:_stepFight(now: number)
	if self._action then
		if now >= self._actionAt + C.Attacks[self._action].Windup then
			self:_land(now)
		end
		return
	end

	local position = self._root.Position
	local target, best = nil, math.huge
	for _, candidate in livingWithin(self._home.Position, C.ArenaRadius) do
		local distance = ((candidate.root.Position - position) * FLAT).Magnitude
		if distance < best then
			target, best = candidate.root, distance
		end
	end
	if not target then
		-- Arena kosong: pertarungan diulang dari awal.
		self._chaseSince = nil
		self._humanoid.Health = C.MaxHealth
		if self._stance < C.Stance then
			self:_setStance(C.Stance)
		end
		self._humanoid:MoveTo(self._home.Position)
		return
	end
	if now < self._readyAt then
		return
	end

	local name = C.Sequence[self._step % #C.Sequence + 1]
	if self._chaseSince and now - self._chaseSince >= C.ChaseSeconds then
		name = "Slam"
	end
	if best <= C.Attacks[name].Reach then
		self._step += 1
		self:_windUp(name, target, now)
		return
	end
	self._chaseSince = self._chaseSince or now
	local fromHome = (target.Position - self._home.Position) * FLAT
	if fromHome.Magnitude > C.Leash then
		fromHome = fromHome.Unit * C.Leash
	end
	self._humanoid:MoveTo(self._home.Position + fromHome)
end

-- Mengembalikan (diterima, alasan). now disuntik supaya bisa dites tanpa menunggu.
function Boss:execute(player: Player, now: number): (boolean, string)
	if self._state == "Executing" then
		return false, "Busy"
	end
	if self._state ~= "Weak" or now >= self._stateAt + C.WeakSeconds then
		return false, "NotWeak"
	end
	local character = player.Character
	local humanoid, root = alive(character)
	if not (character and humanoid and root) then
		return false, "Dead"
	end
	if not Combat.isArmed(character) then
		return false, "NotEquipped"
	end
	local bossRoot = self._root
	if (root.Position - bossRoot.Position).Magnitude > C.ExecuteRange then
		return false, "TooFar"
	end

	self._execution = { player = player, character = character, humanoid = humanoid, root = root, struck = false }
	self:_setTargetable(false)
	self._combat:setLocked(character, true)
	self:_face(root.Position)
	-- Berdiri di jarak tetap supaya gerak cutscene selalu pas. Tingginya dihitung dari lantai,
	-- karena EXECUTE bisa datang saat pemain sedang melompat.
	local floor = self._home.Position.Y - self._humanoid.HipHeight - bossRoot.Size.Y / 2
	local spot = (bossRoot.CFrame * CFrame.new(0, 0, -C.StandDistance)).Position
	local stand = Vector3.new(spot.X, floor + humanoid.HipHeight + root.Size.Y / 2, spot.Z)
	root.Anchored = true
	root.CFrame = CFrame.lookAlong(stand, -bossRoot.CFrame.LookVector)
	-- Sebelum State: client memutuskan dari atribut ini apakah cutscene miliknya.
	self.model:SetAttribute("Executor", player.UserId)
	self:_setState("Executing", now)
	return true, "Executing"
end

-- Satu-satunya jalan keluar dari cutscene, jadi kunci dan jangkar pemain selalu dilepas di sini.
function Boss:_endExecution(now: number)
	local execution = self._execution :: Execution
	self._execution = nil
	self._combat:setLocked(execution.character, false)
	execution.root.Anchored = false
	if execution.struck then
		self:_setState("Defeated", now)
	else
		self:_fightAgain(now)
	end
	self.model:SetAttribute("Executor", nil)
end

function Boss:_blow()
	local execution = self._execution :: Execution
	if execution.struck then
		return
	end
	execution.struck = true
	self._humanoid.Health = 0
	self._playerData:addCoins(execution.player, C.Reward)
end

function Boss:_stepExecution(now: number)
	local execution = self._execution :: Execution
	local gone = execution.player.Character ~= execution.character
		or execution.humanoid.Health <= 0
		or not execution.root:IsDescendantOf(Workspace)
	if gone then
		self:_endExecution(now)
		return
	end
	if now >= self._stateAt + C.BlowAt then
		self:_blow()
	end
	if now >= self._stateAt + C.CutsceneSeconds then
		self:_endExecution(now)
	end
end

-- Skip mempercepat hasil yang sama: ledakan yang belum terjadi dibayar sekali, lalu selesai.
function Boss:skip(player: Player, now: number): (boolean, string)
	if self._state ~= "Executing" then
		return false, "NotExecuting"
	end
	if self._execution.player ~= player then
		return false, "NotExecutor"
	end
	self:_stepExecution(now) -- pemain yang sudah mati tidak bisa memakai skip untuk menang
	if self._state == "Executing" then
		self:_blow()
		self:_endExecution(now)
		return true, "Skipped"
	end
	return false, "NotExecuting"
end

function Boss:step(now: number)
	if self._state == "Fight" then
		self:_stepFight(now)
	elseif self._state == "Weak" then
		if now >= self._stateAt + C.WeakSeconds then
			self:_fightAgain(now)
		end
	elseif self._state == "Executing" then
		self:_stepExecution(now)
	elseif now >= self._stateAt + C.DefeatedSeconds then
		self._root.CFrame = self._home
		self._humanoid.Health = C.MaxHealth
		self._step = 0
		self:_fightAgain(now)
	end
end

function Boss:requestExecute(player: Player, now: number): (boolean, string)
	if not self._executeRequests:allow(player, now) then
		return false, "RateLimited"
	end
	return self:execute(player, now)
end

function Boss:requestSkip(player: Player, now: number): (boolean, string)
	if not self._skipRequests:allow(player, now) then
		return false, "RateLimited"
	end
	return self:skip(player, now)
end

function Boss:removePlayer(player: Player, now: number)
	self._executeRequests:removePlayer(player)
	self._skipRequests:removePlayer(player)
	if self._execution and self._execution.player == player then
		self:_endExecution(now)
	end
end

function Boss:start(execute: RemoteEvent, skip: RemoteEvent)
	-- Argumen kiriman client sengaja tidak diterima: boss dan pemainnya sudah diketahui server.
	execute.OnServerEvent:Connect(function(player: Player)
		self:requestExecute(player, os.clock())
	end)
	skip.OnServerEvent:Connect(function(player: Player)
		self:requestSkip(player, os.clock())
	end)
	RunService.Heartbeat:Connect(function()
		self:step(os.clock())
	end)
end

return Boss
