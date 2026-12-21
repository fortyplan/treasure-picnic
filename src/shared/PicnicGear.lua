-- PicnicGear: 봇과 플레이어에게 입히는 유치원 소풍 차림 (원복 + 노란 유치원 모자 + 작은 백팩)
--
--   * 카탈로그 아이템이 아니라 파트로 직접 만든다 (항상 불러와지고, 모양·색을 마음대로 바꿀 수 있음)
--   * 머리(Head)와 몸통(UpperTorso 또는 R6 Torso)에 붙여서 걷기 동작을 따라 움직인다
--   * 무게 없음, 부딪힘·터치·레이캐스트 없음 (움직임과 보물 시야에 영향 없음)

local PicnicGear = {}

local equippedCallbacks: { (Player, Model) -> () } = {}

PicnicGear.HAT_COLOR = Color3.fromRGB(255, 214, 10) -- 유치원 노란 모자
PicnicGear.BAG_COLORS = { -- 노랑·분홍 가방 (홍보 그림처럼)
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(250, 150, 185),
}
PicnicGear.STRAP_COLOR = Color3.fromRGB(60, 60, 70)

-- shape: "Cylinder"(세운 원기둥), "Ellipsoid"(납작한 공), "Ball", 없으면 상자
local function gearPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	cframe: CFrame,
	shape: string?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Ellipsoid" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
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
	p.CastShadow = true
	p.CFrame = cframe
	p.Parent = parent
	return p
end

-- 붙일 파트(to) 기준 위치를 C0에 직접 적어 두는 Weld를 쓴다.
-- WeldConstraint는 모델이 Workspace에 들어가는 순간의 위치로 간격을 다시 재서,
-- 봇처럼 Workspace 밖에서 만든 모델은 관절이 맞춰지며 모자가 목까지 내려가 붙었다 (2026-12-20)
local function weldAll(folder: Instance, to: BasePart)
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Name = "GearWeld"
			weld.Part0 = to
			weld.Part1 = p
			weld.C0 = to.CFrame:ToObjectSpace(p.CFrame)
			weld.C1 = CFrame.new()
			weld.Parent = p
		end
	end
end

-- 쪽지 선물(RewardGear)도 같은 방식으로 파트를 만들고 붙인다
PicnicGear.part = gearPart
PicnicGear.weldAll = weldAll

