-- Tampilan boss di semua client: tanda serangan, gerak boss, gerak pemain yang mengeksekusi,
-- tebasan, ledakan, dan suara. Semuanya dihitung dari atribut yang ditulis Boss.luau:
--   State, StateAt    Fight | Weak | Executing | Defeated, dan waktu server saat dimulai
--   Action, ActionAt  serangan yang sedang bersiap, dan waktu server saat tandanya muncul
--   ActionAim         titik tengah daerah serangan
--   Executor          UserId pemain di dalam cutscene
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CombatFx = require(script.Parent.CombatFx)
local Config = require(ReplicatedStorage.Shared.Config)
local Controls = require(script.Parent.Controls)

local C = Config.Boss
local GOLD = Controls.GOLD -- bisa ditangkis
local RED = Color3.fromHex("FF5A4A") -- hanya bisa dihindari
local STONE, BRONZE, DARK = Color3.fromHex("666878"), Color3.fromHex("9E6B38"), Color3.fromHex("241C1A")
local STRIKE_LEAD = 0.14 -- detik sebelum serangan tiba, palu mulai diayun
local STRIKE_HOLD = 0.4
local HEAR_WITHIN = 90 -- stud
local FLAT_CYLINDER = CFrame.Angles(math.pi / 2, 0, 0)

type Pose = { [string]: CFrame }

local BossFx = {}

local function angles(pitch: number, yaw: number?): CFrame
	return CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
end

-- lean positif = condong ke belakang; drop = badan turun, dalam stud.
local function bossPose(p: { [string]: number }): Pose
	return {
		Waist = CFrame.new(0, -(p.drop or 0), 0) * angles(p.lean or 0, p.twist),
		Neck = angles(p.head or 0),
		RightShoulder = angles(p.right or 0, p.yaw),
		LeftShoulder = angles(p.left or 0),
	}
end

local IDLE = bossPose({ right = 12, left = 8 })
local WEAK = bossPose({ right = 62, left = 48, lean = -24, drop = 1.1, head = -22 })
local HURT = bossPose({ right = 20, left = 75, lean = 16, twist = 22, drop = 0.6, head = 24 })
local DEAD = bossPose({ right = 22, left = 34, lean = 48, drop = 1.7, head = 14 })
local ATTACK_POSES = {
	Sweep = {
		raise = bossPose({ right = 82, yaw = -95, twist = -42, left = 25 }),
		strike = bossPose({ right = 72, yaw = 70, twist = 46, lean = -8, left = -20 }),
	},
	Slam = {
		raise = bossPose({ right = 190, left = 178, lean = 14, head = 14 }),
		strike = bossPose({ right = 66, left = 60, lean = -26, drop = 0.4, head = -10 }),
	},
	Toll = {
		raise = bossPose({ right = 62, yaw = -88, twist = -16, left = -15 }),
		strike = bossPose({ right = 40, yaw = 58, twist = 12, left = -25, head = 16 }),
	},
}

-- Kaki pemain: lutut menekuk ke belakang, jadi nilainya negatif.
local function playerPose(arm: any, hips: number, knees: number, drop: number): Pose
	return {
		RightShoulder = arm.RightShoulder,
		Waist = arm.Waist,
		RightHip = angles(hips * 0.4),
		LeftHip = angles(hips),
		RightKnee = angles(-knees),
		LeftKnee = angles(-knees),
		Root = CFrame.new(0, -drop, 0),
	}
end

