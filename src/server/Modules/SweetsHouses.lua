-- SweetsHouses: 과자 나라의 2층 과자집 6채 (기획서 v1.23, 4.3절)
--
-- 집마다 뼈대(벽·창문·계단·2층 바닥·미끄럼틀)는 같은 함수로 만들고, 색·지붕·가구는 테마마다 다르다.
--   Ginger 생강 과자집(헨젤과 그레텔), Choco 초콜릿집, CakeShop 케이크집, IceParlor 아이스크림집, Candy 사탕집, Jelly 젤리집
-- 휴대폰 카메라를 위해: 층 높이 15, 방 안에 칸막이 없음, 창문·난간만 반투명(카메라가 통과해서 본다), 벽은 모두 불투명.
-- 자리와 크기는 SweetsLayout.HOUSES에 있다. 뒤져 볼 가구는 여기가 아니라 LayoutBuilder가 배치마다 놓는다.

local CollectionService = game:GetService("CollectionService")

local DetailKit = require(script.Parent.DetailKit)
local Kit = require(script.Parent.SweetsKit)
local MapBuilder = require(script.Parent.MapBuilder)
local SweetsLayout = require(script.Parent.SweetsLayout)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign
local trim = DetailKit.trim

local SweetsHouses = {}

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local CREAM, RED, COOKIE, DARK_COOKIE = Kit.CREAM, Kit.RED, Kit.COOKIE, Kit.DARK_COOKIE
local CHOCO, MILK_CHOCO, WAFER, CANDY = Kit.CHOCO, Kit.MILK_CHOCO, Kit.WAFER, Kit.CANDY
local pick, ground, rod, ellipsoid = Kit.pick, Kit.ground, Kit.rod, Kit.ellipsoid

local F1, F2 = SweetsLayout.FLOORS[1], SweetsLayout.FLOORS[2]
local TOP = SweetsLayout.WALL_TOP
local WALL = SweetsLayout.HOUSE_WALL
local STAIR, SLIDE, LOFT = SweetsLayout.STAIR, SweetsLayout.SLIDE, SweetsLayout.LOFT
local SLAB = 1.2 -- 2층 바닥 두께
local GLASS = Color3.fromRGB(255, 236, 170)

-- 집 하나를 만드는 동안 쓰는 도구. 좌표는 앞문이 +Z인 집 기준이고, 뒤집힌 집은 x 부호가 알아서 바뀐다
local function makeTools(zone: Instance, house)
	local g = ground(house.center.X, house.center.Z)
	local base = CFrame.new(g) * CFrame.Angles(0, SweetsLayout.houseYaw(house), 0)
	local fx = if house.flip then -1 else 1
	local T = {
		zone = zone,
		base = base,
		yaw = SweetsLayout.houseYaw(house),
		w = house.size.X,
		d = house.size.Z,
		hx = house.size.X / 2,
		hz = house.size.Z / 2,
		ix = house.size.X / 2 - WALL,
		iz = house.size.Z / 2 - WALL,
	}
	function T.cf(x: number, y: number, z: number): CFrame
		return base * CFrame.new(fx * x, y, z)
	end
	function T.at(x: number, y: number, z: number): Vector3
		return T.cf(x, y, z).Position
	end
	function T.box(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, props): BasePart
		local p = props or {}
		p.Size = size
		p.CFrame = T.cf(x, y, z)
		p.Color = color
		p.Material = p.Material or SMOOTH
		return block(zone, name, p)
	end
	-- 부딪히지 않는 장식 상자
	function T.deco(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material): BasePart
		return T.box(name, size, x, y, z, color, trim({ Material = material }))
	end
	function T.ball(name: string, diameter: number, x: number, y: number, z: number, color: Color3, props): BasePart
		local p = props or trim({})
		p.Size = Vector3.one * diameter
		p.CFrame = T.cf(x, y, z)
		p.Color = color
		p.Material = p.Material or SMOOTH
		return ball(zone, name, p)
	end
	function T.disc(name: string, x: number, y: number, z: number, diameter: number, h: number, color: Color3, props)
		local p = props or {}
		p.Color = color
		p.Material = p.Material or SMOOTH
		return disc(zone, name, T.at(x, y, z), diameter, h, p)
	end
	function T.rod(name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, solid: boolean?)
		return rod(zone, name, T.at(a.X, a.Y, a.Z), T.at(b.X, b.Y, b.Z), diameter, {
			Color = color,
			CanCollide = solid == true,
		})
	end
	-- 밤에만 켜진다 (태그 NightLight). 그림자가 없는 빛은 벽과 바닥을 뚫고 겹쳐서, 낮에도 켜면 방이 하얗게 뜬다
	function T.light(part: BasePart, range: number, color: Color3)
		local light = Instance.new("PointLight")
		light.Range = range
		light.Brightness = 0.5
		light.Enabled = false
		CollectionService:AddTag(light, "NightLight")
		light.Color = color
		light.Shadows = false
		light.Parent = part
	end
	return T
end

---------------------------------------------------------------------------
-- 뼈대
---------------------------------------------------------------------------

