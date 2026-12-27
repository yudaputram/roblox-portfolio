-- Cutscene EXECUTE untuk pemain yang mengeksekusi: kamera, langit, kontrol, dan tombol skip.
-- Mulai dan berakhir mengikuti atribut State dari server. stop() satu-satunya jalan keluar, dan
-- mengembalikan persis apa yang diubah play().
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BossFx = require(script.Parent.BossFx)
local Config = require(ReplicatedStorage.Shared.Config)
local Controls = require(script.Parent.Controls)

local C = Config.Boss
local STEP, SINK = "CutsceneCamera", "CutsceneSink"
local GRACE = 1.5 -- detik sesudah jadwal selesai; lewat dari ini client keluar sendiri
local SHAKE_DECAY = 1.6
local CLOSING_LINE = "The last bell is silent."
local CLOSING_AT = 6.3
local CORE_GUI = {
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Chat,
	Enum.CoreGuiType.Health,
	Enum.CoreGuiType.EmotesMenu,
}

-- Titik dalam stud dari kaki boss; -Z = arah pemain. Tiap potongan bergerak dari from ke to.
local SHOTS = {
	{ at = 0, from = Vector3.new(7.4, 2, -16.5), to = Vector3.new(6.2, 1.8, -15), look = Vector3.new(0, 4.6, -2) },
	{ at = 1.2, from = Vector3.new(12, 2, -16), to = Vector3.new(11, 2.6, -15), look = Vector3.new(0, 7, -4) },
	{ at = 2, from = Vector3.new(-12, 7, -10), to = Vector3.new(-15, 6, 1), look = Vector3.new(0, 4, 0) },
	{ at = 2.8, from = Vector3.new(8, 3, -18), to = Vector3.new(12, 4, -15), look = Vector3.new(0, 6.6, 0) },
	{ at = 3.7, from = Vector3.new(-6, 2.2, -17), to = Vector3.new(-5, 2, -15.5), look = Vector3.new(0, 4.2, -4) },
	{ at = 5.6, from = Vector3.new(-5.4, 2.4, -16.5), to = Vector3.new(-4.4, 4, -20), look = Vector3.new(0, 4, -4) },
}
local SKY = {
	dusk = { Color = Color3.fromHex("D8455A"), Decay = Color3.fromHex("6A1640"), Density = 0.35, Haze = 2.6 },
	blow = { Color = Color3.fromHex("FF8A48"), Decay = Color3.fromHex("FF6A30"), Density = 0.35, Haze = 2.6 },
}
local TINT = {
	none = { TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0, Brightness = 0 },
	dusk = { TintColor = Color3.fromHex("E9B7C0"), Contrast = 0.22, Saturation = -0.15, Brightness = -0.06 },
	hush = { TintColor = Color3.fromHex("B9B4D8"), Contrast = 0.3, Saturation = -0.6, Brightness = -0.12 },
	blow = { TintColor = Color3.fromHex("FFE7BD"), Contrast = 0.15, Saturation = 0.1, Brightness = 0.08 },
}

local Cutscene = {}

local cleanup: { () -> () } = {}
local playing = false

local function stop()
	if not playing then
		return
	end
	playing = false
	-- Urutan terbalik, dan satu kegagalan tidak menahan pengembalian yang lain.
	for i = #cleanup, 1, -1 do
		local ok, problem = pcall(cleanup[i])
		if not ok then
			warn(`Cutscene: {problem}`)
		end
	end
	table.clear(cleanup)
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad), goal):Play()
end

local function lockControls(player: Player)
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local controls = (require(module) :: any):GetControls()
		controls:Disable()
		table.insert(cleanup, function()
			controls:Enable()
		end)
	end
	-- Tombol toko tetap terdengar walau HUD-nya disembunyikan.
	ContextActionService:BindActionAtPriority(SINK, function()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.B, Enum.KeyCode.ButtonY)
	table.insert(cleanup, function()
		ContextActionService:UnbindAction(SINK)
	end)
end

local function hideOtherUi(player: Player, own: ScreenGui)
	for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") and gui ~= own and gui.Enabled then
			gui.Enabled = false
			table.insert(cleanup, function()
				gui.Enabled = true
			end)
		end
	end
	for _, kind in CORE_GUI do
		if StarterGui:GetCoreGuiEnabled(kind) then
			StarterGui:SetCoreGuiEnabled(kind, false)
			table.insert(cleanup, function()
				StarterGui:SetCoreGuiEnabled(kind, true)
			end)
		end
	end
end

