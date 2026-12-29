-- Satu aksi untuk keyboard, gamepad, dan tombol di layar, plus gaya tombol yang sama di semua HUD.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FONT = "rbxasset://fonts/families/BuilderSans.json"

local Controls = {}

Controls.SURFACE = Color3.fromHex("1B2130")
Controls.STROKE = Color3.fromHex("8A94A6")
Controls.TEXT = Color3.fromHex("FFFFFF")
Controls.GOLD = Color3.fromHex("F2C14E")
Controls.BOLD = Font.new(FONT, Enum.FontWeight.Bold)
Controls.HEAVY = Font.new(FONT, Enum.FontWeight.Heavy)

function Controls.screen(player: Player, name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function Controls.make(class: string, props: { [string]: any }): any
	local instance = Instance.new(class) :: any
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	instance.Parent = props.Parent
	return instance
end

function Controls.button(parent: Instance, name: string, text: string, size: UDim2, corner: UDim): TextButton
	local button = Controls.make("TextButton", {
		Name = name,
		Size = size,
		BackgroundColor3 = Controls.SURFACE,
		BackgroundTransparency = 0.15,
		TextColor3 = Controls.TEXT,
		FontFace = Controls.BOLD,
		TextSize = 18,
		Text = text,
		Visible = false,
		Parent = parent,
	})
	Controls.make("UICorner", { CornerRadius = corner, Parent = button })
	Controls.make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Controls.STROKE,
		Thickness = 2,
		Parent = button,
	})
	return button
end

-- Tombol bulat yang hanya terlihat di layar sentuh; position = sudut kanan bawahnya.
function Controls.touchButton(parent: Instance, name: string, text: string, position: UDim2): TextButton
	local button = Controls.button(parent, name, text, UDim2.fromOffset(76, 76), UDim.new(1, 0))
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = position
	button:SetAttribute("TouchOnly", true)
	return button
end

-- Nama tombol untuk perangkat yang sedang dipakai, atau nil di layar sentuh.
function Controls.hint(keyboard: string, gamepad: string): string?
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return nil
	end
	return if preferred == Enum.PreferredInput.KeyboardAndMouse then keyboard else gamepad
end

-- Mengembalikan fungsi untuk menyalakan dan mematikan aksi beserta tombolnya. Tanpa button, tombol
-- layarnya diurus pemanggil.
function Controls.bind(
	name: string,
	keyboard: Enum.KeyCode?,
	gamepad: Enum.KeyCode,
	button: TextButton?,
	onChanged: (boolean) -> ()
): (boolean) -> ()
	local context = Instance.new("InputContext")
	context.Name = name
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	Controls.make("InputBinding", { Name = "Keyboard", KeyCode = keyboard, Parent = action })
	Controls.make("InputBinding", { Name = "Gamepad", KeyCode = gamepad, Parent = action })
	Controls.make("InputBinding", { Name = "Button", UIButton = button, Parent = action })
	action.StateChanged:Connect(onChanged)
	context.Parent = ReplicatedStorage

	local function updateButton()
		if not button then
			return
		end
		button.Visible = context.Enabled
			and (not button:GetAttribute("TouchOnly") or UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
	return function(enabled: boolean)
		if context.Enabled ~= enabled then
			context.Enabled = enabled
			updateButton()
		end
	end
end

return Controls