-- 벽 한 면의 한 층. holes: { { 가운데, 폭, 아래, 위, 유리 여부 } } (왼쪽부터, 겹치지 않게)
-- along = 벽을 따라가는 좌표 → 집 좌표 (x, z)
local function wall(T, style, frontal: boolean, offset: number, length: number, y0: number, y1: number, holes)
	local function piece(
		name: string,
		from: number,
		to: number,
		bottom: number,
		top: number,
		color,
		props,
		thick: number?
	)
		if to - from < 0.05 or top - bottom < 0.05 then
			return
		end
		local t = thick or WALL
		local size = Vector3.new(to - from, top - bottom, t)
		local mid = (from + to) / 2
		if frontal then
			T.box(name, size, mid, (bottom + top) / 2, offset, color, props)
		else
			T.box(name, Vector3.new(t, size.Y, size.X), offset, (bottom + top) / 2, mid, color, props)
		end
	end
	local function solid(from, to, bottom, top)
		piece("Wall", from, to, bottom, top, style.wall, nil)
	end
	local cursor = -length / 2
	for _, hole in holes do
		local left, right = hole[1] - hole[2] / 2, hole[1] + hole[2] / 2
		solid(cursor, left, y0, y1)
		solid(left, right, y0, hole[3])
		solid(left, right, hole[4], y1)
		if hole[5] then
			piece("Glass", left, right, hole[3], hole[4], GLASS, { Transparency = 0.6, CastShadow = false }, 0.4)
			local middle = (left + right) / 2
			piece("WindowBar", middle - 0.25, middle + 0.25, hole[3] - 0.1, hole[4] + 0.1, style.trim, trim({}), 0.7)
			piece("Sill", left - 0.4, right + 0.4, hole[3] - 0.6, hole[3] + 0.12, style.cream, trim({}), WALL + 1)
			piece("Lintel", left - 0.4, right + 0.4, hole[4] - 0.12, hole[4] + 0.5, style.accent, trim({}), WALL + 0.7)
		end
		cursor = right
	end
	solid(cursor, length / 2, y0, y1)
end

local function buildShell(T, house, style)
	local floors, door = SweetsLayout.FLOORS, SweetsLayout.HOUSE_DOOR
	-- 1층 바닥과 깔개
	T.box("Floor", Vector3.new(T.w - 1, 1.4, T.d - 1), 0, F1 - 0.7, 0, style.floor)
	T.disc("Rug", 0, F1, 9, 9, 0.24, style.accent, trim({}))

	-- 2층 바닥: 계단 구멍(과 가운데 구멍)을 빼고 깐다
	local holes = { { T.ix - STAIR.width, T.ix, STAIR.top, STAIR.bottom } }
	local xs, zs = { -T.ix, T.ix - STAIR.width, T.ix }, { -T.iz, STAIR.top, STAIR.bottom, T.iz }
	if house.loft then
		table.insert(holes, { LOFT.minX, LOFT.maxX, LOFT.minZ, LOFT.maxZ })
		for _, x in { LOFT.minX, LOFT.maxX } do
			table.insert(xs, x)
		end
		for _, z in { LOFT.minZ, LOFT.maxZ } do
			table.insert(zs, z)
		end
	end
	table.sort(xs)
	table.sort(zs)
	for i = 1, #xs - 1 do
		local cx = (xs[i] + xs[i + 1]) / 2
		local from: number? = nil
		for k = 1, #zs do
			local open = k == #zs
			if not open then
				local cz = (zs[k] + zs[k + 1]) / 2
				for _, h in holes do
					open = open or (cx > h[1] and cx < h[2] and cz > h[3] and cz < h[4])
				end
			end
			if open and from then
				T.box(
					"Floor2",
					Vector3.new(xs[i + 1] - xs[i], SLAB, zs[k] - from),
					cx,
					F2 - SLAB / 2,
					(zs[k] + from) / 2,
					style.floor2
				)
				from = nil
			elseif not open and not from then
				from = zs[k]
			end
		end
	end
	T.box("Ceiling", Vector3.new(T.w, SLAB, T.d), 0, TOP + SLAB / 2, 0, style.wall:Lerp(CHOCO, 0.3))

	-- 벽
	local top1, top2 = F2, TOP
	local slideX = -T.ix + SLIDE.inset
	wall(T, style, true, T.hz - WALL / 2, T.w, 0, top1, {
		{ -T.hx * 0.6, 8, 4, 11, true },
		{ 0, door, 0, 10 },
		{ T.hx * 0.6, 8, 4, 11, true },
	})
	wall(T, style, true, T.hz - WALL / 2, T.w, top1, top2, {
		{ -T.hx * 0.6, 8, F2 + 3.5, F2 + 10, true },
		{ 0, 9, F2 + 3.5, F2 + 10, true },
		{ T.hx * 0.6, 8, F2 + 3.5, F2 + 10, true },
	})
	wall(T, style, true, -T.hz + WALL / 2, T.w, 0, top1, {
		{ -8, 8, 4.5, 11, true },
		{ 5, 8, 4.5, 11, true },
	})
	wall(T, style, true, -T.hz + WALL / 2, T.w, top1, top2, {
		{ slideX, SLIDE.width, F2, F2 + 9 },
		{ 3, 9, F2 + 4, F2 + 10, true },
	})
	for _, side in { -1, 1 } do
		wall(T, style, false, side * (T.hx - WALL / 2), T.iz * 2, 0, top1, {
			{ -7.5, 7, 4.5, 11, true },
			{ 6.5, 7, 4.5, 11, true },
		})
		wall(T, style, false, side * (T.hx - WALL / 2), T.iz * 2, top1, top2, {
			{ -7.5, 7, F2 + 4, F2 + 10, true },
			{ 6.5, 7, F2 + 4, F2 + 10, true },
		})
	end

	-- 계단: 걷기 편하게 비스듬한 판 하나에 디딤 줄을 그린다
	local sx = T.ix - STAIR.width / 2
	local a, b = T.at(sx, F1, STAIR.bottom), T.at(sx, F2, STAIR.top)
	local run = CFrame.lookAt((a + b) / 2, b)
	local length = (b - a).Magnitude
	block(T.zone, "Stairs", {
		Size = Vector3.new(STAIR.width - 0.3, 1, length),
		CFrame = run * CFrame.new(0, -0.5, 0),
		Color = style.trim,
		Material = SMOOTH,
	})
	for k = 1, 13 do
		block(
			T.zone,
			"Tread",
			trim({
				Size = Vector3.new(STAIR.width, 0.16, 1),
				CFrame = run * CFrame.new(0, 0.04, length / 2 - k * length / 14),
				Color = if k % 2 == 0 then style.cream else style.accent,
				Material = SMOOTH,
			})
		)
	end

	-- 난간: 설탕 유리 + 지팡이 사탕 손잡이
	local function rail(x0: number, z0: number, x1: number, z1: number)
		local size = Vector3.new(math.max(0.3, math.abs(x1 - x0)), 3, math.max(0.3, math.abs(z1 - z0)))
		T.box(
			"RailGlass",
			size,
			(x0 + x1) / 2,
			F2 + 1.5,
			(z0 + z1) / 2,
			style.accent,
			{ Transparency = 0.55, CastShadow = false }
		)
		T.rod("RailTop", Vector3.new(x0, F2 + 3.1, z0), Vector3.new(x1, F2 + 3.1, z1), 0.6, style.cream)
	end
	local rx = T.ix - STAIR.width - 0.2
	rail(rx, STAIR.top, rx, STAIR.bottom + 0.3)
	rail(rx, STAIR.bottom + 0.3, T.ix, STAIR.bottom + 0.3)
	if house.loft then
		rail(LOFT.minX, LOFT.minZ, LOFT.maxX, LOFT.minZ)
		rail(LOFT.minX, LOFT.maxZ, LOFT.maxX, LOFT.maxZ)
		rail(LOFT.minX, LOFT.minZ, LOFT.minX, LOFT.maxZ)
		rail(LOFT.maxX, LOFT.minZ, LOFT.maxX, LOFT.maxZ)
	end

	-- 2층 뒷문 미끄럼틀 (SlideController가 앉혀서 미끄러뜨린다). 봇은 타지 않고 계단으로 다닌다
	local top, bottom = T.at(slideX, F2, -T.hz), T.at(slideX, 0.7, -T.hz - SLIDE.length)
	local look = CFrame.lookAt((top + bottom) / 2, bottom)
	local slideLength = (bottom - top).Magnitude
	local bed = block(T.zone, "SlideBed", {
		Size = Vector3.new(SLIDE.width - 0.6, 0.6, slideLength),
		CFrame = look * CFrame.new(0, -0.3, 0),
		Color = style.accent,
		Material = SMOOTH,
		CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0.3, 100, 1),
	})
	CollectionService:AddTag(bed, "SlideRamp")
	local oneWay = Instance.new("PathfindingModifier")
	oneWay.Label = "Slide"
	oneWay.Parent = bed
	for _, side in { -1, 1 } do
		block(T.zone, "SlideSide", {
			Size = Vector3.new(0.6, 1.8, slideLength),
			CFrame = look * CFrame.new(side * (SLIDE.width / 2), 0.3, 0),
			Color = style.cream,
			Material = SMOOTH,
		})
	end
