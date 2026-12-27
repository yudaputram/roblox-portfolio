-- Tes boss: serangan, stance, EXECUTE, skip, dan semua cara cutscene berakhir. Waktu disuntik, jadi
-- cutscene 8 detik selesai seketika. Cara jalan sama dengan tests/shop.luau:
-- require(game.ServerStorage.Tests.boss)()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- modules: folder berisi modul server. Bawaan = modul game yang sedang jalan.
return function(modules: any?): string
	modules = modules or (ServerScriptService:FindFirstChild("Combat", true) :: any).Parent
	local Combat = require(modules.Combat) :: any
	local Boss = require(modules.Boss) :: any
	local Config = require(ReplicatedStorage.Shared.Config)
	local B, CC = Config.Boss, Config.Combat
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
	hum:UnequipTools()
	local sword = p.Backpack:FindFirstChild("Pedang")
	sword.Parent = ch
	local home = CFrame.new(300, 4.5, 300) -- jauh dari boss asli
	local made = {}
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(120, 1, 120)
	floor.CFrame = home * CFrame.new(0, -5, 0)
	floor.Parent = workspace
	table.insert(made, floor)

	-- offset dari titik boss; -Z = depan boss
	local function stand(who, offset: Vector3)
		who.Character.HumanoidRootPart.CFrame = home * CFrame.new(offset)
	end
	local function setup()
		local coins, fx = {}, {}
		local combat = Combat.new({
			addCoins = function(_, who, n)
				coins[who] = (coins[who] or 0) + n
			end,
		}, function(kind, model)
			table.insert(fx, { kind, model })
		end)
		local model = Boss.makeModel()
		model:PivotTo(home)
		model.Parent = workspace
		table.insert(made, model)
		local boss = Boss.new(combat, combat._playerData, model)
		hum.Health = 100
		root.Anchored = true
		ch:SetAttribute("Blocking", nil)
		sword.Parent = ch
		stand(p, Vector3.new(0, -1.5, -6))
		return boss, combat, coins, fx
	end
	-- Pemain kedua: karakter sungguhan di Workspace, tapi bukan milik Player, seperti di tests/combat.luau.
	local function rival(offset: Vector3)
		local m = Instance.new("Model")
		m.Name = "Lawan"
		local r = Instance.new("Part")
		r.Name = "HumanoidRootPart"
		r.Size = Vector3.new(2, 2, 1)
		r.Anchored = true
		r.CFrame = home * CFrame.new(offset)
		r.Parent = m
		local h = Instance.new("Humanoid")
		h.RequiresNeck = false
		h.HipHeight = 2
		h.Parent = m
		sword:Clone().Parent = m
		m.Parent = workspace
		table.insert(made, m)
		return { Character = m, UserId = -99 } :: any, h, r
	end
	local swing = CC.Cooldown + 1e-6
	-- Memukul sampai lemah lewat jalur serangan asli.
	local function weaken(boss, combat, t: number): number
		for _ = 1, 20 do
			if boss._state == "Weak" then
				return t
			end
			t += swing
			combat:attack(p, boss.model, t)
		end
		error("boss tidak pernah lemah")
	end
	local function execute(boss, combat, who): number
		local t = weaken(boss, combat, 100)
		local ok, why = boss:execute(who or p, t)
		assert(ok, why)
		return t
	end
	local function locked(combat, character)
		return combat._locked[character] == true
	end
	-- Keadaan yang wajib benar sesudah cutscene berakhir lewat jalan apa pun.
	local function freed(label: string, boss, combat, character)
		eq(`{label}: kunci lepas`, locked(combat, character), false)
		eq(`{label}: jangkar lepas`, character.HumanoidRootPart.Anchored, false)
		eq(`{label}: executor kosong`, boss.model:GetAttribute("Executor"), nil)
		eq(`{label}: tidak ada cutscene`, boss._execution, nil)
	end

	-- pukulan ke boss
	local boss, combat, coins, fx = setup()
	local bh, br = boss._humanoid, boss._root
	eq("mulai Fight", boss.model:GetAttribute("State"), "Fight")
	eq("nyawa penuh", bh.Health, B.MaxHealth)
	eq("pukulan kena", select(2, combat:attack(p, boss.model, 50)), "Hit")
	eq("nyawa turun", bh.Health, B.MaxHealth - 25)
	eq("stance turun", boss.model:GetAttribute("Stance"), 90)
	eq("tidak terdorong", br:FindFirstChild("Knockback"), nil)
	combat:attack(p, boss.model, 50 + swing)
	combat:attack(p, boss.model, 50 + 2 * swing)
	eq("stance langkah 3", boss.model:GetAttribute("Stance"), 60)
	bh.Health = 10
	combat:attack(p, boss.model, 50 + 3 * swing)
	eq("pukulan tidak membunuh", bh.Health, 1)
	eq("tanpa hadiah kill", coins[p], nil)

	-- EXECUTE yang ditolak
	boss, combat, coins = setup()
	eq("belum lemah", select(2, boss:execute(p, 60)), "NotWeak")
	eq("skip tanpa cutscene", select(2, boss:skip(p, 60)), "NotExecuting")
	local t = weaken(boss, combat, 100)
	eq("lemah", boss.model:GetAttribute("State"), "Weak")
	eq("lemah diam", boss._root.Anchored, true)
	eq("lemah tetap bisa dipukul", select(2, combat:attack(p, boss.model, t + swing)), "Hit")
	stand(p, Vector3.new(0, -1.5, -B.ExecuteRange - 0.1))
	eq("dari jauh", select(2, boss:execute(p, t)), "TooFar")
	stand(p, Vector3.new(0, -1.5, -6))
	hum:UnequipTools()
	eq("tanpa pedang", select(2, boss:execute(p, t)), "NotEquipped")
	sword.Parent = ch
	local corpse, corpseHum = rival(Vector3.new(3, -1.5, -5))
	corpseHum.Health = 0
	eq("sudah mati", select(2, boss:execute(corpse, t)), "Dead")
	eq("tanpa karakter", select(2, boss:execute({ UserId = 1 } :: any, t)), "Dead")
	eq("terlambat tepat di batas", select(2, boss:execute(p, t + B.WeakSeconds)), "NotWeak")
	eq("ditolak tidak mengunci", locked(combat, ch), false)
	eq("ditolak tidak dibayar", coins[p], nil)
	boss:step(t + B.WeakSeconds - 0.01)
	eq("masih lemah", boss._state, "Weak")
	boss:step(t + B.WeakSeconds)
	eq("pulih", boss._state, "Fight")
	eq("pulih stance penuh", boss.model:GetAttribute("Stance"), B.Stance)
	eq("pulih bergerak", boss._root.Anchored, false)

	-- EXECUTE yang diterima, sampai selesai
	boss, combat, coins, fx = setup()
	local other = rival(Vector3.new(4, -1.5, -4))
	t = weaken(boss, combat, 100)
	stand(p, Vector3.new(0, 6, -8)) -- sedang melompat
	local ok, why = boss:execute(p, t)
	eq("diterima", ok, true)
	eq("diterima alasan", why, "Executing")
	eq("executor", boss.model:GetAttribute("Executor"), p.UserId)
	eq("terkunci", locked(combat, ch), true)
	eq("pemain ditahan", root.Anchored, true)
	local gap = (root.Position - boss._root.Position) * Vector3.new(1, 0, 1)
	eq("jarak berdiri", math.abs(gap.Magnitude - B.StandDistance) < 0.01, true)
	eq("menghadap boss", root.CFrame.LookVector:Dot(-gap.Unit) > 0.999, true)
	eq("boss menghadap", boss._root.CFrame.LookVector:Dot(gap.Unit) > 0.999, true)
	eq("kaki di lantai", math.abs(root.Position.Y - hum.HipHeight - root.Size.Y / 2) < 0.01, true)
	eq("dobel", select(2, boss:execute(p, t)), "Busy")
	eq("dua pemain bersamaan", select(2, boss:execute(other, t)), "Busy")
	eq("executor tetap", boss.model:GetAttribute("Executor"), p.UserId)
	eq("pemain kedua bebas", locked(combat, other.Character), false)
	-- tidak bisa memberi atau menerima damage
	local health = boss._humanoid.Health
	local before = #fx
	eq("executor menyerang", select(2, combat:attack(p, other.Character, t + swing * 2)), "Locked")
	eq("executor menangkis", select(2, combat:setBlock(p, true)), "Locked")
	eq("executor dipukul", select(2, combat:attack(other, ch, t + swing)), "Locked")
	eq("executor kebal boss", select(2, combat:strike(boss._root, ch, B.Attacks.Slam, t)), "Locked")
	eq("nyawa executor utuh", hum.Health, 100)
	eq("pukulan pemain lain", select(2, combat:attack(other, boss.model, t + swing * 3)), "BadTarget")
	eq("nyawa boss utuh", boss._humanoid.Health, health)
	eq("tidak ada fx kena", #fx - before, 2) -- dua ayunan pemain lain, tanpa Hit
	eq("skip pemain lain", select(2, boss:skip(other, t + 1)), "NotExecutor")
	for _, dt in { 1, 3, B.BlowAt - 0.01 } do
		boss:step(t + dt)
	end
	eq("boss tidak menyerang", boss.model:GetAttribute("Action"), nil)
	eq("belum dibayar", coins[p], nil)
	eq("boss belum kalah", boss._humanoid.Health, health)
	boss:step(t + B.BlowAt)
	eq("ledakan: nyawa 0", boss._humanoid.Health, 0)
	eq("ledakan: dibayar", coins[p], B.Reward)
	eq("ledakan: masih cutscene", boss._state, "Executing")
	boss:step(t + B.BlowAt + 0.1)
	eq("dibayar sekali", coins[p], B.Reward)
	boss:step(t + B.CutsceneSeconds)
	eq("selesai", boss.model:GetAttribute("State"), "Defeated")
	freed("selesai", boss, combat, ch)
	eq("boss tetap ditahan", boss._root.Anchored, true)
	eq("sesudah selesai tidak dibayar lagi", coins[p], B.Reward)
	eq("skip sesudah selesai", select(2, boss:skip(p, t + B.CutsceneSeconds)), "NotExecuting")
	eq("execute mayat", select(2, boss:execute(p, t + B.CutsceneSeconds)), "NotWeak")
	eq("memukul mayat", select(2, combat:attack(p, boss.model, t + 60)), "BadTarget")
	eq("sendi utuh", boss.model.Head:FindFirstChild("Neck") ~= nil, true)
	local up = t + B.CutsceneSeconds + B.DefeatedSeconds
	boss:step(up - 0.01)
	eq("belum bangkit", boss._state, "Defeated")
	boss:step(up)
	eq("bangkit", boss.model:GetAttribute("State"), "Fight")
	eq("bangkit nyawa", boss._humanoid.Health, B.MaxHealth)
	eq("bangkit stance", boss.model:GetAttribute("Stance"), B.Stance)
	root.Anchored = true
	stand(p, Vector3.new(0, -1.5, -6))
	eq("bangkit bisa dipukul", select(2, combat:attack(p, boss.model, t + 90)), "Hit")

	-- Client yang diam saja: jam server tetap menyelesaikannya dalam satu langkah.
	boss, combat, coins = setup()
	t = execute(boss, combat)
	boss:step(t + 60)
	eq("client diam: selesai", boss._state, "Defeated")
	eq("client diam: dibayar", coins[p], B.Reward)
	freed("client diam", boss, combat, ch)

	-- skip
	boss, combat, coins = setup()
	t = execute(boss, combat)
	eq("skip", boss:skip(p, t + 1), true)
	eq("skip: kalah", boss._state, "Defeated")
	eq("skip: nyawa 0", boss._humanoid.Health, 0)
	eq("skip: dibayar", coins[p], B.Reward)
	freed("skip", boss, combat, ch)
	eq("skip dua kali", select(2, boss:skip(p, t + 1)), "NotExecuting")
	boss:step(t + B.BlowAt)
	eq("skip dibayar sekali", coins[p], B.Reward)

	boss, combat, coins = setup()
	t = execute(boss, combat)
	boss:step(t + B.BlowAt)
	boss:skip(p, t + B.BlowAt + 0.5)
	eq("skip sesudah ledakan", boss._state, "Defeated")
	eq("skip sesudah ledakan dibayar sekali", coins[p], B.Reward)

	-- mati, respawn, dan keluar di tengah cutscene
	for _, case in { "mati", "respawn", "hancur", "keluar", "mati lalu skip" } do
		boss, combat, coins = setup()
		local who, whoHum = rival(Vector3.new(0, -1.5, -6))
		local body = who.Character
		t = execute(boss, combat, who)
		if case == "mati" or case == "mati lalu skip" then
			whoHum.Health = 0
		elseif case == "respawn" then
			who.Character = rival(Vector3.new(0, -1.5, -20)).Character
		elseif case == "hancur" then
			body.Parent = nil
		end
		if case == "keluar" then
			boss:removePlayer(who, t + 2)
		elseif case == "mati lalu skip" then
			eq("mati lalu skip ditolak", select(2, boss:skip(who, t + 2)), "NotExecuting")
		else
			boss:step(t + B.BlowAt) -- tepat saat ledakan seharusnya terjadi
		end
		eq(`{case}: tanpa hadiah`, coins[who], nil)
		eq(`{case}: bertarung lagi`, boss.model:GetAttribute("State"), "Fight")
		eq(`{case}: nyawa boss di atas 0`, boss._humanoid.Health > 0, true)
		eq(`{case}: stance penuh`, boss.model:GetAttribute("Stance"), B.Stance)
		eq(`{case}: boss bergerak`, boss._root.Anchored, false)
		eq(`{case}: boss bisa dipukul`, boss.model:HasTag("CombatDummy"), true)
		freed(case, boss, combat, body)
	end
	boss, combat, coins = setup()
	local leaver, leaverHum = rival(Vector3.new(0, -1.5, -6))
	t = execute(boss, combat, leaver)
	boss:step(t + B.BlowAt)
	leaverHum.Health = 0
	boss:step(t + B.BlowAt + 0.1)
	eq("mati sesudah ledakan", boss._state, "Defeated")
	eq("mati sesudah ledakan dibayar sekali", coins[leaver], B.Reward)
	freed("mati sesudah ledakan", boss, combat, leaver.Character)
	boss, combat = setup()
	t = execute(boss, combat)
	boss:removePlayer(leaver, t + 1)
	eq("pemain lain keluar", boss._state, "Executing")
	boss:skip(p, t + 1)

	-- spam dan argumen salah lewat remote tiruan
	boss, combat, coins = setup()
	t = weaken(boss, combat, 100)
	stand(p, Vector3.new(0, -1.5, -40))
	local limited = 0
	for _ = 1, 50 do
		if select(2, boss:requestExecute(p, t)) == "RateLimited" then
			limited += 1
		end
	end
	eq("spam execute dibuang", limited, 50 - B.RequestBurst)
	limited = 0
	for _ = 1, 50 do
		if select(2, boss:requestSkip(p, t)) == "RateLimited" then
			limited += 1
		end
	end
	eq("spam skip dibuang", limited, 50 - B.RequestBurst)
	boss:removePlayer(p, t)
	eq("jatah bersih", boss._executeRequests._buckets[p], nil)
	boss._state = "Fight"
	local asked = {}
	boss.execute = function(_, ...)
		table.insert(asked, { ... })
		return false, "NotWeak"
	end
	local fire = Instance.new("BindableEvent")
	local fireSkip = Instance.new("BindableEvent")
	boss.step = function() end
	boss:start({ OnServerEvent = fire.Event } :: any, { OnServerEvent = fireSkip.Event } :: any)
	fire:Fire(p, 9999, "Kill", workspace, 0 / 0)
	fireSkip:Fire(p, 9999, "Kill", workspace)
	task.wait()
	eq("argumen kiriman dibuang", asked[1] and #asked[1] == 2 and asked[1][1] == p, true)
	eq("argumen waktu dari server", asked[1] and math.abs(asked[1][2] - os.clock()) < 1, true)

	-- serangan boss
	local function windup(name: string, offset: Vector3)
		local b, c, _, f = setup()
		stand(p, offset)
		b._readyAt = 0
		b._step = table.find(B.Sequence, name) - 1
		b:step(200)
		return b, c, f
	end
	local S = B.Attacks.Sweep
	boss, combat, fx = windup("Sweep", Vector3.new(0, -1.5, -6))
	eq("tanda sweep", boss.model:GetAttribute("Action"), "Sweep")
	boss:step(200 + S.Windup - 0.01)
	eq("tanda dulu", hum.Health, 100)
	boss:step(200 + S.Windup)
	eq("sweep kena", hum.Health, 100 - S.Damage)
	eq("sweep selesai", boss.model:GetAttribute("Action"), nil)
	boss:step(200 + S.Windup + S.Recover - 0.01)
	eq("jeda sesudah serangan", boss.model:GetAttribute("Action"), nil)

	boss = windup("Sweep", Vector3.new(0, -1.5, -6))
	stand(p, Vector3.new(0, -1.5, 6))
	boss:step(200 + S.Windup)
	eq("sweep dari belakang", hum.Health, 100)
	boss = windup("Sweep", Vector3.new(0, -1.5, -6))
	stand(p, Vector3.new(0, -1.5, -S.Radius - 0.1))
	boss:step(200 + S.Windup)
	eq("sweep menjauh", hum.Health, 100)

	boss, combat = windup("Sweep", Vector3.new(0, -1.5, -6))
	root.CFrame =
		CFrame.lookAt(root.Position, boss._root.Position * Vector3.new(1, 0, 1) + Vector3.yAxis * root.Position.Y)
	combat:setBlock(p, true)
	boss:step(200 + S.Windup)
	eq("sweep ditangkis", hum.Health, 100)
	eq("tangkis memotong stance", boss.model:GetAttribute("Stance"), B.Stance - B.BlockedStance)

	boss, combat = windup("Sweep", Vector3.new(0, -1.5, -6))
	root.CFrame =
		CFrame.lookAt(root.Position, boss._root.Position * Vector3.new(1, 0, 1) + Vector3.yAxis * root.Position.Y)
	combat:setBlock(p, true)
	boss:_setStance(B.BlockedStance)
	boss:step(200 + S.Windup)
	eq("tangkisan membuat lemah", boss.model:GetAttribute("State"), "Weak")

	local L = B.Attacks.Slam
	boss, combat = windup("Slam", Vector3.new(0, -1.5, -6))
	root.CFrame =
		CFrame.lookAt(root.Position, boss._root.Position * Vector3.new(1, 0, 1) + Vector3.yAxis * root.Position.Y)
	combat:setBlock(p, true)
	boss:step(200 + L.Windup)
	eq("slam tembus tangkisan", hum.Health, 100 - L.Damage)
	eq("slam tidak memotong stance", boss.model:GetAttribute("Stance"), B.Stance)
	boss = windup("Slam", Vector3.new(0, -1.5, -6))
	stand(p, Vector3.new(L.Radius + 0.1, -1.5, -6))
	boss:step(200 + L.Windup)
	eq("slam dihindari", hum.Health, 100)

	local O = B.Attacks.Toll
	boss = windup("Toll", Vector3.new(0, -1.5, 10))
	boss:step(200 + O.Windup)
	eq("toll ke segala arah", hum.Health, 100 - O.Damage)
	boss = windup("Toll", Vector3.new(0, -1.5, 10))
	stand(p, Vector3.new(0, -1.5, O.Radius + 0.1))
	boss:step(200 + O.Windup)
	eq("toll dihindari", hum.Health, 100)

	-- stance habis saat ancang-ancang membatalkan serangan
	boss, combat = windup("Toll", Vector3.new(0, -1.5, -6))
	boss:_loseStance(B.Stance, 200.5)
	eq("serangan batal", boss.model:GetAttribute("Action"), nil)
	boss:step(200 + O.Windup)
	eq("serangan batal tidak kena", hum.Health, 100)

	-- mengejar dan arena kosong
	boss = windup("Sweep", Vector3.new(0, -1.5, -20))
	eq("mengejar dulu", boss.model:GetAttribute("Action"), nil)
	boss:step(200 + B.ChaseSeconds)
	eq("lama mengejar: slam", boss.model:GetAttribute("Action"), "Slam")
	boss, combat = setup()
	combat:attack(p, boss.model, 100)
	stand(p, Vector3.new(0, -1.5, -B.ArenaRadius - 1))
	boss:step(101)
	eq("arena kosong: nyawa", boss._humanoid.Health, B.MaxHealth)
	eq("arena kosong: stance", boss.model:GetAttribute("Stance"), B.Stance)
	eq("luar arena diabaikan", boss.model:GetAttribute("Action"), nil)

	for _, m in made do
		m:Destroy()
	end
	hum.Health = 100
	root.CFrame = CFrame.new(0, 4, 0)
	root.Anchored = false

	local summary = `{pass} lulus, {#fail} gagal`
	if #fail > 0 then
		summary ..= "\n" .. table.concat(fail, "\n")
	end
	print("[tes boss] " .. summary)
	return summary
end
