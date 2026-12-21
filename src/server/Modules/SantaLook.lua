-- SantaLook: 선생님 NPC를 산타클로스로 (크리스마스 에디션, 기획서 v1.12, 4.9절)
--
-- 빨간 옷(소매까지), 하얀 장갑, 검은 장화, 검은 허리띠와 금색 버클, 앞섶 하얀 털,
-- 하얀 수염·콧수염, 빨간 고깔모자(하얀 털 테두리 + 방울). 머리카락 장신구는 뗀다.
-- 파트는 PicnicGear처럼 Weld(C0 직접 지정)로 붙인다. 부딪히지 않고 무게도 없다.

local SantaLook = {}

SantaLook.SUIT = Color3.fromRGB(200, 30, 40)
SantaLook.FUR = Color3.fromRGB(250, 250, 250)
SantaLook.BOOTS = Color3.fromRGB(30, 28, 30)
SantaLook.BELT = Color3.fromRGB(25, 22, 22)
SantaLook.BUCKLE = Color3.fromRGB(255, 205, 60)

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function gear(parent: Instance, name: string, size: Vector3, color: Color3, cframe: CFrame, shape: string?)
	local p = Instance.new("Part")
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Ellipsoid" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.Anchored = false
	p.CastShadow = false
	p.CFrame = cframe
	p.Parent = parent
	return p
end

local function weldAll(folder: Instance, to: BasePart)
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Name = "SantaWeld"
			weld.Part0 = to
			weld.Part1 = p
			weld.C0 = to.CFrame:ToObjectSpace(p.CFrame)
			weld.C1 = CFrame.new()
			weld.Parent = p
		end
	end
end

local function headSize(head: BasePart): (number, number)
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType == Enum.MeshType.Head then
		return 1.25, 1.25
	end
	return math.max(head.Size.X, head.Size.Z), head.Size.Y
end

local function paint(model: Model, names: { string }, color: Color3)
	for _, name in names do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = color
		end
	end
end

-- 몸 색: 빨간 소매, 하얀 장갑, 검은 장화 (R15). R6 단순 모델은 팔만 빨갛게
local function paintBody(model: Model)
	paint(model, {
		"LeftUpperArm",
		"LeftLowerArm",
		"RightUpperArm",
		"RightLowerArm",
		"Left Arm",
		"Right Arm",
		"UpperTorso",
		"LowerTorso",
		"Torso",
		"LeftUpperLeg",
		"RightUpperLeg",
		"LeftLowerLeg",
		"RightLowerLeg",
		"Left Leg",
		"Right Leg",
	}, SantaLook.SUIT)
	paint(model, { "LeftHand", "RightHand" }, SantaLook.FUR)
	paint(model, { "LeftFoot", "RightFoot" }, SantaLook.BOOTS)
	-- 옷 이미지(Shirt/Pants)가 있으면 색을 가리므로 뗀다
	for _, child in model:GetChildren() do
		if child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") then
			child:Destroy()
		end
	end
end

local function addHat(model: Model, head: BasePart)
	local w, h = headSize(head)
	local top = head.CFrame * CFrame.new(0, h / 2, 0)
	local hat = Instance.new("Model")
	hat.Name = "SantaHat"
	-- 하얀 털 테두리 (이마를 살짝 덮게)
	gear(
		hat,
		"Fur",
		Vector3.new(h * 0.24, w * 1.12, w * 1.12),
		SantaLook.FUR,
		top * CFrame.new(0, -h * 0.12, 0) * UPRIGHT,
		"Cylinder"
	)
	-- 빨간 고깔: 점점 좁아지는 원판, 끝은 뒤로 살짝 처진다
	local steps = 4
	for i = 0, steps - 1 do
		local t = i / steps
		local cf = top
			* CFrame.new(0, h * 0.05 + t * h * 0.62, t * t * w * 0.35)
			* CFrame.Angles(math.rad(t * 30), 0, 0)
		gear(
			hat,
			"Cone" .. i,
			Vector3.new(h * 0.2, w * (1.02 - t * 0.72), w * (1.02 - t * 0.72)),
			SantaLook.SUIT,
			cf * UPRIGHT,
			"Cylinder"
		)
	end
	gear(hat, "Pompom", Vector3.one * w * 0.3, SantaLook.FUR, top * CFrame.new(0, h * 0.78, w * 0.42), "Ball")
	weldAll(hat, head)
	hat.Parent = model
end

local function addBeard(model: Model, head: BasePart)
	local w, h = headSize(head)
	local beard = Instance.new("Model")
	beard.Name = "SantaBeard"
	-- 앞은 -Z (LookVector)
	gear(
		beard,
		"Beard",
		Vector3.new(w * 0.95, h * 0.8, w * 0.55),
		SantaLook.FUR,
		head.CFrame * CFrame.new(0, -h * 0.42, -w * 0.3),
		"Ball"
	)
	gear(
		beard,
		"Mustache",
		Vector3.new(w * 0.6, h * 0.16, w * 0.22),
		SantaLook.FUR,
		head.CFrame * CFrame.new(0, -h * 0.12, -w * 0.5),
		"Ball"
	)
	-- 뒤통수 하얀 머리
	gear(
		beard,
		"BackHair",
		Vector3.new(w * 1.05, h * 0.5, w * 0.6),
		SantaLook.FUR,
		head.CFrame * CFrame.new(0, -h * 0.05, w * 0.3),
		"Ball"
	)
	weldAll(beard, head)
	beard.Parent = model
end

local function addBelt(model: Model)
	local torso = model:FindFirstChild("LowerTorso") or model:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local size = torso.Size
	local y = if torso.Name == "LowerTorso" then size.Y * 0.2 else -size.Y * 0.32
	local belt = Instance.new("Model")
	belt.Name = "SantaBelt"
	local cf = torso.CFrame * CFrame.new(0, y, 0)
	gear(belt, "Belt", Vector3.new(size.X * 1.05, math.max(0.3, size.Y * 0.28), size.Z * 1.1), SantaLook.BELT, cf)
	gear(
		belt,
		"Buckle",
		Vector3.new(size.X * 0.3, math.max(0.32, size.Y * 0.3), 0.12),
		SantaLook.BUCKLE,
		cf * CFrame.new(0, 0, -size.Z * 0.56)
	)
	weldAll(belt, torso)
	belt.Parent = model
	-- 앞섶 하얀 털 (윗몸 가운데)
	local upper = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if upper and upper:IsA("BasePart") then
		local trim = Instance.new("Model")
		trim.Name = "SantaTrim"
		gear(
			trim,
			"Front",
			Vector3.new(upper.Size.X * 0.2, upper.Size.Y * 0.95, 0.1),
			SantaLook.FUR,
			upper.CFrame * CFrame.new(0, 0, -upper.Size.Z / 2 - 0.03)
		)
		weldAll(trim, upper)
		trim.Parent = model
	end
end

-- 모델을 산타 옷으로 갈아입힌다. 머리가 없으면 몸 색만 바꾼다
function SantaLook.dress(model: Model)
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") then
			child:Destroy() -- 머리카락·모자 (산타 모자를 쓴다)
		end
	end
	paintBody(model)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		addHat(model, head)
		addBeard(model, head)
	end
	addBelt(model)
	model:SetAttribute("Santa", true)
end

return SantaLook
