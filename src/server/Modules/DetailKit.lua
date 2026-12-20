-- DetailKit: 맵을 더 자세하게 꾸미는 작은 장식들 (잔디 포기, 들꽃, 조약돌, 쓰레기통, 파라솔, 표지판 등)
--
-- 모든 꾸밈은 맵의 Geometry/Details 아래에 둔다. tests/sim/maps.luau가 이 폴더를 보고
--   * 쪽지 숨김 자리를 덮지 않는지, * 봇이 서는 자리·소품을 막지 않는지, * 산책로를 막지 않는지 확인한다.
-- 흩뿌리는 작은 장식은 부딪히지 않고(CanCollide=false) 그림자·레이캐스트도 끄므로 휴대폰에서도 가볍다.
--
-- 위치는 모두 월드 좌표. ground는 땅 위 한 점(발 밑).

local SpawnPlan = require(script.Parent.SpawnPlan)
local TerrainShape = require(script.Parent.TerrainShape)

local DetailKit = {}

type Props = { [string]: any }

local function make(className: string, parent: Instance, name: string, props: Props, shape: Enum.PartType?): BasePart
	local p = Instance.new(className) :: BasePart
	if shape then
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

-- 부딪히지 않는 작은 장식 (그림자·레이캐스트·터치 끔)
local function trim(props: Props): Props
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	return props
end

local function block(parent, name, props): BasePart
	return make("Part", parent, name, props)
end
local function ball(parent, name, props): BasePart
	return make("Part", parent, name, props, Enum.PartType.Ball)
end
local function cylinder(parent, name, props): BasePart
	return make("Part", parent, name, props, Enum.PartType.Cylinder)
end
local function wedge(parent, name, props): BasePart
	return make("WedgePart", parent, name, props)
end

