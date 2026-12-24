-- SweetsKit: 과자 나라 맵(SweetsBuilder, SweetsHouses)이 함께 쓰는 색과 과자 부품
-- 지팡이 사탕, 막대사탕, 도넛, 크림 방울, 딸기, 젤리 곰처럼 여러 곳에 나오는 것을 만든다.

local CollectionService = game:GetService("CollectionService")

local DetailKit = require(script.Parent.DetailKit)
local MapBuilder = require(script.Parent.MapBuilder)
local SweetsLayout = require(script.Parent.SweetsLayout)

local H = MapBuilder.helpers
local make, block, ball = H.make, H.block, H.ball
local trim = DetailKit.trim

local SweetsKit = {}

local O = SweetsLayout.ORIGIN
local SMOOTH = Enum.Material.SmoothPlastic

local CREAM = Color3.fromRGB(255, 248, 238)
local RED = Color3.fromRGB(232, 48, 66)
local COOKIE = Color3.fromRGB(206, 142, 80)
local DARK_COOKIE = Color3.fromRGB(168, 106, 58)
local CHOCO = Color3.fromRGB(96, 56, 36)
local MILK_CHOCO = Color3.fromRGB(140, 86, 54)
local WAFER = Color3.fromRGB(236, 190, 122)
local CANDY = {
	Color3.fromRGB(255, 82, 120), -- 딸기
	Color3.fromRGB(255, 196, 48), -- 레몬
	Color3.fromRGB(64, 200, 240), -- 소다
	Color3.fromRGB(120, 214, 80), -- 사과
	Color3.fromRGB(176, 106, 240), -- 포도
	Color3.fromRGB(255, 140, 50), -- 오렌지
}
local FLOSS = {
	Color3.fromRGB(255, 172, 208),
	Color3.fromRGB(164, 216, 255),
	Color3.fromRGB(214, 184, 255),
	Color3.fromRGB(255, 226, 150),
}

local function pick(list: { Color3 }, i: number): Color3
	return list[(i - 1) % #list + 1]
end

-- 땅 위 월드 위치
local function ground(x: number, z: number): Vector3
	return O + Vector3.new(x, SweetsLayout.groundHeight(x, z), z)
end

local function up(p: Vector3, y: number): Vector3
	return p + Vector3.new(0, y, 0)
end

-- 두 점을 잇는 둥근 막대
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, diameter: number, props)
	props.Size = Vector3.new((b - a).Magnitude, diameter, diameter)
	props.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	props.Material = props.Material or SMOOTH
	return make("Part", parent, name, props, Enum.PartType.Cylinder)
end

