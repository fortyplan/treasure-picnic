-- CharacterRig: 봇과 꾸밈 NPC가 함께 쓰는 사람 모델 만들기
--
--   * AvatarLooks에서 몸(Man)·머리카락·얼굴·옷 색·키를 골라 R15 아바타로 만든다
--   * 아이템이 안 불러와지면 그 부분만 빼고 다시 시도 (AvatarLooks.attempts)
--   * 그래도 실패하면(테스트 환경 등) 팔다리가 있는 R6 모양 대체 모델 (관절이 있어 동작도 재생됨)
--   * 동작(걷기·뛰기 등)은 NpcAnimator.attach로 따로 붙인다

local Players = game:GetService("Players")

local Modules = script.Parent
local AvatarLooks = require(Modules.AvatarLooks)

local CharacterRig = {}

CharacterRig.SHIRT_COLORS = AvatarLooks.SHIRT_COLORS
CharacterRig.SKIN_COLORS = AvatarLooks.SKIN_COLORS
CharacterRig.DEFAULT_PANTS = AvatarLooks.PANTS_COLORS[1]

local rng = {
	next = function()
		return math.random()
	end,
}

local function joint(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1
	m.Parent = part0
end

local function part(model: Model, name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- 대체 모델: 클래식 R6 몸 (머리·몸통·팔·다리, 얼굴, 관절)
function CharacterRig.buildFallback(look: AvatarLooks.Look?): Model
	local l = look or AvatarLooks.pick(rng)
	local model = Instance.new("Model")
	local root = part(model, "HumanoidRootPart", Vector3.new(2, 2, 1), l.shirt)
	root.Transparency = 1
	local torso = part(model, "Torso", Vector3.new(2, 2, 1), l.shirt)
	local head = part(model, "Head", Vector3.new(2, 1, 1), l.skin)
	local leftArm = part(model, "Left Arm", Vector3.new(1, 2, 1), l.skin)
	local rightArm = part(model, "Right Arm", Vector3.new(1, 2, 1), l.skin)
	local leftLeg = part(model, "Left Leg", Vector3.new(1, 2, 1), l.pants)
	local rightLeg = part(model, "Right Leg", Vector3.new(1, 2, 1), l.pants)
	for _, p in { torso, head, leftArm, rightArm, leftLeg, rightLeg } do
		p.Massless = true
	end

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head

	-- Roblox 기본 R6 관절 위치
	local rootC = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	joint("RootJoint", root, torso, rootC, rootC)
	joint(
		"Neck",
		torso,
		head,
		CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	)
	joint(
		"Right Shoulder",
		torso,
		rightArm,
		CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	)
	joint(
		"Left Shoulder",
		torso,
		leftArm,
		CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
	)
	joint(
		"Right Hip",
		torso,
		rightLeg,
		CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	)
	joint(
		"Left Hip",
		torso,
		leftLeg,
		CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
	)

	-- 관절대로 자리 잡기 (몸통 기준)
	torso.CFrame = root.CFrame
	head.CFrame = torso.CFrame * CFrame.new(0, 1.5, 0)
	rightArm.CFrame = torso.CFrame * CFrame.new(1.5, 0, 0)
	leftArm.CFrame = torso.CFrame * CFrame.new(-1.5, 0, 0)
	rightLeg.CFrame = torso.CFrame * CFrame.new(0.5, -2, 0)
	leftLeg.CFrame = torso.CFrame * CFrame.new(-0.5, -2, 0)

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.HipHeight = 0
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

local function fromLook(look: AvatarLooks.Look): Model
	local description = Instance.new("HumanoidDescription")
	for field, value in AvatarLooks.descriptionFields(look) do
		(description :: any)[field] = value
	end
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	assert(model, "모델 없음")
	-- 아이템이 이상하면 오류 없이 머리 없는 모델이 나올 수 있다 (모자·머리카락이 안 붙음). 실패로 보고 다음 시도로
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart") and model:FindFirstChildOfClass("Humanoid")) then
		model:Destroy()
		error("머리 또는 Humanoid 없음")
	end
	return model
end

-- options: AvatarLooks.pick의 override (skin, shirt, pants, body, hair, height, width)
function CharacterRig.build(options: { [string]: any }?, label: string?): Model
	local look = AvatarLooks.pick(rng, options)
	local model: Model? = nil
	local lastError = nil
	for _, attempt in AvatarLooks.attempts(look) do
		local ok, result = pcall(fromLook, attempt)
		if ok then
			model = result
			break
		end
		lastError = result
	end
	if not model then
		warn(
			("[%s] 아바타 생성 실패, 단순 모델 사용: %s"):format(
				label or "CharacterRig",
				tostring(lastError)
			)
		)
		model = CharacterRig.buildFallback(look)
	end
	local m = model :: Model
	m:SetAttribute("Body", look.body)
	m:SetAttribute("Girl", look.girl) -- 원복 고를 때 씀 (여자아이면 치마)
	-- 플레이어용 Animate 스크립트는 서버 모델에서 안 돌아간다. 동작은 NpcAnimator가 맡는다
	local animate = m:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	return m
end

return CharacterRig