end

-- 바깥 꾸밈: 모서리 기둥, 층 사이 크림 띠, 문 둘레 사탕, 간판
local function buildTrim(T, house, style)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			for k = 0, 6 do
				local step = (TOP + 0.2) / 7 -- 벽 윗면과 높이가 겹치지 않게
				local y = k * step
				T.disc(
					"Corner",
					sx * T.hx,
					y + step / 2,
					sz * T.hz,
					2.6,
					step,
					if k % 2 == 0 then style.accent else style.cream
				)
			end
		end
		T.deco("Band", Vector3.new(0.7, 1.4, T.d - 0.6), sx * (T.hx + 0.2), F2 - 0.6, 0, style.cream)
	end
	T.deco("Band", Vector3.new(T.w - 0.6, 1.4, 0.7), 0, F2 - 0.6, T.hz + 0.2, style.cream)
	T.deco("Band", Vector3.new(T.w - 0.6, 1.4, 0.7), 0, F2 - 0.6, -T.hz - 0.2, style.cream)
	-- 띠에서 흘러내리는 크림 (앞면)
	for k = 0, 12 do
		local x = -T.hx + 2 + k * (T.w - 4) / 12
		if math.abs(x) > 7 then
			ellipsoid(
				T.zone,
				"Icicle",
				trim({
					Size = Vector3.new(1.7, 2 + (k * 5 % 4) * 0.6, 0.9),
					CFrame = T.cf(x, F2 - 1.8, T.hz + 0.25),
					Color = style.cream,
					Material = SMOOTH,
				})
			)
		end
	end
	-- 문 둘레
	for _, side in { -1, 1 } do
		for k = 0, 5 do
			T.ball("DoorCandy", 1.5, side * 4.6, F1 + 0.8 + k * 1.75, T.hz + 0.3, pick(CANDY, k + 1))
		end
	end
	local board = T.box("Sign", Vector3.new(13, 3, 0.6), 0, 12, T.hz + 0.8, style.sign or WAFER, { CanCollide = false })
	sign(board, "Sign." .. house.id, style.name)
	T.deco("SignFrame", Vector3.new(13.8, 3.8, 0.4), 0, 12, T.hz + 0.6, style.trim)
	-- 층마다 매단 사탕 등
	for floor, y in { F2 - 3, TOP - 2.5 } do
		local lamp = T.ball("CandyLamp", 2, if floor == 1 and house.loft then 6.5 else 0, y, 0, GLASS, trim({}))
		T.light(lamp, 24, style.glow or Color3.fromRGB(255, 232, 196))
	end