-- 세운 원기둥: 바닥 중심 ground에서 높이 h
local function post(parent, name, ground: Vector3, diameter: number, h: number, props: Props): BasePart
	props.Size = Vector3.new(h, diameter, diameter)
	props.CFrame = CFrame.new(ground + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	return cylinder(parent, name, props)
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

DetailKit.make = make
DetailKit.trim = trim
DetailKit.block = block
DetailKit.ball = ball
DetailKit.cylinder = cylinder
DetailKit.wedge = wedge
DetailKit.post = post
DetailKit.model = model

function DetailKit.folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

---------------------------------------------------------------------------
-- 피해야 할 자리 (쪽지 후보 지점, 봇이 서는 자리, 소품, NPC)
---------------------------------------------------------------------------

local CELL = 16

export type Avoid = {
	free: (self: Avoid, position: Vector3, radius: number) -> boolean,
	add: (self: Avoid, position: Vector3, radius: number) -> (),
}

-- def(MapLayout/BeachLayout)의 모든 후보 지점·소품 배치·NPC를 모은다. 위치는 월드 좌표
function DetailKit.avoidFor(def): Avoid
	local cells: { [number]: { { position: Vector3, radius: number } } } = {}
	local function key(x: number, z: number): number
		return math.floor(x / CELL) * 100000 + math.floor(z / CELL)
	end
	local avoid = {} :: any
	function avoid.add(_, position: Vector3, radius: number)
		local k = key(position.X, position.Z)
		cells[k] = cells[k] or {}
		table.insert(cells[k], { position = position, radius = radius })
	end
	function avoid.free(_, position: Vector3, radius: number): boolean
		local cx, cz = math.floor(position.X / CELL), math.floor(position.Z / CELL)
		for dx = -1, 1 do
			for dz = -1, 1 do
				local list = cells[(cx + dx) * 100000 + cz + dz]
				if list then
					for _, item in list do
						local ox, oz = position.X - item.position.X, position.Z - item.position.Z
						local r = radius + item.radius
						if ox * ox + oz * oz < r * r then
							return false
						end
					end
				end
			end
		end
		return true
	end
	for _, point in SpawnPlan.fixedPoints(def) do
		avoid:add(point.position, 2.5)
	end
	for i = 1, def.LAYOUT_COUNT do
		local plan = SpawnPlan.layout(def, i)
		for _, prop in plan.props do
			avoid:add(prop.position, 4 * (prop.scale or 1))
		end
		for _, point in plan.points do
			avoid:add(point.position, 2.5)
			if point.approach then
				avoid:add(point.approach, 2)
			end
		end
	end
	for _, npc in SpawnPlan.npcs(def) do
		avoid:add(npc.position, 4)
	end
	return avoid :: Avoid
end

---------------------------------------------------------------------------
-- 흩뿌리기: 맵 안 무작위 지점 중 ok(x, z)를 만족하는 곳에 count개
---------------------------------------------------------------------------
function DetailKit.scatter(
	def,
	seed: number,
	count: number,
	ok: (x: number, z: number) -> boolean,
	place: (i: number, ground: Vector3, rng: any) -> ()
)
	local rng = TerrainShape.rng(seed)
	local half = def.HALF_SIZE - 4
	local placed, tries = 0, 0
	while placed < count and tries < count * 25 do
		tries += 1
		local x, z = rng.range(-half, half), rng.range(-half, half)
		if ok(x, z) then
			placed += 1
			place(placed, def.ORIGIN + Vector3.new(x, def.groundHeight(x, z), z), rng)
		end
	end
	return placed
end

---------------------------------------------------------------------------
-- 작은 자연 장식
---------------------------------------------------------------------------

-- 잔디 포기: 기울어진 잎 3장
function DetailKit.grassTuft(parent: Instance, ground: Vector3, color: Color3, height: number?)
	local h = height or 1.6
	local m = model(parent, "Tuft")
	for i = 1, 3 do
		local a = math.rad(i * 120 + ground.X * 7)
		block(
			m,
			"Blade",
			trim({
				Size = Vector3.new(0.18, h * (0.8 + (i % 2) * 0.35), 0.5),
				CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 0.25, h * 0.4, math.sin(a) * 0.25))
					* CFrame.Angles(0, -a, math.rad(14)),
				Color = color,
				Material = Enum.Material.Grass,
			})
		)
	end
end

-- 들꽃: 줄기 + 꽃송이 (+ 가운데)
function DetailKit.flower(parent: Instance, ground: Vector3, petal: Color3, height: number?)
	local h = height or 1.4
	local m = model(parent, "Flower")
	block(
		m,
		"Stem",
		trim({
			Size = Vector3.new(0.12, h, 0.12),
			CFrame = CFrame.new(ground + Vector3.new(0, h / 2, 0)),
			Color = Color3.fromRGB(80, 140, 60),
			Material = Enum.Material.Grass,
		})
	)
	cylinder(
		m,
		"Bloom",
		trim({
			Size = Vector3.new(0.25, 0.75, 0.75),
			CFrame = CFrame.new(ground + Vector3.new(0, h, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = petal,
			Material = Enum.Material.SmoothPlastic,
		})
	)
	ball(
		m,
		"Center",
		trim({
			Size = Vector3.new(0.3, 0.3, 0.3),
			CFrame = CFrame.new(ground + Vector3.new(0, h + 0.12, 0)),
			Color = Color3.fromRGB(255, 215, 60),
			Material = Enum.Material.SmoothPlastic,
		})
	)
end

-- 조약돌 무더기
function DetailKit.pebbles(parent: Instance, ground: Vector3, color: Color3, seed: number)
	local m = model(parent, "Pebbles")
	for i = 1, 3 do
		local a = math.rad(seed * 47 + i * 130)
		local s = 0.6 + ((seed + i) % 3) * 0.35
		ball(
			m,
			"Pebble",
			trim({
				Size = Vector3.new(s * 1.3, s * 0.6, s),
				CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 0.8, s * 0.15, math.sin(a) * 0.8))
					* CFrame.Angles(0, a, 0),
				Color = color,
				Material = Enum.Material.Slate,
			})
		)
	end
