-- LayoutBuilder: 맵마다 보물 후보 지점과 소품 배치(Layout 1~4)를 ServerStorage에 만든다 (기획서 4.3, 4.4, 15절)
--
-- 만든 결과 (클라이언트에는 복제되지 않음). <MapId>는 PicnicPark, SunnyBeach 등
--   ServerStorage/MapData/<MapId>/Fixed/                     고정 후보 지점 (작은 파트, 속성 SpawnId·Zone)
--   ServerStorage/MapData/<MapId>/Layouts/Layout1..4/Props/  소품 모델
--   ServerStorage/MapData/<MapId>/Layouts/Layout1..4/SpawnPoints/ 배치별 후보 지점
--
-- 이미 있으면 만들지 않는다. Studio에서 직접 고친 배치가 있으면 그대로 쓴다.
-- 편집 모드에서 파트로 남기려면 Command Bar에서:
--   require(game.ServerScriptService.Server.Modules.LayoutBuilder).buildAll()
-- 소품을 옮기거나 바꿀 때는 그 근처의 SpawnPoints 파트도 같이 옮긴다.

local ServerStorage = game:GetService("ServerStorage")

local MapRegistry = require(script.Parent.MapRegistry)
local NatureKit = require(script.Parent.NatureKit)
local SpawnPlan = require(script.Parent.SpawnPlan)
local TerrainBuilder = require(script.Parent.TerrainBuilder)

local LayoutBuilder = {}

-- 숨길 자리·소품 모양을 바꾸면 올린다. 예전에 만든 배치가 있으면 새로 만든다
LayoutBuilder.VERSION = 8

