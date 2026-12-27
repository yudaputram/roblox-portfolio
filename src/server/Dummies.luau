-- Boneka latihan, supaya combo, tangkisan, dan dorongan bisa dicoba sendirian. Yang bertanda
-- Attacks memukul pemain terdekat lewat Combat:strike, jalur yang sama dengan pukulan pemain.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Combat = require(script.Parent.Combat)
local Config = require(ReplicatedStorage.Shared.Config)
local Visuals = require(script.Parent.Visuals)

local TICK = 0.2 -- detik antar keputusan boneka
local FLAT = Vector3.new(1, 0, 1)

local Dummies = {}

type Spec = { Name: string, Position: Vector3, Attacks: boolean }

-- Dipakai juga oleh Boss.luau.
function Dummies.makePart(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.CanCollide = false
	part.Massless = true
	part.Parent = parent
	return part
end

-- Nama sendi sama dengan rig R15, jadi client memakai kode ayunan yang sama untuk pemain dan boneka.
-- Rest memberi tahu client pose diam sendi ini, karena ayunan dihitung dari lengan lurus ke bawah.
function Dummies.joint(name: string, part0: BasePart, part1: BasePart, pivot: CFrame, rest: CFrame?)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = part0.CFrame:ToObjectSpace(pivot)
	motor.C1 = part1.CFrame:ToObjectSpace(pivot)
	if rest then
		motor.C0 *= rest
		motor:SetAttribute("Rest", rest)
	end
	motor.Parent = part1
end

local makePart, joint = Dummies.makePart, Dummies.joint

local function makeDummy(spec: Spec): (Model, Humanoid, BasePart)
	local home = CFrame.new(spec.Position) * CFrame.Angles(0, math.pi, 0) -- menghadap titik spawn
	local model = Instance.new("Model")
	model.Name = spec.Name
	local root = makePart("HumanoidRootPart", Vector3.new(2, 2, 1), home, model)
	root.CanCollide = true
	root.Massless = false
	local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), home * CFrame.new(0, 2.2, 0), model)
	joint("Neck", root, head, home * CFrame.new(0, 1.6, 0))
	Visuals.attach(if spec.Attacks then "AttackerBody" else "DummyBody", root)
	Visuals.attach(if spec.Attacks then "AttackerHead" else "DummyHead", head)
	if spec.Attacks then
		local arm = makePart("RightUpperArm", Vector3.new(0.7, 2, 0.7), home * CFrame.new(1.4, 0.4, 0), model)
		joint("RightShoulder", root, arm, home * CFrame.new(1.4, 1.2, 0), CFrame.Angles(math.rad(70), 0, 0))
		Visuals.attach("AttackerArm", arm)
		-- Bilah searah lengan, sama seperti pedang yang dipegang karakter pemain.
		local grip = arm.CFrame * CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
		local handle = makePart("Handle", Vector3.new(0.3, 0.3, 1), grip, model)
		joint("Grip", arm, handle, grip)
		Visuals.attachSword(handle)
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = spec.Name
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2 -- sisi bawah root 2 stud di atas lantai, sama seperti rig R15
	humanoid.RequiresNeck = false
	humanoid.WalkSpeed = 8
	humanoid.Parent = model
	model.PrimaryPart = root
	model:AddTag(Combat.DUMMY_TAG)
	return model, humanoid, root
end

local function nearestPlayer(root: BasePart): Model?
	local best, bestDistance = nil, Config.Combat.DummyAttack.Range
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local targetRoot = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and targetRoot and targetRoot:IsA("BasePart") then
			local distance = (targetRoot.Position - root.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = character, distance
			end
		end
	end
	return best
end

local function face(root: BasePart, direction: Vector3)
	local flat = direction * FLAT
	if flat.Magnitude > 0.01 then
		root.CFrame = CFrame.lookAlong(root.Position, flat)
	end
end

-- Ancang-ancang dulu, baru pukul siapa pun yang masih dalam jangkauan saat pukulan tiba.
local function attack(combat, model: Model, humanoid: Humanoid, root: BasePart, target: Model)
	humanoid:MoveTo(root.Position)
	face(root, target:GetPivot().Position - root.Position)
	combat.fx("Windup", model)
	task.wait(Config.Combat.DummyAttack.Windup)
	if humanoid.Health <= 0 then
		return
	end
	combat.fx("Swing", model, #Config.Combat.Combo)
	local victim = nearestPlayer(root)
	if victim then
		combat:strike(root, victim, Config.Combat.DummyAttack, os.clock())
	end
end

local function run(combat, spec: Spec, model: Model, humanoid: Humanoid, root: BasePart)
	local nextAttack = 0
	while humanoid.Health > 0 do
		task.wait(TICK)
		local target = spec.Attacks and os.clock() >= nextAttack and nearestPlayer(root)
		if target then
			nextAttack = os.clock() + Config.Combat.DummyAttack.Every
			attack(combat, model, humanoid, root, target)
		elseif ((spec.Position - root.Position) * FLAT).Magnitude > 1 then
			humanoid:MoveTo(spec.Position) -- pulang setelah terdorong
		end
	end
end

local function spawnDummy(combat, spec: Spec)
	local model, humanoid, root = makeDummy(spec)
	model.Parent = Workspace
	-- Tanpa ini pemain terdekat mengambil alih fisika boneka dan bisa membawanya ke mana saja.
	root:SetNetworkOwner(nil)
	humanoid.Died:Once(function()
		task.wait(Config.Combat.DummyRespawn)
		model:Destroy()
		spawnDummy(combat, spec)
	end)
	task.spawn(run, combat, spec, model, humanoid, root)
end

function Dummies.start(combat)
	for _, spec in Config.Combat.Dummies do
		spawnDummy(combat, spec)
	end
end

return Dummies