end

---------------------------------------------------------------------------
-- 지붕
---------------------------------------------------------------------------
local ROOFS = {}
local EAVE = TOP + SLAB -- 지붕이 놓이는 높이

local function rim(T, name: string, y: number, out: number, step: number, size: number, colors: { Color3 })
	local nx, nz = math.floor((T.w + out * 2) / step), math.floor((T.d + out * 2) / step)
	local i = 0
	for k = 0, nx do
		for _, side in { -1, 1 } do
			i += 1
			T.ball(name, size, -T.hx - out + k * (T.w + out * 2) / nx, y, side * (T.hz + out), pick(colors, i))
		end
	end
	for k = 1, nz - 1 do
		for _, side in { -1, 1 } do
			i += 1
			T.ball(name, size, side * (T.hx + out), y, -T.hz - out + k * (T.d + out * 2) / nz, pick(colors, i))
		end
	end
end

local function strawberry(T, x: number, y: number, z: number, s: number)
	ellipsoid(
		T.zone,
		"Strawberry",
		trim({ Size = Vector3.new(3.4, 4.4, 3.4) * s, CFrame = T.cf(x, y + 1.7 * s, z), Color = RED, Material = SMOOTH })
	)
	T.disc("Leaf", x, y + 3.9 * s, z, 2 * s, 0.3, Color3.fromRGB(96, 190, 80), trim({}))
end

function ROOFS.Ginger(T)
	local gable = 15
	for _, face in { -1, 1 } do
		for _, side in { -1, 1 } do
			make("WedgePart", T.zone, "Gable", {
				Size = Vector3.new(WALL, gable, T.hx),
				CFrame = T.base
					* CFrame.new(side * T.w / 4, EAVE + gable / 2, face * (T.hz - WALL / 2))
					* CFrame.Angles(0, math.rad(-90 * side), 0),
				Color = COOKIE,
				Material = SMOOTH,
			})
		end
	end
	local slope = math.atan2(gable, T.hx)
	local run = math.sqrt(gable * gable + T.hx ^ 2) + 4
	local colors = { CANDY[1], CREAM, Color3.fromRGB(255, 168, 196), CREAM, CANDY[1], CREAM }
	for _, side in { -1, 1 } do
		-- 지붕 좌표: 꼭대기에서 처마로 내려가는 방향이 +X
		local roof = T.base
			* CFrame.new(0, EAVE + gable + 0.5, 0)
			* CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
			* CFrame.Angles(0, 0, -slope)
		for i = 1, 6 do
			local x = (i - 0.5) * run / 6
			block(T.zone, "Roof", {
				Size = Vector3.new(run / 6 + 0.6, 1, T.d + 5 - (i % 2) * 0.4),
				CFrame = roof * CFrame.new(x, 0.12 * i, 0) * CFrame.Angles(0, 0, math.rad(-3)),
				Color = colors[i],
				Material = SMOOTH,
			})
			if i % 2 == 0 then
				for k = 0, 6 do
					ball(
						T.zone,
						"RoofCandy",
						trim({
							Size = Vector3.one * 2.2,
							CFrame = roof * CFrame.new(x, 0.8 + 0.12 * i, (k - 3) * T.d / 6.5),
							Color = pick(CANDY, k + i),
							Material = SMOOTH,
						})
					)
				end
			end
		end
	end
	T.rod(
		"Ridge",
		Vector3.new(0, EAVE + gable + 1, -T.hz - 2.8),
		Vector3.new(0, EAVE + gable + 1, T.hz + 2.8),
		2.2,
		CREAM
	)
	for _, face in { -1, 1 } do
		for _, side in { -1, 1 } do
			for k = 0, 10 do
				local f = k / 10
				T.ball(
					"GableCream",
					2,
					side * (T.hx + 2.6) * f,
					EAVE + gable + 0.6 - (gable + 1.6) * f,
					face * (T.hz + 2.6),
					CREAM
				)
			end
		end
		-- 하트 과자
		local z = face * (T.hz + 0.2)
		for _, side in { -1, 1 } do
			make(
				"Part",
				T.zone,
				"Heart",
				trim({
					Size = Vector3.new(0.7, 4, 4),
					CFrame = T.cf(side * 1.41, EAVE + 7.4, z) * CFrame.Angles(0, math.rad(90), 0),
					Color = RED,
					Material = SMOOTH,
				}),
				Enum.PartType.Cylinder
			)
		end
		block(
			T.zone,
			"Heart",
			trim({
				Size = Vector3.new(4, 4, 0.7),
				CFrame = T.cf(0, EAVE + 6, z) * CFrame.Angles(0, 0, math.rad(45)),
				Color = RED,
				Material = SMOOTH,
			})
		)
	end
	-- 굴뚝과 마시멜로 연기
	T.box("Chimney", Vector3.new(4.5, 17, 4.5), 14, EAVE + 9, -10, MILK_CHOCO)
	T.box("ChimneyCream", Vector3.new(5.6, 1.6, 5.6), 14, EAVE + 17.6, -10, CREAM)
	for k = 1, 4 do
		T.ball(
			"Smoke",
			1.8 + k * 0.8,
			14 + k,
			EAVE + 18.4 + k * 2.6,
			-10 + (k % 2),
			if k % 2 == 0 then Kit.FLOSS[1] else CREAM
		)
	end
