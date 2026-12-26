-- ChristmasDecor: 크리스마스 에디션 꾸밈 (기획서 v1.12, 4.9절)
--
-- GameConfig.CHRISTMAS_EDITION(스위치)과 CHRISTMAS_UNTIL(끝나는 시각)로 켜고 끈다 (EventTheme).
-- 꺼지면 다음 서버부터 눈·장식 없이 평소 맵으로 다시 만든다.
--   * 눈: 맵을 만들 때 잔디·모래 일부(군데군데)를 눈(Snow) 지형으로 바꾼다 (TerrainBuilder가 snowAt을 부른다)
--     쪽지 숨김 자리·봇이 서는 자리·소품 둘레는 눈을 치워 둔다. 크림색 쪽지가 하얀 눈에 묻히지 않게.
--   * 장식: 큰 크리스마스트리(+선물 상자), 눈사람, 지팡이 사탕, 작은 트리, 나무 위 눈 (Geometry/Details/Christmas)
--     쪽지 자리·산책로·건물과 겹치지 않는 곳을 찾아 놓는다. 거의 다 부딪히지 않는 장식이라 휴대폰에서도 가볍다.
--   * 대기실(유치원 놀이터)에도 트리와 눈사람, 눈 무더기
--   * 선생님 NPC는 산타클로스 옷을 입는다 (SantaLook, NpcService)
--   * 눈 내리는 효과는 클라이언트 ChristmasController

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventTheme = require(Shared.EventTheme)

local DetailKit = require(script.Parent.DetailKit)

local ChristmasDecor = {}

ChristmasDecor.FOLDER = "Christmas"
ChristmasDecor.ATTRIBUTE = "Christmas" -- 맵 폴더에 남겨, 켜고 끈 상태가 바뀌면 맵을 새로 만든다
ChristmasDecor.SNOW_CLEARANCE = 5 -- 쪽지 자리(반지름 2.5) 둘레 이만큼 더 눈을 치운다
ChristmasDecor.MAX_TREE_CAPS = 110 -- 나무 위 눈 (맵마다 최대 개수)

-- 맵마다 눈이 덮는 정도 (0~1, 클수록 많이). 해변은 모래라서 조금만
ChristmasDecor.SNOW_AMOUNT =
	{ PicnicPark = 0.42, SunnyBeach = 0.25, DreamLand = 0.35, SweetsLand = 0.3, JungleRuins = 0.2 }

-- 큰 트리를 세울 구역 (맵 ID → 구역 이름)
ChristmasDecor.TREE_ZONE =
	{ PicnicPark = "Plaza", SunnyBeach = "Palms", DreamLand = "Carousel", SweetsLand = "Square", JungleRuins = "Idols" }

-- 눈이 덮을 수 있는 땅 (길·벽돌·바위는 눈을 치운 것처럼 그대로)
local SNOWABLE = {
	Grass = true,
	LeafyGrass = true,
	Sand = true,
	Ground = true,
	-- 과자 나라의 크림색 땅 (눈이 설탕 가루처럼 보인다)
	Limestone = true,
	Concrete = true,
	Salt = true,
	Basalt = true,
}

ChristmasDecor.SNOW_COLOR = Color3.fromRGB(236, 242, 250)

function ChristmasDecor.enabled(): boolean
	return EventTheme.christmas()
end

local W = Color3.fromRGB(250, 250, 250)
local RED = Color3.fromRGB(205, 35, 45)
local GREEN = Color3.fromRGB(35, 120, 60)
local DARK_GREEN = Color3.fromRGB(25, 95, 50)
local GOLD = Color3.fromRGB(255, 205, 60)
local BARK = Color3.fromRGB(105, 72, 45)
local ORNAMENTS = {
	Color3.fromRGB(230, 50, 60),
	Color3.fromRGB(255, 205, 60),
	Color3.fromRGB(70, 140, 235),
	Color3.fromRGB(245, 245, 245),
	Color3.fromRGB(200, 90, 220),
}
local GIFT_COLORS = {
	{ Color3.fromRGB(220, 50, 60), Color3.fromRGB(255, 215, 80) },
	{ Color3.fromRGB(60, 150, 90), Color3.fromRGB(240, 60, 70) },
	{ Color3.fromRGB(70, 130, 220), Color3.fromRGB(250, 250, 250) },
	{ Color3.fromRGB(250, 205, 70), Color3.fromRGB(210, 50, 60) },
	{ Color3.fromRGB(190, 100, 210), Color3.fromRGB(255, 255, 255) },
}

