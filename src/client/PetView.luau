-- Tampilan panel pet: daftar pet dengan peluangnya, tombol telur, dan hasil menetas. Hanya menggambar
-- state dari PetMenu: tidak membaca data pemain dan tidak memanggil remote.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local HatchScene = require(script.Parent.HatchScene)
local Kit = require(script.Parent.Kit)

local THEME = Kit.THEME
local make, list, label, paragraph = Kit.make, Kit.list, Kit.label, Kit.paragraph

export type State = {
	open: boolean,
	owned: { [string]: boolean },
	equipped: string?,
	pending: number?, -- token request telur yang menunggu balasan
	message: string?,
	revealed: string?, -- pet di layar hasil; nil = daftar yang terlihat
}

export type Handlers = {
	onClose: () -> (),
	onHatch: () -> (),
	onEquip: (petId: string?) -> (),
	onBack: () -> (),
}

local SHORT = 220 -- px; di bawah ini (ponsel mendatar) adegan menetas dan teksnya berdampingan

local PetView = {}
PetView.__index = PetView

local function boostText(petId: string): string
	return `{Config.Pets[petId].CoinMultiplier}x coins you pick up`
end

function PetView.rowState(petId: string, state: State, data: Kit.DataState): (string, Kit.Kind)
	if data.failed then
		return "Unavailable", "disabled"
	elseif not data.loaded then
		return "Loading...", "disabled"
	elseif not state.owned[petId] then
		return "Locked", "disabled"
	elseif state.equipped == petId then
		return "Unequip", "choice"
	end
	return "Equip", "choice"
end

function PetView.eggState(egg, state: State, data: Kit.DataState): (string, Kit.Kind)
	if data.failed then
		return "Unavailable", "disabled"
	elseif not data.loaded then
		return "Loading...", "disabled"
	elseif state.pending then
		return "Hatching...", "disabled"
	end
	local complete = true
	for petId in egg.Odds do
		complete = complete and state.owned[petId] == true
	end
	if complete then
		return "All hatched", "owned"
	elseif data.coins < egg.Price then
		return `Need {egg.Price - data.coins} more`, "disabled"
	end
	return `Hatch: {egg.Price} coins`, "buy"
end

function PetView.new(player: Player, egg, handlers: Handlers)
	local self = setmetatable({}, PetView)
	self._egg = egg
	self._actions = {} :: { [string]: TextButton }
	self._previews = {} :: { [string]: ViewportFrame }

	local title = label("Title", THEME.textTitle, true, THEME.text, 1)
	title.Text = "Pets"
	make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = title }) -- dorong Close ke kanan
	local coins = label("Coins", THEME.textBody, true, THEME.gold, 2)
	local closeButton = Kit.button("CloseButton", 3, 88)
	closeButton.Text = "Close"
	local notice = paragraph("Notice", THEME.warning, 2)
	local rows = Kit.scroller()

	local ids = {}
	for petId in egg.Odds do
		table.insert(ids, petId)
	end
	table.sort(ids, function(a, b)
		return Config.Pets[a].Order < Config.Pets[b].Order
	end)
	for order, petId in ids do
		local pet = Config.Pets[petId]
		local name = paragraph("PetName", THEME.text, 1)
		name.TextSize = THEME.textBody
		name.FontFace = Font.new(THEME.font, Enum.FontWeight.Bold)
		name.Text = pet.Name
		local odds = paragraph("Odds", THEME.text, 2)
		odds.Text = `{egg.Odds[petId]}% chance, {pet.Rarity}`
		local boost = paragraph("Boost", THEME.textMuted, 3)
		boost.Text = boostText(petId)
		local preview = Kit.preview()
		local action = Kit.button("Action", 3, 80)
		make("Frame", {
			Name = petId,
			LayoutOrder = order,
			Size = UDim2.new(1, -10, 0, 0), -- sisakan ruang scrollbar
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = rows,
		}, {
			list(Enum.FillDirection.Horizontal, 12),
			preview,
			make("Frame", {
				Name = "Info",
				LayoutOrder = 2,
				Size = UDim2.new(),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
			}, {
				list(Enum.FillDirection.Vertical, 2),
				make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
				name,
				odds,
				boost,
			}),
			action,
		})
		action.Activated:Connect(function()
			handlers.onEquip(petId)
		end)
		self._actions[petId] = action
		self._previews[petId] = preview
	end

	local eggNote = paragraph("EggNote", THEME.textMuted, 1)
	make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = eggNote })
	local hatchButton = Kit.button("HatchButton", 2, 150)
	local footer = make("Frame", {
		Name = "Egg",
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, THEME.target),
		BackgroundTransparency = 1,
	}, { list(Enum.FillDirection.Horizontal, 12), eggNote, hatchButton })

	-- Layar hasil menggantikan daftar dan tombol telur di panel yang sama.
	local viewport = make("ViewportFrame", {
		Name = "Scene",
		LayoutOrder = 1,
		BackgroundColor3 = THEME.control,
		Ambient = Color3.fromRGB(150, 150, 150),
		LightDirection = Vector3.new(1, -1.5, 1),
	}, {
		make("UICorner", { CornerRadius = UDim.new(0, 6) }),
		make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
	})
	local resultName = paragraph("ResultName", THEME.text, 1)
	resultName.TextSize = THEME.textTitle
	resultName.FontFace = Font.new(THEME.font, Enum.FontWeight.Bold)
	local resultInfo = paragraph("ResultInfo", THEME.textMuted, 2)
	resultInfo.TextSize = THEME.textBody
	local equipButton = Kit.button("EquipButton", 1, 100)
	local backButton = Kit.button("BackButton", 2, 100)
	backButton.Text = "Back"
	local details = make("Frame", {
		Name = "Details",
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		list(Enum.FillDirection.Vertical, 8),
		resultName,
		resultInfo,
		make("Frame", {
			Name = "Buttons",
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, THEME.target),
			BackgroundTransparency = 1,
		}, { list(Enum.FillDirection.Horizontal, 12), equipButton, backButton }),
	})
	local resultLayout = list(Enum.FillDirection.Vertical, 12)
	local result = make("Frame", {
		Name = "Result",
		LayoutOrder = 3,
		Size = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
		Visible = false,
	}, {
		resultLayout,
		make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
		viewport,
		details,
	})
	local function arrange()
		local short = result.AbsoluteSize.Y < SHORT
		resultLayout.FillDirection = if short then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		viewport.Size = if short then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 0)
		details.Size = if short then UDim2.fromOffset(260, 0) else UDim2.fromScale(1, 0) -- 260 = dua tombol
	end
	result:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	arrange()

	-- 436 cukup untuk 4 baris + notice satu baris.
	self.panel = Kit.panel(436, {
		make("Frame", {
			Name = "Header",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, THEME.target),
			BackgroundTransparency = 1,
		}, { list(Enum.FillDirection.Horizontal, 12), title, coins, closeButton }),
		notice,
		rows,
		footer,
		result,
	})

	closeButton.Activated:Connect(handlers.onClose)
	hatchButton.Activated:Connect(handlers.onHatch)
	backButton.Activated:Connect(handlers.onBack)
	equipButton.Activated:Connect(function()
		handlers.onEquip(self._shown)
	end)

	self._ids = ids
	self._coins = coins
	self._notice = notice
	self._rows = rows
	self._footer = footer
	self._eggNote = eggNote
	self._hatchButton = hatchButton
	self._closeButton = closeButton
	self._result = result
	self._viewport = viewport
	self._resultName = resultName
	self._resultInfo = resultInfo
	self._equipButton = equipButton
	self._backButton = backButton
	self._shown = nil :: string? -- pet di layar hasil
	self._finished = false -- animasi selesai, nama dan tombol boleh tampil

	self.gui = make("ScreenGui", {
		Name = "PetGui",
		ResetOnSpawn = false,
		DisplayOrder = 1, -- di atas tombol sentuh LockOnControls dan CombatControls
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	}, { self.panel })
	return self
