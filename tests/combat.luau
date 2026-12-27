-- Tes combat: combo, tangkisan, dorongan, jangkauan, spam, dan pemain lawan pemain. Memakai karakter
-- pemain yang sedang Play, jauh dari arena. Cara jalan sama dengan tests/shop.luau:
-- require(game.ServerStorage.Tests.combat)()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- modules: folder berisi modul server. Bawaan = modul game yang sedang jalan.
return function(modules: any?): string
	modules = modules or (ServerScriptService:FindFirstChild("Combat", true) :: any).Parent
	local Combat = require(modules.Combat) :: any
	local C = require(ReplicatedStorage.Shared.Config).Combat
	local p = Players:GetPlayers()[1] :: any
	local pass, fail = 0, {}
	local function eq(name, got, want)
		if got == want then
			pass += 1
		else
			table.insert(fail, `{name}: {got} ~= {want}`)
		end
	end
	local ch = p.Character
	local hum, root = ch.Humanoid, ch.HumanoidRootPart
	local ff = ch:FindFirstChildOfClass("ForceField")
	if ff then
		ff:Destroy()
	end
	for _, o in ch:GetChildren() do
		if o:IsA("Tool") then
			o.Parent = p.Backpack
		end
	end
	local sword = p.Backpack:FindFirstChild("Pedang")
	local base = CFrame.new(200, 3, 200) -- jauh dari boneka asli
	root.Anchored = true
	root.CFrame = base
	hum.Health = 100
	ch:SetAttribute("Blocking", nil)
	local made = {}
	local function dummy(offset, tag)
		local m = Instance.new("Model")
		local r = Instance.new("Part")
		r.Name = "HumanoidRootPart"
		r.Size = Vector3.new(2, 2, 1)
		r.Anchored = true
		r.CFrame = base * CFrame.new(offset)
		r.Parent = m
		local h = Instance.new("Humanoid")
		h.RequiresNeck = false
		h.Parent = m
		m.PrimaryPart = r
		if tag ~= false then
			m:AddTag("CombatDummy")
		end
		m.Parent = workspace
		table.insert(made, m)
		return m, h, r
	end
	local coins, fx = 0, {}
	local function new()
		coins, fx = 0, {}
		return Combat.new({
			addCoins = function(_, who, n)
				if who == p then
					coins += n
				end
			end,
		}, function(kind, model, ...)
			table.insert(fx, { kind, model, ... })
		end)
	end
	local function kinds()
		local t = {}
		for _, f in fx do
			table.insert(t, f[1])
		end
		return table.concat(t, ",")
	end
	local function push(r)
		local a = r:FindFirstChild("Knockback")
		return a and a:FindFirstChildOfClass("LinearVelocity")
	end
	local near = Vector3.new(0, 0, -5)
	local cd = C.Cooldown + 1e-6

	-- pedang belum dipegang
	local c = new()
	local d, dh, dr = dummy(near)
	eq("belum pegang", select(2, c:attack(p, d, 100)), "NotEquipped")
	eq("belum pegang tanpa fx", #fx, 0)
	eq("block tanpa pedang", select(2, c:setBlock(p, true)), "NotEquipped")
	eq("block tanpa pedang atribut", ch:GetAttribute("Blocking"), nil)
	sword.Parent = ch

	-- combo
	local t = 100
	local ok, why = c:attack(p, d, t)
	eq("langkah 1", ok, true)
	eq("langkah 1 alasan", why, "Hit")
	eq("nyawa 1", dh.Health, 75)
	eq("fx langkah 1", fx[1][3], 1)
	eq("fx urutan", kinds(), "Swing,Hit")
	eq("fx nyawa", fx[2][3], 25)
	eq("fx ringan", fx[2][4], false)
	local v = push(dr)
	eq("dorong menjauh", v and v.VectorVelocity.Z < -7 and math.abs(v.VectorVelocity.X) < 0.01, true)
	eq("dorong ringan datar", v and v.VectorVelocity.Y, 0)
	eq("cooldown", select(2, c:attack(p, d, t + cd - 0.01)), "Cooldown")
	eq("cooldown nyawa", dh.Health, 75)
	t += cd
	c:attack(p, d, t)
	eq("nyawa 2", dh.Health, 50)
	eq("fx langkah 2", fx[3][3], 2)
	t += cd
	ok, why = c:attack(p, d, t)
	eq("nyawa 3", dh.Health, 10)
	eq("fx langkah 3", fx[5][3], 3)
	eq("fx berat", fx[6][4], true)
	v = push(dr)
	eq("dorong kuat", v and v.VectorVelocity.Magnitude > 44 and v.VectorVelocity.Y == 16, true)
	local n = 0
	for _, x in dr:GetChildren() do
		if x.Name == "Knockback" then
			n += 1
		end
	end
	eq("satu pendorong", n, 1)
	eq("belum bayar", coins, 0)
	t += cd
	ok, why = c:attack(p, d, t)
	eq("kill", why, "Kill")
	eq("balik langkah 1", fx[7][3], 1)
	eq("hadiah sekali", coins, C.KillReward)
	t += cd
	eq("target mati", select(2, c:attack(p, d, t)), "TargetDead")
	eq("tidak bayar lagi", coins, C.KillReward)
	task.wait(C.KnockbackSeconds + 0.15)
	eq("pendorong dibersihkan", push(dr), nil)

	-- jendela combo
	c = new()
	d, dh, dr = dummy(near)
	t = 200
	c:attack(p, d, t)
	t += C.ComboWindow + 0.01
	c:attack(p, d, t)
	eq("jendela lewat", fx[3][3], 1)
	t += C.ComboWindow - 1e-6
	c:attack(p, d, t)
	eq("tepat di batas", fx[5][3], 2)

	-- melompat ke langkah 3 lewat ayunan kosong
	c = new()
	d, dh, dr = dummy(near)
	t = 300
	c:attack(p, nil, t)
	t += cd
	c:attack(p, nil, t)
	t += cd
	c:attack(p, d, t)
	eq("ayunan kosong tidak naik", dh.Health, 75)
	t += cd
	c:attack(p, nil, t)
	t += cd
	c:attack(p, d, t)
	eq("meleset mereset", fx[#fx - 1][3], 1)
	-- argumen langkah palsu tidak dipakai
	c = new()
	d, dh = dummy(near)
	c:request(p, d, 400, 3, 999)
	eq("argumen tambahan diabaikan", dh.Health, 75)

	-- jangkauan
	c = new()
	t = 500
	d, dh, dr = dummy(Vector3.new(0, 0, -C.Range))
	eq("tepat jangkauan", c:attack(p, d, t), true)
	d, dh, dr = dummy(Vector3.new(0, 0, -C.Range - 0.05))
	t += 1
	eq("di luar jangkauan", select(2, c:attack(p, d, t)), "TooFar")
	eq("luar jangkauan nyawa", dh.Health, 100)
	eq("luar jangkauan dorong", push(dr), nil)

	-- target palsu
	d = dummy(near, false)
	local outside = dummy(near)
	outside.Parent = game.ServerStorage
	for name, bad in
		{
			angka = 5,
			teks = "x",
			tabel = {},
			benar = true,
			part = root,
			workspace = workspace,
			tanpaTag = d,
			luar = outside,
		} :: { [string]: any }
	do
		t += 1
		eq("target " .. name, select(2, c:attack(p, bad, t)), "BadTarget")
	end
	t += 1
	eq("diri sendiri", select(2, c:attack(p, ch, t)), "Self")

	-- spam
	c = new()
	d, dh = dummy(near)
	local landed, limited = 0, 0
	for i = 1, 200 do
		local o, w = c:request(p, d, 1000 + i * 0.001)
		if o then
			landed += 1
		end
		if w == "RateLimited" then
			limited += 1
		end
	end
	eq("spam satu pukulan", landed, 1)
	eq("spam dibuang", limited >= 188, true)
	eq("spam nyawa", dh.Health, 75)
	-- laju maksimum satu menit
	c = new()
	landed = 0
	d, dh = dummy(near)
	dh.MaxHealth = 1e6
	dh.Health = 1e6
	for i = 0, 1199 do
		if c:request(p, d, 2000 + i * 0.05) then
			landed += 1
		end
	end
	eq("maks 100 ayunan per menit", landed <= 100, true)

	-- block
	c = new()
	d, dh, dr = dummy(near)
	hum.Health = 100
	eq("mulai block", c:setBlock(p, true), true)
	eq("atribut", ch:GetAttribute("Blocking"), true)
	eq("serang saat block", select(2, c:attack(p, d, 3000)), "Blocking")
	eq("serang saat block nyawa", dh.Health, 100)
	local hit = C.DummyAttack
	ok, why = c:strike(dr, ch, hit, 3000)
	eq("depan ditangkis", why, "Blocked")
	eq("tangkis nyawa", hum.Health, 100)
	eq("tangkis tanpa dorong", push(root), nil)
	eq("fx blocked", fx[#fx][1], "Blocked")
	local half = math.rad(C.BlockAngle / 2)
	local function from(angle)
		dr.CFrame = base * CFrame.Angles(0, angle, 0) * CFrame.new(near)
	end
	from(half - 0.03)
	eq("tepi dalam", select(2, c:strike(dr, ch, hit, 3000)), "Blocked")
	from(-half + 0.03)
	eq("tepi dalam kiri", select(2, c:strike(dr, ch, hit, 3000)), "Blocked")
	from(half + 0.03)
	eq("tepi luar", select(2, c:strike(dr, ch, hit, 3000)), "Hit")
	eq("tepi luar nyawa", hum.Health, 100 - hit.Damage)
	from(math.pi)
	eq("belakang", select(2, c:strike(dr, ch, hit, 3000)), "Hit")
	eq("belakang nyawa", hum.Health, 100 - 2 * hit.Damage)
	v = push(root)
	eq("dorong pemain ke depan", v and v.VectorVelocity.Z < 0, true)
	from(0)
	hum.Health = 100
	for name, raw in { satu = 1, teks = "true", tabel = {}, kosong = false } :: { [string]: any } do
		c:setBlock(p, true)
		c:setBlock(p, raw)
		eq("lepas dengan " .. name, ch:GetAttribute("Blocking"), nil)
	end
	eq("sesudah lepas kena", select(2, c:strike(dr, ch, hit, 3000)), "Hit")
	-- macro: serang lalu langsung block
	hum.Health = 100
	from(0)
	c:attack(p, d, 3100)
	c:setBlock(p, true)
	eq("block langsung sesudah ayunan", select(2, c:strike(dr, ch, hit, 3100 + C.BlockDelay - 0.01)), "Hit")
	eq("block sesudah jeda", select(2, c:strike(dr, ch, hit, 3100 + C.BlockDelay + 1e-6)), "Blocked")
	-- pedang dilepas selagi block: Tool.Unequipped
	hum.Health = 100
	sword.Parent = p.Backpack
	ch:SetAttribute("Blocking", true)
	eq("lepas pedang", select(2, c:strike(dr, ch, hit, 3200)), "Hit")
	ch:SetAttribute("Blocking", nil)
	sword.Parent = ch
	-- boneka tidak bisa menangkis walau ada atribut
	d:SetAttribute("Blocking", true)
	sword:Clone().Parent = d
	dr.CFrame = CFrame.lookAt(dr.Position, root.Position)
	eq("boneka beratribut", select(2, c:attack(p, d, 3300)), "Hit")
	-- batas laju block; lepas selalu lewat
	c = new()
	c:requestBlock(p, true, 4000)
	local granted = 1
	for _ = 1, 50 do
		if c:requestBlock(p, true, 4000) then
			granted += 1
		end
	end
	eq("block dibatasi", granted, C.RequestBurst)
	eq("lepas tidak dibatasi", select(2, c:requestBlock(p, false, 4000)), "Released")
	eq("lepas benar", ch:GetAttribute("Blocking"), nil)
	eq("spam block tidak memakai jatah serang", c:request(p, dummy(near), 4000), true)
	-- ForceField
	local shield = Instance.new("ForceField")
	shield.Parent = ch
	hum.Health = 100
	c:strike(dr, ch, hit, 5000)
	eq("pelindung nyawa", hum.Health, 100)
	eq("pelindung fx 0", fx[#fx][3], 0)
	shield:Destroy()
	-- pemain lawan pemain: penyerang table palsu berkarakter, korban pemain asli
	c = new()
	hum.Health = 100
	local foe, foeHum = dummy(near, false)
	foe.Name = "Lawan"
	local foeSword = sword:Clone()
	foeSword.Parent = foe
	local rival = { Character = foe } :: any
	ok, why = c:attack(rival, ch, 6000)
	eq("PvP kena", why, "Hit")
	eq("PvP nyawa", hum.Health, 75)
	eq("PvP dorong", push(root) ~= nil, true)
	c:setBlock(p, true)
	eq("PvP ditangkis", select(2, c:attack(rival, ch, 6000 + cd)), "Blocked")
	eq("PvP tangkis nyawa", hum.Health, 75)
	c:setBlock(p, false)
	c:attack(rival, ch, 6000 + 2 * cd)
	eq("tangkisan mereset combo", hum.Health, 50)
	eq("cooldown per pemain", c:attack(p, dummy(near), 6000 + 2 * cd), true)
	foeHum.Health = 0
	eq("penyerang mati", select(2, c:attack(rival, ch, 6010)), "Dead")
	-- pemain keluar
	c:removePlayer(p)
	eq("state bersih", c._lastSwing[p] == nil and c._landed[p] == nil and c._blockRequests ~= nil, true)

	for _, m in made do
		m:Destroy()
	end
	task.wait(0.3)
	root.Anchored = false
	hum.Health = 100
	root.CFrame = CFrame.new(0, 4, 0)

	local summary = `{pass} lulus, {#fail} gagal`
	if #fail > 0 then
		summary ..= "\n" .. table.concat(fail, "\n")
	end
	print("[tes combat] " .. summary)
	return summary
end
