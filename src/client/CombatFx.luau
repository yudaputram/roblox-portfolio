-- Tampilan pertarungan: ayunan per langkah combo, pose tangkis, dan penanda kena atau
-- ditangkis. Hanya menggambar hasil keputusan server; tidak memengaruhi nyawa atau combo.
--
-- Payload remote CombatFx:
--   "Windup", model            boneka mengangkat senjata sebelum memukul
--   "Swing", model, step       ayunan langkah combo ke-step
--   "Hit", model, dealt, heavy model kehilangan dealt nyawa; heavy untuk pukulan penutup
--   "Blocked", model           model menangkis pukulan
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

type Pose = { RightShoulder: CFrame, Waist: CFrame }
type Swing = { from: Pose, to: Pose, startedAt: number, held: boolean }

local RAISE, SWEEP, RECOVER = 0.07, 0.13, 0.18 -- detik; totalnya di bawah Config.Combat.Cooldown

local MARKER_FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Heavy)
local COLOR_HIT = Color3.fromHex("FFFFFF")
local COLOR_HEAVY = Color3.fromHex("F2C14E")
local COLOR_BLOCKED = Color3.fromHex("8FD3FF")

local CombatFx = {}

-- Transform sendi: lengan lurus ke bawah saat identitas. pitch 90 = ke depan, 180 = ke atas;
-- yaw positif = ke kiri pemain.
function CombatFx.pose(pitch: number, yaw: number, twist: number, lean: number): Pose
	return {
		RightShoulder = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0),
		Waist = CFrame.Angles(math.rad(lean), math.rad(twist), 0),
	}
end

local pose = CombatFx.pose
local SWINGS = {
	{ from = pose(95, -80, -35, 0), to = pose(80, 65, 35, 0) }, -- tebas mendatar dari kanan
	{ from = pose(80, 70, 40, 0), to = pose(100, -75, -35, 0) }, -- balik dari kiri
	{ from = pose(200, 0, 0, 12), to = pose(35, 10, 0, -25) }, -- hantam dari atas
}
local BLOCK_POSE = pose(75, 55, 20, 0)

local swings: { [Model]: Swing } = {}

function CombatFx.setJoints(model: Model, target: { [string]: CFrame }, alpha: number)
	-- Tanpa Animator tidak ada yang mengembalikan Transform, jadi titik awalnya identitas.
	local animated = model:FindFirstChildWhichIsA("Animator", true) ~= nil
	for name, cframe in target do
		local joint = model:FindFirstChild(name, true) :: any
		if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
			local base = if animated then joint.Transform else CFrame.identity
			local rest = joint:GetAttribute("Rest") or CFrame.identity
			joint.Transform = base:Lerp(rest:Inverse() * cframe, alpha)
		end
	end
end

function CombatFx.setTrail(model: Model, enabled: boolean)
	local trail = model:FindFirstChild("SwingTrail", true)
	if trail and trail:IsA("Trail") then
		trail.Enabled = enabled
	end
end

local setJoints, setTrail = CombatFx.setJoints, CombatFx.setTrail

local function stepSwing(model: Model, swing: Swing, now: number): boolean
	local t = now - swing.startedAt
	if swing.held or t < RAISE then
		setJoints(model, swing.from, math.min(t / RAISE, 1))
		return true
	end
	t -= RAISE
	if t < SWEEP then
		setTrail(model, true)
		local alpha = TweenService:GetValue(t / SWEEP, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		setJoints(model, {
			RightShoulder = swing.from.RightShoulder:Lerp(swing.to.RightShoulder, alpha),
			Waist = swing.from.Waist:Lerp(swing.to.Waist, alpha),
		}, 1)
		return true
	end
	setTrail(model, false)
	t -= SWEEP
	setJoints(model, swing.to, math.max(1 - t / RECOVER, 0))
	return t < RECOVER
end

local function update()
	local now = os.clock()
	for model, swing in swings do
		if not (model.Parent and stepSwing(model, swing, now)) then
			swings[model] = nil
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character:GetAttribute("Blocking") and not swings[character] then
			setJoints(character, BLOCK_POSE, 1)
		end
	end
end

function CombatFx.flash(model: Model, color: Color3)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.FillTransparency = 0.35
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	Debris:AddItem(highlight, 0.12)
end

local function marker(model: Model, text: string, color: Color3, size: number)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 70)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
	-- Di Workspace, bukan di model: posisinya tetap walau target mati atau terlempar.
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = head.Position
	anchor.Parent = workspace.Terrain
	gui.Adornee = anchor
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = MARKER_FONT
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromHex("1B2130")
	stroke.Parent = label

	local rise = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, { StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0) }):Play()
	local fade = TweenInfo.new(0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.5)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	Debris:AddItem(anchor, 0.9)
end

local function onEvent(kind: string, model: Model?, ...: any)
	if not model then
		return -- model sudah dihapus atau belum sampai di client ini
	end
	if kind == "Swing" or kind == "Windup" then
		local step = if kind == "Swing" then ... else #SWINGS
		local shape = SWINGS[step]
		local previous = swings[model]
		-- Senjata yang sudah terangkat langsung diayun tanpa mengulang fase angkat.
		local startedAt = if previous and previous.held then os.clock() - RAISE else os.clock()
		swings[model] = { from = shape.from, to = shape.to, startedAt = startedAt, held = kind == "Windup" }
	elseif kind == "Hit" or kind == "Blocked" then
		local dealt: number?, heavy: boolean? = ...
		task.wait(RAISE) -- penanda muncul saat bilah lewat, bukan saat baru diangkat
		if kind == "Blocked" then
			CombatFx.flash(model, COLOR_BLOCKED)
			marker(model, "BLOCK", COLOR_BLOCKED, 34)
		else
			CombatFx.flash(model, if heavy then COLOR_HEAVY else COLOR_HIT)
			marker(
				model,
				tostring(math.round(dealt :: number)),
				if heavy then COLOR_HEAVY else COLOR_HIT,
				if heavy then 52 else 34
			)
		end
	end
end

function CombatFx.start(remote: UnreliableRemoteEvent)
	remote.OnClientEvent:Connect(onEvent)
	-- Sesudah Animator menulis pose frame ini, sebelum fisika memakainya.
	RunService.PreSimulation:Connect(update)
end

return CombatFx
