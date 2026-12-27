-- Bar boss dan tombol EXECUTE. Tombol hanya muncul saat syaratnya terlihat terpenuhi di client;
-- server memeriksa semuanya lagi.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Controls = require(script.Parent.Controls)

local C = Config.Boss
local SWORD = "Pedang" -- nama Tool yang dibuat server (Combat.luau)
local HEALTH = Color3.fromHex("D9534A")
local TRACK = Color3.fromHex("2C3446")
local NEAR = C.ArenaRadius + 6
local SHORT_SCREEN = 420 -- layar ponsel: panel atas dan bar boss tidak menyisakan tempat di tengah

local BossHud = {}

local function bar(parent: Instance, name: string, order: number, height: number, color: Color3): Frame
	local track = Controls.make("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = TRACK,
		BorderSizePixel = 0,
		Parent = parent,
	})
	return Controls.make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = track,
	})
end

local function label(parent: Instance, name: string, order: number, size: number): TextLabel
	return Controls.make("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, size + 4),
		BackgroundTransparency = 1,
		FontFace = Controls.BOLD,
		TextSize = size,
		TextColor3 = Controls.TEXT,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = "",
		Parent = parent,
	})
end

function BossHud.start(player: Player, boss: Model, execute: RemoteEvent)
	local humanoid = boss:WaitForChild("Humanoid") :: Humanoid
	local bossRoot = boss:WaitForChild("HumanoidRootPart") :: BasePart
	local gui = Controls.screen(player, "BossHud")

	-- Di atas hotbar bawaan, di antara kontrol sentuh kiri dan kanan.
	local panel = Controls.make("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -80),
		Size = UDim2.new(1, -528, 0, 0), -- 264 per sisi = tombol sentuh Lock dan Block
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Controls.SURFACE,
		BackgroundTransparency = 0.15,
		Visible = false,
		Parent = gui,
	})
	Controls.make("UISizeConstraint", { MaxSize = Vector2.new(440, math.huge), Parent = panel })
	Controls.make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = panel })
	Controls.make("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 8),
		Parent = panel,
	})
	Controls.make("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel,
	})
	label(panel, "BossName", 1, 18).Text = C.Name
	local healthFill = bar(panel, "Health", 2, 10, HEALTH)
	local stanceFill = bar(panel, "Stance", 3, 6, Controls.GOLD)
	local status = label(panel, "Status", 4, 14)

	local button = Controls.button(gui, "ExecuteButton", "", UDim2.fromOffset(220, 56), UDim.new(0, 8))
	button.BackgroundColor3 = Controls.GOLD
	button.BackgroundTransparency = 0
	button.TextColor3 = Controls.SURFACE
	button.FontFace = Controls.HEAVY
	button.TextSize = 24
	local function placeButton()
		local short = gui.AbsoluteSize.Y < SHORT_SCREEN
		button.AnchorPoint = Vector2.new(if short then 1 else 0.5, 1)
		button.Position = if short then UDim2.new(1, -16, 1, -112) else UDim2.new(0.5, 0, 1, -178)
		button.Size = UDim2.fromOffset(if short then 150 else 220, 56)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeButton)
	placeButton()
	local setExecute = Controls.bind("Execute", Enum.KeyCode.E, Enum.KeyCode.ButtonX, button, function(pressed)
		if pressed then
			execute:FireServer()
		end
	end)

	local function updateHints()
		local key = Controls.hint("E", "X")
		button.Text = if key then `EXECUTE  [{key}]` else "EXECUTE"
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHints)
	updateHints()

	local function controlsText(): string
		local lock, block = Controls.hint("R", "D-pad up"), Controls.hint("F", "LT")
		return if lock then `Stance   [{lock}] Lock on   [{block}] Block` else "Stance"
	end

	local function refresh()
		local state = boss:GetAttribute("State")
		local character = player.Character
		local own = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local offset = if root and root:IsA("BasePart") then root.Position - C.Position else nil
		local near = offset ~= nil and (offset * Vector3.new(1, 0, 1)).Magnitude <= NEAR
		local alive = own ~= nil and own.Health > 0
		panel.Visible = near and (state == "Fight" or state == "Weak")
		healthFill.Size = UDim2.fromScale(humanoid.Health / humanoid.MaxHealth, 1)

		if state ~= "Weak" then
			stanceFill.Size = UDim2.fromScale((boss:GetAttribute("Stance") or C.Stance) / C.Stance, 1)
			status.Text = controlsText()
			setExecute(false)
			return
		end
		-- Selama lemah, bar yang sama menghitung mundur sisa waktunya.
		local left = C.WeakSeconds - (Workspace:GetServerTimeNow() - boss:GetAttribute("StateAt"))
		stanceFill.Size = UDim2.fromScale(math.clamp(left / C.WeakSeconds, 0, 1), 1)
		local armed = character ~= nil and character:FindFirstChild(SWORD) ~= nil
		local close = root ~= nil and (root.Position - bossRoot.Position).Magnitude <= C.ExecuteRange
		status.Text = if not armed
			then "Staggered: equip your sword"
			elseif not close then "Staggered: get close"
			else "Staggered"
		setExecute(alive and armed and close and left > 0)
	end

	task.spawn(function()
		while true do
			refresh()
			task.wait(0.05)
		end
	end)
end

return BossHud
