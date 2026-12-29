-- Gaya dan potongan UI yang dipakai bersama oleh toko dan panel pet.
-- Token desain. Kontras dicek dengan contrast-check.py (WCAG AA).
local THEME = {
	surface = Color3.fromHex("1B2130"),
	control = Color3.fromHex("2C3446"),
	-- Hanya untuk garis tepi: 5.25:1 di atas surface, tapi 4.07:1 di atas control (gagal untuk teks).
	stroke = Color3.fromHex("8A94A6"),
	text = Color3.fromHex("FFFFFF"),
	textMuted = Color3.fromHex("C5CCD8"),
	textDisabled = Color3.fromHex("AEB6C4"),
	gold = Color3.fromHex("F2C14E"), -- aksen: hanya untuk jumlah koin dan tombol yang membelanjakannya
	owned = Color3.fromHex("7FD49B"),
	warning = Color3.fromHex("FFB86B"),
	font = "rbxasset://fonts/families/BuilderSans.json", -- font UI Roblox sendiri
	textTitle = 22,
	textBody = 18,
	textMeta = 15,
	target = 44, -- tinggi minimum target sentuh
	preview = 64,
}

-- buy = membelanjakan koin, choice = pilihan biasa, owned = keterangan tanpa kotak.
export type Kind = "buy" | "choice" | "owned" | "disabled"

-- Bagian state yang sama di semua panel.
export type DataState = { loaded: boolean, failed: boolean, coins: number, status: string? }

local NOTICES = {
	Offline = "Offline mode: progress is not saved.",
	Locked = "Your data is in use on another server. This session is not saved.",
	Error = "Your data could not be loaded. This session is not saved.",
}

local Kit = { THEME = THEME }

function Kit.noticeText(state: DataState): string?
	if state.failed then
		return "Your data did not load. Try rejoining."
	elseif state.status == nil or state.status == "Ok" then
		return nil
	end
	return NOTICES[state.status] or "This session is not saved."
end

function Kit.coinsText(state: DataState): string
	if state.failed then
		return "Coins: -"
	elseif not state.loaded then
		return "Loading..."
	end
	return if state.coins == 1 then "1 coin" else `{state.coins} coins`
end

function Kit.make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for key, value in props do
		(inst :: any)[key] = value
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	return inst
end

function Kit.list(direction: Enum.FillDirection, gap: number): UIListLayout
	return Kit.make("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if direction == Enum.FillDirection.Horizontal
			then Enum.VerticalAlignment.Center
			else Enum.VerticalAlignment.Top,
	})
end

function Kit.padding(vertical: number, horizontal: number): UIPadding
	return Kit.make("UIPadding", {
		PaddingTop = UDim.new(0, vertical),
		PaddingBottom = UDim.new(0, vertical),
		PaddingLeft = UDim.new(0, horizontal),
		PaddingRight = UDim.new(0, horizontal),
	})
end

function Kit.label(name: string, size: number, bold: boolean, color: Color3, order: number): TextLabel
	return Kit.make("TextLabel", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(), -- AutomaticSize hanya menambah, tidak pernah mengecilkan Size bawaan
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		FontFace = Font.new(THEME.font, if bold then Enum.FontWeight.Bold else Enum.FontWeight.Regular),
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
end

-- Label yang membungkus teks: lebar penuh, tinggi mengikuti isi.
function Kit.paragraph(name: string, color: Color3, order: number): TextLabel
	local text = Kit.label(name, THEME.textMeta, false, color, order)
	text.Size = UDim2.fromScale(1, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.TextWrapped = true
	return text
end

function Kit.button(name: string, order: number, minWidth: number): TextButton
	return Kit.make("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, THEME.target),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = THEME.control,
		FontFace = Font.new(THEME.font, Enum.FontWeight.Bold),
		TextSize = THEME.textBody,
		TextColor3 = THEME.text,
		Text = "",
	}, {
		Kit.make("UICorner", { CornerRadius = UDim.new(0, 6) }),
		Kit.make("UIStroke", { Color = THEME.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		Kit.make("UISizeConstraint", { MinSize = Vector2.new(minWidth, THEME.target) }),
		Kit.padding(0, 12),
	})
end

-- Tampilan tombol berganti sesuai kind. Interactable=false mematikan klik dan
-- Selectable=false membuat fokus gamepad melewatinya.
function Kit.applyKind(action: TextButton, kind: Kind)
	local enabled = kind == "buy" or kind == "choice"
	local stroke = action:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Enabled = kind == "choice"
	action.Interactable = enabled
	action.Selectable = enabled
	action.AutoButtonColor = enabled
	action.BackgroundTransparency = if kind == "owned" then 1 else 0
	if kind == "buy" then
		action.BackgroundColor3 = THEME.gold
		action.TextColor3 = THEME.surface
	elseif kind == "choice" then
		action.BackgroundColor3 = THEME.control
		action.TextColor3 = THEME.text
	elseif kind == "owned" then
		action.TextColor3 = THEME.owned
	else
		action.BackgroundColor3 = THEME.control
		action.TextColor3 = THEME.textDisabled
	end
end

-- Panel modal di tengah layar. Layar yang lebih pendek dari maxHeight memakai skala 0.9 dan daftarnya di-scroll.
function Kit.panel(maxHeight: number, children: { Instance }): Frame
	local panel = Kit.make("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.9),
		BackgroundColor3 = THEME.surface,
		Active = true, -- klik/sentuhan di latar panel tidak tembus ke kamera dan karakter
		Visible = false,
		-- Fokus gamepad tidak keluar dari panel selama terbuka.
		SelectionGroup = true,
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
	}, {
		Kit.make("UICorner", { CornerRadius = UDim.new(0, 8) }),
		Kit.make("UISizeConstraint", { MaxSize = Vector2.new(460, maxHeight) }),
		Kit.padding(12, 12),
		Kit.list(Enum.FillDirection.Vertical, 8),
	})
	for _, child in children do
		child.Parent = panel
	end
	return panel
end

-- Daftar yang mengisi sisa tinggi panel.
function Kit.scroller(): ScrollingFrame
	return Kit.make("ScrollingFrame", {
		Name = "List",
		LayoutOrder = 3,
		Size = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = THEME.stroke,
	}, {
		Kit.list(Enum.FillDirection.Vertical, 8),
		Kit.make("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }),
	})
end

function Kit.preview(): ViewportFrame
	return Kit.make("ViewportFrame", {
		Name = "Preview",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(THEME.preview, THEME.preview),
		BackgroundColor3 = THEME.control,
		Ambient = Color3.fromRGB(150, 150, 150),
		LightDirection = Vector3.new(1, -1.5, 1),
	}, { Kit.make("UICorner", { CornerRadius = UDim.new(0, 6) }) })
end

-- model: salinan milik UI, dilihat dari depan (-Z) sedikit dari atas.
function Kit.showModel(preview: ViewportFrame, model: Model)
	local center, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = size.Magnitude / 2 / math.sin(math.rad(camera.FieldOfView / 2))
	camera.CFrame = CFrame.lookAt(center.Position + Vector3.new(0, 0.35, -1).Unit * distance, center.Position)
	camera.Parent = preview
	preview.CurrentCamera = camera
	model.Parent = preview
end

return Kit
