-- PicnicGear: 봇과 플레이어에게 씌우는 유치원 소풍 차림 (노란 유치원 모자 + 작은 백팩)
--
--   * 카탈로그 아이템이 아니라 파트로 직접 만든다 (항상 불러와지고, 모양·색을 마음대로 바꿀 수 있음)
--   * 머리(Head)와 몸통(UpperTorso 또는 R6 Torso)에 붙여서 걷기 동작을 따라 움직인다
--   * 무게 없음, 부딪힘·터치·레이캐스트 없음 (움직임과 보물 시야에 영향 없음)

local PicnicGear = {}

PicnicGear.HAT_COLOR = Color3.fromRGB(255, 214, 10) -- 유치원 노란 모자
PicnicGear.HAT_BAND_COLOR = Color3.fromRGB(255, 255, 255)
PicnicGear.BAG_COLORS = {
	Color3.fromRGB(235, 90, 90),
	Color3.fromRGB(90, 150, 235),
	Color3.fromRGB(250, 150, 190),
	Color3.fromRGB(110, 200, 120),
	Color3.fromRGB(170, 120, 220),
	Color3.fromRGB(255, 160, 60),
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

local function weldAll(folder: Instance, to: BasePart)
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = to
			weld.Part1 = p
			weld.Parent = p
		end
	end
end

-- 원기둥 파트는 X축이 길이 방향이라 세우려면 Z축으로 90도 돌린다
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- 노란 유치원 모자: 둥근 몸통 + 챙 + 흰 띠 + 꼭지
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

-- lift: 모자를 이만큼 위로 올려 씌운다 (큰 머리카락 위에 얹을 때)
function PicnicGear.addHat(model: Model, lift: number?): Model?
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local w, h = headSize(head)
	local top = head.CFrame * CFrame.new(0, h / 2 + (lift or 0), 0)
	local hat = Instance.new("Model")
	hat.Name = "KinderHat"
	local brimY = -h * 0.2 -- 챙 높이 (머리 꼭대기 기준)
	local crownHeight = h * 0.5
	local crownWidth = w * 1.12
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
		Vector3.new(crownWidth, crownWidth * 0.6, crownWidth),
		color,
		top * CFrame.new(0, brimY + crownHeight, 0),
		"Ellipsoid"
	)
	gearPart(
		hat,
		"Brim",
		Vector3.new(0.1, w * 1.6, w * 1.6),
		color,
		top * CFrame.new(0, brimY, 0) * UPRIGHT,
		"Cylinder"
	)
	gearPart(
		hat,
		"Band",
		Vector3.new(h * 0.12, crownWidth + 0.04, crownWidth + 0.04),
		PicnicGear.HAT_BAND_COLOR,
		top * CFrame.new(0, brimY + h * 0.1, 0) * UPRIGHT,
		"Cylinder"
	)
	gearPart(
		hat,
		"Button",
		Vector3.new(0.22, 0.22, 0.22),
		color,
		top * CFrame.new(0, brimY + crownHeight + crownWidth * 0.29, 0),
		"Ball"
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

local function bagColor(index: number): Color3
	return PicnicGear.BAG_COLORS[(index - 1) % #PicnicGear.BAG_COLORS + 1]
end

-- 봇 하나에 모자와 가방을 모두 입힌다. 가방 색은 index로 돌아가며
function PicnicGear.equip(model: Model, index: number)
	-- 봇 머리카락이 너무 높이 솟아 모자를 덮으면 그 머리카락은 뺀다 (모자가 안 보이던 문제)
	for _, accessory in (PicnicGear.coveringAccessories(model)) do
		accessory:Destroy()
	end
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

-- 사람 플레이어: 아바타가 다 불러와진 뒤 겹치는 모자·등 장신구를 빼고 모자와 가방을 입힌다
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
		character.ChildAdded:Connect(function(child)
			if PicnicGear.isClashing(child) then
				task.defer(function()
					child:Destroy()
				end)
			end
		end)
		if not character:FindFirstChild("KinderHat") then
			-- 플레이어 머리카락은 그대로 두고, 높이 솟은 머리면 모자를 그 위로 올려 얹는다
			local _, overflow = PicnicGear.coveringAccessories(character)
			PicnicGear.addHat(character, math.min(overflow, PicnicGear.MAX_HAT_LIFT))
		end
		if not character:FindFirstChild("Backpack") then
			PicnicGear.addBackpack(character, bagColor(math.abs(player.UserId) % #PicnicGear.BAG_COLORS + 1))
		end
	end)
end

return PicnicGear