end

function ROOFS.Choco(T)
	-- 판 초콜릿 지붕 + 흘러내리는 화이트 초콜릿 + 딸기와 과자 막대
	T.box("Roof", Vector3.new(T.w + 5, 2.4, T.d + 5), 0, EAVE + 1.2, 0, CHOCO)
	for i = 0, 4 do
		for k = 0, 3 do
			local cx, cz = (i - 2) * (T.w + 4) / 5, (k - 1.5) * (T.d + 4) / 4
			T.box("RoofSquare", Vector3.new((T.w + 4) / 5 - 1, 1.6, (T.d + 4) / 4 - 1), cx, EAVE + 3, cz, MILK_CHOCO)
			T.deco("RoofSquareTop", Vector3.new((T.w + 4) / 5 - 3, 0.5, (T.d + 4) / 4 - 3), cx, EAVE + 4, cz, CHOCO)
		end
	end
	for k = 0, 14 do
		for _, face in { -1, 1 } do
			ellipsoid(
				T.zone,
				"Icicle",
				trim({
					Size = Vector3.new(3.4, 3 + (k * 7 % 5), 1.4),
					CFrame = T.cf(-T.hx + k * T.w / 14, EAVE + 1.4, face * (T.hz + 2.6)),
					Color = CREAM,
					Material = SMOOTH,
				})
			)
		end
	end
	strawberry(T, -11, EAVE + 4, 5, 2)
	strawberry(T, -4, EAVE + 4, -6, 1.6)
	for k = 0, 2 do
		T.rod(
			"Stick",
			Vector3.new(6 + k * 4, EAVE + 2, -4 + k * 3),
			Vector3.new(10 + k * 4, EAVE + 19 - k * 2, -6 + k * 3),
			1.8,
			if k == 1 then WAFER else DARK_COOKIE
		)
		T.rod(
			"StickChoco",
			Vector3.new(8.4 + k * 4, EAVE + 12 - k, -5.2 + k * 3),
			Vector3.new(10.1 + k * 4, EAVE + 19.4 - k * 2, -6.05 + k * 3),
			2.2,
			if k == 1 then CHOCO else CANDY[1]
		)
	end
end

function ROOFS.CakeShop(T)
	-- 지붕이 곧 2단 딸기 케이크
	T.box("Roof", Vector3.new(T.w + 4, 2.6, T.d + 4), 0, EAVE + 1.3, 0, CREAM)
	rim(T, "Cream", EAVE + 1.2, 1.8, 4.6, 4.4, { CREAM, Color3.fromRGB(255, 196, 214) })
	T.box("RoofCake", Vector3.new(T.w - 9, 8, T.d - 9), 0, EAVE + 6.6, 0, Color3.fromRGB(255, 168, 196))
	T.box("RoofJam", Vector3.new(T.w - 8.6, 1.4, T.d - 8.6), 0, EAVE + 6.4, 0, RED)
	T.box("RoofCream", Vector3.new(T.w - 8, 1.6, T.d - 8), 0, EAVE + 11, 0, CREAM)
	for i = 0, 5 do
		strawberry(T, -T.hx + 7 + i * (T.w - 14) / 5, EAVE + 11.8, T.hz - 6.5, 1)
		strawberry(T, -T.hx + 7 + i * (T.w - 14) / 5, EAVE + 11.8, -T.hz + 6.5, 1)
	end
	for k = 1, 5 do
		local x = (k - 3) * 5.4
		T.disc("Candle", x, EAVE + 15.4, 0, 1.5, 7.4, pick(CANDY, k), { CanCollide = false })
		local flame = ellipsoid(
			T.zone,
			"Flame",
			trim({
				Size = Vector3.new(1.4, 2.6, 1.4),
				CFrame = T.cf(x, EAVE + 20.5, 0),
				Color = Color3.fromRGB(255, 200, 70),
				Material = NEON,
			})
		)
		if k == 3 then
			Kit.nightLight(flame, 40, Color3.fromRGB(255, 210, 130))
		end
	end
end

function ROOFS.IceParlor(T)
	-- 와플 접시 위에 큰 스쿱 셋, 하나는 콘을 모자처럼 썼다
	T.box("Roof", Vector3.new(T.w + 5, 2, T.d + 5), 0, EAVE + 1, 0, Color3.fromRGB(226, 164, 92))
	for k = -3, 3 do
		T.deco("Waffle", Vector3.new(T.w + 5.2, 1, 0.8), 0, EAVE + 1.8, k * 5.4, COOKIE)
	end
	for k = -4, 4 do
		T.deco("Waffle", Vector3.new(0.8, 1, T.d + 5.2), k * 5.4, EAVE + 1.8, 0, COOKIE)
	end
	local scoops = {
		{ -11.5, 1, 19, Color3.fromRGB(255, 150, 186) },
		{ 11.5, 1, 19, Color3.fromRGB(140, 224, 190) },
		{ 0, -2, 23, Color3.fromRGB(255, 244, 214) },
	}
	for i, s in scoops do
		T.ball("Scoop", s[3], s[1], EAVE + 1 + s[3] * 0.4, s[2], s[4], { CanCollide = true })
		local c = T.at(s[1], EAVE + 3, s[2])
		Kit.creamRing(T.zone, "Drip", c, s[3] * 0.44, 12, 4, s[4])
		for k = 1, 10 do
			local a, tilt = k * 2.4, (if i == 3 then 0.65 else 0.35) + (k % 4) * 0.25
			local r = s[3] / 2
			block(
				T.zone,
				"Sprinkle",
				trim({
					Size = Vector3.new(0.5, 0.5, 1.7),
					CFrame = T.cf(
						s[1] + math.cos(a) * math.sin(tilt) * r,
						EAVE + 1 + s[3] * 0.4 + math.cos(tilt) * r,
						s[2] + math.sin(a) * math.sin(tilt) * r
					) * CFrame.Angles(0, a, 0),
					Color = pick(CANDY, k + i),
					Material = SMOOTH,
				})
			)
		end
	end
	local y = EAVE + 1 + 23 * 0.9
	for k = 0, 7 do
		T.disc("ConeHat", 0, y - 1.4 + k * 1.9, -2, 11 - k * 1.35, 1.95, if k % 2 == 0 then COOKIE else WAFER, trim({}))
	end
	T.ball("Cherry", 3.4, -11.5, EAVE + 19.4, 1, RED)
	T.ball("Cherry", 3.4, 11.5, EAVE + 19.4, 1, RED)
