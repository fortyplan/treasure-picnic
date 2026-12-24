-- SweetsBuilder: 네 번째 맵 "과자 나라"를 코드로 만든다 (기획서 v1.23, 4.3절)
--
-- 만든 결과
--   Workspace.Terrain                         크림색 땅, 쿠키·초콜릿 길, 초콜릿 산, 초콜릿 강(물 지형, 색은 SweetsLayout.WATER)
--   Workspace/Maps/SweetsLand/Geometry/       지팡이 사탕 문, 과자 집(안에 들어갈 수 있음), 왕케이크, 초콜릿 폭포, 웨하스 다리,
--                                             아이스크림, 솜사탕 수레, 도넛 마당, 젤리 곰, 가로등, 사탕 나무
--   Workspace/Maps/SweetsLand/Geometry/Details/  땅에 뿌린 스프링클, 포장 사탕 (쪽지 자리는 피한다)
--   Boundary/, StartLine/, ActiveLayout/      다른 맵과 같음
--
-- 좌표 기준은 SweetsLayout에 있다. 이미 같은 이름의 폴더가 Workspace에 있으면 만들지 않는다.

local CollectionService = game:GetService("CollectionService")

local DetailKit = require(script.Parent.DetailKit)
local MapBuilder = require(script.Parent.MapBuilder)
local SweetsLayout = require(script.Parent.SweetsLayout)
local TerrainBuilder = require(script.Parent.TerrainBuilder)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign
local trim = DetailKit.trim

local SweetsBuilder = {}

