-- Pedang di client: saat pemain mengayun, usulkan target terdekat ke server; saat tombol
-- tangkis ditahan, kirim niatnya. Server yang memutuskan kena, combo, dan tangkisan.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local SWORD = "Pedang" -- nama Tool yang dibuat server (Combat.luau)

local Sword = {}

-- Model hidup terdekat dalam jangkauan, atau nil. Hanya usulan: server mengecek ulang semuanya.
function Sword.pickTarget(character: Model): Model?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local best, bestDistance = nil, math.huge
	for _, part in Workspace:GetPartBoundsInRadius(root.Position, Config.Combat.Range, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local targetRoot = model and model:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and targetRoot and targetRoot:IsA("BasePart") then
			local distance = (targetRoot.Position - root.Position).Magnitude
			if distance <= Config.Combat.Range and distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end
	return best
end

-- Tombol sentuh di kiri tombol lompat bawaan. Hanya terlihat di layar sentuh saat pedang dipegang.
local function makeBlockButton(playerGui: Instance): TextButton
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatControls"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local button = Instance.new("TextButton")
	button.Name = "BlockButton"
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -180, 1, -24)
	button.Size = UDim2.fromOffset(76, 76)
	button.BackgroundColor3 = Color3.fromHex("1B2130")
	button.BackgroundTransparency = 0.15
	button.TextColor3 = Color3.fromHex("FFFFFF")
	button.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	button.TextSize = 18
	button.Text = "Block"
	button.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromHex("8A94A6")
	stroke.Thickness = 2
	stroke.Parent = button
	button.Parent = gui
	gui.Parent = playerGui
	return button
end

-- F di keyboard, L2 di gamepad (R2 sudah menyerang), tombol di layar sentuh. Mengembalikan fungsi
-- untuk memberi tahu apakah pedang sedang dipegang; tanpa pedang, tombolnya tidak diambil.
local function bindBlock(player: Player, block: RemoteEvent): (boolean) -> ()
	local button = makeBlockButton(player:WaitForChild("PlayerGui"))
	local context = Instance.new("InputContext")
	context.Name = "Combat"
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "Block"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	for name, props in
		{
			Keyboard = { KeyCode = Enum.KeyCode.F },
			Gamepad = { KeyCode = Enum.KeyCode.ButtonL2 },
			Touch = { UIButton = button },
		} :: { [string]: any }
	do
		local binding = Instance.new("InputBinding")
		binding.Name = name
		for key, value in props do
			(binding :: any)[key] = value
		end
		binding.Parent = action
	end
	action.StateChanged:Connect(function(held: boolean)
		block:FireServer(held)
	end)
	context.Parent = ReplicatedStorage

	local function updateButton()
		button.Visible = context.Enabled and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
	return function(equipped: boolean)
		context.Enabled = equipped
		updateButton()
	end
end

function Sword.start(player: Player, attack: RemoteEvent, block: RemoteEvent)
	local setEquipped = bindBlock(player, block)
	-- Pedang baru dibuat tiap spawn; satu koneksi per Tool walau dipegang dan dilepas berkali-kali.
	local hooked = setmetatable({}, { __mode = "k" }) :: { [Instance]: boolean }
	local function hook(child: Instance)
		if not (child:IsA("Tool") and child.Name == SWORD) then
			return
		end
		setEquipped(true)
		if not hooked[child] then
			hooked[child] = true
			child.Unequipped:Connect(function()
				setEquipped(false)
			end)
			child.Activated:Connect(function()
				local character = player.Character
				if character then
					-- nil berarti ayunan meleset; server tetap memainkan animasi dan cooldown.
					attack:FireServer(Sword.pickTarget(character))
				end
			end)
		end
	end
	-- Karakter lama tidak di-Destroy saat respawn (diukur Hari 9), jadi koneksinya diputus sendiri.
	local childAdded: RBXScriptConnection? = nil
	local function onCharacter(character: Model)
		if childAdded then
			childAdded:Disconnect()
		end
		setEquipped(false)
		childAdded = character.ChildAdded:Connect(hook) -- Tool pindah ke karakter saat dipegang
		for _, child in character:GetChildren() do
			hook(child)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

return Sword