end

function ROOFS.Candy(T)
	-- 줄무늬 천막 같은 사탕 지붕 + 큰 막대사탕 셋
	for k = 0, 3 do
		T.box(
			"Roof",
			Vector3.new(T.w + 5 - k * 9, 2.2, T.d + 5 - k * 8),
			0,
			EAVE + 1.1 + k * 2.2,
			0,
			pick({ CANDY[5], CREAM, CANDY[3], CREAM }, k + 1)
		)
	end
	rim(T, "Gumball", EAVE + 1.4, 2.6, 4.2, 3.2, CANDY)
	for i, x in { -12, 0, 12 } do
		local big = i == 2
		local h = if big then 22 else 15
		T.rod("Stick", Vector3.new(x, EAVE + 1, 0), Vector3.new(x, EAVE + h, 0), 1.2, CREAM)
		Kit.lollipopHead(
			T.zone,
			T.at(x, EAVE + h + (if big then 3 else 2), 0),
			if big then 16 else 12,
			T.yaw + math.rad(90),
			pick({ CANDY[1], CANDY[2], CANDY[4] }, i)
		)
	end
end

function ROOFS.Jelly(T)
	-- 층층이 쌓은 젤리 위에 곰 젤리가 앉아 있다
	for k = 0, 2 do
		T.box(
			"Roof",
			Vector3.new(T.w + 3 - k * 10, 4.6, T.d + 3 - k * 8),
			0,
			EAVE + 2.3 + k * 4.6,
			0,
			pick({ CANDY[1], CANDY[2], CANDY[3] }, k + 1),
			{ Transparency = 0.2 }
		)
	end
	Kit.gummyBear(
		T.zone,
		"RoofBear",
		CFrame.new(T.at(0, EAVE + 13.8, 0)) * T.base.Rotation * CFrame.Angles(0, math.pi, 0),
		1.7,
		CANDY[4]
	)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			T.ball("Gumdrop", 6, sx * (T.hx - 3), EAVE + 5.6, sz * (T.hz - 3), if sx == sz then CANDY[5] else CANDY[6])
		end
	end
end

---------------------------------------------------------------------------
-- 집 안 (뒤져 볼 가구 말고 테마를 보여 주는 큰 물건)
---------------------------------------------------------------------------
local ROOMS = {}

local function table_(T, x: number, y: number, z: number, w: number, d: number, top: Color3, leg: Color3)
	T.box("TableTop", Vector3.new(w, 0.6, d), x, y + 3.2, z, top)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			T.box("TableLeg", Vector3.new(0.6, 2.9, 0.6), x + sx * (w / 2 - 0.6), y + 1.45, z + sz * (d / 2 - 0.6), leg)
		end
	end
end

local function smallCake(T, x: number, y: number, z: number, color: Color3)
	T.disc("SmallCake", x, y + 0.7, z, 2.4, 1.4, color, trim({}))
	T.disc("SmallCakeCream", x, y + 1.5, z, 2.6, 0.4, CREAM, trim({}))
	T.ball("SmallCakeCherry", 0.8, x, y + 2, z, RED)
end

local function stool(T, x: number, y: number, z: number, color: Color3)
	T.disc("Stool", x, y + 0.9, z, 2.4, 1.8, color)
end

local function bed(T, x: number, y: number, z: number, blanket: Color3)
	T.box("Bed", Vector3.new(4.6, 1.8, 8), x, y + 0.9, z, DARK_COOKIE)
	T.box("Blanket", Vector3.new(4.9, 0.8, 5.4), x, y + 2, z + 1.2, blanket)
	T.box("Pillow", Vector3.new(3.4, 1, 1.8), x, y + 2.2, z - 2.8, CREAM)
end

function ROOMS.Ginger(T)
	-- 마녀의 화덕
	local ox, oz = 10.5, -T.iz + 2.6
	T.box("Oven", Vector3.new(8, 7, 5), ox, F1 + 3.5, oz, MILK_CHOCO)
	T.deco("OvenMouth", Vector3.new(4.4, 3.4, 0.4), ox, F1 + 2.7, oz + 2.5, Color3.fromRGB(40, 24, 20))
	T.deco("OvenFire", Vector3.new(3.6, 1, 0.5), ox, F1 + 1.6, oz + 2.65, Color3.fromRGB(255, 140, 40), NEON)
	T.box("OvenTop", Vector3.new(8.6, 0.8, 5.6), ox, F1 + 7.3, oz, CREAM)
	T.box("OvenPipe", Vector3.new(3, F2 - SLAB - 8, 3), ox, (F1 + 7.7 + F2 - SLAB) / 2, oz, MILK_CHOCO)
	-- 식탁
	table_(T, -11, F1, 3, 8, 5, WAFER, RED)
	smallCake(T, -11, F1 + 3.5, 3, CANDY[1])
	stool(T, -5, F1, 3, CANDY[3])
	stool(T, -17, F1, 3, CANDY[4])
	-- 2층: 헨젤과 그레텔의 침대
	bed(T, 9.5, F2, 4, CANDY[3])
	bed(T, -14.5, F2, 2, CANDY[1])
