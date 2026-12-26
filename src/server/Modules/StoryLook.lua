-- StoryLook: 과자 나라와 밀림 유적지 NPC의 모자 (기획서 v1.23, v1.30, 4.7절)
--   마녀: 보라 띠를 두른 검은 고깔모자 / 제빵사: 하얀 주방장 모자 / 헨젤: 초록 모자와 깃털 / 그레텔: 빨간 머릿수건
--   탐험가: 둥근 탐험 모자 / 고고학자: 챙 넓은 갈색 모자
-- 파트는 PicnicGear·SantaLook처럼 Weld(C0 직접 지정)로 머리에 붙인다. 부딪히지 않고 무게도 없다.

local StoryLook = {}

StoryLook.NAME = "StoryHat"

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function headSize(head: BasePart): (number, number)
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType == Enum.MeshType.Head then
		return 1.25, 1.25
	end
	return math.max(head.Size.X, head.Size.Z), head.Size.Y
end

local function piece(
	hat: Model,
	head: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: string?
)
	local p = Instance.new("Part")
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		p.Shape = Enum.PartType.Ball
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
	p.CFrame = head.CFrame * offset
	p.Parent = hat
	local weld = Instance.new("Weld")
	weld.Name = "StoryWeld"
	weld.Part0 = head
	weld.Part1 = p
	weld.C0 = offset
	weld.C1 = CFrame.new()
	weld.Parent = p
end

-- y = 머리 꼭대기에서의 높이, d = 지름, t = 두께 (모두 머리 크기에 대한 비율)
local HATS = {}

function HATS.Witch(disc, _ball)
	local black = Color3.fromRGB(48, 36, 66)
	disc("Brim", -0.12, 2.1, 0.08, black)
	disc("Band", 0, 1.14, 0.16, Color3.fromRGB(176, 106, 240))
	for i = 0, 4 do
		disc("Cone" .. i, 0.18 + i * 0.22, 1.06 - i * 0.21, 0.24, black, i * i * 0.025)
	end
end

function HATS.Baker(disc, ball)
	local white = Color3.fromRGB(252, 250, 246)
	disc("Band", 0.02, 1.12, 0.36, white)
	ball("Puff", 0.42, 1.25, white, 0, 0)
	ball("PuffL", 0.36, 0.85, white, -0.42, 0)
	ball("PuffR", 0.36, 0.85, white, 0.42, 0)
end

function HATS.Hansel(disc, ball)
	local green = Color3.fromRGB(64, 140, 76)
	disc("Brim", -0.1, 1.55, 0.08, green)
	disc("Crown", 0.06, 1.1, 0.3, green)
	disc("Top", 0.26, 0.85, 0.16, green)
	ball("Feather", 0.3, 0.3, Color3.fromRGB(232, 48, 66), 0.52, 0)
end

function HATS.Gretel(disc, ball)
	local red = Color3.fromRGB(232, 60, 80)
	disc("Scarf", -0.06, 1.16, 0.28, red)
	disc("ScarfTop", 0.1, 0.9, 0.14, red)
	ball("KnotL", -0.05, 0.36, red, -0.18, 0.62)
	ball("KnotR", -0.05, 0.36, red, 0.18, 0.62)
end

function HATS.Explorer(disc, ball)
	local khaki = Color3.fromRGB(222, 200, 150)
	disc("Brim", -0.08, 1.65, 0.08, khaki)
	disc("Band", 0.03, 1.16, 0.16, Color3.fromRGB(120, 84, 50))
	disc("Crown", 0.2, 1.1, 0.24, khaki)
	ball("Dome", 0.26, 0.95, khaki, 0, 0)
end

function HATS.Archaeologist(disc)
	local brown = Color3.fromRGB(122, 84, 52)
	disc("Brim", -0.08, 1.85, 0.07, brown)
	disc("Band", 0.03, 1.14, 0.14, Color3.fromRGB(60, 42, 30))
	disc("Crown", 0.22, 1.08, 0.28, brown)
	disc("Top", 0.4, 0.8, 0.12, brown)
end

-- 역할에 맞는 모자가 있으면 씌운다. 원래 쓰고 있던 장신구는 머리카락까지 뗀다 (모자를 뚫고 나오지 않게)
function StoryLook.dress(model: Model, role: string)
	local make = HATS[role]
	local head = model:FindFirstChild("Head")
	if not make or not (head and head:IsA("BasePart")) then
		return
	end
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") then
			child:Destroy()
		end
	end
	local w, h = headSize(head)
	local hat = Instance.new("Model")
	hat.Name = StoryLook.NAME
	make(function(name: string, y: number, d: number, t: number, color: Color3, back: number?)
		local offset = CFrame.new(0, h / 2 + y * h, (back or 0) * w) * UPRIGHT
		piece(hat, head, name, Vector3.new(t * h, d * w, d * w), offset, color, "Cylinder")
	end, function(name: string, y: number, d: number, color: Color3, x: number, z: number)
		piece(hat, head, name, Vector3.one * d * w, CFrame.new(x * w, h / 2 + y * h, z * w), color, "Ball")
	end)
	-- 머리카락 대신 뒤통수를 덮는 머리
	local hair = if role == "Witch" then Color3.fromRGB(150, 150, 165) else Color3.fromRGB(150, 98, 52)
	piece(hat, head, "Hair", Vector3.new(w * 1.06, h * 0.75, w * 0.5), CFrame.new(0, h * 0.06, w * 0.32), hair)
	hat.Parent = model
end

return StoryLook