---------------------------------------------------------------------------
-- 눈 지형
---------------------------------------------------------------------------

local avoidCache: { [string]: any } = {}

local function avoidOf(def)
	local avoid = avoidCache[def.ID]
	if not avoid then
		avoid = DetailKit.avoidFor(def)
		avoidCache[def.ID] = avoid
	end
	return avoid
end

-- 눈 덩어리 모양 (0~1). 큰 얼룩 + 작은 얼룩
function ChristmasDecor.snowNoise(x: number, z: number): number
	local n = math.noise(x / 42, z / 42, 3.7) + 0.45 * math.noise(x / 14, z / 14, 8.1)
	return n + 0.5
end

-- 로컬 좌표 (x, z)의 땅(재질 surface)을 눈으로 바꿀지
function ChristmasDecor.snowAt(def, x: number, z: number, surface: string?): boolean
	if not ChristmasDecor.enabled() then
		return false
	end
	if surface and not SNOWABLE[surface] then
		return false
	end
	local amount = ChristmasDecor.SNOW_AMOUNT[def.ID] or 0.35
	if ChristmasDecor.snowNoise(x, z) < 1 - amount then
		return false
	end
	if def.isWater and def.isWater(x, z) then
		return false
	end
	return avoidOf(def):free(def.ORIGIN + Vector3.new(x, 0, z), ChristmasDecor.SNOW_CLEARANCE)
end

---------------------------------------------------------------------------
-- 장식 부품
---------------------------------------------------------------------------