local swordPose = CombatFx.pose
-- Pose berlaku sejak detik at. Urut waktu.
local PLAYER_POSES = {
	{ at = 0, pose = playerPose(swordPose(-45, -30, -35, -22), 55, 60, 0.7) },
	{ at = 1.2, pose = playerPose(swordPose(200, 0, 0, 14), 60, 80, 0) },
	{ at = 2, pose = playerPose(swordPose(35, 10, 0, -25), 50, 55, 0.6) },
	{ at = 2.6, pose = playerPose(swordPose(85, -80, -40, 0), 40, 50, 0.3) },
	{ at = 2.9, pose = playerPose(swordPose(80, 70, 40, 0), 60, 80, 0) },
	{ at = 3.5, pose = playerPose(swordPose(200, 0, 0, 12), 60, 80, 0) },
	{ at = 3.8, pose = playerPose(swordPose(40, -55, -30, -18), 80, 85, 1.05) },
	{ at = 6.6, pose = playerPose(swordPose(15, 0, 0, 0), 0, 0, 0) },
}
-- Titik yang dilewati pemain, melingkari boss: sudut 0 = tempat berdirinya sendiri.
local PATH = {
	{ at = 1.2, angle = 0, height = 0, faceBoss = true },
	{ at = 1.9, angle = 0, height = 5, faceBoss = true, ease = Enum.EasingStyle.Quad },
	{ at = 2.2, angle = 160, height = 0, faceBoss = true, ease = Enum.EasingStyle.Quint },
	{ at = 2.8, angle = 160, height = 0, faceBoss = true },
	{ at = 3.1, angle = -105, height = 4, faceBoss = true, ease = Enum.EasingStyle.Quint },
	{ at = 3.7, angle = -105, height = 5, faceBoss = true, ease = Enum.EasingStyle.Quad },
	{ at = 4, angle = 0, height = 0, faceBoss = false, ease = Enum.EasingStyle.Quint },
}
BossFx.SLASHES = { 2.02, 2.92, 3.82 }

local model: Model
local root: BasePart
local folder: Folder
local eyes: { BasePart } = {}
local shown: { [Model]: Pose } = {}
local walkPhase = 0
local lastAttack: { name: string, at: number }? = nil
local telegraph: { part: Part, label: BillboardGui, fill: CylinderHandleAdornment, radius: number, at: number, windup: number }? =
	nil
local waves: { { part: Part, ring: CylinderHandleAdornment, radius: number, startedAt: number } } = {}
local executor: Model? = nil
local cuesDone = 0
local exploded = false
local audioOut: AudioDeviceOutput

local function ground(): CFrame
	return root.CFrame * CFrame.new(0, -C.Position.Y, 0)
end

-- Suara bawaan Studio, jadi tidak ada yang diunggah.
local function play(file: string, volume: number, speed: number)
	local distance = (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude
	if distance > HEAR_WITHIN then
		return
	end
	local player = Instance.new("AudioPlayer")
	player.Asset = "rbxasset://sounds/" .. file
	player.Volume = volume * (1 - distance / HEAR_WITHIN)
	player.PlaybackSpeed = speed
	Controls.make("Wire", { SourceInstance = player, TargetInstance = audioOut, Parent = player })
	player.Parent = folder
	player:Play()
	Debris:AddItem(player, 6)
end

local function anchorPart(cframe: CFrame): Part
	return Controls.make("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.one,
		CFrame = cframe,
		Parent = folder,
	})
end

local function disc(part: Part, radius: number, inner: number, angle: number, color: Color3, transparency: number)
	return Controls.make("CylinderHandleAdornment", {
		Adornee = part,
		Radius = radius,
		InnerRadius = inner,
		Angle = angle,
		Height = 0.06,
		-- Sektor dimulai dari +X; diputar supaya tengahnya di depan part.
		CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.rad(90 + angle / 2), 0) * FLAT_CYLINDER,
		Color3 = color,
		Transparency = transparency,
		Parent = part,
	})
end

local function wave(position: Vector3, radius: number, color: Color3)
	local part = anchorPart(CFrame.new(position))
	table.insert(waves, {
		part = part,
		ring = disc(part, 1, 0, 360, color, 0.2),
		radius = radius,
		startedAt = os.clock(),
	})
end