local function folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing :: Folder
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function part(parent: Instance, name: string, props: { [string]: any }, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- 지형 위 지점은 실제 지형 표면에 맞춘다 (계산한 높이와 지형 표면이 조금 다를 수 있어서)
local function snapped(position: Vector3, lift: number): Vector3
	local y = TerrainBuilder.surfaceY(position, position.Y - lift)
	return Vector3.new(position.X, y + lift, position.Z)
end

local function spawnMarker(parent: Instance, point): Vector3
	local position
	if point.onPart or point.indoor then
		position = point.position
	elseif point.liftFrom then
		-- 소품 위·속에 숨긴 쪽지: 소품이 선 땅 높이 기준 (소품도 같은 방법으로 땅에 맞춘다)
		local groundY = TerrainBuilder.surfaceY(point.liftFrom, point.liftFrom.Y)
		position = Vector3.new(point.position.X, groundY + point.lift, point.position.Z)
	else
		position = snapped(point.position, SpawnPlan.POINT_LIFT)
	end
	local marker = part(parent, point.id, {
		Size = Vector3.new(0.6, 0.6, 0.6),
		CFrame = CFrame.new(position),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Color = Color3.fromRGB(255, 0, 255),
	})
	marker:SetAttribute("SpawnId", point.id)
	marker:SetAttribute("Zone", point.zone)
	if point.spot then
		marker:SetAttribute("Spot", point.spot) -- 힌트 NPC용 장소 이름 (4.7절)
	end
	if point.pose then
		marker:SetAttribute("Pose", point.pose) -- 쪽지를 놓는 모양 (클라이언트가 그린다)
	end
	if point.yaw then
		marker:SetAttribute("Yaw", point.yaw)
	end
	if point.approach then
		-- 봇이 걸어가서 서는 자리. 건물 안은 층 바닥 그대로
		marker:SetAttribute("Approach", if point.indoor then point.approach else snapped(point.approach, 0))
	end
	if point.indoor then
		marker:SetAttribute("Indoor", true) -- 건물 안 (맵마다 집 안에 숨길 수를 정한다, OUTDOOR_NOTES)
	end
	if point.search then
		marker:SetAttribute("Search", true) -- 뒤져 봐야 나오는 자리 (4.10절)
	end
	return position
end

local PROP_BUILDERS = {}

function PROP_BUILDERS.Tree(model: Model, base: CFrame, s: number)
	part(model, "Trunk", {
		Size = Vector3.new(1.6, 9, 1.6) * s,
		CFrame = base * CFrame.new(0, 4.5 * s, 0),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
	})
	part(model, "Leaves", {
		Size = Vector3.new(10, 10, 10) * s,
		CFrame = base * CFrame.new(0, 11 * s, 0),
		Color = Color3.fromRGB(85, 165, 75),
		Material = Enum.Material.Grass,
		CanCollide = false,
	}, Enum.PartType.Ball)
	-- 손이 닿는 낮은 가지 (쪽지를 끼워 두는 곳, MapLayout.PROP_SPOTS.Tree)
	local slope = math.rad(25)
	local start = Vector3.new(0.6, 4.2, 0) * s
	local direction = Vector3.new(math.cos(slope), math.sin(slope), 0)
	part(model, "Branch", {
		Size = Vector3.new(3.6, 0.6, 0.6) * s,
		CFrame = base * CFrame.new(start + direction * 1.8 * s) * CFrame.Angles(0, 0, slope),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
		CanCollide = false,
	}, Enum.PartType.Cylinder)
	part(model, "Twig", {
		Size = Vector3.new(1.6, 0.3, 0.3) * s,
		CFrame = base
			* CFrame.new(start + direction * 3.2 * s + Vector3.new(0.3, 0.5, 0) * s)
			* CFrame.Angles(0, 0, math.rad(60)),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
		CanCollide = false,
	}, Enum.PartType.Cylinder)
end

function PROP_BUILDERS.Bush(model: Model, base: CFrame, s: number)
	for i, offset in { Vector3.new(0, 1.2, 0), Vector3.new(1.3, 0.9, 0.6), Vector3.new(-1.2, 0.9, -0.5) } do
		part(model, "Leaves" .. i, {
			Size = Vector3.new(3, 3, 3) * s,
			CFrame = base * CFrame.new(offset * s),
			Color = Color3.fromRGB(70, 140, 60),
			Material = Enum.Material.Grass,
		}, Enum.PartType.Ball)
	end
end

-- 큰 바위 + 작은 바위. 둘 사이에 좁은 틈이 있다 (쪽지를 끼우는 곳, PROP_SPOTS.Rock)
function PROP_BUILDERS.Rock(model: Model, base: CFrame, s: number)
	part(model, "Rock", {
		Size = Vector3.new(4, 2.4, 3.2) * s,
		CFrame = base * CFrame.new(0, 1 * s, 0) * CFrame.Angles(0.15, 0, 0.1),
		Color = Color3.fromRGB(135, 135, 130),
		Material = Enum.Material.Slate,
	})
	part(model, "SmallRock", {
		Size = Vector3.new(2.6, 2, 2.2) * s,
		CFrame = base * CFrame.new(-0.3 * s, 0.8 * s, 3.3 * s) * CFrame.Angles(-0.18, 0.1, -0.08),
		Color = Color3.fromRGB(125, 125, 120),
		Material = Enum.Material.Slate,
	})
end

function PROP_BUILDERS.Bench(model: Model, base: CFrame, _s: number)
	part(model, "Seat", {
		Size = Vector3.new(6, 0.5, 2),
		CFrame = base * CFrame.new(0, 2, 0),
		Color = Color3.fromRGB(150, 105, 65),
		Material = Enum.Material.WoodPlanks,
	})
	part(model, "Back", {
		Size = Vector3.new(6, 1.6, 0.4),
		CFrame = base * CFrame.new(0, 3.2, 0.9),
		Color = Color3.fromRGB(150, 105, 65),
		Material = Enum.Material.WoodPlanks,
	})
	for i, dx in { -2.6, 2.6 } do
		part(model, "Leg" .. i, {
			Size = Vector3.new(0.5, 1.8, 1.6),
			CFrame = base * CFrame.new(dx, 0.9, 0),
			Color = Color3.fromRGB(80, 80, 85),
			Material = Enum.Material.Metal,
		})
	end
end

function PROP_BUILDERS.Stump(model: Model, base: CFrame, s: number)
	part(model, "Stump", {
		Size = Vector3.new(1.6 * s, 2.4 * s, 2.4 * s),
		CFrame = base * CFrame.new(0, 0.8 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(125, 90, 60),
		Material = Enum.Material.Wood,
	}, Enum.PartType.Cylinder)
	-- 가운데가 썩어 파인 구멍 (속을 들여다보는 그루터기)
	part(model, "Hollow", {
		Size = Vector3.new(0.3, 1.3 * s, 1.3 * s),
		CFrame = base * CFrame.new(0, 1.6 * s - 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(55, 38, 25),
		Material = Enum.Material.Wood,
		CanCollide = false,
	}, Enum.PartType.Cylinder)
end

-- 여닫는 상자들 (4.10절). 뚜껑 파트에는 Lid 속성을 달고, 모델의 Hinge 속성에 경첩 위치를 둔다.
-- 찾아보면 그 사람 화면에서만 뚜껑이 열린다 (SearchController). 앞면은 -Z 쪽.
-- inside: 뚜껑 바로 밑의 어두운 판. 열었을 때 속이 빈 상자처럼 보인다
local function lidded(model: Model, hinge: CFrame, lidParts: { Part }, inside: CFrame, insideSize: Vector2)
	model:SetAttribute("Hinge", hinge)
	part(model, "Inside", {
		Size = Vector3.new(insideSize.X, 0.22, insideSize.Y),
		CFrame = inside,
		Color = Color3.fromRGB(50, 38, 30),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	for _, p in lidParts do
		p:SetAttribute("Lid", true)
	end
end

-- 나무 상자
function PROP_BUILDERS.Crate(model: Model, base: CFrame, _s: number)
	local wood = Color3.fromRGB(165, 118, 70)
	local dark = Color3.fromRGB(115, 78, 45)
	part(model, "Box", {
		Size = Vector3.new(3, 1.6, 2.2),
		CFrame = base * CFrame.new(0, 0.8, 0),
		Color = wood,
		Material = Enum.Material.WoodPlanks,
	})
	for i, x in { -1.2, 1.2 } do
		part(model, "Band" .. i, {
			Size = Vector3.new(0.3, 1.4, 2.44),
			CFrame = base * CFrame.new(x, 0.75, 0),
			Color = dark,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	local lid = part(model, "Lid", {
		Size = Vector3.new(3.2, 0.3, 2.4),
		CFrame = base * CFrame.new(0, 1.75, 0),
		Color = dark,
		Material = Enum.Material.WoodPlanks,
	})
	local latch = part(model, "Latch", {
		Size = Vector3.new(0.4, 0.5, 0.2),
		CFrame = base * CFrame.new(0, 1.6, -1.22),
		Color = Color3.fromRGB(225, 185, 80),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	lidded(model, base * CFrame.new(0, 1.6, 1.2), { lid, latch }, base * CFrame.new(0, 1.59, 0), Vector2.new(2.6, 1.8))
end

-- 소풍 바구니 (공원)
function PROP_BUILDERS.Basket(model: Model, base: CFrame, _s: number)
	local wicker = Color3.fromRGB(196, 146, 84)
	part(model, "Body", {
		Size = Vector3.new(2.4, 1.08, 1.7),
		CFrame = base * CFrame.new(0, 0.64, 0),
		Color = wicker,
		Material = Enum.Material.WoodPlanks,
	})
	part(model, "Cloth", {
		Size = Vector3.new(2.64, 0.35, 1.94),
		CFrame = base * CFrame.new(0, 1.125, 0),
		Color = Color3.fromRGB(225, 70, 70),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local lid = part(model, "Lid", {
		Size = Vector3.new(2.6, 0.2, 1.9),
		CFrame = base * CFrame.new(0, 1.42, 0),
		Color = Color3.fromRGB(165, 118, 64),
		Material = Enum.Material.WoodPlanks,
	})
	local knob = part(model, "Knob", {
		Size = Vector3.new(0.7, 0.2, 0.25),
		CFrame = base * CFrame.new(0, 1.6, -0.6),
		Color = Color3.fromRGB(110, 75, 40),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	lidded(model, base * CFrame.new(0, 1.32, 0.95), { lid, knob }, base * CFrame.new(0, 1.31, 0), Vector2.new(2.1, 1.4))
end

-- 맵 하나의 데이터 폴더 (ServerStorage/MapData/<MapId>)
-- 해변 소품
function PROP_BUILDERS.Palm(model: Model, base: CFrame, s: number)
	part(model, "Trunk", {
		Size = Vector3.new(1.4, 11, 1.4) * s,
		CFrame = base * CFrame.new(0, 5.5 * s, 0) * CFrame.Angles(0, 0, math.rad(5)),
		Color = Color3.fromRGB(150, 110, 70),
		Material = Enum.Material.Wood,
	})
	for i = 1, 5 do
		local angle = math.rad(i * 72)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = Vector3.new(0, 11 * s, 0) + dir * 2.6 * s
		local to = Vector3.new(0, 10 * s, 0) + dir * 6 * s
		part(model, "Leaf" .. i, {
			Size = Vector3.new(1, 0.3, 6) * s,
			CFrame = base * CFrame.lookAt(from, to),
			Color = Color3.fromRGB(70, 160, 70),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
	end
end

function PROP_BUILDERS.Umbrella(model: Model, base: CFrame, s: number)
	local colors = { Color3.fromRGB(240, 90, 90), Color3.fromRGB(90, 170, 240), Color3.fromRGB(250, 210, 80) }
	part(model, "Pole", {
		Size = Vector3.new(0.3, 7, 0.3) * s,
		CFrame = base * CFrame.new(0, 3.5 * s, 0),
		Color = Color3.fromRGB(245, 245, 245),
		Material = Enum.Material.SmoothPlastic,
	})
	part(model, "Canopy", {
		Size = Vector3.new(0.4 * s, 8 * s, 8 * s),
		CFrame = base * CFrame.new(0, 7 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = colors[1 + math.floor(s * 10) % 3],
		Material = Enum.Material.Fabric,
		CanCollide = false,
	}, Enum.PartType.Cylinder)
	part(model, "Towel", {
		Size = Vector3.new(2.4, 0.1, 4.4),
		CFrame = base * CFrame.new(-1.8, 0.05, 0),
		Color = colors[1 + math.floor(s * 10 + 1) % 3],
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
end

function PROP_BUILDERS.Chair(model: Model, base: CFrame, _s: number)
	part(model, "Seat", {
		Size = Vector3.new(2.4, 0.4, 3.2),
		CFrame = base * CFrame.new(0, 1.2, 0),
		Color = Color3.fromRGB(80, 160, 220),
		Material = Enum.Material.Fabric,
	})
	part(model, "Back", {
		Size = Vector3.new(2.4, 2.4, 0.4),
		CFrame = base * CFrame.new(0, 2.2, 1.5) * CFrame.Angles(math.rad(-20), 0, 0),
		Color = Color3.fromRGB(80, 160, 220),
		Material = Enum.Material.Fabric,
	})
	for i, offset in
		{ Vector3.new(-1, 0.5, -1.3), Vector3.new(1, 0.5, -1.3), Vector3.new(-1, 0.5, 1.3), Vector3.new(1, 0.5, 1.3) }
	do
		part(model, "Leg" .. i, {
			Size = Vector3.new(0.2, 1, 0.2),
			CFrame = base * CFrame.new(offset),
			Color = Color3.fromRGB(230, 230, 230),
			Material = Enum.Material.Metal,
		})
	end
end

function PROP_BUILDERS.Bucket(model: Model, base: CFrame, s: number)
	part(model, "Bucket", {
		Size = Vector3.new(1.4 * s, 1.2 * s, 1.2 * s),
		CFrame = base * CFrame.new(0, 0.7 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 200, 40),
		Material = Enum.Material.SmoothPlastic,
	}, Enum.PartType.Cylinder)
	part(model, "Spade", {
		Size = Vector3.new(0.2, 1.8, 0.5),
		CFrame = base * CFrame.new(0.9, 0.8, 0.3) * CFrame.Angles(0, 0, math.rad(20)),
		Color = Color3.fromRGB(240, 80, 80),
		Material = Enum.Material.SmoothPlastic,
	})
end

-- 아이스박스 (해변)
function PROP_BUILDERS.Cooler(model: Model, base: CFrame, s: number)
	local colors = { Color3.fromRGB(70, 150, 220), Color3.fromRGB(235, 95, 90), Color3.fromRGB(70, 185, 160) }
	local white = Color3.fromRGB(240, 242, 240)
	part(model, "Box", {
		Size = Vector3.new(2.8, 1.3, 1.8),
		CFrame = base * CFrame.new(0, 0.75, 0),
		Color = colors[1 + math.floor(s * 20) % 3],
		Material = Enum.Material.SmoothPlastic,
	})
	part(model, "Stripe", {
		Size = Vector3.new(3.02, 0.25, 2.02),
		CFrame = base * CFrame.new(0, 0.9, 0),
		Color = white,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local lid = part(model, "Lid", {
		Size = Vector3.new(3, 0.3, 2),
		CFrame = base * CFrame.new(0, 1.55, 0),
		Color = white,
		Material = Enum.Material.SmoothPlastic,
	})
	lidded(model, base * CFrame.new(0, 1.4, 1), { lid }, base * CFrame.new(0, 1.39, 0), Vector2.new(2.4, 1.4))
end

-- 놀이공원 소품 (DreamLayout.PROP_SPOTS)
-- 리본 묶은 선물 상자 (열어 보는 소품)
function PROP_BUILDERS.GiftBox(model: Model, base: CFrame, s: number)
	local colors = { Color3.fromRGB(255, 130, 170), Color3.fromRGB(120, 170, 250), Color3.fromRGB(175, 130, 240) }
	local ribbon = Color3.fromRGB(255, 225, 110)
	local color = colors[1 + math.floor(s * 20) % 3]
	local function piece(name: string, size: Vector3, offset: Vector3, c: Color3, collide: boolean): Part
		return part(model, name, {
			Size = size,
			CFrame = base * CFrame.new(offset),
			Color = c,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = collide,
		})
	end
	piece("Box", Vector3.new(2.4, 1.6, 2.4), Vector3.new(0, 0.8, 0), color, true)
	piece("RibbonX", Vector3.new(2.6, 1.4, 0.35), Vector3.new(0, 0.75, 0), ribbon, false)
	piece("RibbonZ", Vector3.new(0.35, 1.4, 2.6), Vector3.new(0, 0.75, 0), ribbon, false)
	lidded(model, base * CFrame.new(0, 1.6, 1.3), {
		piece("Lid", Vector3.new(2.6, 0.4, 2.6), Vector3.new(0, 1.8, 0), color, true),
		piece("LidRibbonX", Vector3.new(2.8, 0.4, 0.35), Vector3.new(0, 1.92, 0), ribbon, false),
		piece("LidRibbonZ", Vector3.new(0.35, 0.4, 2.8), Vector3.new(0, 1.92, 0), ribbon, false),
		piece("Bow", Vector3.new(0.9, 0.35, 0.45), Vector3.new(0, 2.15, 0), ribbon, false),
	}, base * CFrame.new(0, 1.6, 0), Vector2.new(2, 2))
end

-- 꽃 화분: 나무 상자 + 꽃 (쪽지는 꽃 사이에 꽂거나 화분 옆 땅에)
function PROP_BUILDERS.Planter(model: Model, base: CFrame, s: number)
	part(model, "Box", {
		Size = Vector3.new(2.6, 1.4, 2.6),
		CFrame = base * CFrame.new(0, 0.7, 0),
		Color = Color3.fromRGB(165, 115, 70),
		Material = Enum.Material.WoodPlanks,
	})
	part(model, "Soil", {
		Size = Vector3.new(2.3, 0.3, 2.3),
		CFrame = base * CFrame.new(0, 1.36, 0),
		Color = Color3.fromRGB(90, 65, 45),
		Material = Enum.Material.Ground,
		CanCollide = false,
	})
	local colors = {
		Color3.fromRGB(255, 110, 150),
		Color3.fromRGB(255, 215, 70),
		Color3.fromRGB(170, 120, 240),
		Color3.fromRGB(255, 255, 255),
	}
	local seed = math.floor(s * 100)
	for i = 1, 7 do
		local a = math.rad(i * 51 + seed)
		local r = if i == 7 then 0 else 0.75
		local x, z = math.cos(a) * r - 0.3, math.sin(a) * r
		local h = 1.9 + (i % 3) * 0.25
		part(model, "Stem" .. i, {
			Size = Vector3.new(0.12, h - 1.4, 0.12),
			CFrame = base * CFrame.new(x, 1.4 + (h - 1.4) / 2, z),
			Color = Color3.fromRGB(70, 140, 60),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		part(model, "Flower" .. i, {
			Size = Vector3.new(0.55, 0.4, 0.55),
			CFrame = base * CFrame.new(x, h, z),
			Color = colors[(i + seed) % #colors + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		}, Enum.PartType.Ball)
	end
end

-- 쓰레기통 (쪽지는 통 뒤 땅에)
function PROP_BUILDERS.Bin(model: Model, base: CFrame, s: number)
	local green = math.floor(s * 10) % 2 == 0
	part(model, "Can", {
		Size = Vector3.new(2.6, 1.8, 1.8),
		CFrame = base * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = if green then Color3.fromRGB(70, 150, 90) else Color3.fromRGB(70, 120, 190),
		Material = Enum.Material.Metal,
	}, Enum.PartType.Cylinder)
	part(model, "Lid", {
		Size = Vector3.new(0.3, 2.1, 2.1),
		CFrame = base * CFrame.new(0, 2.75, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(235, 235, 230),
		Material = Enum.Material.SmoothPlastic,
	}, Enum.PartType.Cylinder)
	part(model, "Band", {
		Size = Vector3.new(0.4, 2, 2),
		CFrame = base * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(250, 250, 245),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	}, Enum.PartType.Cylinder)
end

-- 과자 나라 소품 (SweetsLayout.PROP_SPOTS)
local SWEET_COLORS = {
	Color3.fromRGB(255, 82, 120),
	Color3.fromRGB(64, 200, 240),
	Color3.fromRGB(120, 214, 80),
	Color3.fromRGB(176, 106, 240),
	Color3.fromRGB(255, 140, 50),
}
local SWEET_CREAM = Color3.fromRGB(255, 248, 238)

local function sweet(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	collide: boolean?
): Part
	return part(model, name, {
		Size = size,
		CFrame = cf,
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = collide == true,
	}, shape)
end

local function sweetDisc(
	model: Model,
	name: string,
	base: CFrame,
	y: number,
	diameter: number,
	h: number,
	color: Color3,
	collide: boolean?
): Part
	local cf = base * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
	return sweet(model, name, Vector3.new(h, diameter, diameter), cf, color, Enum.PartType.Cylinder, collide)
end

-- 작은 막대사탕: 막대에 묶은 리본에 쪽지를 꽂는다
function PROP_BUILDERS.LollipopTree(model: Model, base: CFrame, s: number)
	local color = SWEET_COLORS[1 + math.floor(s * 40) % #SWEET_COLORS]
	sweetDisc(model, "Stick", base, 4, 0.8, 8.4, SWEET_CREAM, true)
	for i, ring in { 1, 0.76, 0.52, 0.28 } do
		local d = 6.4 * s * ring
		local head = base * CFrame.new(0, 9.4, 0) * CFrame.Angles(0, math.rad(90), 0)
		sweet(
			model,
			"Swirl" .. i,
			Vector3.new(0.7 + i * 0.3, d, d),
			head,
			if i % 2 == 1 then color else SWEET_CREAM,
			Enum.PartType.Cylinder
		)
	end
	for _, side in { -1, 1 } do
		sweet(
			model,
			"Bow",
			Vector3.new(1.2, 0.8, 0.35),
			base * CFrame.new(side * 0.8, 3.75, 0) * CFrame.Angles(0, 0, side * 0.35),
			color
		)
	end
end

-- 앉을 수 있는 납작한 도넛
function PROP_BUILDERS.DonutSeat(model: Model, base: CFrame, s: number)
	local color = SWEET_COLORS[1 + math.floor(s * 40) % #SWEET_COLORS]
	for i = 1, 10 do
		local seg = base
			* CFrame.Angles(0, math.rad(i * 36), 0)
			* CFrame.new(1.55, 0.8, 0)
			* CFrame.Angles(0, math.rad(90), 0)
		sweet(
			model,
			"Dough",
			Vector3.new(1.5, 1.4, 1.4),
			seg,
			Color3.fromRGB(226, 164, 92),
			Enum.PartType.Cylinder,
			true
		)
		sweet(
			model,
			"Icing",
			Vector3.new(1.75, 1.28, 1.28),
			seg * CFrame.new(0, 0.14, 0),
			color,
			Enum.PartType.Cylinder
		)
	end
end

-- 솜사탕 덤불 (뒤지는 소품)
function PROP_BUILDERS.CottonBush(model: Model, base: CFrame, s: number)
	local colors = { Color3.fromRGB(255, 172, 208), Color3.fromRGB(164, 216, 255), Color3.fromRGB(214, 184, 255) }
	local color = colors[1 + math.floor(s * 40) % #colors]
	for i, o in
		{ Vector3.new(0, 1.3, 0), Vector3.new(1.4, 0.9, 0.6), Vector3.new(-1.3, 0.9, -0.5), Vector3.new(0.1, 0.8, 1.4) }
	do
		local puff = if i % 2 == 0 then color:Lerp(SWEET_CREAM, 0.35) else color
		sweet(
			model,
			"Puff" .. i,
			Vector3.one * (if i == 1 then 3.2 else 2.6) * s,
			base * CFrame.new(o * s),
			puff,
			Enum.PartType.Ball,
			true
		)
	end
end

-- 젤리 바위 (뒤지는 소품)
function PROP_BUILDERS.JellyRock(model: Model, base: CFrame, s: number)
	local pick = math.floor(s * 40)
	for i, o in
		{
			{ Vector3.new(0, 1, 0), Vector3.new(3.2, 2.4, 2.8) },
			{ Vector3.new(1.7, 0.6, 0.9), Vector3.new(1.8, 1.5, 1.8) },
			{ Vector3.new(-1.6, 0.6, 0.8), Vector3.new(1.7, 1.6, 1.7) },
		}
	do
		local cf = base * CFrame.new(o[1] * s) * CFrame.Angles(0, i * 0.7, 0)
		local jelly = sweet(model, "Jelly" .. i, o[2] * s, cf, SWEET_COLORS[1 + (pick + i) % #SWEET_COLORS], nil, true)
		jelly.Transparency = 0.15
	end
end

-- 젤리집 안의 젤리 덩어리 (모양은 같고 서는 자리만 앞쪽, SweetsLayout.PROP_SPOTS)
PROP_BUILDERS.JellyBlock = PROP_BUILDERS.JellyRock

-- 쿠키 통 (여는 소품)
function PROP_BUILDERS.CookieJar(model: Model, base: CFrame, s: number)
	local color = SWEET_COLORS[1 + math.floor(s * 40) % #SWEET_COLORS]
	sweetDisc(model, "Jar", base, 1.05, 2.8, 2.1, color, true)
	sweetDisc(model, "Band", base, 1.05, 3, 0.7, SWEET_CREAM)
	sweet(
		model,
		"Label",
		Vector3.new(0.12, 1.3, 1.3),
		base * CFrame.new(0, 1.05, -1.45) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(196, 130, 70),
		Enum.PartType.Cylinder
	)
	lidded(model, base * CFrame.new(0, 2.1, 1.35), {
		sweetDisc(model, "Lid", base, 2.3, 3.1, 0.4, SWEET_CREAM, true),
		sweet(
			model,
			"Knob",
			Vector3.one * 0.8,
			base * CFrame.new(0, 2.75, 0),
			Color3.fromRGB(196, 130, 70),
			Enum.PartType.Ball
		),
	}, base * CFrame.new(0, 2.1, 0), Vector2.new(1.8, 1.8))
end

-- 컵케이크: 크림 뚜껑이 열린다 (여는 소품)
function PROP_BUILDERS.Cupcake(model: Model, base: CFrame, s: number)
	local color = SWEET_COLORS[1 + math.floor(s * 40) % #SWEET_COLORS]
	sweetDisc(model, "CupFoot", base, 0.4, 2.3, 0.8, Color3.fromRGB(150, 92, 56), true)
	sweetDisc(model, "Cup", base, 1, 2.7, 0.8, Color3.fromRGB(176, 112, 68), true)
	local soft = color:Lerp(SWEET_CREAM, 0.35)
	lidded(model, base * CFrame.new(0, 1.4, 1.35), {
		sweetDisc(model, "Cream1", base, 1.7, 3, 0.6, soft, true),
		sweetDisc(model, "Cream2", base, 2.2, 2.2, 0.6, soft:Lerp(SWEET_CREAM, 0.4)),
		sweetDisc(model, "Cream3", base, 2.65, 1.3, 0.5, soft),
		sweet(
			model,
			"Cherry",
			Vector3.one * 0.8,
			base * CFrame.new(0, 3.15, 0),
			Color3.fromRGB(232, 48, 66),
			Enum.PartType.Ball
		),
	}, base * CFrame.new(0, 1.41, 0), Vector2.new(1.7, 1.7))
end

-- 과자집 안 가구 --------------------------------------------------------
-- 웨하스 찬장: 위 뚜껑이 열린다 (앞면 -Z)
function PROP_BUILDERS.Cabinet(model: Model, base: CFrame, s: number)
	local color = SWEET_COLORS[1 + math.floor(s * 40) % #SWEET_COLORS]
	local wafer, dark = Color3.fromRGB(236, 190, 122), Color3.fromRGB(150, 92, 56)
	sweet(model, "Body", Vector3.new(4, 2.8, 2.2), base * CFrame.new(0, 1.4, 0), wafer, nil, true)
	for _, side in { -1, 1 } do
		sweet(model, "Door", Vector3.new(1.7, 2, 0.16), base * CFrame.new(side * 0.95, 1.35, -1.14), dark)
		sweet(model, "Knob", Vector3.one * 0.4, base * CFrame.new(side * 0.35, 1.5, -1.3), color, Enum.PartType.Ball)
	end
	lidded(model, base * CFrame.new(0, 2.8, 1.1), {
		sweet(model, "Lid", Vector3.new(4.3, 0.4, 2.5), base * CFrame.new(0, 3, 0), SWEET_CREAM, nil, true),
	}, base * CFrame.new(0, 2.81, 0), Vector2.new(3.6, 1.8))
end

-- 사탕 보물 상자
function PROP_BUILDERS.CandyChest(model: Model, base: CFrame, s: number)
	local color = SWEET_COLORS[1 + math.floor(s * 40) % #SWEET_COLORS]
	sweet(
		model,
		"Body",
		Vector3.new(3.4, 1.7, 2.2),
		base * CFrame.new(0, 0.85, 0),
		Color3.fromRGB(150, 92, 56),
		nil,
		true
	)
	for _, x in { -1.2, 1.2 } do
		sweet(model, "Band", Vector3.new(0.4, 1.5, 2.45), base * CFrame.new(x, 0.8, 0), SWEET_CREAM)
	end
	lidded(model, base * CFrame.new(0, 1.7, 1.1), {
		sweet(model, "Lid", Vector3.new(3.6, 0.7, 2.4), base * CFrame.new(0, 2.05, 0), color, nil, true),
		sweet(
			model,
			"Latch",
			Vector3.one * 0.8,
			base * CFrame.new(0, 1.8, -1.2),
			Color3.fromRGB(255, 196, 48),
			Enum.PartType.Ball
		),
	}, base * CFrame.new(0, 1.71, 0), Vector2.new(3, 1.8))
end

-- 알사탕이 가득한 통
function PROP_BUILDERS.Barrel(model: Model, base: CFrame, s: number)
	local pick = math.floor(s * 40)
	sweetDisc(model, "Barrel", base, 1.1, 2.6, 2.2, Color3.fromRGB(206, 142, 80), true)
	sweetDisc(model, "Hoop1", base, 0.5, 2.84, 0.3, SWEET_COLORS[1 + pick % #SWEET_COLORS])
	sweetDisc(model, "Hoop2", base, 1.7, 2.84, 0.3, SWEET_COLORS[1 + pick % #SWEET_COLORS])
	for i = 1, 6 do
		local a = i * math.pi / 3
		local at = if i == 6 then Vector3.new(0, 2.6, 0) else Vector3.new(math.cos(a) * 0.75, 2.3, math.sin(a) * 0.75)
		sweet(
			model,
			"Gum",
			Vector3.one,
			base * CFrame.new(at),
			SWEET_COLORS[1 + (pick + i) % #SWEET_COLORS],
			Enum.PartType.Ball
		)
	end
end

-- 마시멜로 쿠션 더미
function PROP_BUILDERS.Cushions(model: Model, base: CFrame, s: number)
	local pick = math.floor(s * 40)
	for i, o in { Vector3.new(-0.9, 0.5, 0), Vector3.new(0.9, 0.62, 0.2), Vector3.new(0, 1.4, 0.1) } do
		local color = SWEET_COLORS[1 + (pick + i) % #SWEET_COLORS]:Lerp(SWEET_CREAM, 0.45)
		sweet(
			model,
			"Cushion" .. i,
			Vector3.new(2, 0.9, 2),
			base * CFrame.new(o) * CFrame.Angles(0, i * 0.5, 0),
			color,
			nil,
			true
		)
	end
end

-- 밀림 유적지 소품 (JungleLayout.PROP_SPOTS)
local RUIN_STONE = Color3.fromRGB(172, 150, 112)
local RUIN_DARK = Color3.fromRGB(120, 102, 76)
local RUIN_MOSS = Color3.fromRGB(94, 148, 58)
local RUIN_GOLD = Color3.fromRGB(236, 184, 66)
local RUIN_CLAY = {
	Color3.fromRGB(186, 108, 68),
	Color3.fromRGB(206, 146, 92),
	Color3.fromRGB(150, 92, 66),
}
local STANDING = CFrame.Angles(0, 0, math.rad(90))

local function ruin(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	collide: boolean?
): Part
	return part(model, name, {
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		CanCollide = collide == true,
	}, shape)
end

-- 금테 두른 보물상자: 둥근 뚜껑이 열린다 (앞면 -Z)
function PROP_BUILDERS.RuinChest(model: Model, base: CFrame, s: number)
	local wood = if math.floor(s * 40) % 2 == 0 then Color3.fromRGB(134, 84, 48) else Color3.fromRGB(112, 66, 44)
	local W, M = Enum.Material.WoodPlanks, Enum.Material.Metal
	ruin(model, "Body", Vector3.new(3.6, 1.6, 2.3), base * CFrame.new(0, 0.8, 0), wood, W, nil, true)
	for _, x in { -1.35, 1.35 } do
		ruin(model, "Band", Vector3.new(0.4, 1.4, 2.6), base * CFrame.new(x, 0.75, 0), RUIN_GOLD, M)
	end
	local barrel = Enum.PartType.Cylinder
	local lid = {
		ruin(model, "Lid", Vector3.new(3.9, 2.2, 2.2), base * CFrame.new(0, 1.75, 0), wood, W, barrel, true),
		ruin(model, "LidRim", Vector3.new(4.1, 0.3, 2.66), base * CFrame.new(0, 1.78, 0), RUIN_GOLD, M),
		ruin(model, "Lock", Vector3.new(0.7, 0.8, 0.3), base * CFrame.new(0, 1.65, -1.42), RUIN_GOLD, M),
	}
	for _, x in { -1.35, 1.35 } do
		local at = base * CFrame.new(x, 1.75, 0)
		table.insert(lid, ruin(model, "LidBand", Vector3.new(0.4, 2.42, 2.42), at, RUIN_GOLD, M, barrel))
	end
	lidded(model, base * CFrame.new(0, 1.6, 1.15), lid, base * CFrame.new(0, 1.58, 0), Vector2.new(2.1, 1.9))
end

-- 무늬 항아리: 나무 뚜껑이 열린다. 옆에 작은 항아리 하나
function PROP_BUILDERS.RuinJar(model: Model, base: CFrame, s: number)
	local pick = math.floor(s * 40)
	local clay = RUIN_CLAY[1 + pick % #RUIN_CLAY]
	local paint = RUIN_CLAY[1 + (pick + 1) % #RUIN_CLAY]:Lerp(Color3.fromRGB(250, 236, 205), 0.6)
	local MAT = Enum.Material.Sand
	local tube, round = Enum.PartType.Cylinder, Enum.PartType.Ball
	local function ring(name: string, y: number, d: number, h: number, color: Color3, collide: boolean?): Part
		return ruin(model, name, Vector3.new(h, d, d), base * CFrame.new(0, y, 0) * STANDING, color, MAT, tube, collide)
	end
	ring("Foot", 0.25, 1.7, 0.5, clay, true)
	ruin(model, "Belly", Vector3.one * 2.9, base * CFrame.new(0, 1.6, 0), clay, MAT, round, true)
	ring("Stripe1", 1.6, 2.98, 0.3, paint)
	ring("Stripe2", 2.15, 2.8, 0.16, paint)
	ring("Neck", 2.85, 1.5, 0.7, clay, true)
	ring("Rim", 3.2, 1.9, 0.2, paint)
	for _, side in { -1, 1 } do
		ruin(
			model,
			"Handle",
			Vector3.new(0.3, 1, 0.4),
			base * CFrame.new(side * 1.25, 2.55, 0) * CFrame.Angles(0, 0, side * 0.55),
			clay,
			MAT
		)
	end
	local small = base * CFrame.new(1.95, 0, 0.9)
	ruin(model, "SmallBelly", Vector3.one * 1.5, small * CFrame.new(0, 0.7, 0), paint, MAT, round)
	ruin(model, "SmallNeck", Vector3.new(0.5, 0.8, 0.8), small * CFrame.new(0, 1.5, 0) * STANDING, clay, MAT, tube)
	local top = ring("Lid", 3.46, 1.65, 0.24, Color3.fromRGB(122, 86, 54))
	local knob = ruin(model, "Knob", Vector3.one * 0.5, base * CFrame.new(0, 3.7, 0), RUIN_DARK, MAT, round)
	lidded(
		model,
		base * CFrame.new(0, 3.34, 0.8),
		{ top, knob },
		base * CFrame.new(0, 3.32, 0),
		Vector2.new(0.95, 0.95)
	)
end

-- 이끼 낀 작은 석상 (둥근 눈으로 웃는 얼굴이 -Z를 본다)
function PROP_BUILDERS.MiniIdol(model: Model, base: CFrame, s: number)
	local stone = RUIN_STONE:Lerp(RUIN_DARK, (math.floor(s * 40) % 3) * 0.2)
	local MAT = Enum.Material.Slate
	local function piece(name: string, size: Vector3, at: Vector3, color: Color3, collide: boolean?)
		return ruin(model, name, size, base * CFrame.new(at), color, MAT, nil, collide)
	end
	piece("Base", Vector3.new(2.9, 0.7, 2.5), Vector3.new(0, 0.35, 0), RUIN_DARK, true)
	piece("Body", Vector3.new(1.9, 1.5, 1.5), Vector3.new(0, 1.45, 0), stone, true)
	piece("Head", Vector3.new(2.5, 1.7, 2), Vector3.new(0, 3, 0), stone, true)
	piece("Brow", Vector3.new(2.2, 0.35, 0.4), Vector3.new(0, 3.5, -1.05), RUIN_DARK)
	piece("Nose", Vector3.new(0.45, 0.7, 0.45), Vector3.new(0, 3, -1.12), RUIN_DARK)
	for _, side in { -1, 1 } do
		piece("Arm", Vector3.new(0.5, 1.1, 1.1), Vector3.new(side * 1.1, 1.5, -0.4), RUIN_DARK)
		piece("Ear", Vector3.new(0.4, 0.8, 0.8), Vector3.new(side * 1.4, 2.95, 0), RUIN_DARK)
		piece("Smile", Vector3.new(0.35, 0.35, 0.3), Vector3.new(side * 0.6, 2.45, -1.02), RUIN_DARK)
		local eye = piece("Eye", Vector3.new(0.45, 0.45, 0.24), Vector3.new(side * 0.62, 3.1, -1.02), RUIN_GOLD)
		eye.Material = Enum.Material.Neon
	end
	piece("Mouth", Vector3.new(1.1, 0.22, 0.3), Vector3.new(0, 2.32, -1.04), RUIN_DARK)
	local moss = piece("Moss", Vector3.new(2.7, 0.3, 2.2), Vector3.new(0, 3.95, 0), RUIN_MOSS)
	moss.Material = Enum.Material.Grass
	local drip = piece("MossDrip", Vector3.new(0.6, 0.9, 0.2), Vector3.new(0.95, 3.6, 1.06), RUIN_MOSS)
	drip.Material = Enum.Material.Grass
end

function LayoutBuilder.mapFolder(mapId: string): Folder
	return folder(folder(ServerStorage, "MapData"), mapId)
end

function LayoutBuilder.buildFixedSpawns(def)
	local root = LayoutBuilder.mapFolder(def.ID)
	if root:FindFirstChild("Fixed") then
		return
	end
	local fixed = Instance.new("Folder")
	fixed.Name = "Fixed"
	for _, point in SpawnPlan.fixedPoints(def) do
		spawnMarker(fixed, point)
	end
	fixed.Parent = root
end

function LayoutBuilder.buildLayout(def, index: number)
	local layouts = folder(LayoutBuilder.mapFolder(def.ID), "Layouts")
	local name = "Layout" .. index
	if layouts:FindFirstChild(name) then
		return
	end
	local plan = SpawnPlan.layout(def, index)
	local layout = Instance.new("Folder")
	layout.Name = name
	local props = folder(layout, "Props")
	local models = {}
	for i, prop in plan.props do
		local model = Instance.new("Model")
		model.Name = ("%s%02d"):format(prop.kind, i)
		local ground = if prop.indoor
			then prop.position
			else snapped(prop.position, 0) - Vector3.new(0, SpawnPlan.PROP_SINK, 0) -- 살짝 묻어서 뜨지 않게
		local base = CFrame.new(ground) * CFrame.Angles(0, prop.yaw, 0)
		PROP_BUILDERS[prop.kind](model, base, prop.scale)
		if NatureKit.on(def.ID) then
			NatureKit.dressProp(prop.kind, model, base, prop.scale)
		end
		if prop.room then
			-- 벽 바깥이나 다른 층에서는 돋보기를 띄우지 않는다 (SearchController)
			model:SetAttribute("RoomMin", prop.room.min)
			model:SetAttribute("RoomMax", prop.room.max)
		end
		model.Parent = props
		models[i] = model
	end
	local points = folder(layout, "SpawnPoints")
	for _, point in plan.points do
		local position = spawnMarker(points, point)
		if point.search then
			-- 클라이언트가 돋보기를 띄울 소품. 쪽지가 들어 있는지는 적지 않는다 (서버만 안다)
			models[point.prop]:SetAttribute("SearchId", point.id)
			models[point.prop]:SetAttribute("SearchPos", position)
		end
	end
	layout.Parent = layouts
end

function LayoutBuilder.build(def)
	-- 맵 지형이 바뀌었으면(버전이 다르면) 예전 후보 지점·배치를 지우고 새로 만든다
	local root = LayoutBuilder.mapFolder(def.ID)
	if
		root:GetAttribute("MapVersion") ~= def.VERSION
		or root:GetAttribute("LayoutVersion") ~= LayoutBuilder.VERSION
	then
		root:ClearAllChildren()
		root:SetAttribute("MapVersion", def.VERSION)
		root:SetAttribute("LayoutVersion", LayoutBuilder.VERSION)
	end
	LayoutBuilder.buildFixedSpawns(def)
	for i = 1, def.LAYOUT_COUNT do
		LayoutBuilder.buildLayout(def, i)
	end
end

function LayoutBuilder.buildAll()
	for _, entry in MapRegistry.MAPS do
		LayoutBuilder.build(entry.def)
	end
end

-- 후보 지점 파트들을 읽어서 데이터로 (TreasureService가 사용)
function LayoutBuilder.readSpawnPoints(container: Instance): {
	{
		id: string,
		zone: string,
		position: Vector3,
		spot: string?,
		pose: string?,
		yaw: number?,
		approach: Vector3?,
		search: boolean?,
		indoor: boolean?,
	}
}
	local list = {}
	for _, marker in container:GetChildren() do
		if marker:IsA("BasePart") then
			table.insert(list, {
				id = marker:GetAttribute("SpawnId") or marker.Name,
				zone = marker:GetAttribute("Zone") or "Unknown",
				position = marker.Position,
				spot = marker:GetAttribute("Spot"),
				pose = marker:GetAttribute("Pose"),
				yaw = marker:GetAttribute("Yaw"),
				approach = marker:GetAttribute("Approach"),
				search = marker:GetAttribute("Search") == true,
				indoor = marker:GetAttribute("Indoor") == true,
			})
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

function LayoutBuilder.layoutCount(mapId: string): number
	local data = ServerStorage:FindFirstChild("MapData")
	local map = data and data:FindFirstChild(mapId)
	local layouts = map and map:FindFirstChild("Layouts")
	return if layouts then #layouts:GetChildren() else 0
end

return LayoutBuilder
