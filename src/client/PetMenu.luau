-- Panel pet: membuka dan menutup, mengirim permintaan, dan membaca cermin dari server. Tidak pernah
-- menentukan hasil undian atau mengubah kepemilikan; keputusan tetap di server.
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Controls = require(script.Parent.Controls)
local Kit = require(script.Parent.Kit)
local PetView = require(script.Parent.PetView)

local EGG = "MeadowEgg"
local REPLY_TIMEOUT = 3 -- detik; server tidak membalas request yang kena rate limit
local LOAD_TIMEOUT = 60

local PetMenu = {}

local function usesDirectionalFocus(): boolean
	local preferred = UserInputService.PreferredInput
	return preferred == Enum.PreferredInput.Gamepad or preferred == Enum.PreferredInput.MicroGamepad
end

-- data: state milik init.client (koin dan status data), dibaca saja. onOpenChanged dipanggil sebelum
-- panel berubah, supaya HUD dan toko menyesuaikan diri.
function PetMenu.start(player: Player, remotes: Instance, data: Kit.DataState, onOpenChanged: (boolean) -> ())
	local hatchEgg = remotes:WaitForChild("HatchEgg") :: RemoteEvent
	local hatchResult = remotes:WaitForChild("HatchResult") :: RemoteEvent
	local equipPet = remotes:WaitForChild("EquipPet") :: RemoteEvent
	local egg = Config.Eggs[EGG]

	local menu = {}
	local state: PetView.State = {
		open = false,
		owned = {},
		equipped = player:GetAttribute("EquippedPet"),
		pending = nil,
		message = nil,
		revealed = nil,
	}
	local view
	local models: Instance? = nil
	local nextToken = 0
	local setCloseBinding

	-- navigating: pemain sudah memakai fokus tombol, walau PreferredInput bukan gamepad.
	local function focus(navigating: boolean?)
		task.spawn(function()
			RunService.RenderStepped:Wait() -- target harus sudah tergambar supaya bisa dipilih
			if state.open and (navigating or usesDirectionalFocus()) then
				GuiService.SelectedObject = view:focusTarget()
			end
		end)
	end

	function menu.render()
		view:render(state, data)
		if state.pending or view:isHatching() then
			return -- fokus diam di tombol telur, supaya A yang ditekan berulang tidak mengenai tombol lain
		end
		-- Tombol yang sedang dipilih gamepad bisa jadi nonaktif.
		local selected = GuiService.SelectedObject
		if state.open and selected and selected:IsDescendantOf(view.panel) and not selected.Selectable then
			GuiService.SelectedObject = view:focusTarget()
		end
	end

	local function setOpen(open: boolean)
		if state.open == open or not view.gui.Enabled then
			return -- cutscene boss mematikan semua ScreenGui, dan tombol P tidak boleh menembusnya
		end
		onOpenChanged(open)
		state.open = open
		state.message = nil
		state.revealed = nil
		view:hideResult()
		ProximityPromptService.Enabled = not open -- E dan ButtonX tidak menembus panel
		setCloseBinding(open)
		menu.render()
		if open then
			focus()
		elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(view.panel) then
			GuiService.SelectedObject = nil
		end
	end

	function menu.toggle()
		setOpen(not state.open)
	end

	function menu.close()
		setOpen(false)
	end

	local function hatch()
		local _, kind = PetView.eggState(egg, state, data)
		if kind ~= "buy" then
			return -- tombol nonaktif: jangan kirim apa pun walau event tetap terpicu
		end
		nextToken += 1
		local token = nextToken
		state.pending = token
		state.message = nil
		menu.render()
		hatchEgg:FireServer(EGG)
		task.delay(REPLY_TIMEOUT, function()
			-- Token beda berarti balasan sudah datang atau ada request yang lebih baru.
			if state.pending == token then
				state.pending = nil
				state.message = "No reply from the server. Try again."
				menu.render()
			end
		end)
	end

	view = PetView.new(player, egg, {
		onClose = menu.close,
		onHatch = hatch,
		onEquip = function(petId: string?)
			-- Tampilan baru berubah saat atribut EquippedPet dari server berubah.
			equipPet:FireServer(if petId == state.equipped then nil else petId)
		end,
		onBack = function()
			local navigating = GuiService.SelectedObject ~= nil
			state.revealed = nil
			view:hideResult()
			menu.render()
			focus(navigating)
		end,
	})

	hatchResult.OnClientEvent:Connect(function(reason: string, petId: string?)
		state.pending = nil
		if (reason == "Ok" or reason == "Duplicate") and petId and models and state.open then
			local navigating = GuiService.SelectedObject ~= nil
			state.revealed = petId
			view:showResult(models, petId, reason == "Duplicate", function()
				menu.render()
				focus(navigating)
			end)
		elseif reason == "NotEnoughCoins" then
			state.message = "Not enough coins for this egg."
		end
		menu.render()
	end)

	-- P di keyboard, DPadLeft di gamepad. Selama panel terbuka DPad memindah fokus, jadi gamepad
	-- menutupnya dengan ButtonB atau tombol Close.
	Controls.bind("TogglePets", Enum.KeyCode.P, Enum.KeyCode.DPadLeft, nil, function(pressed)
		if pressed and not (state.open and usesDirectionalFocus()) then
			menu.toggle()
		end
	end)(true)
	setCloseBinding = Controls.bind("ClosePets", nil, Enum.KeyCode.ButtonB, nil, function(pressed)
		if pressed then
			menu.close()
		end
	end)

	-- Telur di dunia membuka panel yang sama dengan tombol HUD.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Name == "OpenEgg" then
			setOpen(true)
		end
	end)

	player:GetAttributeChangedSignal("EquippedPet"):Connect(function()
		state.equipped = player:GetAttribute("EquippedPet")
		menu.render()
	end)

	task.spawn(function()
		local owned = player:WaitForChild("Pets", LOAD_TIMEOUT)
		if not owned then
			return -- init.client sudah menampilkan pesan gagal memuat
		end
		owned.ChildAdded:Connect(function(child)
			state.owned[child.Name] = true
			menu.render()
		end)
		for _, child in owned:GetChildren() do
			state.owned[child.Name] = true
		end
		menu.render()
	end)

	-- Datang setelah server selesai membuat mesh. Tanpa Mesh API modelnya kosong, panel tetap jalan.
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("PetModels")
		for petId in egg.Odds do
			view:setPreview(petId, folder:WaitForChild(petId):Clone())
		end
		folder:WaitForChild("Egg")
		models = folder
	end)

	menu.render()
	return menu
end

return PetMenu
