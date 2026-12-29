-- Animasi menetas di dalam ViewportFrame. Hasil undian sudah disimpan server sebelum ini diputar,
-- jadi menutup panel di tengah animasi tidak menghilangkan pet.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local WOBBLE = 1.2 -- detik telur bergoyang makin kencang
local OPEN = 0.35 -- detik kedua separuh telur menjauh
local GROW = 0.45 -- detik pet membesar, mulai saat telur terbuka
local START_SCALE = 0.2
local FOV = 40

local HatchScene = {}

-- Membesar sedikit melewati ukuran akhir, lalu kembali.
local function easeOutBack(t: number): number
	local u = t - 1
	return 1 + 2.4 * u * u * u + 1.4 * u * u
end

-- egg: Model berisi EggTop dan EggBottom. onRevealed dipanggil sekali saat pet terlihat penuh.
-- Mengembalikan fungsi untuk menghentikan animasi dan membuang modelnya.
function HatchScene.play(viewport: ViewportFrame, egg: Model, pet: Model, onRevealed: () -> ()): () -> ()
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 2.6, -6.6), Vector3.new(0, 1.35, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	-- FieldOfView diukur vertikal. Di viewport yang lebih tinggi daripada lebar, sayap pet terpotong.
	local function fit()
		local size = viewport.AbsoluteSize
		local aspect = if size.X > 0 and size.Y > 0 then math.min(size.X / size.Y, 1) else 1
		camera.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(FOV / 2)) / aspect))
	end
	fit()
	local resized = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local connection: RBXScriptConnection? = nil
	local function stop()
		resized:Disconnect()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		egg:Destroy()
		pet:Destroy()
		camera:Destroy()
	end

	pet:PivotTo(CFrame.identity)
	if GuiService.ReducedMotionEnabled then
		pet.Parent = viewport
		onRevealed()
		return stop
	end

	egg:PivotTo(CFrame.identity)
	egg.Parent = viewport
	local halves = {}
	for _, name in { "EggTop", "EggBottom" } do
		local part = egg:FindFirstChild(name) :: BasePart?
		if part then -- tanpa Mesh API separuh telur tidak ada; pet tetap ditampilkan
			table.insert(halves, { part = part, home = part.CFrame, up = if name == "EggTop" then 1 else -1 })
		end
	end
	local elapsed, revealed = 0, false
	connection = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		if elapsed < WOBBLE then
			local swing = math.sin(elapsed * 20) * math.rad(2 + 12 * elapsed / WOBBLE)
			egg:PivotTo(CFrame.Angles(0, 0, swing))
			return
		end
		local open = math.min((elapsed - WOBBLE) / OPEN, 1)
		for _, half in halves do
			half.part.CFrame = CFrame.new(0, half.up * 2.6 * open, 0)
				* CFrame.Angles(open * half.up * 0.9, 0, 0)
				* half.home
			half.part.Transparency = open
		end
		if not pet.Parent then
			pet.Parent = viewport
		end
		local grow = math.min((elapsed - WOBBLE) / GROW, 1)
		pet:ScaleTo(START_SCALE + (1 - START_SCALE) * easeOutBack(grow))
		pet:PivotTo(CFrame.Angles(0, math.sin(math.max(elapsed - WOBBLE - GROW, 0) * 1.2) * 0.5, 0))
		if grow == 1 and not revealed then
			revealed = true
			onRevealed()
		end
	end)
	return stop
end

return HatchScene