-- 원기둥 파트는 X축이 길이 방향이라 세우려면 Z축으로 90도 돌린다
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- 노란 유치원 모자 (작은 벙거지): 낮은 몸통 + 둥근 윗부분 + 처진 짧은 챙
-- 파트 꼭대기의 월드 높이 (기울어진 파트도 계산)
function PicnicGear.partTopY(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	local extent = math.abs(cf.RightVector.Y) * size.X / 2
		+ math.abs(cf.UpVector.Y) * size.Y / 2
		+ math.abs(cf.LookVector.Y) * size.Z / 2
	return cf.Position.Y + extent
end

-- 머리 크기 (R6 클래식 머리는 파트보다 실제 모양이 작다)
local function headSize(head: BasePart): (number, number)
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType == Enum.MeshType.Head then
		return 1.25, 1.25
	end
	return math.max(head.Size.X, head.Size.Z), head.Size.Y
end
PicnicGear.headSize = headSize

-- 머리 꼭대기보다 이만큼(머리 높이 비율) 넘게 솟은 장신구는 모자를 덮어 가린다
PicnicGear.COVER_RATIO = 0.4
PicnicGear.MAX_HAT_LIFT = 1.5

-- 모자를 덮을 만큼 높이 솟은 장신구(머리카락 등)와, 가장 높은 꼭대기가 머리 꼭대기보다 얼마나 높은지
function PicnicGear.coveringAccessories(model: Model): ({ Accessory }, number)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return {}, 0
	end
	local _, h = headSize(head)
	local headTop = head.CFrame.Position.Y + h / 2
	local limit = headTop + h * PicnicGear.COVER_RATIO
	local list, highest = {}, 0
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") then
			local handle = child:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local topY = PicnicGear.partTopY(handle)
				if topY > limit then
					table.insert(list, child)
					highest = math.max(highest, topY - limit)
				end
			end
		end
	end
	return list, highest
end

-- 머리카락이 머리 중심에서 옆·앞뒤로 얼마나 퍼져 있는지 (머리 기준 반지름). 머리카락이 없으면 0
PicnicGear.MAX_CROWN_RATIO = 1.25 -- 모자 둥근 부분은 머리 폭의 최대 이 배까지 커진다
function PicnicGear.hairRadius(model: Model): number
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return 0
	end
	local radius = 0
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") then
			local ok, accessoryType = pcall(function()
				return (child :: Accessory).AccessoryType
			end)
			local handle = child:FindFirstChild("Handle")
			if ok and accessoryType == Enum.AccessoryType.Hair and handle and handle:IsA("BasePart") then
				-- 머리 기준 좌표에서 손잡이 파트가 차지하는 범위
				local rel = head.CFrame:ToObjectSpace(handle.CFrame)
				local size = handle.Size
				local function extent(axis: Vector3): number
					return math.abs(rel.RightVector:Dot(axis)) * size.X / 2
						+ math.abs(rel.UpVector:Dot(axis)) * size.Y / 2
						+ math.abs(rel.LookVector:Dot(axis)) * size.Z / 2
				end
				local p = rel.Position
				radius = math.max(radius, math.abs(p.X) + extent(Vector3.xAxis), math.abs(p.Z) + extent(Vector3.zAxis))
			end
		end
	end
	return radius
end

-- lift: 모자를 이만큼 위로 올려 씌운다 (큰 머리카락 위에 얹을 때)
-- 머리카락이 머리보다 넓으면 모자도 그만큼 넓게 (머리카락이 모자를 뚫고 나오지 않게)
function PicnicGear.addHat(model: Model, lift: number?): Model?
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local w, h = headSize(head)
	local top = head.CFrame * CFrame.new(0, h / 2 + (lift or 0), 0)
	local hat = Instance.new("Model")
	hat.Name = "KinderHat"
	-- 작고 부드러운 유치원 벙거지: 머리에 꼭 맞는 낮은 몸통 + 둥근 윗부분 + 아래로 처진 짧은 챙
	-- (2026-12-20: 넓고 평평한 챙과 큰 몸통이 공사장 안전모 같다고 해서 줄임)
	local brimY = -h * 0.24 -- 챙이 시작하는 높이 (머리 꼭대기 기준)
	local crownHeight = h * 0.36 -- 머리 꼭대기를 감싸고 조금 위로
	local crownWidth = math.clamp(PicnicGear.hairRadius(model) * 2 * 1.02, w * 1.06, w * PicnicGear.MAX_CROWN_RATIO)
	local color = PicnicGear.HAT_COLOR
	gearPart(
		hat,
		"Crown",
		Vector3.new(crownHeight, crownWidth, crownWidth),
		color,
		top * CFrame.new(0, brimY + crownHeight / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	gearPart(
		hat,
		"Dome",
		Vector3.new(crownWidth, crownWidth * 0.45, crownWidth),
		color,
		top * CFrame.new(0, brimY + crownHeight, 0),
		"Ellipsoid"
	)
	-- 챙: 위쪽은 조금, 아래쪽은 조금 더 넓은 두 고리를 겹쳐 아래로 처진 모양
	local ring = h * 0.08
	gearPart(
		hat,
		"Brim",
		Vector3.new(ring, crownWidth * 1.16, crownWidth * 1.16),
		color,
		top * CFrame.new(0, brimY + ring / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	gearPart(
		hat,
		"BrimEdge",
		Vector3.new(ring, crownWidth * 1.32, crownWidth * 1.32),
		color,
		top * CFrame.new(0, brimY - ring / 2, 0) * UPRIGHT,
		"Cylinder"
	)
	weldAll(hat, head)
	hat.Parent = model
	return hat
end

-- 작은 백팩: 가방 + 앞주머니 + 뚜껑 + 어깨끈 두 개
function PicnicGear.addBackpack(model: Model, color: Color3): Model?
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return nil
	end
	local s = torso.Size
	local bagSize = Vector3.new(s.X * 0.62, s.Y * 0.75, 0.55)
	-- 몸통 뒤쪽(+Z)에 붙인다
	local back = torso.CFrame * CFrame.new(0, s.Y * 0.02, s.Z / 2 + bagSize.Z / 2 - 0.02)
	local bag = Instance.new("Model")
	bag.Name = "Backpack"
	gearPart(bag, "Bag", bagSize, color, back)
	gearPart(
		bag,
		"Pocket",
		Vector3.new(bagSize.X * 0.7, bagSize.Y * 0.38, 0.22),
		color:Lerp(Color3.new(1, 1, 1), 0.25),
		back * CFrame.new(0, -bagSize.Y * 0.22, bagSize.Z / 2 + 0.1)
	)
	gearPart(
		bag,
		"Flap",
		Vector3.new(bagSize.X + 0.04, bagSize.Y * 0.25, bagSize.Z + 0.06),
		color:Lerp(Color3.new(0, 0, 0), 0.15),
		back * CFrame.new(0, bagSize.Y * 0.4, 0)
	)
	for _, side in { -1, 1 } do
		-- 어깨 위로 넘어와 앞가슴까지 내려오는 끈
		gearPart(
			bag,
			"StrapTop",
			Vector3.new(0.25, 0.12, s.Z + 0.1),
			PicnicGear.STRAP_COLOR,
			torso.CFrame * CFrame.new(side * s.X * 0.22, s.Y / 2 + 0.04, 0)
		)
		gearPart(
			bag,
			"StrapFront",
			Vector3.new(0.25, s.Y * 0.55, 0.08),
			PicnicGear.STRAP_COLOR,
			torso.CFrame * CFrame.new(side * s.X * 0.22, s.Y * 0.2, -s.Z / 2 - 0.04)
		)
	end
	weldAll(bag, torso :: BasePart)
	bag.Parent = model
	return bag
end

---------------------------------------------------------------------------
-- 유치원 원복: 흰 반팔 카라티(회색 카라, 곰돌이 패치) + 남색 반바지(또는 남색 치마) + 흰 운동화
--   * 옷 이미지 대신 몸 부위 색을 바꾸고 카라·패치·치마를 파트로 붙인다 (이미지 업로드 필요 없음)
--   * 원래 입고 있던 옷(클래식 셔츠·바지·티셔츠 그림, 겹쳐 입는 옷)은 벗긴다
---------------------------------------------------------------------------
PicnicGear.UNIFORM = {
	shirt = Color3.fromRGB(248, 248, 244), -- 흰 카라티
	collar = Color3.fromRGB(150, 150, 158), -- 회색 카라
	shorts = Color3.fromRGB(32, 52, 128), -- 남색 반바지·치마
	shoe = Color3.fromRGB(250, 250, 250), -- 흰 운동화
	bear = Color3.fromRGB(150, 95, 55), -- 곰돌이 패치
	bearMuzzle = Color3.fromRGB(235, 200, 160),
}

-- 몸 부위 → 원복 색 역할. skin이면 원래 피부색 (머리 색을 따라감)
-- skirt = true이면 허벅지도 피부 (치마 파트가 덮음)
function PicnicGear.uniformRole(partName: string, skirt: boolean?): string?
	if partName == "UpperTorso" or partName == "Torso" then
		return "shirt"
	elseif partName == "LeftUpperArm" or partName == "RightUpperArm" then
		return "shirt" -- 반팔 소매
	elseif partName == "LowerTorso" then
		return "shorts"
	elseif partName == "LeftUpperLeg" or partName == "RightUpperLeg" then
		return if skirt then "skin" else "shorts"
	elseif partName == "Left Leg" or partName == "Right Leg" then
		return if skirt then "skin" else "shorts" -- R6 대체 모델
	elseif partName == "LeftFoot" or partName == "RightFoot" then
		return "shoe"
	elseif
		partName == "LeftLowerArm"
		or partName == "RightLowerArm"
		or partName == "LeftHand"
		or partName == "RightHand"
		or partName == "LeftLowerLeg"
		or partName == "RightLowerLeg"
		or partName == "Left Arm"
		or partName == "Right Arm"
	then
		return "skin"
	end
	return nil
end

-- 벗길 겹쳐 입는 옷 종류 (AccessoryType 이름)
PicnicGear.CLOTHING_ACCESSORIES =
	{ "TShirt", "Shirt", "Pants", "Jacket", "Sweater", "Shorts", "LeftShoe", "RightShoe", "DressSkirt" }

local function accessoryTypeIn(accessory: Instance, names: { string }): boolean
	if not accessory:IsA("Accessory") then
		return false
	end
	local ok, accessoryType = pcall(function()
		return (accessory :: Accessory).AccessoryType
	end)
	if not ok or accessoryType == nil then
		return false
	end
	for _, name in names do
		local okEnum, item = pcall(function()
			return (Enum.AccessoryType :: any)[name]
		end)
		if okEnum and accessoryType == item then
			return true
		end
	end
	return false
end

function PicnicGear.isClothing(child: Instance): boolean
	return child:IsA("Shirt")
		or child:IsA("Pants")
		or child:IsA("ShirtGraphic")
		or accessoryTypeIn(child, PicnicGear.CLOTHING_ACCESSORIES)
end

local SIDEWAYS = CFrame.Angles(0, math.rad(90), 0) -- 원기둥 축을 앞뒤(Z)로

-- 회색 카라 + 곰돌이 패치 (몸통 앞)
local function addShirtDetails(model: Model, torso: BasePart)
	local s = torso.Size
	local u = PicnicGear.UNIFORM
	local details = Instance.new("Model")
	details.Name = "UniformDetails"
	local front = -s.Z / 2 - 0.03
	-- 카라: 목 둘레 띠 + 앞쪽으로 늘어진 두 날개
	gearPart(
		details,
		"CollarBand",
		Vector3.new(s.X * 0.5, 0.12, s.Z + 0.06),
		u.collar,
		torso.CFrame * CFrame.new(0, s.Y / 2 - 0.02, 0)
	)
	for _, side in { -1, 1 } do
		gearPart(
			details,
			"CollarFlap",
			Vector3.new(s.X * 0.2, s.Y * 0.2, 0.06),
			u.collar,
			torso.CFrame
				* CFrame.new(side * s.X * 0.12, s.Y / 2 - s.Y * 0.11, front)
				* CFrame.Angles(0, 0, math.rad(side * 28))
		)
	end
	-- 곰돌이 패치 (입은 사람 기준 왼쪽 가슴)
	local bear = torso.CFrame * CFrame.new(-s.X * 0.22, s.Y * 0.08, front)
	local d = math.min(s.X, s.Y) * 0.17
	gearPart(details, "BearFace", Vector3.new(0.05, d, d), u.bear, bear * SIDEWAYS, "Cylinder")
	for _, side in { -1, 1 } do
		gearPart(
			details,
			"BearEar",
			Vector3.new(d * 0.4, d * 0.4, d * 0.4),
			u.bear,
			bear * CFrame.new(side * d * 0.38, d * 0.42, 0),
			"Ball"
		)
	end
	gearPart(
		details,
		"BearMuzzle",
		Vector3.new(0.04, d * 0.4, d * 0.4),
		u.bearMuzzle,
		bear * CFrame.new(0, -d * 0.12, -0.04) * SIDEWAYS,
		"Cylinder"
	)
	weldAll(details, torso)
	details.Parent = model
end

-- 남색 치마 (허리에서 허벅지 중간까지, 아래로 살짝 퍼짐)
local function addSkirt(model: Model, hips: BasePart)
	local s = hips.Size
	local u = PicnicGear.UNIFORM
	local skirt = Instance.new("Model")
	skirt.Name = "UniformSkirt"
	-- 허리 기준점: R15는 LowerTorso 가운데, R6 대체 모델은 Torso 아래쪽
	local waist = if hips.Name == "Torso" then hips.CFrame * CFrame.new(0, -s.Y / 2 + 0.2, 0) else hips.CFrame
	local width = s.X
	local length = width * 0.55 -- 허벅지 중간까지
	gearPart(
		skirt,
		"Skirt",
		Vector3.new(width * 1.06, length, s.Z * 1.3),
		u.shorts,
		waist * CFrame.new(0, -length * 0.35, 0)
	)
	gearPart(
		skirt,
		"Hem",
		Vector3.new(width * 1.2, length * 0.3, s.Z * 1.5),
		u.shorts,
		waist * CFrame.new(0, -length * 0.7, 0)
	)
	weldAll(skirt, hips)
	skirt.Parent = model
end

-- options.skirt: 치마 (기본은 반바지), options.skin: 피부색 (기본은 머리 색)
function PicnicGear.applyUniform(model: Model, options: { skirt: boolean?, skin: Color3? }?)
	local opts = options or {}
	for _, child in model:GetChildren() do
		if PicnicGear.isClothing(child) or child:IsA("BodyColors") then
			child:Destroy() -- 원래 옷과 몸 색 설정(다시 칠해 버림)은 뺀다
		end
	end
	local head = model:FindFirstChild("Head")
	local skin = opts.skin or (if head and head:IsA("BasePart") then head.Color else Color3.fromRGB(255, 220, 185))
	local u = PicnicGear.UNIFORM
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			local role = PicnicGear.uniformRole(child.Name, opts.skirt)
			if role then
				child.Color = if role == "skin" then skin else (u :: any)[role]
				if child:IsA("MeshPart") then
					pcall(function()
						(child :: MeshPart).TextureID = "" -- 몸 메시에 그려진 무늬 지우기
					end)
				end
			end
		end
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") and not model:FindFirstChild("UniformDetails") then
		addShirtDetails(model, torso)
	end
	local hips = model:FindFirstChild("LowerTorso") or model:FindFirstChild("Torso")
	if opts.skirt and hips and hips:IsA("BasePart") and not model:FindFirstChild("UniformSkirt") then
		addSkirt(model, hips)
	end
end

local function bagColor(index: number): Color3
	return PicnicGear.BAG_COLORS[(index - 1) % #PicnicGear.BAG_COLORS + 1]
end

-- 봇 하나에 원복·모자·가방을 모두 입힌다 (여자아이면 치마). 가방 색은 index로 돌아가며
function PicnicGear.equip(model: Model, index: number)
	-- 봇 머리카락이 너무 높이 솟아 모자를 덮으면 그 머리카락은 뺀다 (모자가 안 보이던 문제)
	for _, accessory in (PicnicGear.coveringAccessories(model)) do
		accessory:Destroy()
	end
	PicnicGear.applyUniform(model, { skirt = model:GetAttribute("Girl") == true })
	PicnicGear.addHat(model)
	PicnicGear.addBackpack(model, bagColor(index))
end

-- 플레이어 아바타의 모자·등 장신구는 유치원 모자·가방과 겹쳐서 뺀다 (머리카락·얼굴 장신구·옷은 그대로)
PicnicGear.CLASHING_ACCESSORIES = { "Hat", "Back" }

function PicnicGear.isClashing(accessory: Instance): boolean
	if not accessory:IsA("Accessory") then
		return false
	end
	local ok, accessoryType = pcall(function()
		return (accessory :: Accessory).AccessoryType
	end)
	if not ok or accessoryType == nil then
		return false
	end
	for _, name in PicnicGear.CLASHING_ACCESSORIES do
		if accessoryType == (Enum.AccessoryType :: any)[name] then
			return true
		end
	end
	return false
end

local function removeClashing(character: Model)
	for _, child in character:GetChildren() do
		if PicnicGear.isClashing(child) then
			child:Destroy()
		end
	end
end

-- 플레이어 머리카락이 높이 솟았으면 모자를 이만큼 올려 얹는다
function PicnicGear.hatLift(character: Model): number
	local _, overflow = PicnicGear.coveringAccessories(character)
	return math.min(overflow, PicnicGear.MAX_HAT_LIFT)
end

-- 노란 모자·가방이 없으면 다시 씌운다 (쪽지 선물을 벗길 때도 쓴다)
function PicnicGear.restorePlayerGear(player: Player, character: Model)
	if not character:FindFirstChild("KinderHat") then
		-- 플레이어 머리카락은 그대로 두고, 높이 솟은 머리면 모자를 그 위로 올려 얹는다
		PicnicGear.addHat(character, PicnicGear.hatLift(character))
	end
	if not character:FindFirstChild("Backpack") then
		PicnicGear.addBackpack(character, bagColor(math.abs(player.UserId) % #PicnicGear.BAG_COLORS + 1))
	end
end

-- 사람 캐릭터에 원복·모자·가방을 다 입힌 뒤 부를 함수 (쪽지 선물을 이어서 입힌다)
function PicnicGear.onPlayerEquipped(fn: (Player, Model) -> ())
	table.insert(equippedCallbacks, fn)
end

-- 사람 플레이어: 아바타가 다 불러와진 뒤 겹치는 모자·등 장신구와 옷을 벗기고 원복·모자·가방을 입힌다
function PicnicGear.equipPlayer(player: Player, character: Model)
	task.spawn(function()
		local head = character:WaitForChild("Head", 10)
		if not head then
			return
		end
		-- 아바타(장신구·몸 크기)가 다 불러와질 때까지 최대 5초 기다린다
		local loaded = false
		pcall(function()
			loaded = player:HasAppearanceLoaded()
		end)
		if not loaded then
			local done = false
			local connection
			pcall(function()
				connection = player.CharacterAppearanceLoaded:Connect(function()
					done = true
				end)
			end)
			local waited = 0
			while not done and waited < 5 do
				waited += task.wait(0.1)
			end
			if connection then
				connection:Disconnect()
			end
		end
		if player.Character ~= character or not character.Parent then
			return
		end
		removeClashing(character)
		PicnicGear.applyUniform(character) -- 원래 옷을 벗고 원복 (피부·머리카락·얼굴은 그대로)
		character.ChildAdded:Connect(function(child)
			if PicnicGear.isClashing(child) or PicnicGear.isClothing(child) then
				task.defer(function()
					child:Destroy()
				end)
			end
		end)
		PicnicGear.restorePlayerGear(player, character)
		character:SetAttribute("GearReady", true)
		for _, fn in equippedCallbacks do
			task.spawn(fn, player, character)
		end
	end)
end

return PicnicGear