end

-- 버섯 (숲 바닥)
function DetailKit.mushroom(parent: Instance, ground: Vector3, capColor: Color3)
	local m = model(parent, "Mushroom")
	post(m, "Stalk", ground, 0.35, 0.7, trim({ Color = Color3.fromRGB(245, 240, 225) }))
	ball(
		m,
		"Cap",
		trim({
			Size = Vector3.new(0.9, 0.5, 0.9),
			CFrame = CFrame.new(ground + Vector3.new(0, 0.75, 0)),
			Color = capColor,
			Material = Enum.Material.SmoothPlastic,
		})
	)
end

-- 쓰러진 통나무 (부딪히지 않음)
function DetailKit.log(parent: Instance, ground: Vector3, yaw: number, length: number)
	local m = model(parent, "FallenLog")
	cylinder(
		m,
		"Log",
		trim({
			Size = Vector3.new(length, 1.3, 1.3),
			CFrame = CFrame.new(ground + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, yaw, 0),
			Color = Color3.fromRGB(110, 80, 55),
			Material = Enum.Material.Wood,
		})
	)
	ball(
		m,
		"Moss",
		trim({
			Size = Vector3.new(length * 0.4, 0.5, 1.1),
			CFrame = CFrame.new(ground + Vector3.new(0, 1.05, 0)) * CFrame.Angles(0, yaw, 0),
			Color = Color3.fromRGB(90, 140, 60),
			Material = Enum.Material.Grass,
		})
	)
end

