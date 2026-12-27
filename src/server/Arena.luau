-- Arena boneka latihan dan arena boss. Hanya latar: aturan pertarungan tidak membaca apa pun di sini.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Visuals = require(script.Parent.Visuals)

local CENTER = CFrame.new(0, 0, -32) -- titik tengah Config.Combat.Dummies, tepi depannya dekat titik spawn
local RADIUS = 20
local BOSS_CENTER = CFrame.new(Config.Boss.Position * Vector3.new(1, 0, 1))
local BOSS_RADIUS = Config.Boss.ArenaRadius
-- Satu ruas pagar 6,28 stud, jadi jumlah ruas yang menutup lingkaran sama dengan radiusnya.
local GATE = 1 -- ruas kosong di kiri dan kanan ruas tengah yang menghadap titik spawn

local Arena = {}

-- Sudut 0 = arah titik spawn (+Z).
local function around(angle: number, radius: number): CFrame
	return CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius)
end

function Arena.build()
	local folder = Instance.new("Folder")
	folder.Name = "Arena"

	local function place(name: string, cframe: CFrame)
		local part = Visuals.clone(name, cframe)
		if part then
			part.Anchored = true
			part.Parent = folder
		end
	end
	local function fence(center: CFrame, radius: number)
		for i = GATE + 1, radius - GATE - 1 do
			place("ArenaFence", center * around(i / radius * 2 * math.pi, radius))
		end
	end

	place("ArenaFloor", CENTER)
	fence(CENTER, RADIUS)
	for _, degrees in { 130, 162, 198, 230 } do
		place("ArenaBanner", CENTER * around(math.rad(degrees), RADIUS - 1.5))
	end
	for _, degrees in { 108, 114.5, 250 } do
		place("ArenaBarrel", CENTER * around(math.rad(degrees), RADIUS - 2))
	end

	place("BossFloor", BOSS_CENTER)
	fence(BOSS_CENTER, BOSS_RADIUS)
	for _, degrees in { 19.5, 340.5 } do -- menutup ujung pagar di gerbang
		place("BossPillar", BOSS_CENTER * around(math.rad(degrees), BOSS_RADIUS))
	end
	for _, degrees in { 80, 128, 180, 232, 280 } do
		place("BossPillar", BOSS_CENTER * around(math.rad(degrees), BOSS_RADIUS + 2.5))
	end
	folder.Parent = Workspace
end

return Arena
