-- Tampilan HUD (koin, status ronde) dan toko. Hanya menggambar state yang diberikan
-- controller (init.client): tidak membaca data pemain dan tidak memanggil remote.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)

local THEME = Kit.THEME
local make, list, padding = Kit.make, Kit.list, Kit.padding
local label, paragraph, button = Kit.label, Kit.paragraph, Kit.button

export type State = {
	loaded: boolean, -- leaderstats dan Inventory sudah sampai dari server
	failed: boolean, -- data tidak sampai dalam batas waktu
	coins: number,
	owned: { [string]: boolean },
	pending: { [string]: number }, -- itemId -> token request yang menunggu balasan
	status: string?, -- atribut DataStatus dari server
	message: string?,
	open: boolean,
	keyHint: boolean,
	round: string?, -- teks dari RoundStatus.text; nil = baris disembunyikan
	covered: boolean, -- panel pet sedang terbuka di atas HUD
}

local ShopView = {}
ShopView.__index = ShopView

function ShopView.rowState(itemId: string, state: State): (string, Kit.Kind)
	local price = Config.Items[itemId].Price
	if state.failed then
		return "Unavailable", "disabled"
	elseif not state.loaded then
		return "Loading...", "disabled"
	elseif state.owned[itemId] then
		return "Owned", "owned"
	elseif state.pending[itemId] then
		return "Buying...", "disabled"
	elseif state.coins < price then
		return `Need {price - state.coins} more`, "disabled"
	end
	return "Buy", "buy"
end

export type Handlers = {
	onToggle: () -> (),
	onBuy: (itemId: string) -> (),
	onPets: () -> (),
}

function ShopView.new(parent: Instance, handlers: Handlers)
	local self = setmetatable({}, ShopView)
	self._actions = {} :: { [string]: TextButton }
	self._previews = {} :: { [string]: ViewportFrame }

	local hudCoins = label("Coins", THEME.textBody, true, THEME.gold, 1)
	local shopButton = button("ShopButton", 2, 88)
	local petsButton = button("PetsButton", 3, 88)
	local hudNotice = paragraph("Notice", THEME.warning, 2)
	hudNotice.Size = UDim2.fromOffset(280, 0)
	-- Lebar tetap sama dengan Notice; teks panjang (seri banyak pemenang) turun ke baris baru.
	local hudRound = paragraph("Round", THEME.text, 0)
	hudRound.Size = UDim2.fromOffset(280, 0)
	hudRound.TextSize = THEME.textBody
	local hud = make("Frame", {
		Name = "Hud",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = THEME.surface,
		Active = true, -- sentuhan di latar HUD tidak ikut memutar kamera
	}, {
		make("UICorner", { CornerRadius = UDim.new(0, 8) }),
		padding(8, 12),
		list(Enum.FillDirection.Vertical, 4),
		hudRound,
		make("Frame", {
			Name = "Bar",
			LayoutOrder = 1,
			Size = UDim2.new(),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, { list(Enum.FillDirection.Horizontal, 12), hudCoins, shopButton, petsButton }),
		hudNotice,
	})

	local title = label("Title", THEME.textTitle, true, THEME.text, 1)
	title.Text = "Shop"
	local panelCoins = label("Coins", THEME.textBody, true, THEME.gold, 2)
	local closeButton = button("CloseButton", 3, 88)
	closeButton.Text = "Close"
	local rows = Kit.scroller()
	local panelNotice = paragraph("Notice", THEME.warning, 2)
	local message = paragraph("Message", THEME.text, 4)
	-- Satu baris dipesan supaya daftar tidak bergeser saat pesan muncul.
	make("UISizeConstraint", { MinSize = Vector2.new(0, 20), Parent = message })
	-- 364 cukup untuk 3 baris + notice satu baris.
	local panel = Kit.panel(364, {
		make("Frame", {
			Name = "Header",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, THEME.target),
			BackgroundTransparency = 1,
		}, {
			list(Enum.FillDirection.Horizontal, 12),
			title,
			panelCoins,
			closeButton,
		}),
		panelNotice,
		rows,
		message,
	})
	make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = title }) -- dorong Close ke kanan

	local ids = {}
	for itemId in Config.Items do
		table.insert(ids, itemId)
	end
	table.sort(ids, function(a, b)
		return Config.Items[a].Order < Config.Items[b].Order
	end)
	for _, itemId in ids do
		local item = Config.Items[itemId]
		local name = paragraph("ItemName", THEME.text, 1)
		name.TextSize = THEME.textBody
		name.FontFace = Font.new(THEME.font, Enum.FontWeight.Bold)
		local perk = paragraph("Perk", THEME.textMuted, 2)
		local price = label("Price", THEME.textMeta, true, THEME.text, 3)
		name.Text = item.Name
		perk.Text = item.Perk
		price.Text = `{item.Price} coins`
		local action = button("Action", 3, 100)
		local preview = Kit.preview()
		make("Frame", {
			Name = itemId,
			LayoutOrder = item.Order,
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
				perk,
				price,
			}),
			action,
		})
		action.Activated:Connect(function()
			handlers.onBuy(itemId)
		end)
		self._actions[itemId] = action
		self._previews[itemId] = preview
	end
	self._ids = ids

	shopButton.Activated:Connect(handlers.onToggle)
	petsButton.Activated:Connect(handlers.onPets)
	closeButton.Activated:Connect(handlers.onToggle)

	self.gui = make("ScreenGui", {
		Name = "ShopGui",
		ResetOnSpawn = false, -- dibuat sekali oleh script ini; respawn tidak boleh menghapusnya
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, { hud, panel })
	self.panel = panel
	self._hud = hud
	self._hudCoins = hudCoins
	self._hudNotice = hudNotice
	self._hudRound = hudRound
	self._shopButton = shopButton
	self._petsButton = petsButton
	self._panelCoins = panelCoins
	self._panelNotice = panelNotice
	self._message = message
	self._closeButton = closeButton
	self.gui.Parent = parent
	return self
end

function ShopView:render(state: State)
	local notice = Kit.noticeText(state)
	self._hud.Visible = not state.open and not state.covered
	self.panel.Visible = state.open
	self._hudCoins.Text = Kit.coinsText(state)
	self._panelCoins.Text = Kit.coinsText(state)
	self._shopButton.Text = if state.keyHint then "Shop (B)" else "Shop"
	self._petsButton.Text = if state.keyHint then "Pets (P)" else "Pets"
	self._hudNotice.Text = notice or ""
	self._hudNotice.Visible = notice ~= nil
	self._hudRound.Text = state.round or ""
	self._hudRound.Visible = state.round ~= nil
	self._panelNotice.Text = notice or ""
	self._panelNotice.Visible = notice ~= nil
	self._message.Text = state.message or ""
	for itemId, action in self._actions do
		local text, kind = ShopView.rowState(itemId, state)
		action.Text = text
		Kit.applyKind(action, kind)
	end
end

function ShopView:setPreview(itemId: string, model: Model)
	Kit.showModel(self._previews[itemId], model)
end

-- Target fokus gamepad: tombol Buy pertama menurut urutan toko, atau Close.
function ShopView:focusTarget(): GuiObject
	for _, itemId in self._ids do
		if self._actions[itemId].Selectable then
			return self._actions[itemId]
		end
	end
	return self._closeButton
end

return ShopView
