-- Kunci target: kamera dan badan pemain menghadap boneka atau boss terdekat. Hanya tampilan dan
-- pilihan target; server tetap memeriksa jarak setiap pukulan.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Controls = require(script.Parent.Controls)

local TAG = "CombatDummy" -- sama dengan Combat.DUMMY_TAG di server
local ACQUIRE, RELEASE = 40, 50 -- stud; selisihnya mencegah kunci berkedip di batas jarak
local PITCH = math.rad(-14)
local TURN_RATE = 9 -- makin besar makin cepat kamera berputar
local STEP = "LockOnCamera"
local FLAT = Vector3.new(1, 0, 1)

type Lock = { target: Model, root: BasePart, humanoid: Humanoid, owned: { Instance }, align: AlignOrientation }

local LockOn = {}

local lock: Lock? = nil

function LockOn.target(): Model?
	return lock and lock.target
end

local function rootOf(model: Model?): BasePart?
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

function LockOn.release()
	local current = lock
	if not current then
		return
	end
	lock = nil
	RunService:UnbindFromRenderStep(STEP)
	current.humanoid.AutoRotate = true
	for _, instance in current.owned do
		instance:Destroy()
	end
end

local function step(dt: number)
	local current = lock :: Lock
	local targetRoot = rootOf(current.target)
	local offset = targetRoot and targetRoot.Position - current.root.Position
	if
		not offset
		or not current.target:HasTag(TAG)
		or current.humanoid.Health <= 0
		or not current.root:IsDescendantOf(Workspace)
		or offset.Magnitude > RELEASE
	then
		LockOn.release()
		return
	end
	local flat = offset * FLAT
	if flat.Magnitude < 0.5 then
		return
	end
	local facing = CFrame.lookAlong(Vector3.zero, flat)
	current.align.CFrame = facing

	local camera = Workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	-- Kamera bawaan membaca arah kamera frame ini sebagai titik awal frame berikutnya.
	local focus = camera.Focus.Position
	local distance = (camera.CFrame.Position - focus).Magnitude
	local wanted = facing * CFrame.Angles(PITCH, 0, 0)
	local look = camera.CFrame.Rotation:Lerp(wanted, 1 - math.exp(-TURN_RATE * dt)).LookVector
	camera.CFrame = CFrame.lookAlong(focus - look * distance, look)
end

local function acquire(player: Player)
	local root = rootOf(player.Character)
	if not root then
		return
	end
	local target, best = nil, ACQUIRE
	for _, model in CollectionService:GetTagged(TAG) do
		local targetRoot = rootOf(model :: Model)
		local distance = targetRoot and (targetRoot.Position - root.Position).Magnitude
		if distance and distance < best then
			target, best = model :: Model, distance
		end
	end
	if not target then
		return
	end
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local attachment = Controls.make("Attachment", { Name = "LockOn", Parent = root })
	local align = Controls.make("AlignOrientation", {
		Name = "LockOn",
		Mode = Enum.OrientationAlignmentMode.OneAttachment,
		Attachment0 = attachment,
		MaxTorque = 1e6,
		Responsiveness = 40,
		CFrame = root.CFrame.Rotation,
		Parent = root,
	})
	local marker = Controls.make("BillboardGui", {
		Name = "LockOnMarker",
		Size = UDim2.fromOffset(22, 22),
		StudsOffset = Vector3.new(0, 0, 4), -- di depan badan target, bukan di dalamnya
		LightInfluence = 0,
		Adornee = target:FindFirstChild("HumanoidRootPart"),
		Parent = player:FindFirstChild("PlayerGui"),
	})
	local diamond = Controls.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(11, 11),
		Rotation = 45,
		BackgroundColor3 = Controls.TEXT,
		BorderSizePixel = 0,
		Parent = marker,
	})
	Controls.make("UIStroke", { Color = Controls.SURFACE, Thickness = 2, Parent = diamond })
	humanoid.AutoRotate = false
	lock = {
		target = target,
		root = root,
		humanoid = humanoid,
		owned = { attachment, align, marker },
		align = align,
	}
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
end

function LockOn.start(player: Player)
	local gui = Controls.screen(player, "LockOnControls")
	local button = Controls.touchButton(gui, "LockButton", "Lock", UDim2.new(1, -180, 1, -112))
	local setEnabled = Controls.bind("LockOn", Enum.KeyCode.R, Enum.KeyCode.DPadUp, button, function(pressed)
		if not pressed then
			return
		end
		if lock then
			LockOn.release()
		else
			acquire(player)
		end
	end)
	setEnabled(true)
	player.CharacterRemoving:Connect(LockOn.release)
end

return LockOn