local function burst(position: Vector3, count: number, speed: number)
	for i = 1, count do
		local size = 0.4 + math.random() * 0.9
		local shard = Controls.make("Part", {
			Size = Vector3.new(size, size * 0.7, size * 0.8),
			Color = if i % 3 == 0 then BRONZE else STONE,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Parent = folder,
		})
		local around = i / count * 2 * math.pi
		local out = Vector3.new(math.cos(around), 0.7 + math.random(), math.sin(around))
		shard.AssemblyLinearVelocity = out * speed * (0.5 + math.random() * 0.5)
		shard.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), 0)
		TweenService:Create(shard, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.one * 0.05,
		}):Play()
		Debris:AddItem(shard, 1.7)
	end
end

local function clearTelegraph()
	if telegraph then
		telegraph.part:Destroy()
		telegraph.label:Destroy()
		telegraph = nil
	end
end

local function showTelegraph(name: string)
	clearTelegraph()
	local attack = C.Attacks[name]
	local aim = model:GetAttribute("ActionAim") :: Vector3
	local color = if attack.Unblockable then RED else GOLD
	local flat = ground()
	local part = anchorPart(CFrame.new(aim.X, flat.Y, aim.Z) * flat.Rotation)
	local angle = attack.Angle or 360
	disc(part, attack.Radius, attack.Radius - 0.3, angle, color, 0.1)
	-- Kata dan warna membawa arti yang sama, supaya tetap terbaca tanpa membedakan warna.
	local label = Controls.make("BillboardGui", {
		Size = UDim2.fromOffset(200, 50),
		StudsOffset = Vector3.new(0, -1.4, 4), -- di depan dada: di atas kepala ia tertutup HUD
		LightInfluence = 0,
		Adornee = model:FindFirstChild("Head"),
		Parent = folder,
	})
	local text = Controls.make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Controls.HEAVY,
		Text = if attack.Unblockable then "DODGE" else "BLOCK",
		TextSize = 34,
		TextColor3 = color,
		Parent = label,
	})
	Controls.make("UIStroke", { Thickness = 3, Color = Controls.SURFACE, Parent = text })
	telegraph = {
		part = part,
		label = label,
		fill = disc(part, 0.1, 0, angle, color, 0.6),
		radius = attack.Radius,
		at = model:GetAttribute("ActionAt") :: number,
		windup = attack.Windup,
	}
end

local function onAction()
	local name = model:GetAttribute("Action") :: string?
	if name then
		lastAttack = { name = name, at = model:GetAttribute("ActionAt") :: number }
		showTelegraph(name)
		return
	end
	local landed = telegraph and model:GetAttribute("State") == "Fight"
	local aim = telegraph and telegraph.part.Position
	clearTelegraph()
	if not (landed and aim and lastAttack) then
		return -- serangan batal karena boss lemah
	end
	if lastAttack.name == "Sweep" then
		play("action_get_up.mp3", 0.7, 0.7)
	else
		local attack = C.Attacks[lastAttack.name]
		wave(aim, attack.Radius, RED)
		play("impact_explosion_03.mp3", 0.6, if lastAttack.name == "Toll" then 0.6 else 1.1)
		if lastAttack.name == "Slam" then
			burst(aim, 12, 34)
		end
	end
end

local function explode()
	exploded = true
	local center = root.Position + Vector3.yAxis
	burst(center, 46, 62)
	wave(ground().Position, 26, GOLD)
	wave(ground().Position, 14, Controls.TEXT)
	CombatFx.flash(model, GOLD)
	play("impact_explosion_03.mp3", 1, 0.8)
end

local function slash(index: number)
	local tilt = ({ -28, 12, 62 })[index]
	local blade = Controls.make("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Material = Enum.Material.Neon,
		Color = if index == 3 then GOLD else Controls.TEXT,
		Size = Vector3.new(19, 0.7, 0.12),
		CFrame = root.CFrame * CFrame.new(0, 0.8, -2.4) * CFrame.Angles(0, 0, math.rad(tilt)),
		Parent = folder,
	})
	TweenService:Create(blade, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = Vector3.new(26, 0.02, 0.02),
	}):Play()
	Debris:AddItem(blade, 0.4)
	burst(root.Position + Vector3.yAxis, 6, 26)
	CombatFx.flash(model, Controls.TEXT)
	play("action_jump_land.mp3", 1, 1.5)
