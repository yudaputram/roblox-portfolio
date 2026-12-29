-- Menggambar pet semua pemain di client ini. Server hanya menulis atribut EquippedPet; posisi pet
-- dihitung tiap client, jadi gerakannya halus dan tidak memakai jaringan. Pet tidak punya tabrakan
-- dan tidak dibaca aturan game apa pun.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local OFFSET = CFrame.new(3, 0, 2.6) -- kanan belakang pemain
local FOLLOW_RATE = 7 -- makin besar makin rapat; sama di semua frame rate
local TURN_RATE = 9
local SNAP = 45 -- stud; lebih jauh dari ini pet langsung pindah (respawn, teleport)
local WALKING = 1 -- stud per detik
local STEP_HEIGHT = 0.5
local R6_HIPS = 2 -- HipHeight R6 selalu 0, jadi panjang kakinya ditulis di sini

type Follower = { petId: string, model: Model, position: Vector3?, facing: CFrame, phase: number }

local PetFollow = {}

local followers: { [Player]: Follower } = {}

local function remove(player: Player)
	local follower = followers[player]
	if follower then
		follower.model:Destroy()
		followers[player] = nil
	end
end

local function update(player: Player, models: Instance)
	remove(player)
	local petId = player:GetAttribute("EquippedPet")
	local template = petId and Config.Pets[petId] and models:FindFirstChild(petId)
	if template then
		followers[player] = {
			petId = petId,
			model = template:Clone(),
			position = nil,
			facing = CFrame.identity,
			phase = 0,
		}
	end
end

local function step(player: Player, follower: Follower, dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or not character:IsDescendantOf(Workspace) then
		follower.model.Parent = nil
		follower.position = nil -- muncul langsung di samping karakter berikutnya
		return
	end

	local hips = if humanoid.RigType == Enum.HumanoidRigType.R6 then R6_HIPS else humanoid.HipHeight
	local floor = root.Position - Vector3.new(0, hips + root.Size.Y / 2, 0)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local heading = if look.Magnitude > 0.01 then CFrame.lookAlong(Vector3.zero, look) else follower.facing
	local target = floor + heading * OFFSET.Position

	local position = follower.position
	if not position or (target - position).Magnitude > SNAP then
		position = target
		follower.facing = heading
	end
	local moved = (position :: Vector3):Lerp(target, 1 - math.exp(-FOLLOW_RATE * dt))
	local travel = (moved - position :: Vector3) * Vector3.new(1, 0, 1)
	local walking = travel.Magnitude > WALKING * dt
	-- Saat berjalan pet menghadap arah geraknya, saat diam menghadap arah pemain.
	local wanted = if walking then CFrame.lookAlong(Vector3.zero, travel) else heading
	follower.facing = follower.facing:Lerp(wanted, 1 - math.exp(-TURN_RATE * dt))
	follower.position = moved

	local hover = Config.Pets[follower.petId].Hover
	follower.phase += dt * (if walking and hover == 0 then 11 else 2.4)
	local lift = if hover > 0
		then hover + math.sin(follower.phase) * 0.25
		elseif walking then math.abs(math.sin(follower.phase)) * STEP_HEIGHT
		else 0
	follower.model:PivotTo(CFrame.new(moved + Vector3.new(0, lift, 0)) * follower.facing)
	follower.model.Parent = Workspace
end

function PetFollow.start()
	local models = ReplicatedStorage:WaitForChild("PetModels") -- datang setelah server selesai membuat mesh
	local function add(player: Player)
		player:GetAttributeChangedSignal("EquippedPet"):Connect(function()
			update(player, models)
		end)
		update(player, models)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(remove)
	for _, player in Players:GetPlayers() do
		add(player)
	end
	RunService.RenderStepped:Connect(function(dt: number)
		for player, follower in followers do
			step(player, follower, dt)
		end
	end)
end

return PetFollow
