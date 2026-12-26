-- Arena tempat boneka latihan berdiri. Hanya latar: aturan pertarungan tidak membaca apa pun di sini.
local Workspace = game:GetService("Workspace")

local Visuals = require(script.Parent.Visuals)

local CENTER = CFrame.new(0, 0, -32) -- titik tengah Config.Combat.Dummies, tepi depannya dekat titik spawn
local RADIUS = 20
local FENCES = 20 -- satu ruas pagar 6,28 stud, jadi 20 ruas menutup lingkaran beradius 20
local GATE = 1 -- ruas kosong di kiri dan kanan ruas tengah yang menghadap titik spawn

local Arena = {}

function Arena.build()
	local folder = Instance.new("Folder")
	folder.Name = "Arena"

	local function place(name: string, cframe: CFrame)
		local part = Visuals.clone(name, CENTER * cframe)
		if part then
			part.Anchored = true
			part.Parent = folder
		end
	end

	-- Sudut 0 = arah titik spawn (+Z).
	local function around(angle: number, radius: number): CFrame
		return CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius)
	end

	place("ArenaFloor", CFrame.identity)
	for i = GATE + 1, FENCES - GATE - 1 do
		place("ArenaFence", around(i / FENCES * 2 * math.pi, RADIUS))
	end
	for _, degrees in { 130, 162, 198, 230 } do
		place("ArenaBanner", around(math.rad(degrees), RADIUS - 1.5))
	end
	for _, degrees in { 108, 114.5, 250 } do
		place("ArenaBarrel", around(math.rad(degrees), RADIUS - 2))
	end
	folder.Parent = Workspace
end

return Arena