local trim = DetailKit.trim
local block, ball, cylinder, model = DetailKit.block, DetailKit.ball, DetailKit.cylinder, DetailKit.model

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- 납작하거나 길쭉한 공 (Ball 모양 파트는 가로·세로·높이가 늘 같아서, 상자에 구 메시를 씌운다)
local function ellipsoid(parent: Instance, name: string, props): BasePart
	local p = block(parent, name, props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function disc(parent: Instance, name: string, center: Vector3, diameter: number, h: number, props)
	props.Size = Vector3.new(h, diameter, diameter)
	props.CFrame = CFrame.new(center) * UPRIGHT
	return cylinder(parent, name, props)
end

-- 별빛: 밤에만 켜진다 (MapService가 NightLight 태그 불빛을 켜고 끈다)
local function nightLight(part: BasePart, color: Color3, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 1
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	pcall(function()
		game:GetService("CollectionService"):AddTag(light, "NightLight")
	end)
end

-- 선물 상자: 상자 + 리본 두 줄 + 매듭
local function gift(parent: Instance, ground: Vector3, size: number, yaw: number, colors)
	local m = model(parent, "Gift")
	local cf = CFrame.new(ground + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, yaw, 0)
	block(
		m,
		"Box",
		trim({ Size = Vector3.one * size, CFrame = cf, Color = colors[1], Material = Enum.Material.SmoothPlastic })
	)
	block(
		m,
		"RibbonX",
		trim({ Size = Vector3.new(size + 0.2, size + 0.2, size * 0.18), CFrame = cf, Color = colors[2] })
	)
	block(
		m,
		"RibbonZ",
		trim({ Size = Vector3.new(size * 0.18, size + 0.2, size + 0.2), CFrame = cf, Color = colors[2] })
	)
	ball(
		m,
		"Bow",
		trim({
			Size = Vector3.new(size * 0.45, size * 0.22, size * 0.3),
			CFrame = cf * CFrame.new(0, size / 2 + 0.12, 0),
			Color = colors[2],
		})
	)
end

-- 큰 크리스마스트리 (밑동 지름 약 2*radius, 높이 h) + 둘레 선물 상자
function ChristmasDecor.bigTree(parent: Instance, ground: Vector3, h: number, seed: number): Model
	local m = model(parent, "ChristmasTree")
	local radius = h * 0.32
	block(m, "Trunk", {
		Size = Vector3.new(radius * 0.25, h * 0.2, radius * 0.25),
		CFrame = CFrame.new(ground + Vector3.new(0, h * 0.1, 0)),
		Color = BARK,
		Material = Enum.Material.Wood,
		CastShadow = false,
	})
	-- 전나무 모양: 아래로 처진 가지 층 6개. 층마다 넓고 얇은 가지 끝 + 좁은 안쪽 (위로 갈수록 좁아짐)
	local base = h * 0.16
	local coneH = h * 0.8
	local layers = 6
	for layer = 0, layers - 1 do
		local t = layer / layers
		local width = radius * 2 * (1 - t * 0.85)
		local y = base + coneH * t
		local step = coneH / layers
		disc(
			m,
			"Boughs" .. layer,
			ground + Vector3.new(0, y + step * 0.3, 0),
			width,
			step * 0.6,
			trim({ Color = if layer % 2 == 0 then GREEN else DARK_GREEN, Material = Enum.Material.Grass })
		)
		disc(
			m,
			"Inner" .. layer,
			ground + Vector3.new(0, y + step * 0.8, 0),
			width * 0.62,
			step * 0.6,
			trim({ Color = DARK_GREEN, Material = Enum.Material.Grass })
		)
	end
	-- 장식 방울: 원뿔 겉면에 나선으로
	local count = 14
	for i = 1, count do
		-- 가지 층 끝에 매단다 (층마다 두세 개씩 돌아가며)
		local t = ((i - 1) % layers) / layers
		local r = radius * (1 - t * 0.85) * 0.92
		local a = i * 2.4 + seed
		local y = base + coneH * t + coneH / layers * 0.05
		ball(
			m,
			"Ornament" .. i,
			trim({
				Size = Vector3.one * math.max(0.7, h * 0.045),
				CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)),
				Color = ORNAMENTS[i % #ORNAMENTS + 1],
				Material = if i % 3 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			})
		)
	end
	-- 꼭대기 별
	local star = ball(
		m,
		"Star",
		trim({
			Size = Vector3.one * math.max(1.2, h * 0.08),
			CFrame = CFrame.new(ground + Vector3.new(0, base + coneH + h * 0.03, 0)),
			Color = GOLD,
			Material = Enum.Material.Neon,
		})
	)
	nightLight(star, Color3.fromRGB(255, 220, 140), 18)
	-- 둘레에 선물 상자
	for i = 1, 5 do
		local a = i * 1.25 + seed
		local d = radius * 1.05 + 0.8
		gift(m, ground + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), 1.1 + (i % 3) * 0.35, a, GIFT_COLORS[i])
	end
	return m
end

-- 작은 트리 (화분 없이 땅에): 원판 4개 + 방울 4개 + 별
function ChristmasDecor.smallTree(parent: Instance, ground: Vector3, h: number, seed: number): Model
	local m = model(parent, "SmallTree")
	local radius = h * 0.3
	disc(
		m,
		"Trunk",
		ground + Vector3.new(0, h * 0.08, 0),
		radius * 0.3,
		h * 0.16,
		trim({ Color = BARK, Material = Enum.Material.Wood })
	)
	for i = 0, 3 do
		local t = i / 4
		disc(
			m,
			"Needles" .. i,
			ground + Vector3.new(0, h * 0.16 + h * 0.75 * t + h * 0.1, 0),
			radius * 2 * (1 - t * 0.85),
			h * 0.22,
			trim({
				Color = if i % 2 == 0 then GREEN else DARK_GREEN,
				Material = Enum.Material.Grass,
			})
		)
	end
	for i = 1, 4 do
		local a = i * 1.6 + seed
		local t = 0.15 + i * 0.16
		local r = radius * (1 - t * 0.85)
		ball(
			m,
			"Ornament" .. i,
			trim({
				Size = Vector3.one * 0.5,
				CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * r, h * (0.2 + t * 0.75), math.sin(a) * r)),
				Color = ORNAMENTS[(i + seed) % #ORNAMENTS + 1],
			})
		)
	end
	ball(
		m,
		"Star",
		trim({
			Size = Vector3.one * 0.7,
			CFrame = CFrame.new(ground + Vector3.new(0, h * 1.02, 0)),
			Color = GOLD,
			Material = Enum.Material.Neon,
		})
	)
	return m