end

function ROOMS.Choco(T)
	-- 초콜릿 분수
	local x, z = -8, 1
	for i, r in { 4, 2.8, 1.6 } do
		local y = F1 + 0.9 + (i - 1) * 2.8
		T.disc("FountainBowl", x, y, z, r * 2, 0.9, if i == 1 then CREAM else MILK_CHOCO)
		T.disc("FountainChoco", x, y + 0.5, z, r * 2 - 0.8, 0.2, CHOCO, trim({}))
		T.disc("FountainPole", x, y + 1.6, z, 1.6, 2.6, CHOCO, { CanCollide = false })
	end
	for k = 1, 8 do
		local a = k * math.pi / 4
		T.rod(
			"Flow",
			Vector3.new(x + math.cos(a) * 1.4, F1 + 6.6, z + math.sin(a) * 1.4),
			Vector3.new(x + math.cos(a) * 2.9, F1 + 1.2, z + math.sin(a) * 2.9),
			0.5,
			MILK_CHOCO
		)
	end
	-- 포장대: 컨베이어와 판 초콜릿
	T.box("Conveyor", Vector3.new(4, 2.6, 11), 6.5, F1 + 1.3, 1, Color3.fromRGB(90, 200, 214))
	T.box("Belt", Vector3.new(3.4, 0.3, 11.2), 6.5, F1 + 2.7, 1, CREAM)
	for k = 0, 3 do
		T.deco("Bar", Vector3.new(2.2, 0.6, 1.6), 6.5, F1 + 3.1, -3 + k * 2.7, if k % 2 == 0 then CHOCO else MILK_CHOCO)
	end
	-- 2층: 초콜릿 소파와 코코아 탁자
	T.box("Sofa", Vector3.new(3.4, 1.8, 8), -9, F2 + 0.9, 1, MILK_CHOCO)
	T.box("SofaBack", Vector3.new(1.2, 3.4, 8.4), -10.6, F2 + 1.7, 1, CHOCO)
	T.disc("CocoaTable", -2.5, F2 + 1.4, 1, 5, 2.8, WAFER)
	T.disc("Mug", -2.5, F2 + 3.6, 1, 1.7, 1.6, CREAM, trim({}))
	T.disc("Cocoa", -2.5, F2 + 4.48, 1, 1.4, 0.1, CHOCO, trim({}))
end

function ROOMS.CakeShop(T)
	-- 진열대와 케이크
	T.box("Counter", Vector3.new(12, 3, 3.4), -5, F1 + 1.5, 1.5, CANDY[1]:Lerp(CREAM, 0.4))
	T.box("CounterTop", Vector3.new(12.6, 0.5, 4), -5, F1 + 3.2, 1.5, CREAM)
	for k = 0, 2 do
		smallCake(T, -9 + k * 4, F1 + 3.5, 1.5, pick({ CANDY[2], CANDY[1], CANDY[4] }, k + 1))
	end
	for k = 0, 1 do
		stool(T, 5.5, F1, -1 + k * 5, CANDY[3 + k])
	end
	-- 2층: 생일상
	table_(T, -4, F2, 2, 11, 5, CREAM, CANDY[1])
	smallCake(T, -4, F2 + 3.5, 2, CANDY[1])
	smallCake(T, -7.8, F2 + 3.5, 2, CANDY[3])
	smallCake(T, -0.2, F2 + 3.5, 2, CANDY[2])
	for k = 0, 3 do
		T.ball("Balloon", 2.6, -11 + k * 5, F2 + 11, 10 - (k % 2) * 3, pick(CANDY, k + 1))
		T.rod(
			"String",
			Vector3.new(-11 + k * 5, F2 + 6, 10 - (k % 2) * 3),
			Vector3.new(-11 + k * 5, F2 + 9.8, 10 - (k % 2) * 3),
			0.1,
			CREAM
		)
	end
end

function ROOMS.IceParlor(T)
	-- 아이스크림 진열 냉장고
	T.disc("Freezer", -3, F1 + 1.4, 0, 9, 2.8, Color3.fromRGB(150, 220, 240))
	T.disc("FreezerTop", -3, F1 + 2.9, 0, 9.4, 0.4, CREAM)
	for k = 1, 6 do
		local a = k * math.pi / 3
		T.ball(
			"Tub",
			2.3,
			-3 + math.cos(a) * 2.9,
			F1 + 3.4,
			math.sin(a) * 2.9,
			pick({ CANDY[1], CREAM, CANDY[3], MILK_CHOCO, CANDY[2], CANDY[4] }, k)
		)
	end
	-- 2층: 콘 의자와 탁자
	T.disc("ConeTable", 7.2, F2 + 1.5, 4, 4, 3, COOKIE)
	T.ball("TableScoop", 2.4, 7.2, F2 + 3.6, 4, CANDY[1])
	for i, z in { -0.5, 8 } do
		stool(T, 7.2, F2, z, CANDY[i + 2])
	end
end