end

type Cue = { at: number, run: () -> () }
local CUES: { Cue } = {
	{
		at = 1.2,
		run = function()
			play("action_get_up.mp3", 0.9, 1.3)
			play("action_falling.ogg", 0.35, 1)
		end,
	},
	{
		at = BossFx.SLASHES[1],
		run = function()
			slash(1)
		end,
	},
	{
		at = BossFx.SLASHES[2],
		run = function()
			slash(2)
		end,
	},
	{
		at = BossFx.SLASHES[3],
		run = function()
			slash(3)
		end,
	},
	{ at = C.BlowAt, run = explode },
}

local function ease(style: Enum.EasingStyle?, alpha: number): number
	return if style then TweenService:GetValue(alpha, style, Enum.EasingDirection.Out) else alpha
end

local function pathPoint(point: any): CFrame
	local at = ground() * CFrame.Angles(0, math.rad(point.angle), 0) * CFrame.new(0, point.height, -C.StandDistance)
	return if point.faceBoss then at * CFrame.Angles(0, math.pi, 0) else at
end

-- Tempat kaki pemain di detik t.
local function pathAt(t: number): CFrame
	local previous = PATH[1]
	for _, point in PATH do
		if t < point.at then
			local alpha = math.clamp((t - previous.at) / (point.at - previous.at), 0, 1)
			return pathPoint(previous):Lerp(pathPoint(point), ease(point.ease, alpha))
		end
		previous = point
	end
	return pathPoint(previous)
end

local function approach(target: Model, pose: Pose, rate: number, dt: number): Pose
	local current = shown[target] or {}
	local alpha = 1 - math.exp(-rate * dt)
	for name, cframe in pose do
		current[name] = (current[name] or CFrame.identity):Lerp(cframe, alpha)
	end
	shown[target] = current
	return current
end

-- Karakter digeser lewat sendi Root, bukan HumanoidRootPart: posisi aslinya tetap milik server.
local function moveExecutor(character: Model, t: number, dt: number)
	local anchor = character:FindFirstChild("HumanoidRootPart")
	local joint = character:FindFirstChild("Root", true) :: any
	if not (anchor and anchor:IsA("BasePart")) then
		return
	end
	local pose = PLAYER_POSES[1].pose
	for _, step in PLAYER_POSES do
		if t >= step.at then
			pose = step.pose
		end
	end
	local current = approach(character, pose, 16, dt)
	local joints = table.clone(current)
	joints.Root = nil
	if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
		local pivot = if joint:IsA("Motor6D") then joint.C0 else joint.Attachment0.CFrame
		local height = anchor.Position.Y - ground().Y
		local wanted = pathAt(t) * CFrame.new(0, height, 0) * current.Root
		joint.Transform = pivot:Inverse() * anchor.CFrame:ToObjectSpace(wanted) * pivot
	end
	CombatFx.setJoints(character, joints, 1)
	CombatFx.setTrail(character, t > 1.9 and t < 4.1)
end

local function dropExecutor()
	local character = executor
	executor = nil
	if character and character.Parent then
		local rest = {}
		for name in shown[character] or {} do
			rest[name] = CFrame.identity
		end
		CombatFx.setJoints(character, rest, 1)
		CombatFx.setTrail(character, false)
	end
	if character then
		shown[character] = nil
	end
end