end

-- 눈사람: 눈덩이 3개 + 눈 2개 + 당근 코 + 모자 + 목도리. 맨 아래 눈덩이만 부딪힌다
function ChristmasDecor.snowman(parent: Instance, ground: Vector3, yaw: number, scarf: Color3): Model
	local m = model(parent, "Snowman")
	local cf = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
	local snow = { Color = W, Material = Enum.Material.Snow }
	local bottom = table.clone(snow)
	bottom.Size = Vector3.one * 3.2
	bottom.CFrame = cf * CFrame.new(0, 1.4, 0)
	bottom.CastShadow = false
	ball(m, "Bottom", bottom)
	local middle = trim(table.clone(snow))
	middle.Size = Vector3.one * 2.4
	middle.CFrame = cf * CFrame.new(0, 3.5, 0)
	ball(m, "Middle", middle)
	local head = trim(table.clone(snow))
	head.Size = Vector3.one * 1.7
	head.CFrame = cf * CFrame.new(0, 5.1, 0)
	ball(m, "Head", head)
	for i, x in { -0.3, 0.3 } do
		ball(
			m,
			"Eye" .. i,
			trim({
				Size = Vector3.one * 0.22,
				CFrame = cf * CFrame.new(x, 5.35, -0.75),
				Color = Color3.fromRGB(30, 30, 35),
			})
		)
	end
	block(
		m,
		"Nose",
		trim({
			Size = Vector3.new(0.2, 0.2, 0.8),
			CFrame = cf * CFrame.new(0, 5.1, -1.1),
			Color = Color3.fromRGB(245, 135, 40),
		})
	)
	disc(m, "Scarf", (cf * CFrame.new(0, 4.4, 0)).Position, 1.9, 0.35, trim({ Color = scarf }))
	local hatColor = Color3.fromRGB(35, 35, 40)
	disc(m, "HatBrim", (cf * CFrame.new(0, 5.85, 0)).Position, 1.8, 0.12, trim({ Color = hatColor }))
	disc(m, "HatTop", (cf * CFrame.new(0, 6.35, 0)).Position, 1.15, 1, trim({ Color = hatColor }))
	return m
end