local O = SweetsLayout.ORIGIN
local Z = SweetsLayout.ZONES
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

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
		rod(m, "Cane" .. i, points[i], points[i + 1] + (points[i + 1] - points[i]).Unit * 0.12, thick, {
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
			Size = Vector3.new(diameter * 0.13 + i * 0.12, diameter * ring[1], diameter * ring[1]),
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
			Size = Vector3.new(length, tube * 1.84, tube * 1.84),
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

---------------------------------------------------------------------------
-- 지팡이 사탕 문과 큰길
---------------------------------------------------------------------------
local function buildGate(geometry: Instance)
	local zone = folder(geometry, "Gate")
	for i, side in { -1, 1 } do
		candyCane(zone, "GateCane" .. i, ground(side * 12, 160), 21, 2.4, Vector3.new(-side, 0, 0))
		candyCane(zone, "SmallCane" .. i, ground(side * 17, 160), 13, 1.6, Vector3.new(side, 0, 0))
	end
	local board = block(zone, "Sign", {
		Size = Vector3.new(17, 4.4, 1),
		CFrame = CFrame.new(up(ground(0, 160), 14.5)),
		Color = WAFER,
		Material = SMOOTH,
	})
	sign(board, "Map.SweetsLand", "Sweets Land")
	block(zone, "SignFrame", {
		Size = Vector3.new(18, 5.4, 0.7),
		CFrame = CFrame.new(up(ground(0, 160), 14.5)),
		Color = CHOCO,
		Material = SMOOTH,
	})
	for k = 0, 8 do
		ball(
			zone,
			"SignCandy",
			trim({
				Size = Vector3.one * 1.1,
				CFrame = CFrame.new(up(ground(-8.6 + k * 2.15, 160), 17.4)),
				Color = pick(CANDY, k + 1),
				Material = SMOOTH,
			})
		)
	end
	-- 큰길 옆 지팡이 사탕 한 쌍씩
	for i, z in SweetsLayout.CANE_Z do
		for j, side in { -1, 1 } do
			candyCane(zone, ("RoadCane%d_%d"):format(i, j), ground(side * 8, z), 9, 1, Vector3.new(-side, 0, 0))
		end
	end
end

---------------------------------------------------------------------------
-- 과자 집
---------------------------------------------------------------------------
local function buildHouse(geometry: Instance)
	local zone = folder(geometry, "House")
	local size, t = SweetsLayout.HOUSE_SIZE, SweetsLayout.HOUSE_WALL
	local w, h, d = size.X, size.Y, size.Z
	local door, doorH = SweetsLayout.HOUSE_DOOR, 9
	local base = CFrame.new(ground(Z.House.X, Z.House.Z))
	local function b(name: string, sz: Vector3, x: number, y: number, z: number, color: Color3, props): BasePart
		local p = props or {}
		p.Size = sz
		p.CFrame = base * CFrame.new(x, y, z)
		p.Color = color
		p.Material = p.Material or SMOOTH
		return block(zone, name, p)
	end
	-- 바닥: 쿠키 + 체크무늬 초콜릿 타일
	local floorTop = SweetsLayout.HOUSE_FLOOR
	b("Floor", Vector3.new(w, 1.4, d), 0, floorTop - 0.7, 0, WAFER)
	for i = 0, 5 do
		for j = 0, 3 do
			if (i + j) % 2 == 0 then
				b(
					"Tile",
					Vector3.new(5.8, 0.06, 6.1),
					-14.6 + i * 5.85,
					floorTop,
					-9.2 + j * 6.15,
					COOKIE,
					{ CanCollide = false }
				)
			end
		end
	end
	-- 벽: 옆 두 면, 앞뒤는 가운데 문을 비운다
	for _, side in { -1, 1 } do
		b("SideWall", Vector3.new(t, h, d), side * (w / 2 - t / 2), h / 2, 0, COOKIE)
		local half = (w - door) / 2
		for _, face in { -1, 1 } do
			b("FrontWall", Vector3.new(half, h, t), side * (door / 2 + half / 2), h / 2, face * (d / 2 - t / 2), COOKIE)
		end
	end
	for _, face in { -1, 1 } do
		b("DoorTop", Vector3.new(door, h - doorH, t), 0, doorH + (h - doorH) / 2, face * (d / 2 - t / 2), COOKIE)
	end
	-- 박공 (삼각 벽)
	local gable = 15
	for _, face in { -1, 1 } do
		for _, side in { -1, 1 } do
			make("WedgePart", zone, "Gable", {
				Size = Vector3.new(t, gable, w / 2),
				CFrame = base
					* CFrame.new(side * w / 4, h + gable / 2, face * (d / 2 - t / 2))
					* CFrame.Angles(0, math.rad(-90 * side), 0),
				Color = COOKIE,
				Material = SMOOTH,
			})
		end
	end
	-- 지붕: 경사면마다 과자 널 6줄, 줄마다 다른 색. 널 끝에는 동글동글 초콜릿 알
	local slope = math.atan2(gable, w / 2)
	local run = math.sqrt(gable * gable + (w / 2) ^ 2) + 4
	local rows = 6
	local roofColors = { CANDY[1], CREAM, Color3.fromRGB(255, 168, 196), CREAM, CANDY[1], CREAM }
	for _, side in { -1, 1 } do
		-- 지붕 좌표: 꼭대기에서 처마로 내려가는 방향이 +X
		local roof = base
			* CFrame.new(0, h + gable + 0.5, 0)
			* CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
			* CFrame.Angles(0, 0, -slope)
		for i = 1, rows do
			local x = (i - 0.5) * run / rows
			block(zone, "Roof", {
				Size = Vector3.new(run / rows + 0.6, 1, d + 5),
				CFrame = roof * CFrame.new(x, 0.12 * i, 0) * CFrame.Angles(0, 0, math.rad(-3)),
				Color = roofColors[i],
				Material = SMOOTH,
			})
			if i % 2 == 0 then
				for k = 0, 6 do
					ball(
						zone,
						"RoofCandy",
						trim({
							Size = Vector3.one * 1.7,
							CFrame = roof * CFrame.new(x, 0.7 + 0.12 * i, -14.4 + k * 4.8),
							Color = pick(CANDY, k + i),
							Material = SMOOTH,
						})
					)
				end
			end
		end
		-- 처마에서 흘러내리는 크림
		for k = 0, 16 do
			ellipsoid(
				zone,
				"Icicle",
				trim({
					Size = Vector3.new(1.3, 2 + (k * 5 % 4) * 0.7, 2),
					CFrame = CFrame.new((roof * CFrame.new(run, -0.3, -d / 2 - 2 + k * (d + 4) / 16)).Position),
					Color = CREAM,
					Material = SMOOTH,
				})
			)
		end
	end
	rod(
		zone,
		"Ridge",
		(base * CFrame.new(0, h + gable + 1, -d / 2 - 2.8)).Position,
		(base * CFrame.new(0, h + gable + 1, d / 2 + 2.8)).Position,
		2,
		{ Color = CREAM }
	)
	-- 박공 크림 테두리와 하트 과자
	for _, face in { -1, 1 } do
		local z = face * (d / 2 + 2.6)
		for _, side in { -1, 1 } do
			for k = 0, 9 do
				local f = k / 9
				ball(
					zone,
					"GableCream",
					trim({
						Size = Vector3.one * 1.8,
						CFrame = base * CFrame.new(side * (w / 2 + 2.6) * f, h + gable + 0.6 - (gable + 2) * f, z),
						Color = CREAM,
						Material = SMOOTH,
					})
				)
			end
		end
		local heart = base * CFrame.new(0, h + 6.2, face * (d / 2 + 0.2))
		for _, side in { -1, 1 } do
			make("Part", zone, "Heart", {
				Size = Vector3.new(0.7, 3, 3),
				CFrame = heart * CFrame.new(side * 1.06, 1.06, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = RED,
				Material = SMOOTH,
				CanCollide = false,
			}, Enum.PartType.Cylinder)
		end
		block(zone, "Heart", {
			Size = Vector3.new(3, 3, 0.7),
			CFrame = heart * CFrame.Angles(0, 0, math.rad(45)),
			Color = RED,
			Material = SMOOTH,
			CanCollide = false,
		})
		-- 문틀: 지팡이 사탕 기둥과 젤리 아치
		for _, side in { -1, 1 } do
			for k = 0, 5 do
				make("Part", zone, "DoorPost", {
					Size = Vector3.new(1.6, 1.3, 1.3),
					CFrame = base
						* CFrame.new(side * (door / 2 + 0.6), floorTop + 0.7 + k * 1.55, face * (d / 2 + 0.4))
						* UPRIGHT,
					Color = if k % 2 == 0 then RED else CREAM,
					Material = SMOOTH,
				}, Enum.PartType.Cylinder)
			end
		end
		for k = 0, 8 do
			local a = math.rad(k * 22.5)
			ball(
				zone,
				"DoorArch",
				trim({
					Size = Vector3.one * 1.7,
					CFrame = base * CFrame.new(
						math.cos(a) * (door / 2 + 0.6),
						doorH + 0.3 + math.sin(a) * 2.4,
						face * (d / 2 + 0.4)
					),
					Color = pick(CANDY, k + 1),
					Material = SMOOTH,
				})
			)
		end
		-- 앞뒤 창문: 설탕 유리 + 초콜릿 창살 + 크림 받침
		for _, side in { -1, 1 } do
			local x = side * 12
			local z2 = face * (d / 2 + 0.05)
			b(
				"Window",
				Vector3.new(5, 5, 0.3),
				x,
				7,
				z2,
				Color3.fromRGB(255, 226, 130),
				{ Material = SMOOTH, CanCollide = false }
			)
			b("WindowBar", Vector3.new(0.5, 5.4, 0.5), x, 7, z2, CHOCO, { CanCollide = false })
			b("WindowBar", Vector3.new(5.4, 0.5, 0.5), x, 7, z2, CHOCO, { CanCollide = false })
			for k = -2, 2 do
				ball(
					zone,
					"Sill",
					trim({
						Size = Vector3.one * 1.5,
						CFrame = base * CFrame.new(x + k * 1.3, 4.2, z2),
						Color = if k % 2 == 0 then CREAM else CANDY[1],
						Material = SMOOTH,
					})
				)
			end
			ball(
				zone,
				"WallCandy",
				trim({
					Size = Vector3.one * 1.6,
					CFrame = base * CFrame.new(side * 7, 10.8, z2),
					Color = CANDY[3],
					Material = SMOOTH,
				})
			)
			ball(
				zone,
				"WallCandy",
				trim({
					Size = Vector3.one * 1.6,
					CFrame = base * CFrame.new(side * 17.2, 10.8, z2),
					Color = CANDY[4],
					Material = SMOOTH,
				})
			)
		end
	end
	-- 옆벽: 큰 동그란 쿠키와 사탕
	for _, side in { -1, 1 } do
		for k = -1, 1 do
			local at = base * CFrame.new(side * (w / 2 + 0.1), 7, k * 8.4)
			make("Part", zone, "WallCookie", {
				Size = Vector3.new(0.7, 5, 5),
				CFrame = at,
				Color = if k == 0 then CHOCO else DARK_COOKIE,
				Material = SMOOTH,
				CanCollide = false,
			}, Enum.PartType.Cylinder)
			for c = 1, 5 do
				local a = c * 1.26
				ball(
					zone,
					"Chip",
					trim({
						Size = Vector3.one * 0.8,
						CFrame = at * CFrame.new(side * 0.35, math.cos(a) * 1.5, math.sin(a) * 1.5),
						Color = if k == 0 then CREAM else CHOCO,
						Material = SMOOTH,
					})
				)
			end
		end
	end
	-- 굴뚝과 마시멜로 연기
	b("Chimney", Vector3.new(4, 15, 4), -13, h + 10.5, -9.5, MILK_CHOCO)
	b("ChimneyCream", Vector3.new(5, 1.4, 5), -13, h + 18, -9.5, CREAM)
	for k = 1, 4 do
		ball(
			zone,
			"Smoke",
			trim({
				Size = Vector3.one * (1.6 + k * 0.7),
				CFrame = base * CFrame.new(-13 + k * 0.9, h + 18.6 + k * 2.4, -9.5 + (k % 2)),
				Color = if k % 2 == 0 then FLOSS[1] else CREAM,
				Material = SMOOTH,
			})
		)
	end

	-- 집 안 ------------------------------------------------------------
	local function at(p: Vector3): (number, number)
		return p.X, p.Z
	end
	-- 마녀의 화덕
	local ox, oz = at(SweetsLayout.OVEN)
	b("Oven", Vector3.new(8, 7, 5), ox, floorTop + 3.5, oz, MILK_CHOCO)
	b(
		"OvenMouth",
		Vector3.new(4.4, 3.4, 0.4),
		ox,
		floorTop + 2.7,
		oz + 2.5,
		Color3.fromRGB(40, 24, 20),
		{ CanCollide = false }
	)
	b(
		"OvenFire",
		Vector3.new(3.6, 1, 0.5),
		ox,
		floorTop + 1.6,
		oz + 2.55,
		Color3.fromRGB(255, 140, 40),
		{ Material = NEON, CanCollide = false }
	)
	b("OvenTop", Vector3.new(8.6, 0.8, 5.6), ox, floorTop + 7.3, oz, CREAM)
	b("OvenPipe", Vector3.new(3, 8, 3), ox + 1, floorTop + 11.4, oz, MILK_CHOCO)
	-- 웨하스 식탁과 작은 케이크, 젤리 의자
	local tx, tz = at(SweetsLayout.TABLE)
	b("TableTop", Vector3.new(8, 0.6, 5), tx, floorTop + 3.4, tz, WAFER)
	for _, sx in { -3.3, 3.3 } do
		for _, sz in { -1.9, 1.9 } do
			b("TableLeg", Vector3.new(0.6, 3.1, 0.6), tx + sx, floorTop + 1.55, tz + sz, RED)
		end
	end
	local tableAt = (base * CFrame.new(tx, floorTop + 3.7, tz)).Position
	disc(zone, "SmallCake", up(tableAt, 0.7), 2.6, 1.4, { Color = CANDY[1], Material = SMOOTH, CanCollide = false })
	disc(zone, "SmallCakeCream", up(tableAt, 1.5), 2.8, 0.4, { Color = CREAM, Material = SMOOTH, CanCollide = false })
	ball(
		zone,
		"SmallCakeCherry",
		trim({ Size = Vector3.one * 0.8, CFrame = CFrame.new(up(tableAt, 2)), Color = RED, Material = SMOOTH })
	)
	for i, sx in { -6, 6 } do
		disc(
			zone,
			"Stool",
			(base * CFrame.new(tx + sx, floorTop + 1, tz)).Position,
			2.6,
			2,
			{ Color = CANDY[i + 2], Material = SMOOTH }
		)
	end
	-- 침대: 카스텔라 이불, 마시멜로 베개
	local bx, bz = at(SweetsLayout.BED)
	b("Bed", Vector3.new(5.5, 2, 9), bx, floorTop + 1, bz, DARK_COOKIE)
	b("Blanket", Vector3.new(5.8, 0.8, 6), bx, floorTop + 2.2, bz - 1.4, FLOSS[1])
	b("Pillow", Vector3.new(4, 1, 2), bx, floorTop + 2.4, bz + 3, CREAM)
	-- 선반과 사탕 항아리
	local sx0, sz0 = at(SweetsLayout.SHELF)
	for k = 1, 2 do
		b("Shelf", Vector3.new(9, 0.5, 2), sx0, floorTop + 2.6 + k * 2.4, sz0, DARK_COOKIE)
		for j = 1, 4 do
			local jar = (base * CFrame.new(sx0 - 4.6 + j * 1.85, floorTop + 3.6 + k * 2.4, sz0)).Position
			disc(zone, "Jar", jar, 1.2, 1.5, { Color = pick(CANDY, j + k * 2), Material = SMOOTH, CanCollide = false })
			disc(zone, "JarLid", up(jar, 0.85), 1.3, 0.25, { Color = CREAM, Material = SMOOTH, CanCollide = false })
		end
	end
	-- 천장에 매단 사탕 등: 집 안은 어두워서 낮에도 켜 둔다
	local lampAt = (base * CFrame.new(0, h + 1, 0)).Position
	rod(zone, "LampCord", up(lampAt, 0.8), up(lampAt, gable - 1), 0.2, { Color = CHOCO, CanCollide = false })
	local lamp = ball(zone, "CandyLamp", {
		Size = Vector3.one * 2.4,
		CFrame = CFrame.new(lampAt),
		Color = Color3.fromRGB(255, 226, 150),
		Material = NEON,
		CanCollide = false,
	})
	local light = Instance.new("PointLight")
	light.Range = 34
	light.Brightness = 1
	light.Color = Color3.fromRGB(255, 226, 180)
	light.Shadows = false
	light.Parent = lamp
end

---------------------------------------------------------------------------
-- 왕케이크
---------------------------------------------------------------------------
local function buildCake(geometry: Instance)
	local zone = folder(geometry, "Cake")
	local c = ground(Z.Cake.X, Z.Cake.Z)
	local colors = { CANDY[1]:Lerp(CREAM, 0.35), Color3.fromRGB(140, 220, 190), Color3.fromRGB(196, 164, 250) }
	disc(zone, "Plate", up(c, 0.2), 41, 0.8, { Color = CREAM, Material = SMOOTH })
	local y = 0.5
	for i, tier in SweetsLayout.CAKE_TIERS do
		local r, height = tier[1], tier[2]
		disc(zone, "Tier" .. i, up(c, y + height / 2), r * 2, height, { Color = colors[i], Material = SMOOTH })
		disc(zone, "TierCream" .. i, up(c, y + height + 0.2), r * 2 + 0.8, 1, { Color = CREAM, Material = SMOOTH })
		local n = math.floor(r * 1.7)
		creamRing(zone, "CreamDrop", up(c, y + height - 0.4), r + 0.1, n, 2.4, CREAM)
		creamRing(zone, "CreamFoot", up(c, y + 0.7), r + 0.2, n, 1.8, pick(CANDY, i + 1))
		-- 케이크 옆면 사탕 단추
		for k = 1, n do
			local a = (k + 0.5) * 2 * math.pi / n
			ball(
				zone,
				"Button",
				trim({
					Size = Vector3.one * 1.1,
					CFrame = CFrame.new(up(c, y + height * 0.45) + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)),
					Color = pick(CANDY, k + i),
					Material = SMOOTH,
				})
			)
		end
		-- 단 위의 딸기
		if i < 3 then
			local edge = (r + SweetsLayout.CAKE_TIERS[i + 1][1]) / 2
			for k = 1, 8 do
				local a = k * math.pi / 4 + i * 0.4
				ellipsoid(
					zone,
					"Strawberry",
					trim({
						Size = Vector3.new(2, 2.6, 2),
						CFrame = CFrame.new(
							up(c, y + height + 1.8) + Vector3.new(math.cos(a) * edge, 0, math.sin(a) * edge)
						),
						Color = RED,
						Material = SMOOTH,
					})
				)
			end
		end
		y += height
	end
	for k = 1, 5 do
		local a = k * 2 * math.pi / 5
		local foot = up(c, y + 0.6) + Vector3.new(math.cos(a) * 4.6, 0, math.sin(a) * 4.6)
		disc(
			zone,
			"Candle" .. k,
			up(foot, 2.5),
			1.1,
			5,
			{ Color = pick(CANDY, k + 1), Material = SMOOTH, CanCollide = false }
		)
		local flame = ellipsoid(
			zone,
			"Flame" .. k,
			trim({
				Size = Vector3.new(1, 1.9, 1),
				CFrame = CFrame.new(up(foot, 6.1)),
				Color = Color3.fromRGB(255, 200, 70),
				Material = NEON,
			})
		)
		if k == 1 then
			nightLight(flame, 40, Color3.fromRGB(255, 210, 130))
		end
	end
	lollipopHead(zone, up(c, y + 5), 6, math.rad(90), CANDY[1])
	rod(zone, "TopperStick", up(c, y), up(c, y + 4), 0.6, { Color = CREAM, CanCollide = false })
end

---------------------------------------------------------------------------
-- 초콜릿 폭포와 웨하스 다리
---------------------------------------------------------------------------
local function buildFalls(geometry: Instance)
	local zone = folder(geometry, "Falls")
	local f = SweetsLayout.FALLS
	local c = O + Vector3.new(f.X, 0, f.Z)
	-- 초콜릿 덩어리 절벽: 판 초콜릿을 쌓은 모양
	for i, piece in
		{
			{ -12, 7, -1, 13, 18 },
			{ 12, 6, -1, 13, 16 },
			{ 0, 8, -2.5, 14, 20 },
			{ -15.5, 3, 3, 6, 9 },
			{ 15.5, 2.5, 3, 6, 8 },
		}
	do
		block(zone, "Cliff" .. i, {
			Size = Vector3.new(piece[4], piece[5], 9),
			CFrame = CFrame.new(c + Vector3.new(piece[1], piece[2] - 1, piece[3])),
			Color = if i % 2 == 0 then MILK_CHOCO else CHOCO,
			Material = SMOOTH,
		})
		-- 초콜릿 칸 무늬
		for row = 0, 1 do
			block(zone, "Square", {
				Size = Vector3.new(piece[4] * 0.8, piece[5] * 0.34, 0.6),
				CFrame = CFrame.new(
					c + Vector3.new(piece[1], piece[2] - 1 + (row - 0.5) * piece[5] * 0.44, piece[3] + 4.6)
				),
				Color = if i % 2 == 0 then CHOCO else MILK_CHOCO,
				Material = SMOOTH,
				CanCollide = false,
			})
		end
	end
	-- 흘러내리는 초콜릿: 물결이 진 판 + 밝은 줄기
	local flow = Color3.fromRGB(112, 62, 34)
	for k = -3, 3 do
		rod(zone, "Flow", c + Vector3.new(k * 1.5, 17.4, 2.6), c + Vector3.new(k * 1.7, -2, 4.2 + (k % 2) * 0.5), 2.6, {
			Color = if k % 2 == 0 then flow else Color3.fromRGB(150, 90, 52),
			CanCollide = false,
		})
	end
	rod(
		zone,
		"FlowLip",
		c + Vector3.new(-5.4, 17.4, 1.6),
		c + Vector3.new(5.4, 17.4, 1.6),
		3,
		{ Color = flow, CanCollide = false }
	)
	for k = 1, 9 do
		ball(
			zone,
			"Foam",
			trim({
				Size = Vector3.one * (1.8 + (k % 3) * 0.6),
				CFrame = CFrame.new(c + Vector3.new(-6.4 + k * 1.3, -0.7, 5.6 + (k % 2) * 1.1)),
				Color = Color3.fromRGB(206, 160, 116),
				Material = SMOOTH,
			})
		)
	end
	-- 절벽 위 생크림과 체리, 과자 막대
	for k = 1, 8 do
		ball(
			zone,
			"Whip",
			trim({
				Size = Vector3.one * (5 + (k % 3)),
				CFrame = CFrame.new(c + Vector3.new(-17 + k * 3.8, 14.5 + (k * 5 % 4), -3.5)),
				Color = CREAM,
				Material = SMOOTH,
			})
		)
	end
	for i, x in { -11, 11 } do
		ball(
			zone,
			"Cherry" .. i,
			trim({
				Size = Vector3.one * 4,
				CFrame = CFrame.new(c + Vector3.new(x, 20, -2)),
				Color = RED,
				Material = SMOOTH,
			})
		)
	end
	local bridges = folder(geometry, "Bridges")
	for i, bridge in SweetsLayout.BRIDGES do
		H.buildBridge(bridges, O, bridge, SweetsLayout.groundHeight)
		-- 나무다리 모양에 과자 색을 입힌다: 웨하스 바닥, 지팡이 사탕 난간
		local n = 0
		for _, p in bridges[bridge.id]:GetDescendants() do
			if p:IsA("BasePart") then
				p.Material = SMOOTH
				if p.Name == "Rail" then
					p.Color = RED
				elseif p.Name == "RailPost" then
					n += 1
					p.Color = pick(CANDY, n + i)
				elseif p.Name == "Pile" then
					p.Color = CREAM
				else
					p.Color = WAFER
				end
			end
		end
		-- 웨하스 줄무늬
		local cf = CFrame.new(O + bridge.center + Vector3.new(0, bridge.deckTop, 0)) * CFrame.Angles(0, bridge.yaw, 0)
		local deck = bridge.length - 12
		for k = 0, 7 do
			block(
				bridges,
				"WaferLine",
				trim({
					Size = Vector3.new(bridge.width - 1, 0.08, 0.5),
					CFrame = cf * CFrame.new(0, 0, -deck / 2 + (k + 0.5) * deck / 8),
					Color = DARK_COOKIE,
					Material = SMOOTH,
				})
			)
		end
	end
end

---------------------------------------------------------------------------
-- 아이스크림 언덕
---------------------------------------------------------------------------
local SCOOPS = {
	{ Color3.fromRGB(255, 150, 186), Color3.fromRGB(255, 244, 214), CHOCO },
	{ Color3.fromRGB(150, 226, 190), Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 150, 186) },
	{ Color3.fromRGB(140, 206, 255), Color3.fromRGB(206, 170, 250), Color3.fromRGB(255, 244, 214) },
}

local function buildIceCream(geometry: Instance)
	local zone = folder(geometry, "IceCream")
	for i, p in SweetsLayout.CONES do
		local g = ground(p.X, p.Z)
		local steps, h = 9, 13
		for k = 1, steps do
			local f = k / steps
			disc(zone, "Cone", up(g, h * (f - 0.5 / steps) - 0.3), 2 + 8 * f, h / steps + 0.05, {
				Color = if k % 2 == 0 then Color3.fromRGB(222, 160, 88) else Color3.fromRGB(240, 186, 112),
				Material = SMOOTH,
			})
		end
		disc(zone, "ConeRim", up(g, h), 11, 1.2, { Color = COOKIE, Material = SMOOTH })
		for k, color in SCOOPS[i] do
			local d = 11.4 - k * 1.7
			local y = h + 3 + (k - 1) * 5.4
			ball(
				zone,
				"Scoop",
				trim({ Size = Vector3.one * d, CFrame = CFrame.new(up(g, y)), Color = color, Material = SMOOTH })
			)
			creamRing(zone, "Drip", up(g, y - d * 0.24), d * 0.43, 8, 2, color)
		end
		ball(
			zone,
			"Cherry",
			trim({ Size = Vector3.one * 2.4, CFrame = CFrame.new(up(g, h + 18.4)), Color = RED, Material = SMOOTH })
		)
		rod(
			zone,
			"WaferStick",
			up(g, h + 9) + Vector3.new(2, 0, 0),
			up(g, h + 19) + Vector3.new(5.5, 0, 0),
			1.2,
			{ Color = DARK_COOKIE, CanCollide = false }
		)
	end
	for i, p in SweetsLayout.POPSICLES do
		local g = CFrame.new(ground(p.X, p.Z)) * CFrame.Angles(0, i * 0.8, math.rad(6 - i * 4))
		block(
			zone,
			"Stick",
			{ Size = Vector3.new(1.4, 5, 0.7), CFrame = g * CFrame.new(0, 2, 0), Color = WAFER, Material = SMOOTH }
		)
		for k = 0, 2 do
			block(zone, "Pop", {
				Size = Vector3.new(5, 3.2, 2),
				CFrame = g * CFrame.new(0, 5.6 + k * 3.2, 0),
				Color = pick(CANDY, i + k * 2),
				Material = SMOOTH,
			})
		end
		make("Part", zone, "PopTop", {
			Size = Vector3.new(2, 5, 5),
			CFrame = g * CFrame.new(0, 13.6, 0) * CFrame.Angles(0, math.rad(90), 0),
			Color = pick(CANDY, i + 4),
			Material = SMOOTH,
			CanCollide = false,
		}, Enum.PartType.Cylinder)
	end
end

---------------------------------------------------------------------------
-- 솜사탕 수레
---------------------------------------------------------------------------
local function buildCottonCart(geometry: Instance)
	local zone = folder(geometry, "CottonCart")
	local g = ground(SweetsLayout.COTTON_CART.X, SweetsLayout.COTTON_CART.Z)
	block(
		zone,
		"Cart",
		{ Size = Vector3.new(7, 3, 4), CFrame = CFrame.new(up(g, 2.2)), Color = CANDY[1], Material = SMOOTH }
	)
	block(
		zone,
		"CartTop",
		{ Size = Vector3.new(7.6, 0.5, 4.6), CFrame = CFrame.new(up(g, 3.9)), Color = CREAM, Material = SMOOTH }
	)
	for _, x in { -2.4, 2.4 } do
		for _, z in { -2.1, 2.1 } do
			make("Part", zone, "Wheel", {
				Size = Vector3.new(0.4, 2, 2),
				CFrame = CFrame.new(g + Vector3.new(x, 1, z)) * CFrame.Angles(0, math.rad(90), 0),
				Color = CHOCO,
				Material = SMOOTH,
			}, Enum.PartType.Cylinder)
		end
		rod(zone, "CartPole", g + Vector3.new(x * 1.35, 4, 0), g + Vector3.new(x * 1.35, 10, 0), 0.4, { Color = CREAM })
	end
	disc(zone, "Bowl", up(g, 4.7), 3.6, 1.2, { Color = Color3.fromRGB(200, 210, 225), Material = SMOOTH })
	for k = 1, 5 do
		ball(
			zone,
			"Floss",
			trim({
				Size = Vector3.one * 2,
				CFrame = CFrame.new(g + Vector3.new(math.cos(k * 1.26), 5.6 + (k % 2) * 0.6, math.sin(k * 1.26))),
				Color = pick(FLOSS, k),
				Material = SMOOTH,
			})
		)
	end
	for k = 1, 6 do
		block(zone, "Awning", {
			Size = Vector3.new(1.5, 0.4, 6),
			CFrame = CFrame.new(g + Vector3.new(-5.25 + k * 1.5, 10.2, 0)) * CFrame.Angles(math.rad(6), 0, 0),
			Color = if k % 2 == 0 then CREAM else CANDY[3],
			Material = SMOOTH,
		})
	end
end

---------------------------------------------------------------------------
-- 도넛 마당
---------------------------------------------------------------------------
local function buildDonuts(geometry: Instance)
	local zone = folder(geometry, "Donuts")
	for i, p in SweetsLayout.DONUT_ARCHES do
		-- 세워서 아래쪽을 땅에 묻은 도넛: 가운데 구멍으로 걸어서 지나간다
		donut(
			zone,
			"DonutArch" .. i,
			CFrame.new(up(ground(p.X, p.Z), 5.2)) * CFrame.Angles(math.rad(90), 0, 0),
			8,
			2.7,
			if i == 1 then CANDY[1] else CHOCO,
			true
		)
	end
	for i, p in SweetsLayout.DONUT_FLATS do
		donut(
			zone,
			"BigDonut" .. i,
			CFrame.new(up(ground(p.X, p.Z), 1.5)),
			3.9,
			1.9,
			pick({ CANDY[3], CANDY[5], CANDY[2] }, i),
			true
		)
	end
	for i, p in SweetsLayout.MACARONS do
		local g = ground(p.X, p.Z)
		for k = 0, 3 do
			local c = up(g, k * 3.4) + Vector3.new((k * 3 % 4 - 1.5) * 0.35, 0, (k * 5 % 3 - 1) * 0.4)
			local color = pick(CANDY, i + k * 2):Lerp(CREAM, 0.25)
			disc(zone, "Shell", up(c, 0.7), 8.2, 1.4, { Color = color, Material = SMOOTH })
			disc(zone, "Filling", up(c, 1.7), 7.4, 0.7, { Color = CREAM, Material = SMOOTH })
			disc(zone, "Shell", up(c, 2.7), 8.2, 1.4, { Color = color, Material = SMOOTH })
		end
	end
end

---------------------------------------------------------------------------
-- 젤리 곰 마당
---------------------------------------------------------------------------
local function buildGummies(geometry: Instance)
	local zone = folder(geometry, "Gummies")
	for i, p in SweetsLayout.BEARS do
		local s = if i == 1 then 1.5 else 1
		local g = ground(p.X, p.Z)
		-- 마당 가운데 길 쪽을 바라본다
		local look = ground(120, 136)
		local cf = CFrame.lookAt(g, Vector3.new(look.X, g.Y, look.Z))
		local color = pick({ CANDY[1], CANDY[4], CANDY[2], CANDY[3], CANDY[5] }, i)
		local m = DetailKit.model(zone, "GummyBear" .. i)
		local function blob(name: string, size: Vector3, at: Vector3, solid: boolean?)
			ellipsoid(m, name, {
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
	end
	for i, p in SweetsLayout.JELLY_CUBES do
		local g = ground(p.X, p.Z)
		for k = 0, 2 do
			block(zone, "Jelly", {
				Size = Vector3.one * (5.6 - k * 1.3),
				CFrame = CFrame.new(up(g, 2.6 + k * 4.4 - (if k == 2 then 0.6 else 0)))
					* CFrame.Angles(0, k * 0.6 + i, 0),
				Color = pick(CANDY, i + k),
				Material = SMOOTH,
				Transparency = 0.15,
			})
		end
	end
end

---------------------------------------------------------------------------
-- 가로등과 사탕 나무
---------------------------------------------------------------------------
local function buildLamps(geometry: Instance)
	local lamps = folder(geometry, "Lamps")
	for i, spot in SweetsLayout.lampSpots() do
		local p = ground(spot.X, spot.Z)
		local m = DetailKit.model(lamps, "Lamp" .. i)
		for k = 0, 4 do
			disc(
				m,
				"Pole",
				up(p, 0.9 + k * 1.8),
				0.7,
				1.8,
				{ Color = if k % 2 == 0 then CREAM else pick(CANDY, i), Material = SMOOTH }
			)
		end
		local globe = ball(m, "Globe", {
			Size = Vector3.one * 2.2,
			CFrame = CFrame.new(up(p, 10)),
			Color = pick(CANDY, i):Lerp(CREAM, 0.45),
			Material = NEON,
			CanCollide = false,
		})
		nightLight(globe, 28, pick(CANDY, i):Lerp(Color3.fromRGB(255, 226, 180), 0.6))
		-- 사탕 포장지 양 끝
		for _, side in { -1, 1 } do
			make(
				"WedgePart",
				m,
				"Wrapper",
				trim({
					Size = Vector3.new(0.3, 1.8, 1.5),
					CFrame = CFrame.new(up(p, 10) + Vector3.new(side * 1.7, 0, 0))
						* CFrame.Angles(0, math.rad(90 * side), 0),
					Color = CREAM,
					Material = SMOOTH,
				})
			)
		end
	end
end

local TREES = {}

function TREES.Lollipop(m: Instance, p: Vector3, s: number, i: number, simple: boolean)
	local h = 11 * s
	rod(m, "Stick", up(p, -0.5), up(p, h), 1 * s, { Color = CREAM })
	lollipopHead(m, up(p, h + 2.6 * s), 8.5 * s, i * 0.9, pick(CANDY, i), simple)
end

function TREES.Cotton(m: Instance, p: Vector3, s: number, i: number, simple: boolean)
	local color = pick(FLOSS, i)
	rod(m, "Stick", up(p, -0.5), up(p, 8 * s), 1.3 * s, { Color = CREAM })
	local puffs = {
		{ Vector3.new(0, 10.5, 0), 8.5 },
		{ Vector3.new(2.8, 8.6, 1), 5.6 },
		{ Vector3.new(-2.4, 9, -1.8), 6 },
		{ Vector3.new(-0.8, 8.2, 2.8), 5.4 },
		{ Vector3.new(0.7, 13.8, -0.4), 5.4 },
	}
	for k = 1, if simple then 2 else #puffs do
		ball(m, "Leaves" .. k, {
			Size = Vector3.one * puffs[k][2] * s,
			CFrame = CFrame.new(p + puffs[k][1] * s),
			Color = if k % 2 == 0 then color:Lerp(CREAM, 0.3) else color,
			Material = SMOOTH,
			CanCollide = false,
		})
	end
end

-- 설탕 묻은 젤리 봉우리
function TREES.Gumdrop(m: Instance, p: Vector3, s: number, i: number, _simple: boolean)
	local color = pick(CANDY, i)
	disc(m, "Base", up(p, 2 * s), 7 * s, 4.6 * s, { Color = color, Material = SMOOTH })
	ball(m, "Top", {
		Size = Vector3.one * 7 * s,
		CFrame = CFrame.new(up(p, 4.2 * s)),
		Color = color:Lerp(CREAM, 0.12),
		Material = SMOOTH,
	})
end

local function buildTrees(geometry: Instance)
	local trees = folder(geometry, "Trees")
	for i, t in SweetsLayout.sceneryTrees() do
		local m = DetailKit.model(trees, t.kind .. i)
		TREES[t.kind](m, ground(t.position.X, t.position.Z), t.scale, i, not t.inside)
	end
end

---------------------------------------------------------------------------
-- 땅 꾸밈: 스프링클과 포장 사탕 (쪽지 자리·길은 피한다)
---------------------------------------------------------------------------
local function buildDetails(geometry: Instance)
	local details = folder(geometry, "Details")
	local avoid = DetailKit.avoidFor(SweetsLayout)
	local function open(r: number)
		return function(x: number, z: number): boolean
			return SweetsLayout.isDry(x, z)
				and SweetsLayout.chocolateDistance(x, z) > 4
				and SweetsLayout.pathDistance(x, z) > 1
				and not SweetsLayout.inStructure(x, z, r)
				and avoid:free(O + Vector3.new(x, 0, z), r + 1)
		end
	end
	local sprinkles = folder(details, "Sprinkles")
	DetailKit.scatter(SweetsLayout, 4101, 420, open(1), function(i, g, rng)
		make(
			"Part",
			sprinkles,
			"Sprinkle",
			trim({
				Size = Vector3.new(1.5, 0.4, 0.4),
				CFrame = CFrame.new(up(g, 0.15)) * CFrame.Angles(0, rng.range(0, 6.28), 0),
				Color = pick(CANDY, i),
				Material = SMOOTH,
			}),
			Enum.PartType.Cylinder
		)
	end)
	local candies = folder(details, "Candies")
	DetailKit.scatter(SweetsLayout, 4102, 70, open(2), function(i, g, rng)
		local m = DetailKit.model(candies, "WrappedCandy")
		local cf = CFrame.new(up(g, 0.7)) * CFrame.Angles(0, rng.range(0, 6.28), 0)
		local color = pick(CANDY, i)
		ball(m, "Candy", trim({ Size = Vector3.one * 1.7, CFrame = cf, Color = color, Material = SMOOTH }))
		for _, side in { -1, 1 } do
			make(
				"WedgePart",
				m,
				"Wrapper",
				trim({
					Size = Vector3.new(0.25, 1.3, 1.1),
					CFrame = cf * CFrame.new(side * 1.2, 0, 0) * CFrame.Angles(0, math.rad(90 * side), 0),
					Color = color:Lerp(CREAM, 0.6),
					Material = SMOOTH,
				})
			)
		end
	end)
end

function SweetsBuilder.build(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild(SweetsLayout.ID)
	if existing and H.isOutdated(existing, SweetsLayout.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Folder
	end
	local land = Instance.new("Folder")
	land.Name = SweetsLayout.ID
	land:SetAttribute(H.BUILT_ATTRIBUTE, true)
	land:SetAttribute("MapVersion", SweetsLayout.VERSION)

	TerrainBuilder.clear(SweetsLayout)
	TerrainBuilder.build(SweetsLayout)

	local geometry = folder(land, "Geometry")
	buildGate(geometry)
	buildHouse(geometry)
	buildCake(geometry)
	buildFalls(geometry)
	buildIceCream(geometry)
	buildCottonCart(geometry)
	buildDonuts(geometry)
	buildGummies(geometry)
	buildLamps(geometry)
	buildTrees(geometry)
	buildDetails(geometry)

	H.buildBoundary(
		folder(land, "Boundary"),
		O,
		SweetsLayout.HALF_SIZE,
		Color3.fromRGB(255, 150, 180),
		SMOOTH,
		{ groundHeight = SweetsLayout.groundHeight, isWater = SweetsLayout.isWater }
	)
	H.buildStartLine(land, O, SweetsLayout.START_LINE_Z, {
		postColor = RED,
		postMaterial = SMOOTH,
		bannerColor = Color3.fromRGB(255, 214, 226),
	})
	folder(land, "ActiveLayout")

	land.Parent = maps
	return land
end

return SweetsBuilder