local function onState()
	local state = model:GetAttribute("State")
	dropExecutor()
	if state == "Executing" then
		local player = Players:GetPlayerByUserId(model:GetAttribute("Executor") or 0)
		executor = player and player.Character
		exploded = false
		-- Client yang masuk di tengah cutscene tidak memutar ulang tebasan yang sudah lewat.
		local t = Workspace:GetServerTimeNow() - (model:GetAttribute("StateAt") :: number)
		cuesDone = 0
		while CUES[cuesDone + 1] and CUES[cuesDone + 1].at < t - 0.5 do
			cuesDone += 1
		end
	elseif state == "Defeated" and not exploded then
		explode() -- cutscene dilewati sebelum ledakan
	elseif state == "Weak" then
		play("impact_explosion_03.mp3", 0.5, 1.6)
	end
	if state ~= "Executing" then
		exploded = state == "Defeated"
	end
	for _, eye in eyes do
		eye.Color = if state == "Defeated" then DARK elseif state == "Fight" then GOLD else RED
		eye.Material = if state == "Defeated" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	end
end

local function poseFor(state: string, now: number): (Pose, number)
	if state == "Weak" then
		return WEAK, 8
	elseif state == "Defeated" then
		return DEAD, 7
	elseif state == "Executing" then
		local t = now - (model:GetAttribute("StateAt") :: number)
		if t >= C.BlowAt then
			return DEAD, 7
		end
		for _, at in BossFx.SLASHES do
			if t >= at and t < at + 0.3 then
				return HURT, 26
			end
		end
		return WEAK, 6
	elseif lastAttack then
		local t = now - lastAttack.at
		local windup = C.Attacks[lastAttack.name].Windup
		if t < windup - STRIKE_LEAD then
			return ATTACK_POSES[lastAttack.name].raise, 7
		elseif t < windup + STRIKE_HOLD then
			return ATTACK_POSES[lastAttack.name].strike, 24
		end
	end
	return IDLE, 6
end

local function update(dt: number)
	local now = Workspace:GetServerTimeNow()
	local state = model:GetAttribute("State") :: string
	local pose, rate = poseFor(state, now)
	local joints = approach(model, pose, rate, dt)
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	walkPhase += speed * dt * 0.7
	local stride = math.sin(walkPhase) * math.min(speed / C.WalkSpeed, 1) * 24
	joints.RightHip = angles(stride)
	joints.LeftHip = angles(-stride)
	CombatFx.setJoints(model, joints, 1)

	if telegraph then
		local alpha = math.clamp((now - telegraph.at) / telegraph.windup, 0, 1)
		telegraph.fill.Radius = math.max(telegraph.radius * alpha, 0.1)
	end
	for i = #waves, 1, -1 do
		local current = waves[i]
		local alpha = (os.clock() - current.startedAt) / 0.4
		if alpha >= 1 then
			current.part:Destroy()
			table.remove(waves, i)
		else
			current.ring.Radius = 1 + current.radius * ease(Enum.EasingStyle.Quad, alpha)
			current.ring.InnerRadius = current.ring.Radius * 0.88
			current.ring.Transparency = 0.2 + 0.8 * alpha
		end
	end

	if state == "Executing" then
		local t = now - (model:GetAttribute("StateAt") :: number)
		if executor and executor.Parent then
			moveExecutor(executor, t, dt)
		end
		while CUES[cuesDone + 1] and t >= CUES[cuesDone + 1].at do
			cuesDone += 1
			CUES[cuesDone].run()
		end
	end
end

function BossFx.start(boss: Model)
	model = boss
	root = boss:WaitForChild("HumanoidRootPart") :: BasePart
	folder = Controls.make("Folder", { Name = "BossFx", Parent = Workspace })
	audioOut = Controls.make("AudioDeviceOutput", { Name = "BossFxOutput", Parent = SoundService })
	for _, child in boss:GetChildren() do
		if child.Name == "Eye" and child:IsA("BasePart") then
			table.insert(eyes, child)
		end
	end
	exploded = boss:GetAttribute("State") == "Defeated"
	boss:GetAttributeChangedSignal("Action"):Connect(onAction)
	boss:GetAttributeChangedSignal("State"):Connect(onState)
	onState()
	if boss:GetAttribute("Action") then
		onAction()
	end
	-- Sesudah Animator menulis pose frame ini, sama seperti CombatFx.
	RunService.PreSimulation:Connect(update)
end

return BossFx
