-- MapBuilder: 소풍 공원과 대기실의 기본 골격(임시 지형)을 코드로 만든다.
--
-- 만든 결과 (기획서 15절 구조)
--   Workspace/Lobby/                      대기실 (트램펄린, 장애물 코스, 미끄럼틀)
--   Workspace/Maps/PicnicPark/Geometry/   고정 구조 (땅, 산책로, 연못, 놀이터, 언덕, 소풍존, 꽃밭, 캠핑존, 가로등)
--   Workspace/Maps/PicnicPark/Boundary/   보이지 않는 경계벽 + 낮은 울타리
--   Workspace/Maps/PicnicPark/StartLine/  출발선, 출발 위치 10개(Start01~10), 안전 지점(SafeSpawn)
--
-- 보물 후보 지점과 소품 배치(Layout)는 LayoutBuilder가 ServerStorage에 만든다 (클라이언트가 볼 수 없게).
--
-- 이미 같은 이름의 폴더가 Workspace에 있으면 그 부분은 만들지 않는다.
-- 그래서 Studio에서 직접 꾸민 맵이 있으면 그대로 쓴다.
--
-- 편집 모드에서 맵을 실제 파트로 남기고 싶다면 Studio 명령 바(View > Command Bar)에서:
--   require(game.ServerScriptService.Server.Modules.MapBuilder).build()
-- 를 한 번 실행하고 place 파일을 저장한다. 그다음부터는 그 파트를 직접 꾸미면 된다.

local CollectionService = game:GetService("CollectionService")

local MapLayout = require(script.Parent.MapLayout)

local MapBuilder = {}

-- 좌표 기준은 MapLayout에 있다 (SpawnPlan과 같은 값을 쓰기 위해)
MapBuilder.PARK_HALF_SIZE = MapLayout.PARK_HALF_SIZE
MapBuilder.LOBBY_CENTER = MapLayout.LOBBY_CENTER
MapBuilder.LOBBY_HALF_SIZE = MapLayout.LOBBY_HALF_SIZE
MapBuilder.START_LINE_Z = MapLayout.START_LINE_Z
MapBuilder.ZONES = MapLayout.ZONES

local BUILT_ATTRIBUTE = "TreasurePicnicBuilt"

type Props = { [string]: any }

local function folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function make(className: string, parent: Instance, name: string, props: Props, shape: Enum.PartType?): BasePart
	local p = Instance.new(className) :: BasePart
	if shape then
		-- 모양을 먼저 정해야 Size가 그대로 적용된다
		(p :: Part).Shape = shape
	end
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

local function block(parent: Instance, name: string, props: Props): BasePart
	return make("Part", parent, name, props)
end

local function ball(parent: Instance, name: string, props: Props): BasePart
	return make("Part", parent, name, props, Enum.PartType.Ball)
end

-- 세운 원기둥(원판). Roblox 원기둥은 X축 방향이라 Z축으로 90도 돌려 세운다.
local function disc(
	parent: Instance,
	name: string,
	center: Vector3,
	diameter: number,
	height: number,
	props: Props
): BasePart
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	return make("Part", parent, name, props, Enum.PartType.Cylinder)
end

-- textKey: Strings.lua의 번역 키. 클라이언트가 플레이어 언어로 바꿔 보여준다.
local function sign(part: BasePart, textKey: string, fallbackText: string)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = fallbackText
		label:SetAttribute("TextKey", textKey)
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.fromRGB(90, 60, 30)
		label.Parent = gui
		gui.Parent = part
	end
end