local function play(boss: Model, gui: ScreenGui, line: TextLabel, flash: Frame, startedAt: number)
	local camera = Workspace.CurrentCamera
	local calm = GuiService.ReducedMotionEnabled
	local bossRoot = boss:FindFirstChild("HumanoidRootPart") :: BasePart
	local ground = bossRoot.CFrame * CFrame.new(0, -C.Position.Y, 0)

	-- Tanpa objek Sky, Atmosphere tidak mewarnai langit. Teksturnya sama dengan langit bawaan.
	local sky = Controls.make("Sky", { Name = "CutsceneSky", CelestialBodiesShown = false, Parent = Lighting })
	local atmosphere = Controls.make("Atmosphere", { Name = "CutsceneAir", Density = 0, Parent = Lighting })
	local tint = Controls.make("ColorCorrectionEffect", { Name = "CutsceneTint", Parent = Lighting })
	table.insert(cleanup, function()
		sky:Destroy()
		atmosphere:Destroy()
		tint:Destroy()
	end)

	gui.Enabled = true
	line.TextTransparency = 1
	flash.BackgroundTransparency = 1
	table.insert(cleanup, function()
		gui.Enabled = false
	end)

	local fieldOfView, cameraType, cameraSubject = camera.FieldOfView, camera.CameraType, camera.CameraSubject
	table.insert(cleanup, function()
		RunService:UnbindFromRenderStep(STEP)
		camera.FieldOfView = fieldOfView
		camera.CameraType = cameraType
		-- Sesudah respawn, subjek lama sudah tidak dipakai dan kamera bawaan memilih yang baru.
		if cameraSubject and cameraSubject:IsDescendantOf(Workspace) then
			camera.CameraSubject = cameraSubject
		end
	end)

	local trauma = 0
	local cues = {
		{
			at = 0,
			run = function()
				tween(atmosphere, 0.8, SKY.dusk)
				tween(tint, 0.8, TINT.dusk)
			end,
		},
		{
			at = 4.4,
			run = function()
				tween(tint, 0.6, TINT.hush)
			end,
		},
		{
			at = C.BlowAt,
			run = function()
				trauma = 1
				tween(atmosphere, 0.25, SKY.blow)
				tween(tint, 0.25, TINT.blow)
				-- Satu kilatan saja sepanjang cutscene.
				if not calm then
					flash.BackgroundTransparency = 0.25
					tween(flash, 0.5, { BackgroundTransparency = 1 })
				end
			end,
		},
		{
			at = CLOSING_AT,
			run = function()
				tween(line, 0.5, { TextTransparency = 0 })
			end,
		},
		{
			at = C.CutsceneSeconds - 0.7,
			run = function()
				tween(atmosphere, 0.6, { Density = 0, Haze = 0 })
				tween(tint, 0.6, TINT.none)
			end,
		},
	}
	for _, at in BossFx.SLASHES do
		table.insert(cues, {
			at = at,
			run = function()
				trauma = math.max(trauma, 0.55)
			end,
		})
	end

	local previous = -1
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local t = Workspace:GetServerTimeNow() - startedAt
		if t > C.CutsceneSeconds + GRACE then
			stop()
			return
		end
		for _, cue in cues do
			if t >= cue.at and previous < cue.at then
				cue.run()
			end
		end
		previous = t

		local shot, ends = SHOTS[1], C.CutsceneSeconds
		for i, candidate in SHOTS do
			if t >= candidate.at then
				shot = candidate
				ends = if SHOTS[i + 1] then SHOTS[i + 1].at else C.CutsceneSeconds
			end
		end
		local alpha = if calm then 0 else math.clamp((t - shot.at) / (ends - shot.at), 0, 1)
		alpha = TweenService:GetValue(alpha, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		local view = CFrame.lookAt(ground * shot.from:Lerp(shot.to, alpha), ground * shot.look)

		trauma = math.max(trauma - SHAKE_DECAY * dt, 0)
		local shake = if calm then 0 else trauma * trauma
		view *= CFrame.new(math.sin(t * 51) * shake * 0.5, math.sin(t * 69) * shake * 0.4, 0) * CFrame.Angles(
			0,
			0,
			math.sin(t * 33) * shake * 0.03
		)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 60
		camera.CFrame = view
		camera.Focus = ground
	end)
end

local function letterbox(gui: ScreenGui): (TextLabel, Frame)
	for _, y in { 0, 1 } do
		Controls.make("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, y),
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, 0.11),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			Parent = gui,
		})
	end
	local flash = Controls.make("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("FFF1D0"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = gui,
	})
	local line = Controls.make("TextLabel", {
		Name = "ClosingLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.945),
		Size = UDim2.fromScale(0.56, 0.07),
		BackgroundTransparency = 1,
		FontFace = Controls.HEAVY,
		Text = CLOSING_LINE,
		TextColor3 = Controls.TEXT,
		TextScaled = true,
		TextTransparency = 1,
		Parent = gui,
	})
	Controls.make("UITextSizeConstraint", { MaxTextSize = 44, Parent = line })
	return line, flash
end

function Cutscene.start(player: Player, boss: Model, skip: RemoteEvent)
	local gui = Controls.screen(player, "Cutscene")
	gui.ScreenInsets = Enum.ScreenInsets.None -- bilah hitam sampai ke tepi layar
	gui.DisplayOrder = 10
	gui.Enabled = false
	local line, flash = letterbox(gui)

	local skipGui = Controls.screen(player, "CutsceneSkip")
	skipGui.DisplayOrder = 11
	local button = Controls.button(skipGui, "SkipButton", "", UDim2.fromOffset(120, 44), UDim.new(0, 8))
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -20, 1, -16)
	local setSkip = Controls.bind("SkipCutscene", Enum.KeyCode.X, Enum.KeyCode.ButtonB, button, function(pressed)
		if pressed then
			skip:FireServer()
		end
	end)

	local function onState()
		local mine = boss:GetAttribute("State") == "Executing" and boss:GetAttribute("Executor") == player.UserId
		if not mine then
			stop()
			return
		end
		if playing then
			return
		end
		playing = true
		local key = Controls.hint("X", "B")
		button.Text = if key then `Skip  [{key}]` else "Skip"
		table.insert(cleanup, function()
			setSkip(false)
		end)
		lockControls(player)
		hideOtherUi(player, gui)
		skipGui.Enabled = true
		play(boss, gui, line, flash, boss:GetAttribute("StateAt"))
		setSkip(true)
	end
	boss:GetAttributeChangedSignal("State"):Connect(onState)
	player.CharacterRemoving:Connect(stop)
	onState()
end

return Cutscene