-- 납작하거나 길쭉한 공 (Ball 모양 파트는 늘 동그래서, 상자에 구 메시를 씌운다)
local function ellipsoid(parent: Instance, name: string, props)
	local p = block(parent, name, props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function nightLight(parent: Instance, range: number, color: Color3)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = 1.3
	light.Color = color
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	CollectionService:AddTag(light, "NightLight")
end

---------------------------------------------------------------------------
-- 과자 부품
---------------------------------------------------------------------------

-- 지팡이 사탕: 빨강·하양 마디가 번갈아. dir = 갈고리가 휘는 방향
local function candyCane(parent: Instance, name: string, base: Vector3, h: number, thick: number, dir: Vector3)
	local m = DetailKit.model(parent, name)
	local radius = h * 0.2
	local points = {}
	local straight = h - radius
	local steps = 6
	for i = 0, steps do
		table.insert(points, up(base, -0.3 + (straight + 0.3) * i / steps))
	end
	for i = 1, 6 do
		local a = math.rad(i * 32)
		table.insert(points, up(base, straight + math.sin(a) * radius) + dir * (radius - math.cos(a) * radius))
	end
	for i = 1, #points - 1 do
		-- 휘는 곳만 마디를 조금 겹친다. 곧은 곳에서 겹치면 빨강과 하양이 같은 면에서 깜빡인다
		local overlap = if i > steps then (points[i + 1] - points[i]).Unit * 0.12 else Vector3.zero
		rod(m, "Cane" .. i, points[i], points[i + 1] + overlap, thick, {
			Color = if i % 2 == 0 then CREAM else RED,
			CanCollide = i <= steps,
		})
	end
	return m
end

-- 막대사탕 머리: 겹친 원판으로 소용돌이 무늬. face = 바라보는 방향 (앞뒤 모두 보인다)
local function lollipopHead(
	parent: Instance,
	center: Vector3,
	diameter: number,
	yaw: number,
	color: Color3,
	simple: boolean?
)
	local face = CFrame.new(center) * CFrame.Angles(0, yaw, 0) -- 원기둥 축(X)이 앞뒤
	local rings = if simple
		then { { 1, color }, { 0.6, CREAM } }
		else {
			{ 1, color },
			{ 0.78, CREAM },
			{ 0.56, color },
			{ 0.32, CREAM },
		}
	for i, ring in rings do
		make("Part", parent, "Swirl" .. i, {
			Size = Vector3.new(diameter * 0.13 + i * 0.4, diameter * ring[1], diameter * ring[1]),
			CFrame = face,
			Color = ring[2],
			Material = SMOOTH,
			CanCollide = false,
		}, Enum.PartType.Cylinder)
	end
end

-- 도넛: 안쪽 원 둘레를 원기둥 마디로. cf의 XZ 평면에 눕는다 (윗면 +Y에 크림과 스프링클)
local function donut(
	parent: Instance,
	name: string,
	cf: CFrame,
	ring: number,
	tube: number,
	color: Color3,
	solid: boolean
)
	local m = DetailKit.model(parent, name)
	local n = 14
	local length = 2 * (ring + tube * 0.5) * math.tan(math.pi / n) + 0.2
	for i = 1, n do
		local seg = cf * CFrame.Angles(0, i * 2 * math.pi / n, 0) * CFrame.new(ring, 0, 0)
		local along = seg * CFrame.Angles(0, math.rad(90), 0)
		make("Part", m, "Dough", {
			Size = Vector3.new(length, tube * 2, tube * 2),
			CFrame = along,
			Color = Color3.fromRGB(226, 164, 92),
			Material = SMOOTH,
			CanCollide = solid,
		}, Enum.PartType.Cylinder)
		make("Part", m, "Icing", {
			Size = Vector3.new(length + 0.3, tube * 1.84, tube * 1.84),
			CFrame = seg * CFrame.new(0, tube * 0.22, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color = color,
			Material = SMOOTH,
			CanCollide = false,
		}, Enum.PartType.Cylinder)
		block(
			m,
			"Sprinkle",
			trim({
				Size = Vector3.new(tube * 0.13, tube * 0.13, tube * 0.42),
				CFrame = seg
					* CFrame.new((i % 3 - 1) * tube * 0.4, tube * (1.12 - (i % 3 - 1) ^ 2 * 0.1), 0)
					* CFrame.Angles(0, i * 1.9, 0),
				Color = pick(CANDY, i),
				Material = SMOOTH,
			})
		)
	end
end

-- 크림 방울 줄: 원 둘레를 따라 흘러내리는 크림
local function creamRing(
	parent: Instance,
	name: string,
	center: Vector3,
	r: number,
	count: number,
	size: number,
	color: Color3
)
	for i = 1, count do
		local a = i * 2 * math.pi / count
		local drop = size * (0.85 + (i * 7 % 5) * 0.1)
		ball(
			parent,
			name,
			trim({
				Size = Vector3.one * drop,
				CFrame = CFrame.new(center + Vector3.new(math.cos(a) * r, -(i % 3) * size * 0.18, math.sin(a) * r)),
				Color = color,
				Material = SMOOTH,
			})
		)
	end
end

-- 젤리 곰. cf = 발밑 가운데, 앞(-Z)을 본다
local function gummyBear(parent: Instance, name: string, cf: CFrame, s: number, color: Color3)
	local m = DetailKit.model(parent, name)
	local function blob(part: string, size: Vector3, at: Vector3, solid: boolean?)
		ellipsoid(m, part, {
			Size = size * s,
			CFrame = cf * CFrame.new(at * s),
			Color = color,
			Material = SMOOTH,
			Transparency = 0.12,
			CanCollide = solid == true,
		})
	end
	blob("Body", Vector3.new(6, 7, 5), Vector3.new(0, 3.6, 0), true)
	blob("Belly", Vector3.new(4.2, 4.6, 2), Vector3.new(0, 3.4, -1.9))
	blob("Head", Vector3.new(4.8, 4.4, 4.4), Vector3.new(0, 8.4, -0.2))
	blob("Snout", Vector3.new(2, 1.5, 1.6), Vector3.new(0, 7.9, -2.2))
	for _, side in { -1, 1 } do
		blob("Ear", Vector3.new(1.8, 1.8, 1.2), Vector3.new(side * 1.8, 10.4, 0))
		blob("Arm", Vector3.new(2, 3.4, 2), Vector3.new(side * 2.8, 4.8, -1.2))
		blob("Leg", Vector3.new(2.5, 2.4, 4), Vector3.new(side * 2.1, 1.2, -2))
		ball(
			m,
			"Eye",
			trim({
				Size = Vector3.one * 0.6 * s,
				CFrame = cf * CFrame.new(Vector3.new(side * 0.95, 8.9, -2.15) * s),
				Color = CHOCO,
				Material = SMOOTH,
			})
		)
	end
	return m
end

SweetsKit.CREAM = CREAM
SweetsKit.RED = RED
SweetsKit.COOKIE = COOKIE
SweetsKit.DARK_COOKIE = DARK_COOKIE
SweetsKit.CHOCO = CHOCO
SweetsKit.MILK_CHOCO = MILK_CHOCO
SweetsKit.WAFER = WAFER
SweetsKit.CANDY = CANDY
SweetsKit.FLOSS = FLOSS
SweetsKit.pick = pick
SweetsKit.ground = ground
SweetsKit.up = up
SweetsKit.rod = rod
SweetsKit.ellipsoid = ellipsoid
SweetsKit.nightLight = nightLight
SweetsKit.candyCane = candyCane
SweetsKit.lollipopHead = lollipopHead
SweetsKit.donut = donut
SweetsKit.creamRing = creamRing
SweetsKit.gummyBear = gummyBear

return SweetsKit
