-- Kios di dekat titik spawn dan model item untuk pratinjau di UI. Hanya tampilan: membuka toko
-- dari sini sama dengan menekan tombol di HUD, dan pembelian tetap lewat Shop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Visuals = require(script.Parent.Visuals)

local KIOSK = CFrame.new(-19, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0) -- muka kios ke titik spawn
local COUNTER = Vector3.new(0, 3.2, -1.2) -- permukaan meja, relatif terhadap kios
local ITEM_GAP = 3 -- stud antar item di meja
local PAIR_GAP = 1.2 -- stud antara sepatu kiri dan kanan

local ShopDisplay = {}

local function makeItemModel(itemId: string, item): Model
	local model = Instance.new("Model")
	model.Name = itemId
	local turn = CFrame.Angles(0, math.rad(item.DisplayTurn), 0)
	for i in item.Attachments do -- item berpasangan (sepatu) punya dua titik pasang
		local offset = (i - (#item.Attachments + 1) / 2) * PAIR_GAP
		local part = Visuals.clone(item.Mesh, turn * CFrame.new(offset, 0, 0))
		if part then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Parent = model
		end
	end
	-- Bawaannya ikut arah part, jadi DisplayTurn hilang saat model dipindah ke meja.
	model.WorldPivot = CFrame.new((model:GetBoundingBox()).Position)
	return model
end

function ShopDisplay.build()
	-- Titik nol mesh kios ada di lantai, jadi separuh bawah balok ini terkubur.
	local kiosk = Instance.new("Part")
	kiosk.Name = "ShopKiosk"
	kiosk.Size = Vector3.new(10, 14, 4.4)
	kiosk.CFrame = KIOSK
	kiosk.Anchored = true
	Visuals.attach("ShopKiosk", kiosk)

	local front = Instance.new("Attachment")
	front.Name = "Front"
	front.Position = Vector3.new(0, 4, -2.2)
	front.Parent = kiosk
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenShop" -- dikenali client dari nama ini
	prompt.ObjectText = "Shop"
	prompt.ActionText = "Open"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false -- titiknya menempel di balok kios sendiri
	prompt.Parent = front

	local previews = Instance.new("Folder")
	previews.Name = "ItemModels"
	for itemId, item in Config.Items do
		local model = makeItemModel(itemId, item)
		local onCounter = model:Clone()
		local height = onCounter:GetExtentsSize().Y
		onCounter:PivotTo(KIOSK * CFrame.new(COUNTER + Vector3.new((2 - item.Order) * ITEM_GAP, height / 2, 0)))
		onCounter.Parent = kiosk
		model.Parent = previews
	end
	kiosk.Parent = Workspace
	previews.Parent = ReplicatedStorage
end

return ShopDisplay