local function invisibleWall(parent: Instance, name: string, cf: CFrame, size: Vector3)
	block(parent, name, {
		CFrame = cf,
		Size = size,
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

-- 사방을 막는 보이지 않는 벽 + 낮은 울타리
local function buildBoundary(
	parent: Instance,
	center: Vector3,
	half: number,
	fenceColor: Color3,
	fenceMaterial: Enum.Material
)
	local wallHeight = 80
	local thickness = 2
	local length = half * 2 + thickness * 2
	local sides = {
		{ "North", Vector3.new(0, 0, -half - thickness / 2), Vector3.new(length, 0, thickness) },
		{ "South", Vector3.new(0, 0, half + thickness / 2), Vector3.new(length, 0, thickness) },
		{ "West", Vector3.new(-half - thickness / 2, 0, 0), Vector3.new(thickness, 0, length) },
		{ "East", Vector3.new(half + thickness / 2, 0, 0), Vector3.new(thickness, 0, length) },
	}
	for _, side in sides do
		local name, offset, footprint = side[1], side[2], side[3]
		invisibleWall(
			parent,
			"Wall" .. name,
			CFrame.new(center + offset + Vector3.new(0, wallHeight / 2, 0)),
			Vector3.new(footprint.X, wallHeight, footprint.Z)
		)
		block(parent, "Fence" .. name, {
			CFrame = CFrame.new(center + offset + Vector3.new(0, 1.5, 0)),
			Size = Vector3.new(footprint.X, 3, footprint.Z),
			Color = fenceColor,
			Material = fenceMaterial,
		})
	end
end

local function tree(parent: Instance, name: string, at: Vector3, scale: number)
	local model = Instance.new("Model")
	model.Name = name
	block(model, "Trunk", {
		Size = Vector3.new(1.6, 8, 1.6) * scale,
		CFrame = CFrame.new(at + Vector3.new(0, 4 * scale, 0)),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
	})
	ball(model, "Leaves", {
		Size = Vector3.new(9, 9, 9) * scale,
		CFrame = CFrame.new(at + Vector3.new(0, 10 * scale, 0)),
		Color = Color3.fromRGB(80, 160, 70),
		Material = Enum.Material.Grass,
	})
	model.Parent = parent
end

---------------------------------------------------------------------------
-- 공원
---------------------------------------------------------------------------

local function buildGround(geometry: Instance)
	local half = MapBuilder.PARK_HALF_SIZE
	block(geometry, "Ground", {
		Size = Vector3.new(half * 2, 4, half * 2),
		CFrame = CFrame.new(0, -2, 0),
		Color = Color3.fromRGB(106, 168, 79),
		Material = Enum.Material.Grass,
	})
	-- 산책로: 남북(출발선 → 언덕), 동서
	local pathProps = { Color = Color3.fromRGB(214, 190, 140), Material = Enum.Material.Sand }
	pathProps.Size = Vector3.new(10, 1, 250)
	pathProps.CFrame = CFrame.new(0, -0.4, 0)
	block(geometry, "PathNorthSouth", table.clone(pathProps))
	pathProps.Size = Vector3.new(220, 1, 10)
	pathProps.CFrame = CFrame.new(0, -0.39, 0)
	block(geometry, "PathEastWest", table.clone(pathProps))
end

local function buildPond(geometry: Instance)
	local zone = folder(geometry, "Pond")
	local c = MapBuilder.ZONES.Pond
	disc(zone, "Water", c + Vector3.new(0, 0.15, 0), 46, 0.5, {
		Color = Color3.fromRGB(80, 160, 220),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.15,
		Reflectance = 0.1,
	})
	for i = 1, 10 do
		local angle = math.rad(i * 36)
		local size = 3 + (i % 3)
		ball(zone, "Rock" .. i, {
			Size = Vector3.new(size, size * 0.7, size),
			CFrame = CFrame.new(c + Vector3.new(math.cos(angle) * 25, 0.6, math.sin(angle) * 25)),
			Color = Color3.fromRGB(140, 140, 135),
			Material = Enum.Material.Slate,
		})
	end
end

local function buildPlayground(geometry: Instance)
	local zone = folder(geometry, "Playground")
	local c = MapBuilder.ZONES.Playground
	block(zone, "Sandbox", {
		Size = Vector3.new(40, 1, 40),
		CFrame = CFrame.new(c + Vector3.new(0, -0.38, 0)),
		Color = Color3.fromRGB(235, 215, 165),
		Material = Enum.Material.Sand,
	})

	-- 미끄럼틀: 탑(+Z 쪽) → 경사(-Z 쪽으로 내려감)
	local towerCenter = c + Vector3.new(-8, 0, 5)
	block(zone, "SlidePlatform", {
		Size = Vector3.new(6, 1, 6),
		CFrame = CFrame.new(towerCenter + Vector3.new(0, 5.5, 0)),
		Color = Color3.fromRGB(230, 90, 80),
		Material = Enum.Material.Plastic,
	})
	for i, offset in
		{ Vector3.new(-2.5, 0, -2.5), Vector3.new(2.5, 0, -2.5), Vector3.new(-2.5, 0, 2.5), Vector3.new(2.5, 0, 2.5) }
	do
		block(zone, "SlidePost" .. i, {
			Size = Vector3.new(0.8, 5, 0.8),
			CFrame = CFrame.new(towerCenter + offset + Vector3.new(0, 2.5, 0)),
			Color = Color3.fromRGB(250, 250, 250),
		})
	end
	make("WedgePart", zone, "SlideRamp", {
		Size = Vector3.new(4, 6, 14),
		CFrame = CFrame.new(towerCenter + Vector3.new(0, 3, -3 - 7)),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Plastic,
	})
	for i = 1, 5 do
		block(zone, "SlideStep" .. i, {
			Size = Vector3.new(4, i, 2),
			CFrame = CFrame.new(towerCenter + Vector3.new(0, i / 2, 3 + (6 - i) * 2 - 1)),
			Color = Color3.fromRGB(120, 180, 240),
			Material = Enum.Material.Plastic,
		})
	end

	-- 그네
	local swing = c + Vector3.new(10, 0, -8)
	for i, dx in { -6, 6 } do
		block(zone, "SwingPost" .. i, {
			Size = Vector3.new(1, 10, 1),
			CFrame = CFrame.new(swing + Vector3.new(dx, 5, 0)),
			Color = Color3.fromRGB(70, 120, 200),
		})
	end
	block(zone, "SwingBar", {
		Size = Vector3.new(13, 1, 1),
		CFrame = CFrame.new(swing + Vector3.new(0, 10.5, 0)),
		Color = Color3.fromRGB(70, 120, 200),
	})
	for i, dx in { -3, 3 } do
		block(zone, "SwingRope" .. i, {
			Size = Vector3.new(0.2, 8, 0.2),
			CFrame = CFrame.new(swing + Vector3.new(dx, 6, 0)),
			Color = Color3.fromRGB(60, 60, 60),
			CanCollide = false,
		})
		block(zone, "SwingSeat" .. i, {
			Size = Vector3.new(2, 0.3, 1),
			CFrame = CFrame.new(swing + Vector3.new(dx, 2, 0)),
			Color = Color3.fromRGB(230, 90, 80),
		})
	end

	-- 정글짐(낮은 놀이대)
	local gym = c + Vector3.new(8, 0, 10)
	block(zone, "GymDeck", {
		Size = Vector3.new(8, 1, 8),
		CFrame = CFrame.new(gym + Vector3.new(0, 3.5, 0)),
		Color = Color3.fromRGB(120, 200, 120),
	})
	for i, offset in
		{ Vector3.new(-3.5, 0, -3.5), Vector3.new(3.5, 0, -3.5), Vector3.new(-3.5, 0, 3.5), Vector3.new(3.5, 0, 3.5) }
	do
		block(zone, "GymPost" .. i, {
			Size = Vector3.new(0.8, 3, 0.8),
			CFrame = CFrame.new(gym + offset + Vector3.new(0, 1.5, 0)),
			Color = Color3.fromRGB(250, 250, 250),
		})
	end
end

local function buildHill(geometry: Instance)
	local zone = folder(geometry, "Hill")
	local c = MapBuilder.ZONES.Hill
	-- 큰 공을 땅에 묻어 완만한 언덕을 만든다 (꼭대기 높이 10)
	ball(zone, "Mound", {
		Size = Vector3.new(60, 60, 60),
		CFrame = CFrame.new(c + Vector3.new(0, -20, 0)),
		Color = Color3.fromRGB(96, 158, 72),
		Material = Enum.Material.Grass,
	})
end

local function buildPicnic(geometry: Instance)
	local zone = folder(geometry, "Picnic")
	local c = MapBuilder.ZONES.Picnic
	local mats = {
		{ Vector3.new(-12, 0, -8), Color3.fromRGB(220, 70, 70) },
		{ Vector3.new(6, 0, -10), Color3.fromRGB(80, 140, 220) },
		{ Vector3.new(-4, 0, 10), Color3.fromRGB(245, 205, 70) },
	}
	for i, m in mats do
		block(zone, "Mat" .. i, {
			Size = Vector3.new(9, 0.2, 9),
			CFrame = CFrame.new(c + m[1] + Vector3.new(0, 0.1, 0)),
			Color = m[2],
			Material = Enum.Material.Fabric,
		})
	end
	for i, at in { c + Vector3.new(16, 0, 4), c + Vector3.new(16, 0, 14) } do
		local bench = Instance.new("Model")
		bench.Name = "Bench" .. i
		block(bench, "Seat", {
			Size = Vector3.new(2, 0.5, 7),
			CFrame = CFrame.new(at + Vector3.new(0, 2, 0)),
			Color = Color3.fromRGB(150, 105, 65),
			Material = Enum.Material.WoodPlanks,
		})
		for j, dz in { -3, 3 } do
			block(bench, "Leg" .. j, {
				Size = Vector3.new(1.6, 1.8, 0.5),
				CFrame = CFrame.new(at + Vector3.new(0, 0.9, dz)),
				Color = Color3.fromRGB(90, 90, 90),
				Material = Enum.Material.Metal,
			})
		end
		bench.Parent = zone
	end
	block(zone, "Basket", {
		Size = Vector3.new(2.5, 1.6, 1.8),
		CFrame = CFrame.new(c + Vector3.new(-12, 1, -8)),
		Color = Color3.fromRGB(180, 130, 70),
		Material = Enum.Material.Wood,
	})
end

local function buildFlowers(geometry: Instance)
	local zone = folder(geometry, "Flowers")
	local c = MapBuilder.ZONES.Flowers
	local petalColors = {
		Color3.fromRGB(240, 90, 120),
		Color3.fromRGB(250, 210, 70),
		Color3.fromRGB(170, 110, 230),
		Color3.fromRGB(255, 255, 255),
	}
	local bed = 0
	for bx = -1, 1, 2 do
		for bz = -1, 1, 2 do
			bed += 1
			local bedCenter = c + Vector3.new(bx * 10, 0, bz * 7)
			block(zone, "Bed" .. bed, {
				Size = Vector3.new(14, 0.8, 8),
				CFrame = CFrame.new(bedCenter + Vector3.new(0, 0.4, 0)),
				Color = Color3.fromRGB(110, 75, 50),
				Material = Enum.Material.Ground,
			})
			local n = 0
			for fx = -5, 5, 2.5 do
				for fz = -2.5, 2.5, 2.5 do
					n += 1
					ball(zone, ("Flower%d_%d"):format(bed, n), {
						Size = Vector3.new(1, 1, 1),
						CFrame = CFrame.new(bedCenter + Vector3.new(fx, 1.3, fz)),
						Color = petalColors[(n + bed) % #petalColors + 1],
						Material = Enum.Material.SmoothPlastic,
						CanCollide = false,
					})
				end
			end
		end
	end
end

local function buildCamp(geometry: Instance)
	local zone = folder(geometry, "Camp")
	local c = MapBuilder.ZONES.Camp
	-- A자 텐트: 기울인 판 두 장
	local tentCenter = c + Vector3.new(0, 0, -8)
	local panelLength = 6
	local tilt = math.rad(35)
	for i, dir in { -1, 1 } do
		local x = dir * (panelLength / 2) * math.sin(tilt)
		local y = (panelLength / 2) * math.cos(tilt)
		block(zone, "TentPanel" .. i, {
			Size = Vector3.new(0.3, panelLength, 8),
			CFrame = CFrame.new(tentCenter + Vector3.new(x, y, 0)) * CFrame.Angles(0, 0, -dir * tilt),
			Color = Color3.fromRGB(240, 140, 60),
			Material = Enum.Material.Fabric,
		})
	end
	-- 모닥불
	local fireAt = c + Vector3.new(0, 0, 6)
	for i, angle in { 0, 60, 120 } do
		block(zone, "Log" .. i, {
			Size = Vector3.new(4, 0.6, 0.6),
			CFrame = CFrame.new(fireAt + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, math.rad(angle), 0),
			Color = Color3.fromRGB(110, 75, 45),
			Material = Enum.Material.Wood,
		})
	end
	local ember = ball(zone, "Ember", {
		Size = Vector3.new(1.4, 1, 1.4),
		CFrame = CFrame.new(fireAt + Vector3.new(0, 0.7, 0)),
		Color = Color3.fromRGB(255, 140, 40),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Parent = ember
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(255, 170, 90)
	light.Parent = ember
	for i, offset in { Vector3.new(4, 0, 2), Vector3.new(-4, 0, 2) } do
		block(zone, "LogSeat" .. i, {
			Size = Vector3.new(1.2, 1.2, 4),
			CFrame = CFrame.new(fireAt + offset + Vector3.new(0, 0.6, 0)),
			Color = Color3.fromRGB(130, 90, 55),
			Material = Enum.Material.Wood,
		})
	end
end

-- 밤에만 켜지는 가로등 (CollectionService 태그 "NightLight")
local function buildLamps(geometry: Instance)
	local lamps = folder(geometry, "Lamps")
	for i, at in MapLayout.lampSpots() do
		local lamp = Instance.new("Model")
		lamp.Name = "Lamp" .. i
		block(lamp, "Post", {
			Size = Vector3.new(0.6, 10, 0.6),
			CFrame = CFrame.new(at + Vector3.new(0, 5, 0)),
			Color = Color3.fromRGB(50, 50, 55),
			Material = Enum.Material.Metal,
		})
		local head = ball(lamp, "Head", {
			Size = Vector3.new(1.6, 1.6, 1.6),
			CFrame = CFrame.new(at + Vector3.new(0, 10.5, 0)),
			Color = Color3.fromRGB(255, 235, 180),
			Material = Enum.Material.Neon,
		})
		local light = Instance.new("PointLight")
		light.Range = 30
		light.Brightness = 1.5
		light.Color = Color3.fromRGB(255, 225, 170)
		light.Shadows = false
		light.Enabled = false
		light.Parent = head
		CollectionService:AddTag(light, "NightLight")
		lamp.Parent = lamps
	end
end

-- 공원 밖(울타리 바깥) 장식 나무. 공원 안 소품은 Task 2의 소품 배치(Layout)에서 다룬다.
local function buildOuterTrees(geometry: Instance)
	local trees = folder(geometry, "OuterTrees")
	local half = MapBuilder.PARK_HALF_SIZE
	local n = 0
	for d = -half + 10, half - 10, 28 do
		for _, at in
			{
				Vector3.new(d, 0, -half - 10),
				Vector3.new(-half - 10, 0, d),
				Vector3.new(half + 10, 0, d),
			}
		do
			n += 1
			tree(trees, "OuterTree" .. n, at, 1 + (n % 3) * 0.2)
		end
	end
	-- 바깥 나무가 떠 있지 않도록 공원보다 넓은 바닥
	block(geometry, "OuterGround", {
		Size = Vector3.new(half * 2 + 60, 4, half * 2 + 60),
		CFrame = CFrame.new(0, -2.2, 0),
		Color = Color3.fromRGB(96, 150, 70),
		Material = Enum.Material.Grass,
		CanQuery = false,
	})
end

-- 출발선 (모든 맵 공통 모양). origin: 맵 중심, style: 기둥 재질 등
local function buildStartLine(map: Instance, origin: Vector3, startZ: number, style: { [string]: any }?)
	local startLine = folder(map, "StartLine")
	local o = origin
	local z = startZ
	style = style or {}
	block(startLine, "Stripe", {
		Size = Vector3.new(50, 0.2, 2),
		CFrame = CFrame.new(o + Vector3.new(0, 0.15, z)),
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.SmoothPlastic,
	})
	for i, dx in { -27, 27 } do
		block(startLine, "ArchPost" .. i, {
			Size = Vector3.new(1.5, 14, 1.5),
			CFrame = CFrame.new(o + Vector3.new(dx, 7, z)),
			Color = style.postColor or Color3.fromRGB(255, 255, 255),
			Material = style.postMaterial or Enum.Material.Wood,
		})
	end
	local banner = block(startLine, "Banner", {
		Size = Vector3.new(56, 4, 0.6),
		CFrame = CFrame.new(o + Vector3.new(0, 13, z)),
		Color = style.bannerColor or Color3.fromRGB(255, 240, 200),
		Material = Enum.Material.Fabric,
	})
	sign(banner, "Sign.StartLine", "START")

	-- 출발 위치 10개: 같은 출발선 안, 5스터드 간격, 맵 안쪽(-Z)을 바라봄
	local positions = folder(startLine, "StartPositions")
	for i = 1, 10 do
		local at = o + Vector3.new(-22.5 + (i - 1) * 5, 0.6, z + 4)
		local marker = block(positions, ("Start%02d"):format(i), {
			Size = Vector3.new(2, 0.2, 2),
			CFrame = CFrame.lookAt(at, at + Vector3.new(0, 0, -1)),
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.6,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
		})
		marker:SetAttribute("StartIndex", i)
	end

	-- 추락·사망 시 복귀하는 안전 지점 (3.6절)
	local safeAt = o + Vector3.new(0, 0.6, z + 15)
	block(startLine, "SafeSpawn", {
		Size = Vector3.new(4, 0.2, 4),
		CFrame = CFrame.lookAt(safeAt, safeAt + Vector3.new(0, 0, -1)),
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
	})
end

function MapBuilder.buildPark(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild("PicnicPark")
	if existing then
		return existing :: Folder
	end
	local park = Instance.new("Folder")
	park.Name = "PicnicPark"
	park:SetAttribute(BUILT_ATTRIBUTE, true)

	local geometry = folder(park, "Geometry")
	buildGround(geometry)
	buildPond(geometry)
	buildPlayground(geometry)
	buildHill(geometry)
	buildPicnic(geometry)
	buildFlowers(geometry)
	buildCamp(geometry)
	buildLamps(geometry)
	buildOuterTrees(geometry)

	buildBoundary(
		folder(park, "Boundary"),
		Vector3.zero,
		MapBuilder.PARK_HALF_SIZE,
		Color3.fromRGB(60, 120, 50),
		Enum.Material.Grass
	)
	buildStartLine(park, Vector3.zero, MapBuilder.START_LINE_Z)
	folder(park, "ActiveLayout") -- 라운드마다 고른 소품 배치가 여기에 복제된다 (MapService)

	park.Parent = maps
	return park
end

---------------------------------------------------------------------------
-- 대기실 (3.5절)
---------------------------------------------------------------------------

function MapBuilder.buildLobby(): Folder
	local existing = workspace:FindFirstChild("Lobby")
	if existing then
		return existing :: Folder
	end
	local lobby = Instance.new("Folder")
	lobby.Name = "Lobby"
	lobby:SetAttribute(BUILT_ATTRIBUTE, true)
	local c = MapBuilder.LOBBY_CENTER
	local half = MapBuilder.LOBBY_HALF_SIZE

	block(lobby, "Floor", {
		Size = Vector3.new(half * 2, 4, half * 2),
		CFrame = CFrame.new(c + Vector3.new(0, -2, 0)),
		Color = Color3.fromRGB(160, 215, 130),
		Material = Enum.Material.Grass,
	})

	local spawnAt = c + Vector3.new(0, 0.5, 20)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- 포스필드 없음
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.lookAt(spawnAt, spawnAt + Vector3.new(0, 0, -1))
	spawn.Color = Color3.fromRGB(255, 230, 150)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn:SetAttribute(BUILT_ATTRIBUTE, true)
	spawn.Parent = lobby

	local signPart = block(lobby, "Sign", {
		Size = Vector3.new(40, 8, 1),
		CFrame = CFrame.new(c + Vector3.new(0, 10, -half + 6)),
		Color = Color3.fromRGB(255, 245, 220),
		Material = Enum.Material.WoodPlanks,
	})
	sign(signPart, "Sign.Lobby", "Treasure Picnic")

	-- 트램펄린: 클라이언트 LobbyController가 태그 "Trampoline"을 보고 튕겨 준다
	local trampolines = folder(lobby, "Trampolines")
	local trampolineSpots = {
		{ Vector3.new(-35, 0.5, 10), Color3.fromRGB(240, 90, 120) },
		{ Vector3.new(-22, 0.5, -8), Color3.fromRGB(90, 170, 240) },
		{ Vector3.new(-45, 0.5, -20), Color3.fromRGB(250, 200, 60) },
	}
	for i, spot in trampolineSpots do
		local pad = disc(trampolines, "Trampoline" .. i, c + spot[1], 10, 1, {
			Color = spot[2],
			Material = Enum.Material.SmoothPlastic,
		})
		pad:SetAttribute("BouncePower", 90)
		CollectionService:AddTag(pad, "Trampoline")
	end

	-- 작은 장애물 코스: 점점 높아지는 발판
	local course = folder(lobby, "ObstacleCourse")
	for i = 1, 8 do
		block(course, "Step" .. i, {
			Size = Vector3.new(5, 1, 5),
			CFrame = CFrame.new(c + Vector3.new(18 + (i % 2) * 8, i * 2 - 0.5, 25 - i * 7)),
			Color = Color3.fromHSV((i * 0.11) % 1, 0.5, 1),
			Material = Enum.Material.SmoothPlastic,
		})
	end

	-- 미끄럼틀: 사다리(TrussPart)로 올라가서 -Z 방향으로 내려온다
	local slide = folder(lobby, "Slide")
	local tower = c + Vector3.new(48, 0, 20)
	block(slide, "Platform", {
		Size = Vector3.new(8, 1, 8),
		CFrame = CFrame.new(tower + Vector3.new(0, 11.5, 0)),
		Color = Color3.fromRGB(230, 90, 80),
	})
	make("TrussPart", slide, "Ladder", {
		Size = Vector3.new(2, 12, 2),
		CFrame = CFrame.new(tower + Vector3.new(0, 6, 5)),
		Color = Color3.fromRGB(250, 250, 250),
	})
	make("WedgePart", slide, "Ramp", {
		Size = Vector3.new(6, 12, 24),
		CFrame = CFrame.new(tower + Vector3.new(0, 6, -4 - 12)),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.SmoothPlastic,
	})

	buildBoundary(folder(lobby, "Boundary"), c, half, Color3.fromRGB(255, 255, 255), Enum.Material.WoodPlanks)

	lobby.Parent = workspace
	return lobby
end

-- 다른 맵 빌더(BeachBuilder 등)가 같은 도우미를 쓰도록 공개
MapBuilder.helpers = {
	folder = folder,
	make = make,
	block = block,
	ball = ball,
	disc = disc,
	sign = sign,
	buildBoundary = buildBoundary,
	buildStartLine = buildStartLine,
	tree = tree,
	BUILT_ATTRIBUTE = BUILT_ATTRIBUTE,
}

function MapBuilder.build()
	MapBuilder.buildLobby()
	MapBuilder.buildPark()
end

return MapBuilder