-- 나비 한 마리 (날개 두 장, 꽃 위에 앉음)
function DetailKit.butterfly(parent: Instance, at: Vector3, color: Color3, yaw: number)
	local m = model(parent, "Butterfly")
	for _, side in { -1, 1 } do
		block(
			m,
			"Wing",
			trim({
				Size = Vector3.new(0.5, 0.05, 0.6),
				CFrame = CFrame.new(at)
					* CFrame.Angles(0, yaw, 0)
					* CFrame.new(side * 0.25, 0, 0)
					* CFrame.Angles(0, 0, math.rad(side * 35)),
				Color = color,
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
end

---------------------------------------------------------------------------
-- 공원·해변 시설물
---------------------------------------------------------------------------

-- 쓰레기통 (초록 통 + 테두리 + 뚜껑)
function DetailKit.trashBin(parent: Instance, ground: Vector3, color: Color3?)
	local m = model(parent, "TrashBin")
	local c = color or Color3.fromRGB(60, 120, 80)
	post(m, "Can", ground, 2, 3, { Color = c, Material = Enum.Material.Metal })
	post(
		m,
		"Rim",
		ground + Vector3.new(0, 3, 0),
		2.2,
		0.25,
		trim({ Color = Color3.fromRGB(70, 70, 75), Material = Enum.Material.Metal })
	)
	post(
		m,
		"Lid",
		ground + Vector3.new(0, 3.25, 0),
		1.4,
		0.35,
		trim({ Color = Color3.fromRGB(70, 70, 75), Material = Enum.Material.Metal })
	)
	return m
end

-- 파라솔: cf는 바닥 중심. 줄무늬 천 8장 + 기둥
function DetailKit.parasol(
	parent: Instance,
	ground: Vector3,
	colorA: Color3,
	colorB: Color3,
	radius: number?,
	tilt: number?
)
	local m = model(parent, "Parasol")
	local r = radius or 4
	local h = 6.5
	local lean = tilt or 0
	local top = CFrame.new(ground) * CFrame.Angles(lean, 0, 0) * CFrame.new(0, h, 0)
	block(m, "Pole", {
		Size = Vector3.new(0.3, h + 0.6, 0.3),
		CFrame = CFrame.new(ground) * CFrame.Angles(lean, 0, 0) * CFrame.new(0, (h + 0.6) / 2 - 0.3, 0),
		Color = Color3.fromRGB(240, 240, 235),
		Material = Enum.Material.Metal,
	})
	local slope = math.rad(18)
	local width = 2 * r * math.tan(math.rad(22.5)) + 0.1
	for i = 1, 8 do
		local turn = top * CFrame.Angles(0, math.rad(i * 45), 0) * CFrame.Angles(slope, 0, 0)
		local color = if i % 2 == 0 then colorA else colorB
		block(
			m,
			"Panel" .. i,
			trim({
				Size = Vector3.new(width * 0.5, 0.12, r * 0.55),
				CFrame = turn * CFrame.new(0, 0, r * 0.275),
				Color = color,
				Material = Enum.Material.Fabric,
			})
		)
		block(
			m,
			"PanelOuter" .. i,
			trim({
				Size = Vector3.new(width, 0.12, r * 0.5),
				CFrame = turn * CFrame.new(0, -0.02, r * 0.75),
				Color = color,
				Material = Enum.Material.Fabric,
			})
		)
	end
	ball(m, "Tip", trim({ Size = Vector3.new(0.5, 0.5, 0.5), CFrame = top * CFrame.new(0, 0.35, 0), Color = colorA }))
	return m
end

-- 방향 표지판: 기둥 + 화살표 판 여러 장. signs = { { key, fallback, yaw } } (yaw = 화살표가 가리키는 방향, 라디안)
function DetailKit.signpost(parent: Instance, ground: Vector3, signs, signFn)
	local m = model(parent, "Signpost")
	local wood = Color3.fromRGB(140, 100, 62)
	block(m, "Post", {
		Size = Vector3.new(0.6, 8, 0.6),
		CFrame = CFrame.new(ground + Vector3.new(0, 4, 0)),
		Color = wood,
		Material = Enum.Material.Wood,
	})
	ball(
		m,
		"Cap",
		trim({ Size = Vector3.new(0.9, 0.9, 0.9), CFrame = CFrame.new(ground + Vector3.new(0, 8.1, 0)), Color = wood })
	)
	for i, s in signs do
		local y = 7.3 - (i - 1) * 1.35
		-- 판의 +X쪽 끝이 가리키는 방향
		local cf = CFrame.new(ground + Vector3.new(0, y, 0)) * CFrame.Angles(0, -s[3], 0) * CFrame.new(2.1, 0, 0)
		local board = block(m, "Board" .. i, {
			Size = Vector3.new(3.6, 1.05, 0.25),
			CFrame = cf,
			Color = Color3.fromRGB(250, 240, 215),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
		})
		block(
			m,
			"Arrow" .. i,
			trim({
				Size = Vector3.new(0.74, 0.74, 0.24),
				CFrame = cf * CFrame.new(1.8, 0, 0) * CFrame.Angles(0, 0, math.rad(45)),
				Color = Color3.fromRGB(250, 240, 215),
				Material = Enum.Material.WoodPlanks,
			})
		)
		if signFn then
			signFn(board, s[1], s[2])
		end
	end
	return m
end

-- 피크닉 테이블 (상판 + 긴 의자 2개). cf: 바닥 중심, 긴 쪽이 X
function DetailKit.picnicTable(parent: Instance, cf: CFrame, color: Color3?)
	local m = model(parent, "PicnicTable")
	local wood = color or Color3.fromRGB(165, 118, 72)
	block(m, "Top", {
		Size = Vector3.new(8, 0.4, 3.2),
		CFrame = cf * CFrame.new(0, 3, 0),
		Color = wood,
		Material = Enum.Material.WoodPlanks,
	})
	for _, side in { -1, 1 } do
		block(m, "Seat", {
			Size = Vector3.new(8, 0.35, 1.2),
			CFrame = cf * CFrame.new(0, 1.8, side * 2.4),
			Color = wood,
			Material = Enum.Material.WoodPlanks,
		})
		for _, x in { -3, 3 } do
			block(m, "Leg", {
				Size = Vector3.new(0.4, 3.4, 0.4),
				CFrame = cf * CFrame.new(x, 1.5, side * 1.1) * CFrame.Angles(math.rad(side * -22), 0, 0),
				Color = wood,
				Material = Enum.Material.Wood,
				CanCollide = false,
			})
		end
	end
	return m
end

-- 낮은 산울타리 (부딪힘). from → to 직선
function DetailKit.hedge(parent: Instance, a: Vector3, b: Vector3, color: Color3?)
	local m = model(parent, "Hedge")
	local length = (b - a).Magnitude
	local c = color or Color3.fromRGB(70, 130, 60)
	block(m, "Body", {
		Size = Vector3.new(2.2, 2.4, length),
		CFrame = CFrame.lookAt((a + b) / 2 + Vector3.new(0, 1.1, 0), b + Vector3.new(0, 1.1, 0)),
		Color = c,
		Material = Enum.Material.Grass,
	})
	return m
end

-- 깃발 줄 (삼각 깃발). a, b는 줄의 양 끝 (월드)
function DetailKit.bunting(parent: Instance, a: Vector3, b: Vector3, colors: { Color3 }, sag: number?)
	local m = model(parent, "Bunting")
	local n = math.max(3, math.floor((b - a).Magnitude / 2.2))
	local dip = sag or 1.5
	local prev = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - Vector3.new(0, dip * 4 * t * (1 - t), 0)
		block(
			m,
			"String",
			trim({
				Size = Vector3.new(0.08, 0.08, (p - prev).Magnitude),
				CFrame = CFrame.lookAt((p + prev) / 2, p),
				Color = Color3.fromRGB(240, 240, 240),
			})
		)
		local mid = (p + prev) / 2
		local dir = (p - prev).Unit
		-- 마름모 깃발 (위 꼭짓점이 줄에 닿게)
		local center = mid - Vector3.new(0, 0.57, 0)
		block(
			m,
			"Flag",
			trim({
				Size = Vector3.new(0.06, 0.8, 0.8),
				CFrame = CFrame.lookAt(center, center + dir) * CFrame.Angles(math.rad(45), 0, 0),
				Color = colors[(i - 1) % #colors + 1],
				Material = Enum.Material.Fabric,
			})
		)
		prev = p
	end
	return m
end

DetailKit.PARTY_COLORS = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(90, 170, 255),
	Color3.fromRGB(130, 220, 120),
	Color3.fromRGB(240, 130, 220),
}

-- 출발선 아치(MapBuilder.buildStartLine)의 풍선 다발과 깃발 줄. origin: 맵 중심, startZ: 출발선 로컬 Z
function DetailKit.startLineDecor(parent: Instance, origin: Vector3, startZ: number)
	local colors = DetailKit.PARTY_COLORS
	for side, dx in { -27, 27 } do
		local base = origin + Vector3.new(dx, 12, startZ)
		for k = 1, 5 do
			local a = math.rad(k * 72 + side * 20)
			local top = base + Vector3.new(math.cos(a) * 1.6, 3.5 + (k % 2) * 1.2, math.sin(a) * 1.6)
			ball(
				parent,
				"Balloon",
				trim({
					Size = Vector3.new(1.6, 1.9, 1.6),
					CFrame = CFrame.new(top),
					Color = colors[(k + side) % #colors + 1],
					Material = Enum.Material.SmoothPlastic,
					Reflectance = 0.1,
				})
			)
			block(
				parent,
				"BalloonString",
				trim({
					Size = Vector3.new(0.05, 0.05, (top - base).Magnitude),
					CFrame = CFrame.lookAt((top + base) / 2, top),
					Color = Color3.fromRGB(240, 240, 240),
				})
			)
		end
	end
	DetailKit.bunting(
		parent,
		origin + Vector3.new(-27, 10.8, startZ + 0.4),
		origin + Vector3.new(27, 10.8, startZ + 0.4),
		colors,
		1.2
	)
end

return DetailKit
