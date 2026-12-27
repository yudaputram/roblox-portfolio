-- Memasang item yang dimiliki pemain ke karakternya. Hanya server yang memanggil ini, dengan isi
-- Inventory dari PlayerData, jadi item yang tampil di karakter selalu item yang sudah dibayar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Visuals = require(script.Parent.Visuals)

-- Awalan supaya tidak tertukar dengan aksesori avatar yang kebetulan bernama sama.
local PREFIX = "ShopItem_"

local Equipment = {}
Equipment.__index = Equipment
Equipment.PREFIX = PREFIX

function Equipment.new(playerData)
	local self = setmetatable({}, Equipment)
	self._playerData = playerData
	self._characterAdded = {} :: { [Player]: RBXScriptConnection }
	return self
end

-- Accessory menempel lewat Attachment bernama sama di badan, jadi berlaku untuk R6 dan R15.
local function makeAccessory(itemId: string, mesh: string, attachmentName: string): Accessory
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	local attachment = Instance.new("Attachment")
	attachment.Name = attachmentName
	attachment.Parent = handle
	Visuals.attach(mesh, handle)
	local accessory = Instance.new("Accessory")
	accessory.Name = PREFIX .. itemId
	handle.Parent = accessory
	return accessory
end

-- Aman dipanggil berulang: item yang sudah terpasang di karakter ini dilewati.
function Equipment.apply(player: Player, inventory: { [string]: boolean })
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return -- belum spawn; addPlayer memasangnya saat karakter muncul
	end
	for itemId in inventory do
		local item = Config.Items[itemId]
		if item and not character:FindFirstChild(PREFIX .. itemId) then
			for _, attachmentName in item.Attachments do
				humanoid:AddAccessory(makeAccessory(itemId, item.Mesh, attachmentName))
			end
			for property, value in item.Humanoid do
				(humanoid :: any)[property] = value
			end
		end
	end
end

-- Karakter bisa muncul sebelum atau sesudah data termuat. Kalau sebelum, PlayerData memanggil
-- apply lewat onChanged begitu load selesai.
function Equipment:addPlayer(player: Player)
	local function onCharacter()
		local data = self._playerData:get(player)
		if data then
			Equipment.apply(player, data.Inventory)
		end
	end
	self._characterAdded[player] = player.CharacterAdded:Connect(onCharacter)
	onCharacter()
end

function Equipment:removePlayer(player: Player)
	local connection = self._characterAdded[player]
	if connection then
		connection:Disconnect()
		self._characterAdded[player] = nil
	end
end

return Equipment
