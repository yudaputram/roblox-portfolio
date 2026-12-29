-- Telur di dekat titik spawn, dan model pet untuk client. Hanya tampilan: telur di dunia membuka panel
-- yang sama dengan tombol HUD, dan pembelian tetap lewat Pets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Visuals = require(script.Parent.Visuals)

local NEST = CFrame.new(18, 0, -2) * CFrame.Angles(0, math.pi / 2, 0) -- muka sarang ke titik spawn
local EGG_HEIGHT = 1.5 -- dasar telur di atas lantai

local PetDisplay = {}

local function makeModel(name: string, meshes: { string }): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, mesh in meshes do
		local part = Visuals.clone(mesh, CFrame.identity)
		if part then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Parent = model
		end
	end
	model.WorldPivot = CFrame.identity -- titik nol aset, bukan titik tengah part
	return model
end

function PetDisplay.build()
	local egg = makeModel("Egg", { "EggBottom", "EggTop" })

	-- Titik nol mesh sarang ada di lantai, jadi separuh bawah balok ini terkubur.
	local nest = Instance.new("Part")
	nest.Name = "EggNest"
	nest.Size = Vector3.new(5, 3, 5)
	nest.CFrame = NEST
	nest.Anchored = true
	Visuals.attach("EggNest", nest)
	local onNest = egg:Clone()
	onNest:PivotTo(NEST * CFrame.new(0, EGG_HEIGHT, 0))
	onNest.Parent = nest

	local front = Instance.new("Attachment")
	front.Name = "Front"
	front.Position = Vector3.new(0, 3.4, -1.6)
	front.Parent = nest
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenEgg" -- dikenali client dari nama ini
	prompt.ObjectText = Config.Eggs.MeadowEgg.Name
	prompt.ActionText = "See odds"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false -- titiknya di dalam mesh telur
	prompt.Parent = front

	local models = Instance.new("Folder")
	models.Name = "PetModels"
	for petId, pet in Config.Pets do
		makeModel(petId, { pet.Mesh }).Parent = models
	end
	egg.Parent = models
	nest.Parent = Workspace
	models.Parent = ReplicatedStorage
end

return PetDisplay