-- 지팡이 사탕: 빨강·하양 마디 4개 + 고리
function ChristmasDecor.candyCane(parent: Instance, ground: Vector3, yaw: number, h: number): Model
	local m = model(parent, "CandyCane")
	local cf = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
	local seg = h / 4
	for i = 0, 3 do
		disc(
			m,
			"Stick" .. i,
			(cf * CFrame.new(0, seg * (i + 0.5), 0)).Position,
			0.45,
			seg,
			trim({
				Color = if i % 2 == 0 then RED else W,
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
	-- 고리: 비스듬한 마디 두 개
	block(
		m,
		"Hook1",
		trim({
			Size = Vector3.new(0.45, 0.45, 0.9),
			CFrame = cf * CFrame.new(0, h + 0.25, 0.35) * CFrame.Angles(math.rad(-45), 0, 0),
			Color = W,
		})
	)
	block(
		m,
		"Hook2",
		trim({
			Size = Vector3.new(0.45, 0.45, 0.8),
			CFrame = cf * CFrame.new(0, h + 0.15, 0.95) * CFrame.Angles(math.rad(55), 0, 0),
			Color = RED,
		})
	)
	return m
end

-- 납작한 눈 무더기 (지형이 없는 대기실용)
local function snowPatch(parent: Instance, ground: Vector3, size: number, seed: number)
	local m = model(parent, "SnowPatch")
	for i = 1, 3 do
		local a = seed + i * 2.1
		local r = size * 0.22 * (i - 1)
		disc(
			m,
			"Snow" .. i,
			ground + Vector3.new(math.cos(a) * r, 0.025 + i * 0.01, math.sin(a) * r), -- 잔디(0)와 길 윗면(0.2) 사이
			size * (1 - (i - 1) * 0.25),
			0.12,
			trim({
				Color = ChristmasDecor.SNOW_COLOR,
				Material = Enum.Material.Snow,
			})
		)
	end
end

---------------------------------------------------------------------------
-- 놓을 자리 찾기
---------------------------------------------------------------------------

local CELL = 16

-- 이미 있는 건물·장식 (부딪히는 것, 바닥보다 높이 솟은 것)
local function occupancyGrid(roots: { Instance }, floorY: (Vector3) -> number)
	-- 칸마다 그 칸에 걸친 파트의 가로 범위(상자)를 넣어 둔다
	local cells: { [number]: { { minX: number, maxX: number, minZ: number, maxZ: number, minY: number, maxY: number } } } =
		{}
	local function addBox(minX: number, maxX: number, minZ: number, maxZ: number, minY: number, maxY: number)
		local box = { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ, minY = minY, maxY = maxY }
		for cx = math.floor(minX / CELL), math.floor(maxX / CELL) do
			for cz = math.floor(minZ / CELL), math.floor(maxZ / CELL) do
				local k = cx * 100000 + cz
				cells[k] = cells[k] or {}
				table.insert(cells[k], box)
			end
		end
	end
	local function add(p: Vector3, r: number, h: number?)
		addBox(p.X - r, p.X + r, p.Z - r, p.Z + r, p.Y, p.Y + (h or 9))
	end
	for _, root in roots do
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local cf, size = d.CFrame, d.Size
				local ex = math.abs(cf.RightVector.X) * size.X / 2
					+ math.abs(cf.UpVector.X) * size.Y / 2
					+ math.abs(cf.LookVector.X) * size.Z / 2
				local ez = math.abs(cf.RightVector.Z) * size.X / 2
					+ math.abs(cf.UpVector.Z) * size.Y / 2
					+ math.abs(cf.LookVector.Z) * size.Z / 2
				local ey = math.abs(cf.RightVector.Y) * size.X / 2
					+ math.abs(cf.UpVector.Y) * size.Y / 2
					+ math.abs(cf.LookVector.Y) * size.Z / 2
				local p = cf.Position
				local ground = floorY(p)
				-- 바닥에 깔린 것(매트·길)은 빼고. 높이는 놓을 장식 키와 비교한다 (grid.free)
				if p.Y + ey > ground + 0.8 then
					addBox(p.X - ex, p.X + ex, p.Z - ez, p.Z + ez, p.Y - ey, p.Y + ey)
				end
			end
		end
	end
	local grid = {}
	-- p(발밑)에 반지름 r, 키 h(기본 9)인 장식을 놓을 수 있는지
	function grid.free(p: Vector3, r: number, h: number?): boolean
		local top = p.Y + (h or 9)
		local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
		local reach = math.ceil(r / CELL)
		for dx = -reach, reach do
			for dz = -reach, reach do
				local list = cells[(cx + dx) * 100000 + cz + dz]
				if list then
					for _, box in list do
						-- 점에서 상자까지 가장 가까운 거리
						local ox = math.max(box.minX - p.X, 0, p.X - box.maxX)
						local oz = math.max(box.minZ - p.Z, 0, p.Z - box.maxZ)
						if ox * ox + oz * oz < r * r and box.maxY > p.Y + 0.8 and box.minY < top then
							return false
						end
					end
				end
			end
		end
		return true
	end
	grid.add = add
	return grid
end

-- 장식끼리 겹치지 않게 (대기실용, DetailKit.avoidFor와 같은 모양)
local function simpleAvoid()
	local list = {}
	local avoid = {}
	function avoid.add(_, p: Vector3, r: number)
		table.insert(list, { p = p, r = r })
	end
	function avoid.free(_, p: Vector3, r: number): boolean
		for _, item in list do
			local ox, oz = p.X - item.p.X, p.Z - item.p.Z
			if ox * ox + oz * oz < (r + item.r) ^ 2 then
				return false
			end
		end
		return true
	end
	return avoid
end

-- site: 장식할 곳의 정보
--   origin, half, groundY(x, z) 로컬 높이, okGround(x, z, r) 땅이 괜찮은지, avoid(쪽지 자리), grid(건물)
local function findSpot(site, near: Vector3, r: number, minD: number, maxD: number, h: number?): Vector3?
	local d = minD
	while d <= maxD do
		local steps = math.max(6, math.floor(d * 0.6))
		for i = 0, steps - 1 do
			local a = i / steps * math.pi * 2 + d * 0.37
			local x, z = near.X + math.cos(a) * d, near.Z + math.sin(a) * d
			if math.max(math.abs(x), math.abs(z)) < site.half - r - 6 and site.okGround(x, z, r) then
				local world = site.origin + Vector3.new(x, site.groundY(x, z), z)
				if site.avoid:free(world, r) and site.grid.free(world, r, h) then
					site.avoid:add(world, r)
					site.grid.add(world, r, h)
					return world
				end
			end
		end
		d += 3
	end
	return nil
end

-- 비탈이 완만하고, 물·산책로가 아닌 땅
local function mapGroundCheck(def)
	return function(x: number, z: number, r: number): boolean
		local h = def.groundHeight(x, z)
		for _, o in { { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
			local px, pz = x + o[1], z + o[2]
			if def.isWater and def.isWater(px, pz) then
				return false
			end
			if math.abs(def.groundHeight(px, pz) - h) > 1.2 then
				return false
			end
		end
		if def.blocksDecor and def.blocksDecor(x, z, r) then
			return false
		end
		if def.pathDistance and def.pathDistance(x, z) < r + 2.5 then
			return false
		end
		return true
	end
end

-- 나무 꼭대기에 눈 얹기 (Geometry 안의 나무 모델: Leaves1 = 가장 큰 잎 뭉치, Needles3 = 침엽수 꼭대기)
-- inside(p): 맵 안쪽 나무인지. 안쪽 나무부터 얹고, 남으면 울타리 밖 나무에도
local function capTrees(root: Instance, parent: Instance, limit: number, inside: ((Vector3) -> boolean)?): number
	local first, rest = {}, {}
	for _, d in root:GetDescendants() do
		if
			d:IsA("BasePart")
			and (d.Name == "Leaves1" or d.Name == "Needles3")
			and d.Parent
			and d.Parent:IsA("Model")
		then
			if inside == nil or inside(d.CFrame.Position) then
				table.insert(first, d)
			else
				table.insert(rest, d)
			end
		end
	end
	-- 밖의 나무는 골고루 건너뛰며
	local step = math.max(1, math.floor(#rest / math.max(1, limit - #first)))
	for i = 1, #rest, step do
		table.insert(first, rest[i])
	end
	local caps = 0
	for _, d in first do
		if caps >= limit then
			break
		end
		local size = d.Size
		local w, h
		if d.Name == "Needles3" then
			w, h = size.Y, size.X -- 세운 원기둥 (X가 높이)
		else
			w, h = math.min(size.X, size.Z), size.Y
		end
		local top = d.CFrame.Position + Vector3.new(0, h / 2, 0)
		ellipsoid(
			parent,
			"TreeSnow",
			trim({
				Size = Vector3.new(w * 0.78, math.max(0.5, h * 0.3), w * 0.78),
				CFrame = CFrame.new(top - Vector3.new(0, h * 0.08, 0)),
				Color = ChristmasDecor.SNOW_COLOR,
				Material = Enum.Material.Snow,
			})
		)
		caps += 1
	end
	return caps
end

-- 3D 모델 나무(NatureKit)는 눈 덩이를 얹으면 떠 보여서, 안쪽 나무의 잎 색을 눈 맞은 색으로 바꾼다.
-- 에디션이 끝나면 맵을 새로 만들므로 되돌릴 필요가 없다
local function frostTrees(root: Instance, inside: (Vector3) -> boolean)
	for _, d in root:GetDescendants() do
		if d.Name == "Foliage" and d:IsA("BasePart") and inside(d.CFrame.Position) then
			local look = d:FindFirstChild("Look") :: any
			if look then
				look.Color = look.Color:Lerp(ChristmasDecor.SNOW_COLOR, 0.5)
			end
		end
	end
end

local function clearFolder(parent: Instance?)
	local existing = parent and parent:FindFirstChild(ChristmasDecor.FOLDER)
	if existing then
		existing:Destroy()
	end
end

---------------------------------------------------------------------------
-- 맵 꾸미기
---------------------------------------------------------------------------

-- 맵 하나를 꾸민다. 이미 꾸며 놓았으면 그대로. 크리스마스 에디션이 꺼져 있으면 꾸밈을 치운다.
function ChristmasDecor.decorateMap(def, map: Instance): Folder?
	local geometry = map:FindFirstChild("Geometry")
	local details = geometry and geometry:FindFirstChild("Details")
	if not ChristmasDecor.enabled() then
		clearFolder(details)
		return nil
	end
	if not geometry then
		return nil
	end
	details = DetailKit.folder(geometry, "Details")
	local existing = details:FindFirstChild(ChristmasDecor.FOLDER)
	if existing then
		return existing :: Folder
	end
	local root = Instance.new("Folder")
	root.Name = ChristmasDecor.FOLDER

	local roots = { geometry }
	for _, name in { "Boundary", "StartLine" } do
		local f = map:FindFirstChild(name)
		if f then
			table.insert(roots, f)
		end
	end
	local origin = def.ORIGIN
	local site = {
		origin = origin,
		half = def.HALF_SIZE,
		groundY = def.groundHeight,
		okGround = mapGroundCheck(def),
		avoid = DetailKit.avoidFor(def),
		grid = occupancyGrid(roots, function(p: Vector3): number
			return origin.Y + def.groundHeight(p.X - origin.X, p.Z - origin.Z)
		end),
	}

	-- 1) 나무 위 눈 (지금 있는 나무에 얹으므로 장식보다 먼저)
	local function insideMap(p: Vector3): boolean
		local o = p - origin
		return math.max(math.abs(o.X), math.abs(o.Z)) < def.HALF_SIZE
	end
	capTrees(geometry, root, ChristmasDecor.MAX_TREE_CAPS, insideMap)
	frostTrees(geometry, insideMap)

	-- 2) 큰 트리: 구역 가운데 근처
	local zones = def.ZONES or {}
	local treeZone = zones[ChristmasDecor.TREE_ZONE[def.ID] or ""] or Vector3.zero
	local spot = findSpot(site, treeZone, 7, 12, 60, 22) or findSpot(site, treeZone, 7, 0, 120, 22)
	if spot then
		ChristmasDecor.bigTree(root, spot, 20, #def.ID)
	end

	-- 3) 출발선 옆 트리 한 쌍 (출발하면서 바로 보이게)
	if def.START_LINE_Z then
		for i, side in { -1, 1 } do
			local s = findSpot(site, Vector3.new(side * 30, 0, def.START_LINE_Z - 14), 3, 0, 24)
			if s then
				ChristmasDecor.smallTree(root, s, 8, i)
			end
		end
	end

	-- 4) 구역마다 눈사람, 지팡이 사탕 한 쌍, 작은 트리, 선물 상자
	local scarves = { RED, Color3.fromRGB(60, 140, 230), Color3.fromRGB(70, 170, 90), Color3.fromRGB(250, 200, 60) }
	for i, name in def.ZONE_ORDER or {} do
		local c = zones[name]
		if c then
			local s = findSpot(site, c, 2.5, 10, 45)
			if s then
				ChristmasDecor.snowman(root, s, i * 1.3, scarves[i % #scarves + 1])
			end
			local cane = findSpot(site, c, 1.5, 14, 50)
			if cane then
				ChristmasDecor.candyCane(root, cane, i * 0.9, 4.5)
				ChristmasDecor.candyCane(root, cane + Vector3.new(1.6, 0, 0.4), i * 0.9 + 2.6, 3.8)
			end
			local t = findSpot(site, c, 2.5, 18, 55)
			if t then
				ChristmasDecor.smallTree(root, t, 7, i)
			end
			local g = findSpot(site, c, 1.5, 6, 40)
			if g then
				local p = GIFT_COLORS[i % #GIFT_COLORS + 1]
				gift(root, g, 1.4, i, p)
				gift(root, g + Vector3.new(1.3, 0, 0.6), 1, i + 0.7, GIFT_COLORS[(i + 2) % #GIFT_COLORS + 1])
			end
		end
	end

	root.Parent = details
	return root
end

-- 대기실 꾸미기 (유치원 놀이터). 평평한 바닥(높이 center.Y) 위
function ChristmasDecor.decorateLobby(lobby: Instance, center: Vector3, half: number): Folder?
	if not ChristmasDecor.enabled() then
		clearFolder(lobby)
		return nil
	end
	local existing = lobby:FindFirstChild(ChristmasDecor.FOLDER)
	if existing then
		return existing :: Folder
	end
	local root = Instance.new("Folder")
	root.Name = ChristmasDecor.FOLDER
	local spawn = lobby:FindFirstChild("LobbySpawn")
	local avoid = simpleAvoid() -- 쪽지 자리는 없다 (장식끼리 겹치지 않게만)
	if spawn and spawn:IsA("BasePart") then
		avoid:add(spawn.CFrame.Position, 8)
	end
	-- 사람마다 다른 시작 자리도 비워 둔다
	local spots = lobby:FindFirstChild("LobbySpots")
	for _, spot in if spots then spots:GetChildren() else {} do
		if spot:IsA("BasePart") then
			avoid:add(spot.CFrame.Position, 4)
		end
	end
	local paths = lobby:FindFirstChild("Paths")
	local site = {
		origin = center,
		half = half,
		groundY = function()
			return 0
		end,
		okGround = function(x: number, z: number, r: number): boolean
			-- 길 위는 비워 둔다
			if paths then
				for _, p in paths:GetChildren() do
					if p:IsA("BasePart") then
						local lp = p.CFrame:PointToObjectSpace(center + Vector3.new(x, 0, z))
						if math.abs(lp.X) < p.Size.X / 2 + r and math.abs(lp.Z) < p.Size.Z / 2 + r then
							return false
						end
					end
				end
			end
			return true
		end,
		avoid = avoid,
		grid = occupancyGrid({ lobby }, function()
			return center.Y
		end),
	}
	local tree = findSpot(site, Vector3.new(14, 0, 22), 6, 0, 30, 18)
	if tree then
		ChristmasDecor.bigTree(root, tree, 16, 3)
	end
	for i, at in { Vector3.new(-30, 0, 20), Vector3.new(34, 0, 18), Vector3.new(-20, 0, -12) } do
		local s = findSpot(site, at, 2.5, 0, 20)
		if s then
			ChristmasDecor.snowman(root, s, i * 2, if i == 2 then RED else Color3.fromRGB(60, 140, 230))
		end
	end
	for i, at in { Vector3.new(-8, 0, 30), Vector3.new(8, 0, 30) } do
		local s = findSpot(site, at, 1.5, 0, 12)
		if s then
			ChristmasDecor.candyCane(root, s, i * 3, 4.5)
		end
	end
	for i = 1, 12 do
		local a = i * 2.39
		local at = Vector3.new(math.cos(a) * (20 + i * 3.3), 0, math.sin(a) * (20 + i * 3.3))
		local s = findSpot(site, at, 3, 0, 10)
		if s then
			snowPatch(root, s, 6 + (i % 3) * 2, i)
		end
	end
	capTrees(lobby, root, 30)
	root.Parent = lobby
	return root
end

return ChristmasDecor