function ROOMS.Candy(T)
	-- 커다란 뽑기 기계
	T.disc("GumballBase", -7, F1 + 1.6, 0, 6, 3.2, RED)
	T.box("GumballSlot", Vector3.new(1.6, 1.6, 0.6), -7, F1 + 1.7, 2.9, CREAM, { CanCollide = false })
	T.ball(
		"GumballGlass",
		7.4,
		-7,
		F1 + 6.4,
		0,
		Color3.fromRGB(220, 240, 255),
		{ Transparency = 0.65, CanCollide = true, CastShadow = false }
	)
	for k = 1, 16 do
		local a, r = k * 2.4, 0.6 + (k % 4) * 0.62
		T.ball("Gum", 1.5, -7 + math.cos(a) * r, F1 + 4.6 + (k % 5) * 0.7, math.sin(a) * r, pick(CANDY, k))
	end
	T.disc("GumballCap", -7, F1 + 10, 0, 3.6, 1, RED)
	-- 사탕 막대 화분
	for i, x in { 3, 7 } do
		T.disc("Pot", x, F1 + 0.8, 3 - i * 2, 2.4, 1.6, pick(CANDY, i + 2))
		T.rod("PotStick", Vector3.new(x, F1 + 1.4, 3 - i * 2), Vector3.new(x, F1 + 6, 3 - i * 2), 0.4, CREAM)
		T.ball("PotCandy", 2.8, x, F1 + 7, 3 - i * 2, pick(CANDY, i + 4))
	end
	-- 2층: 포장 사탕 소파
	for i, z in { -3.5, 4.5 } do
		T.box("CandySofa", Vector3.new(7, 2.2, 3), -4, F2 + 1.1, z, pick({ CANDY[1], CANDY[3] }, i))
		for _, side in { -1, 1 } do
			T.deco("Wrapper", Vector3.new(1.4, 2.6, 3.4), -4 + side * 4.1, F2 + 1.3, z, CREAM)
		end
	end
	T.disc("CandyRug", -4, F2, 0.5, 12, 0.24, CANDY[2], trim({}))
end

function ROOMS.Jelly(T)
	-- 젤리 트램펄린: 2층 가운데 구멍으로 튀어 올라간다 (LobbyController)
	local x, z = (LOFT.minX + LOFT.maxX) / 2, 0
	T.disc("JellyPad", x, F1 + 0.35, z, 8, 0.7, CANDY[5])
	local pad = T.disc("JellyTop", x, F1 + 0.85, z, 7, 0.5, CANDY[4], { Transparency = 0.1 })
	pad:SetAttribute("BouncePower", 92)
	CollectionService:AddTag(pad, "Trampoline")
	for k = 1, 10 do
		local a = k * math.pi / 5
		T.ball("PadCandy", 1.1, x + math.cos(a) * 3.9, F1 + 0.75, math.sin(a) * 3.9, pick(CANDY, k))
	end
	-- 젤리 의자
	for i, sz in { -4, 5 } do
		T.box(
			"JellyChair",
			Vector3.new(3, 2, 3),
			8,
			F1 + 1,
			sz,
			pick({ CANDY[1], CANDY[3] }, i),
			{ Transparency = 0.15 }
		)
	end
	T.box("JellyTable", Vector3.new(4, 2.6, 5), 8, F2 + 1.3, 3, CANDY[2], { Transparency = 0.15 })
end

---------------------------------------------------------------------------
-- 테마
---------------------------------------------------------------------------
local STYLES = {
	Ginger = {
		name = "Gingerbread House",
		wall = COOKIE,
		trim = CHOCO,
		cream = CREAM,
		accent = CANDY[1],
		floor = WAFER,
		floor2 = DARK_COOKIE,
	},
	Choco = {
		name = "Chocolate House",
		wall = MILK_CHOCO,
		trim = CHOCO,
		cream = CREAM,
		accent = CANDY[6],
		floor = Color3.fromRGB(196, 140, 96),
		floor2 = Color3.fromRGB(170, 112, 74),
	},
	CakeShop = {
		name = "Cake House",
		wall = Color3.fromRGB(255, 204, 220),
		trim = Color3.fromRGB(214, 96, 132),
		cream = CREAM,
		accent = CANDY[2],
		floor = Color3.fromRGB(226, 160, 178),
		floor2 = Color3.fromRGB(196, 152, 104),
	},
	IceParlor = {
		name = "Ice Cream House",
		wall = Color3.fromRGB(150, 222, 236),
		trim = COOKIE,
		cream = CREAM,
		accent = Color3.fromRGB(255, 150, 186),
		floor = Color3.fromRGB(120, 178, 204),
		floor2 = COOKIE,
		glow = Color3.fromRGB(226, 242, 255),
	},
	Candy = {
		name = "Candy House",
		wall = Color3.fromRGB(255, 214, 96),
		trim = CANDY[5],
		cream = CREAM,
		accent = CANDY[3],
		floor = Color3.fromRGB(196, 150, 230),
		floor2 = Color3.fromRGB(120, 190, 150),
	},
	Jelly = {
		name = "Jelly House",
		wall = Color3.fromRGB(120, 220, 110),
		trim = CANDY[5],
		cream = CREAM,
		accent = CANDY[6],
		floor = Color3.fromRGB(122, 176, 220),
		floor2 = Color3.fromRGB(214, 130, 170),
	},
}

function SweetsHouses.build(geometry: Instance)
	local houses = folder(geometry, "Houses")
	for _, house in SweetsLayout.HOUSES do
		local T = makeTools(folder(houses, house.id), house)
		local style = STYLES[house.id]
		buildShell(T, house, style)
		buildTrim(T, house, style)
		ROOFS[house.id](T)
		ROOMS[house.id](T)
	end
end

return SweetsHouses
