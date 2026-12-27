-- Tampilan buatan Blender (tools/blender/aset.py). Data di ServerStorage.Assets dijadikan mesh saat
-- server mulai, tanpa unggahan. Aturan pertarungan dan toko tidak pernah membaca mesh ini.
local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local Visuals = {}

type MeshData = { Center: { number }, Points: { { number } }, Colors: { { number } }, Triangles: { { number } } }
type Template = { part: MeshPart, center: Vector3 }

local templates: { [string]: Template } = {}

local function build(name: string, data: MeshData): Template
	local mesh = AssetService:CreateEditableMesh()
	local points, vertices, colors = {}, {}, {}
	for i, p in data.Points do
		points[i] = Vector3.new(p[1], p[2], p[3])
		vertices[i] = mesh:AddVertex(points[i])
	end
	for i, c in data.Colors do
		colors[i] = mesh:AddColor(Color3.new(c[1], c[2], c[3]), 1)
	end
	for _, t in data.Triangles do
		local a, b, c = points[t[1]], points[t[2]], points[t[3]]
		-- Satu normal per segitiga: sisi low-poly tetap datar.
		local normal = mesh:AddNormal((b - a):Cross(c - a).Unit)
		local face = mesh:AddTriangle(vertices[t[1]], vertices[t[2]], vertices[t[3]])
		mesh:SetFaceNormals(face, { normal, normal, normal })
		mesh:SetFaceColors(face, { colors[t[4]], colors[t[4]], colors[t[4]] })
	end
	-- Content dari EditableMesh langsung tidak direplikasi ke client; hasil fungsi ini iya.
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(result == Enum.CreateContentResult.Success, tostring(result))
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name = name
	part.Color = Color3.new(1, 1, 1) -- dikalikan dengan warna di mesh
	part.Material = Enum.Material.SmoothPlastic
	mesh:Destroy()
	return { part = part, center = Vector3.new(data.Center[1], data.Center[2], data.Center[3]) }
end

-- Yield. Gagal (misalnya izin Mesh API mati di place yang sudah publish) hanya menghilangkan
-- tampilan: part logika tetap terlihat dan pertarungan tetap jalan.
function Visuals.load()
	for _, module in ServerStorage.Assets:GetChildren() do
		local ok, result = pcall(build, module.Name, require(module) :: any)
		if ok then
			templates[module.Name] = result
		else
			warn(`[Visuals] {module.Name} tidak bisa dibuat: {result}`)
		end
	end
end

-- cframe = letak titik nol aset, bukan titik tengah mesh.
function Visuals.clone(name: string, cframe: CFrame): MeshPart?
	local template = templates[name]
	if not template then
		return nil
	end
	local part = template.part:Clone()
	part.CFrame = cframe * CFrame.new(template.center)
	return part
end

function Visuals.attach(name: string, base: BasePart)
	local part = Visuals.clone(name, base.CFrame)
	if not part then
		return
	end
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	-- Bukan WeldConstraint: jaraknya baru dicatat saat masuk dunia, sesudah AddAccessory memindah base.
	local weld = Instance.new("Weld")
	weld.Part0 = base
	weld.Part1 = part
	weld.C0 = base.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	part.Parent = base
	base.Transparency = 1
end

-- Pedang: genggaman di titik nol base, bilah ke arah -Z. Trail dinyalakan client saat mengayun.
function Visuals.attachSword(base: BasePart)
	Visuals.attach("Sword", base)
	local inner = Instance.new("Attachment")
	inner.Name = "TrailInner"
	inner.Position = Vector3.new(0, 0, -1.6)
	inner.Parent = base
	local outer = Instance.new("Attachment")
	outer.Name = "TrailOuter"
	outer.Position = Vector3.new(0, 0, -4.2)
	outer.Parent = base
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = inner
	trail.Attachment1 = outer
	trail.Lifetime = 0.16
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.LightEmission = 0.6
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = base
end

return Visuals