end

function PetView:render(state: State, data: Kit.DataState)
	local notice = Kit.noticeText(data)
	self.panel.Visible = state.open
	-- Sebelum daftar disembunyikan: Roblox langsung memindah fokus dari tombol telur ke tombol lain.
	self._closeButton.Selectable = not self:isHatching()
	self._coins.Text = Kit.coinsText(data)
	self._notice.Text = notice or ""
	self._notice.Visible = notice ~= nil
	self._rows.Visible = state.revealed == nil
	self._footer.Visible = state.revealed == nil
	self._result.Visible = state.revealed ~= nil

	self._eggNote.Text = state.message
		or `{self._egg.Name}. A pet you already own gives {self._egg.DuplicateRefund} coins back.`
	self._eggNote.TextColor3 = if state.message then THEME.text else THEME.textMuted
	local eggText, eggKind = PetView.eggState(self._egg, state, data)
	self._hatchButton.Text = eggText
	Kit.applyKind(self._hatchButton, eggKind)
	for petId, action in self._actions do
		local text, kind = PetView.rowState(petId, state, data)
		action.Text = text
		Kit.applyKind(action, kind)
	end

	local isEquipped = state.revealed ~= nil and state.equipped == state.revealed
	self._equipButton.Text = if isEquipped then "Equipped" else "Equip"
	Kit.applyKind(self._equipButton, if isEquipped then "owned" else "choice")
	self._equipButton.Visible = self._finished
	self._backButton.Visible = self._finished
end

-- models: folder PetModels dari server. onRevealed dipanggil setelah nama dan tombol tampil.
function PetView:showResult(models: Instance, petId: string, duplicate: boolean, onRevealed: () -> ())
	self:hideResult()
	local pet = Config.Pets[petId]
	self._shown = petId
	self._stop = HatchScene.play(
		self._viewport,
		models:FindFirstChild("Egg"):Clone(),
		models:FindFirstChild(petId):Clone(),
		function()
			self._finished = true
			self._resultName.Text = if duplicate then `Another {pet.Name}` else `You hatched {pet.Name}`
			self._resultInfo.Text = if duplicate
				then `You already own it, so {self._egg.DuplicateRefund} coins came back.`
				else `{pet.Rarity}, {boostText(petId)}`
			onRevealed()
		end
	)
end

function PetView:hideResult()
	if self._stop then
		self._stop()
		self._stop = nil
	end
	self._shown = nil
	self._finished = false
	self._resultName.Text = ""
	self._resultInfo.Text = ""
end

function PetView:setPreview(petId: string, model: Model)
	Kit.showModel(self._previews[petId], model)
end

function PetView:isHatching(): boolean
	return self._shown ~= nil and not self._finished
end

-- Target fokus gamepad: tombol utama yang aktif, atau Close.
function PetView:focusTarget(): GuiObject
	local targets = if self._result.Visible then { self._equipButton, self._backButton } else { self._hatchButton }
	if not self._result.Visible then
		for _, petId in self._ids do
			table.insert(targets, self._actions[petId])
		end
	end
	for _, target in targets do
		if target.Visible and target.Selectable then
			return target
		end
	end
	return self._closeButton
end

return PetView
