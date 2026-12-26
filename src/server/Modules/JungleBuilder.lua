-- JungleBuilder: 다섯 번째 맵 "밀림 유적지"를 코드로 만든다 (기획서 v1.30, 4.3절)
--
-- 만든 결과
--   Workspace.Terrain                         산, 산길, 절벽, 폭포 못, 강
--   Workspace/Maps/JungleRuins/Geometry/      대신전·보물 창고·등불 동굴(실내), 돌계단, 석상 길, 폭포 절벽, 수로 아치,
--                                             항아리 마당, 큰 나무, 탐험대 캠프, 다리, 횃불, 밀림 나무
--   Workspace/Maps/JungleRuins/Geometry/Details/  고사리, 넓은 잎, 꽃 (쪽지 자리는 피한다)
--   Boundary/, StartLine/, ActiveLayout/      다른 맵과 같음 (울타리 대신 산이 맵을 두른다)
--
-- 등불: 실내 등불은 낮에도 켜져 있다 (NightLight 태그를 달지 않는다). 바깥 횃불은 밤에만 켠다.
-- 좌표 기준은 JungleLayout에 있다. 이미 같은 이름의 폴더가 Workspace에 있으면 만들지 않는다.

local CollectionService = game:GetService("CollectionService")

local BeachBuilder = require(script.Parent.BeachBuilder)
local DetailKit = require(script.Parent.DetailKit)
local JungleLayout = require(script.Parent.JungleLayout)
local MapBuilder = require(script.Parent.MapBuilder)
local NatureKit = require(script.Parent.NatureKit)
local TerrainBuilder = require(script.Parent.TerrainBuilder)
local TerrainShape = require(script.Parent.TerrainShape)

local H = MapBuilder.helpers
local folder, make, block, ball, disc = H.folder, H.make, H.block, H.ball, H.disc
local trim, model = DetailKit.trim, DetailKit.model

local JungleBuilder = {}

local O = JungleLayout.ORIGIN
local L = JungleLayout

local SLATE = Enum.Material.Slate
local COBBLE = Enum.Material.Cobblestone
local GRASS = Enum.Material.Grass
local WOOD = Enum.Material.Wood
local PLANKS = Enum.Material.WoodPlanks
local FABRIC = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

local STONE = Color3.fromRGB(180, 156, 114)
local STONE2 = Color3.fromRGB(160, 137, 100)
local DARK = Color3.fromRGB(118, 100, 74)
local CLIFF = Color3.fromRGB(126, 118, 102)
local MOSS = Color3.fromRGB(94, 150, 56)
local MOSS2 = Color3.fromRGB(74, 128, 50)
local RUST = Color3.fromRGB(170, 78, 48)
local GOLD = Color3.fromRGB(238, 186, 64)
local FLAME = Color3.fromRGB(255, 176, 76)
local JADE = Color3.fromRGB(96, 226, 160)
local WATER = Color3.fromRGB(150, 224, 236)
local FOAM = Color3.fromRGB(236, 250, 252)
local TIMBER = Color3.fromRGB(116, 80, 50)
local ROPE = Color3.fromRGB(186, 156, 104)
local CLAY = Color3.fromRGB(188, 112, 70)

local function ground(x: number, z: number): Vector3
	return O + Vector3.new(x, L.groundHeight(x, z), z)
end

local function up(p: Vector3, y: number): Vector3
	return p + Vector3.new(0, y, 0)
end

local function put(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material): BasePart
	return block(parent, name, { Size = size, CFrame = cf, Color = color, Material = material or SLATE })
end

local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material): BasePart
	return block(parent, name, trim({ Size = size, CFrame = cf, Color = color, Material = material or SLATE }))
end

-- 두 점을 잇는 둥근 막대
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, color: Color3, material, solid)
	local props = {
		Size = Vector3.new((b - a).Magnitude, d, d),
		CFrame = CFrame.lookAt(
			(a + b) / 2,
			b,
			if math.abs((b - a).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		) * CFrame.Angles(0, math.rad(90), 0),
		Color = color,
		Material = material or WOOD,
	}
	return make("Part", parent, name, if solid then props else trim(props), Enum.PartType.Cylinder)
end

-- 납작한 공 (Ball 파트는 늘 동그래서 상자에 구 메시를 씌운다)
local function ellipsoid(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material): BasePart
	local part = deco(parent, name, size, cf, color, material or GRASS)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function light(parent: Instance, range: number, brightness: number, always: boolean?)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = FLAME
	l.Shadows = false
	l.Enabled = always == true
	l.Parent = parent
	if not always then
		CollectionService:AddTag(l, "NightLight")
	end
end

-- 울퉁불퉁한 바위 (3D 바위 모델을 쓰는 맵이면 모델로 덮는다)
local function crag(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, pick: number)
	local part = put(parent, name, size, cf, color)
	if NatureKit.on(L.ID) then
		NatureKit.coverRock(part, pick)
	end
end

---------------------------------------------------------------------------
-- 유적 부품
---------------------------------------------------------------------------

-- 돌 윗면을 덮은 이끼와 늘어진 덩굴. cf = 돌 윗면 가운데, sx·sz = 돌 크기,
-- sides = 덩굴이 늘어지는 쪽 ("X"·"Z", 없으면 네 면 모두). 이어 붙인 돌은 이음매 쪽을 뺀다
local function moss(parent: Instance, cf: CFrame, sx: number, sz: number, seed: number, vines: number?, sides: string?)
	local m = model(parent, "MossTop")
	deco(m, "Moss", Vector3.new(sx + 0.5, 0.6, sz + 0.5), cf * CFrame.new(0, 0.2, 0), MOSS, GRASS)
	local rng = TerrainShape.rng(seed * 97 + 13)
	for i = 1, vines or 4 do
		local length = rng.range(1.4, 4.4)
		local side = if sides == "Z" then i % 2 * 2 elseif sides == "X" then i % 2 * 2 + 1 else i % 4

		local along = rng.range(-0.4, 0.4)
		local at = if side == 0
			then Vector3.new(along * sx, 0, -sz / 2 - 0.36 - i * 0.004)
			elseif side == 1 then Vector3.new(sx / 2 + 0.36 + i * 0.004, 0, along * sz)
			elseif side == 2 then Vector3.new(along * sx, 0, sz / 2 + 0.36 + i * 0.004)
			else Vector3.new(-sx / 2 - 0.36 - i * 0.004, 0, along * sz)
		local wide = rng.range(0.5, 1.1)
		deco(
			m,
			"Vine",
			if side % 2 == 0 then Vector3.new(wide, length, 0.35) else Vector3.new(0.35, length, wide),
			cf * CFrame.new(at.X, 0.32 - (i % 3) * 0.1 - length / 2, at.Z),
			MOSS2,
			GRASS
		)
	end
end

-- 웃는 돌 얼굴 부조. cf = 얼굴 가운데 앞면 (-Z가 앞), k = 크기
local function face(parent: Instance, cf: CFrame, k: number)
	local m = model(parent, "StoneFace")
	local function bit(name: string, x: number, y: number, sx: number, sy: number, sz: number, color: Color3, material)
		deco(
			m,
			name,
			Vector3.new(sx, sy, sz) * k,
			cf * CFrame.new(x * k, y * k, -sz * k / 2 + (if material then -0.02 else 0.12)),
			color,
			material
		)
	end
	bit("Brow", 0, 1.35, 4.2, 0.55, 0.9, DARK)
	bit("Nose", 0, 0.2, 0.8, 1.7, 0.8, DARK)
	bit("Lip", 0, -1.35, 2.3, 0.4, 0.55, DARK)
	for _, side in { -1, 1 } do
		bit("Socket", side * 1.25, 0.55, 1.3, 0.95, 0.35, DARK)
		bit("Eye", side * 1.25, 0.55, 0.75, 0.5, 0.55, JADE, NEON)
		bit("Cheek", side * 1.45, -1, 0.55, 0.7, 0.45, DARK)
	end
end

-- 매달린 등불. top = 줄을 맨 자리, drop = 줄 길이
local function lantern(parent: Instance, top: Vector3, drop: number, range: number, brightness: number)
	local m = model(parent, "Lantern")
	local at = top - Vector3.new(0, drop, 0)
	rod(m, "Cord", top, at, 0.16, DARK, WOOD)
	deco(m, "Cap", Vector3.new(1.7, 0.3, 1.7), CFrame.new(at), TIMBER, WOOD)
	local glow = deco(m, "Glow", Vector3.new(1.1, 1.5, 1.1), CFrame.new(at - Vector3.new(0, 0.9, 0)), FLAME, NEON)
	deco(m, "Foot", Vector3.new(1.5, 0.25, 1.5), CFrame.new(at - Vector3.new(0, 1.75, 0)), TIMBER, WOOD)
	for _, x in { -0.62, 0.62 } do
		for _, z in { -0.62, 0.62 } do
			deco(m, "Frame", Vector3.new(0.16, 1.5, 0.16), CFrame.new(at + Vector3.new(x, -0.88, z)), TIMBER, WOOD)
		end
	end
	light(glow, range, brightness, true)
	return m
end

-- 돌 화로. 실내는 늘, 바깥은 밤에 빛난다
local function brazier(parent: Instance, base: Vector3, always: boolean?)
	local m = model(parent, "Brazier")
	disc(m, "Stem", up(base, 1), 1.2, 2.4, { Color = DARK, Material = SLATE })
	disc(m, "Bowl", up(base, 2.5), 3, 0.9, { Color = STONE2, Material = SLATE })
	local coal = disc(m, "Coal", up(base, 2.98), 2.2, 0.3, trim({ Color = FLAME, Material = NEON }))
	local fire = Instance.new("Fire")
	fire.Size = 3.5
	fire.Heat = 5
	fire.Parent = coal
	light(coal, 22, 1, always)
end

-- 무너진 돌기둥
local function column(parent: Instance, base: Vector3, h: number, seed: number)
	local m = model(parent, "Column")
	put(m, "Plinth", Vector3.new(4, 1, 4), CFrame.new(up(base, 0.1)), DARK)
	local y, i = 0.6, 0
	while y < h do
		i += 1
		local tall = math.min(3, h - y)
		put(
			m,
			"Drum",
			Vector3.new(2.7 - (i % 2) * 0.25, tall, 2.7 - (i % 2) * 0.25),
			CFrame.new(up(base, y + tall / 2)) * CFrame.Angles(0, (seed * 7 + i * 5) % 9 * 0.05, 0),
			if i % 2 == 0 then STONE2 else STONE
		)
		y += tall
	end
	if h > 10 then
		put(m, "Capital", Vector3.new(4, 1.2, 4), CFrame.new(up(base, h + 0.6)), STONE)
		moss(m, CFrame.new(up(base, h + 1.2)), 4, 4, seed, 4)
	else
		moss(m, CFrame.new(up(base, h)), 2.4, 2.4, seed, 3)
	end
end

---------------------------------------------------------------------------
-- 방 껍데기: 바닥, 문이 뚫린 벽 4면, 천장
---------------------------------------------------------------------------
local WALL = L.ROOM_WALL
local function shell(parent: Instance, room, wallColor: Color3, floorColor: Color3)
	local c = O + room.center
	local hx, hz, y0, y1 = room.half.X, room.half.Z, room.floor, room.floor + room.height
	block(parent, "Floor", {
		Size = Vector3.new((hx + WALL) * 2 - 0.2, 2, (hz + WALL) * 2 - 0.2),
		CFrame = CFrame.new(c.X, y0 - 1, c.Z),
		Color = floorColor,
		Material = COBBLE,
	})
	block(parent, "Ceiling", {
		Size = Vector3.new((hx + WALL) * 2 + 1, 2, (hz + WALL) * 2 + 1),
		CFrame = CFrame.new(c.X, y1 + 1, c.Z),
		Color = DARK,
		Material = SLATE,
	})
	local sides = {
		N = { alongX = true, fixed = -hz - WALL / 2, reach = hx + WALL },
		S = { alongX = true, fixed = hz + WALL / 2, reach = hx + WALL },
		W = { alongX = false, fixed = -hx - WALL / 2, reach = hz },
		E = { alongX = false, fixed = hx + WALL / 2, reach = hz },
	}
	for name, side in sides do
		local function segment(from: number, to: number, bottom: number, top: number)
			if to - from < 0.05 then
				return
			end
			local mid, length = (from + to) / 2, to - from
			block(parent, "Wall" .. name, {
				Size = if side.alongX
					then Vector3.new(length, top - bottom, WALL)
					else Vector3.new(WALL, top - bottom, length),
				CFrame = CFrame.new(
					c.X + (if side.alongX then mid else side.fixed),
					(bottom + top) / 2,
					c.Z + (if side.alongX then side.fixed else mid)
				),
				Color = wallColor,
				Material = SLATE,
			})
		end
		local from = -side.reach
		for _, door in room.doors do
			if door.side == name then
				segment(from, door.at - door.width / 2, y0 - 1.5, y1)
				segment(door.at - door.width / 2, door.at + door.width / 2, y0 + L.DOOR_HEIGHT, y1)
				from = door.at + door.width / 2
				-- 문틀
				local out = side.fixed + (if side.fixed > 0 then 1 else -1) * 0.7
				for _, s in { -1, 1 } do
					local at = door.at + s * (door.width / 2 + 0.62)
					block(parent, "DoorPost", {
						Size = if side.alongX then Vector3.new(1.5, 11.4, 1.6) else Vector3.new(1.6, 11.4, 1.5),
						CFrame = CFrame.new(
							c.X + (if side.alongX then at else out),
							y0 + 4.2,
							c.Z + (if side.alongX then out else at)
						),
						Color = DARK,
						Material = SLATE,
					})
				end
				block(parent, "Lintel", {
					Size = if side.alongX
						then Vector3.new(door.width + 4.4, 1.8, 2)
						else Vector3.new(2, 1.8, door.width + 4.4),
					CFrame = CFrame.new(
						c.X + (if side.alongX then door.at else out),
						y0 + L.DOOR_HEIGHT + 0.8,
						c.Z + (if side.alongX then out else door.at)
					),
					Color = STONE,
					Material = SLATE,
				})
			end
		end
		segment(from, side.reach, y0 - 1.5, y1)
	end
	return c, y0, y1
end

-- 벽 무늬 띠 (손이 안 닿는 높이)
local function frieze(parent: Instance, room, y: number)
	local c = O + room.center
	local hx, hz = room.half.X, room.half.Z
	for _, side in { -1, 1 } do
		deco(parent, "Frieze", Vector3.new(hx * 2, 1.4, 0.3), CFrame.new(c.X, y, c.Z + side * (hz - 0.1)), RUST)
		deco(parent, "Frieze", Vector3.new(0.3, 1.4, hz * 2 - 0.6), CFrame.new(c.X + side * (hx - 0.1), y, c.Z), RUST)
		local k = -hx + 3
		while k < hx - 2 do
			deco(
				parent,
				"Glyph",
				Vector3.new(1.1, 0.8, 0.3),
				CFrame.new(c.X + k, y, c.Z + side * (hz - 0.25)),
				GOLD,
				Enum.Material.Metal
			)
			k += 4
		end
	end
end

---------------------------------------------------------------------------
-- 산 위 대신전
---------------------------------------------------------------------------
local ROOM = {}
for _, room in L.ROOMS do
	ROOM[room.id] = room
end

local function buildTemple(geometry: Instance)
	local zone = folder(geometry, "Temple")
	local room = ROOM.Temple
	local c, y0, y1 = shell(zone, room, STONE, STONE2)
	frieze(zone, room, y0 + 13)

	-- 안: 기둥 4개에 등불, 제단 위 황금 석상, 붉은 양탄자
	for _, x in { -13, 13 } do
		for _, z in { -8, 8 } do
			local at = Vector3.new(c.X + x, y0, c.Z + z)
			put(zone, "PillarFoot", Vector3.new(4, 1, 4), CFrame.new(up(at, 0.5)), DARK)
			put(zone, "Pillar", Vector3.new(2.8, room.height - 1, 2.8), CFrame.new(up(at, room.height / 2)), STONE)
			put(zone, "PillarTop", Vector3.new(4, 1.2, 4), CFrame.new(up(at, room.height - 0.6)), DARK)
			local inward = if x < 0 then 1 else -1
			rod(zone, "LampArm", up(at, 11), up(at, 11) + Vector3.new(inward * 4.2, 0, 0), 0.3, TIMBER)
			lantern(zone, up(at, 11) + Vector3.new(inward * 4, 0, 0), 1.2, 24, 1.1)
		end
	end
	for _, x in { -20, 20 } do
		lantern(zone, Vector3.new(c.X + x, y1, c.Z), 6, 22, 0.9)
	end
	deco(zone, "Carpet", Vector3.new(6, 0.3, 26), CFrame.new(c.X, y0 + 0.07, c.Z + 5), RUST, Enum.Material.Fabric)
	deco(zone, "CarpetTrim", Vector3.new(7, 0.2, 27), CFrame.new(c.X, y0 + 0.01, c.Z + 5), GOLD, Enum.Material.Fabric)
	local altar = Vector3.new(c.X, y0, c.Z - 13)
	put(zone, "AltarStep", Vector3.new(10, 1, 7), CFrame.new(up(altar, 0.5)), DARK)
	put(zone, "Altar", Vector3.new(7, 1.6, 5), CFrame.new(up(altar, 1.8)), STONE)
	local golden = Enum.Material.Metal
	put(zone, "IdolBody", Vector3.new(3, 2.6, 2.4), CFrame.new(up(altar, 3.9)), GOLD, golden)
	put(zone, "IdolHead", Vector3.new(3.8, 3, 3), CFrame.new(up(altar, 6.7)), GOLD, golden)
	face(zone, CFrame.new(up(altar, 6.6) + Vector3.new(0, 0, 1.5)) * CFrame.Angles(0, math.pi, 0), 0.75)
	for i = -2, 2 do
		local h = 2.4 - math.abs(i) * 0.5
		deco(
			zone,
			"Crown",
			Vector3.new(0.6, h, 0.4),
			CFrame.new(up(altar, 8.1 + h / 2) + Vector3.new(i * 0.7, 0, 0)),
			RUST
		)
	end
	for _, x in { -6.6, 6.6 } do
		brazier(zone, altar + Vector3.new(x, 0, 3.4), true)
	end

	-- 밖: 위로 갈수록 좁아지는 단, 큰 얼굴, 이끼 지붕
	local roof = y1 + 2
	moss(zone, CFrame.new(c.X, roof, c.Z), 57, 41, 3, 16)
	put(zone, "Tier2", Vector3.new(38, 9, 25), CFrame.new(c.X, roof + 4.5, c.Z - 2), STONE2)
	put(zone, "Tier2Band", Vector3.new(38.8, 1.2, 25.8), CFrame.new(c.X, roof + 6.8, c.Z - 2), RUST)
	put(zone, "Tier2Roof", Vector3.new(42, 1.6, 29), CFrame.new(c.X, roof + 9.8, c.Z - 2), DARK)
	moss(zone, CFrame.new(c.X, roof + 10.6, c.Z - 2), 42, 29, 5, 14)
	put(zone, "Tier3", Vector3.new(20, 7, 13), CFrame.new(c.X, roof + 14, c.Z - 3), STONE)
	put(zone, "Tier3Roof", Vector3.new(24, 1.4, 17), CFrame.new(c.X, roof + 18.2, c.Z - 3), DARK)
	moss(zone, CFrame.new(c.X, roof + 18.9, c.Z - 3), 24, 17, 7, 10)
	face(zone, CFrame.new(c.X, roof + 3.6, c.Z + 10.5) * CFrame.Angles(0, math.pi, 0), 1.9)
	face(zone, CFrame.new(c.X, roof + 14, c.Z + 3.5) * CFrame.Angles(0, math.pi, 0), 1.3)
	for _, x in { -14.5, 14.5 } do
		put(zone, "TierBlock", Vector3.new(5, 7, 5), CFrame.new(c.X + x, roof + 3.5, c.Z + 13), STONE)
		moss(zone, CFrame.new(c.X + x, roof + 7, c.Z + 13), 5, 5, math.floor(x), 5)
	end
	for _, x in { -11, 11 } do
		brazier(zone, ground(x, -92))
	end
end

---------------------------------------------------------------------------
-- 돌계단과 석상 길
---------------------------------------------------------------------------
local function buildStairs(geometry: Instance)
	local zone = folder(geometry, "Stairs")
	local s = L.STAIR
	local a, b = O + Vector3.new(0, s.y0, s.z0), O + Vector3.new(0, s.y1, s.z1)
	-- 걷는 면은 매끈한 비탈 하나 (보이지 않음), 디딤판은 보이기만 한다
	block(zone, "Ramp", {
		Size = Vector3.new(s.width - 2, 1, (b - a).Magnitude + 1.4),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.5, 0),
		Transparency = 1,
		CastShadow = false,
	})
	local rise, run = (s.y1 - s.y0) / s.steps, (s.z0 - s.z1) / s.steps
	for i = 1, s.steps do
		local top = s.y0 + (i - 0.5) * rise
		local z = s.z0 - (i - 0.5) * run
		local part = put(
			zone,
			"Step",
			Vector3.new(s.width - 2, 2.6, run + 0.02),
			CFrame.new(O + Vector3.new(0, top - 1.3, z)),
			if i % 2 == 0 then STONE else STONE2,
			COBBLE
		)
		part.CanCollide = false
		if i % 3 == 0 then
			local side = if i % 2 == 0 then -1 else 1
			deco(
				zone,
				"StepMoss",
				Vector3.new(3.4, 0.3, run - 0.2),
				CFrame.new(O + Vector3.new(side * (4 + i % 5), top + 0.02, z)),
				MOSS,
				GRASS
			)
		end
	end
	-- 옆 난간벽: 네 단으로 올라간다
	for _, side in { -1, 1 } do
		for k = 0, 3 do
			local z = s.z0 - 5 - k * 10
			local top = s.y0 + 5 + k * 5 + 2.4
			put(
				zone,
				"SideWall",
				Vector3.new(2.6, 9, 10.2),
				CFrame.new(O + Vector3.new(side * (s.width / 2 + 0.4), top - 4.5, z)),
				if k % 2 == 0 then STONE2 else STONE
			)
			moss(
				zone,
				CFrame.new(O + Vector3.new(side * (s.width / 2 + 0.4), top, z)),
				2.6,
				9.4,
				k * 3 + side + 9,
				5,
				"X"
			)
		end
	end
	for i, c in L.GUARDIANS do
		local base = ground(c.X, c.Z)
		put(zone, "GuardianBase", Vector3.new(10, 3, 9), CFrame.new(up(base, 0.6)), DARK)
		put(zone, "GuardianHead", Vector3.new(8.4, 10, 7), CFrame.new(up(base, 7)), STONE)
		put(zone, "GuardianHat", Vector3.new(9.6, 2, 8.2), CFrame.new(up(base, 13)), RUST)
		moss(zone, CFrame.new(up(base, 14)), 9.6, 8.2, i + 20, 8)
		face(zone, CFrame.new(up(base, 6.8) + Vector3.new(0, 0, 3.5)) * CFrame.Angles(0, math.pi, 0), 1.7)
	end
end

local function buildIdols(geometry: Instance)
	local zone = folder(geometry, "Idols")
	for i, idol in L.IDOLS do
		local m = model(zone, "Idol" .. i)
		local cf = CFrame.new(ground(idol.position.X, idol.position.Z)) * CFrame.Angles(0, idol.yaw, 0)
		local tall = 5 + (i % 3) * 1.2
		put(m, "Base", Vector3.new(7, 2, 6.4), cf * CFrame.new(0, 0.5, 0), DARK)
		put(m, "Body", Vector3.new(4.6, tall, 3.8), cf * CFrame.new(0, 1.5 + tall / 2, 0), STONE2)
		put(m, "Head", Vector3.new(5.6, 4.6, 4.8), cf * CFrame.new(0, 3.8 + tall, 0), STONE)
		face(m, cf * CFrame.new(0, 3.7 + tall, -2.4), 1.15)
		put(m, "Hat", Vector3.new(6.6, 1.1, 5.8), cf * CFrame.new(0, 6.65 + tall, 0), if i % 2 == 0 then RUST else DARK)
		moss(m, cf * CFrame.new(0, 7.2 + tall, 0), 6.6, 5.8, i + 40, 6)
		for _, side in { -1, 1 } do
			put(
				m,
				"Arm",
				Vector3.new(1.1, tall * 0.7, 2.6),
				cf * CFrame.new(side * 2.75, 1.7 + tall * 0.42, -0.5),
				DARK
			)
			deco(m, "Hand", Vector3.new(1.7, 1, 0.9), cf * CFrame.new(side * 1.1, 1.9 + tall * 0.35, -2.2), DARK)
		end
		deco(m, "Gem", Vector3.new(1, 1, 0.5), cf * CFrame.new(0, 1.8 + tall * 0.72, -1.95), JADE, NEON)
	end
	local columns = folder(geometry, "Columns")
	for i, col in L.COLUMNS do
		column(columns, ground(col.position.X, col.position.Z), col.height, i)
	end
end

---------------------------------------------------------------------------
-- 보물 창고 (산허리에 반쯤 묻힌 돌집)
---------------------------------------------------------------------------
local function buildTreasury(geometry: Instance)
	local zone = folder(geometry, "Treasury")
	local room = ROOM.Treasury
	local c, y0, y1 = shell(zone, room, STONE2, DARK)
	frieze(zone, room, y0 + 11.6)
	moss(zone, CFrame.new(c.X, y1 + 2, c.Z), 45, 37, 11, 14)
	put(zone, "Pediment", Vector3.new(20, 5, 3), CFrame.new(c.X, y1 + 4.5, c.Z + 17), STONE)
	face(zone, CFrame.new(c.X, y1 + 4.4, c.Z + 18.5) * CFrame.Angles(0, math.pi, 0), 1.1)
	moss(zone, CFrame.new(c.X, y1 + 7, c.Z + 17), 20, 3, 12, 8)
	for _, x in { -12, 12 } do
		brazier(zone, ground(-140 + x, -100))
	end

	-- 가운데 금화 더미와 보석
	local pile = Vector3.new(c.X, y0, c.Z - 3)
	local coin = Enum.Material.Metal
	for i, tier in { { 8.4, 0.5 }, { 6.4, 0.6 }, { 4.4, 0.7 }, { 2.4, 0.7 } } do
		local y = ({ 0.25, 0.8, 1.45, 2.15 })[i]
		disc(zone, "Gold" .. i, up(pile, y), tier[1], tier[2], {
			Color = if i % 2 == 0 then GOLD else GOLD:Lerp(RUST, 0.18),
			Material = coin,
		})
	end
	local gems = { JADE, Color3.fromRGB(240, 90, 110), Color3.fromRGB(110, 160, 250), Color3.fromRGB(250, 240, 200) }
	for i = 1, 22 do
		local a = i * 2.4
		local r = 0.6 + (i % 6) * 0.62
		local y = ({ 2.6, 2.6, 1.9, 1.9, 1.2, 0.6 })[i % 6 + 1]
		local at = CFrame.new(up(pile, y) + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			* CFrame.Angles(a, a * 2, 0)
		if i % 4 == 0 then
			deco(zone, "Gem", Vector3.one * 0.7, at, gems[i / 4 % #gems + 1], Enum.Material.SmoothPlastic)
		else
			make(
				"Part",
				zone,
				"Coin",
				trim({ Size = Vector3.new(0.16, 0.95, 0.95), CFrame = at, Color = GOLD, Material = coin }),
				Enum.PartType.Cylinder
			)
		end
	end
	for _, o in { { -12, -8 }, { 12, -8 }, { -12, 7 }, { 12, 7 }, { 0, 8 } } do
		lantern(zone, Vector3.new(c.X + o[1], y1, c.Z + o[2]), 4.5, 23, 1.1)
	end
	-- 천장 들보와 벽 선반
	for _, x in { -12, 0, 12 } do
		put(zone, "Beam", Vector3.new(1.4, 1.4, 31.6), CFrame.new(c.X + x, y1 - 0.75, c.Z), TIMBER, WOOD)
	end
	for _, x in { -11, 11 } do
		deco(zone, "Shelf", Vector3.new(9, 0.4, 1.6), CFrame.new(c.X + x, y0 + 7, c.Z - 15.1), TIMBER, PLANKS)
		for k = -1, 1 do
			local at = Vector3.new(c.X + x + k * 2.8, y0 + 8, c.Z - 15)
			ball(
				zone,
				"ShelfJar",
				trim({ Size = Vector3.one * 1.6, CFrame = CFrame.new(at), Color = CLAY, Material = SLATE })
			)
			disc(
				zone,
				"ShelfJarNeck",
				up(at, 0.9),
				0.9,
				0.6,
				trim({ Color = if k == 0 then GOLD else STONE, Material = SLATE })
			)
		end
	end
end

---------------------------------------------------------------------------
-- 큰 폭포와 뒤쪽 등불 동굴
---------------------------------------------------------------------------
local function mist(parent: Instance, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate
	e.Lifetime = NumberRange.new(1.2, 2.2)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Size = NumberSequence.new(2.4, 5)
	e.Transparency = NumberSequence.new(0.72, 1)
	e.Color = ColorSequence.new(FOAM)
	e.LightInfluence = 1
	e.Parent = parent
end

-- 물줄기: 폭이 다른 반투명 줄 여러 겹. 지나갈 수 있다 (z가 커질수록 앞)
local function curtain(
	parent: Instance,
	x: number,
	z: number,
	width: number,
	bottom: number,
	top: number,
	strips: number
)
	local m = model(parent, "Waterfall")
	local h, y = top - bottom, (top + bottom) / 2
	local sheet = deco(
		m,
		"Sheet",
		Vector3.new(width, h, 0.5),
		CFrame.new(O + Vector3.new(x, y, z)),
		WATER,
		Enum.Material.SmoothPlastic
	)
	sheet.Transparency = 0.42
	for i = 1, strips do
		local t = (i - 0.5) / strips - 0.5
		local tall = h * (0.55 + (i * 37 % 10) * 0.045)
		local strip = deco(
			m,
			"Streak",
			Vector3.new(width / strips * (0.3 + (i % 3) * 0.12), tall, 0.3),
			CFrame.new(
				O + Vector3.new(x + t * width, if i % 2 == 0 then top - tall / 2 else bottom + tall / 2, z + 0.5)
			),
			FOAM,
			Enum.Material.SmoothPlastic
		)
		strip.Transparency = 0.35
	end
	for i = 0, math.max(2, math.floor(width / 3)) do
		local fx = x - width / 2 + i * 3
		local foam = ellipsoid(
			m,
			"Foam",
			Vector3.new(4, 1.8 + (i % 2) * 0.6, 3.4),
			CFrame.new(O + Vector3.new(fx, math.max(bottom, L.WATER_LEVEL) + 0.2, z + 1 + (i % 2))),
			FOAM,
			Enum.Material.SmoothPlastic
		)
		foam.Transparency = 0.25
		if i % 3 == 1 then
			mist(foam, 6)
		end
	end
	return m
end

local function buildFalls(geometry: Instance)
	local zone = folder(geometry, "Falls")
	local F = L.FALLS
	local cx, cz = F.center.X, F.center.Z
	-- 동굴 위 바위산: 층층이 쌓은 바위 (지형은 속이 빈 곳을 못 만들어 바위로 덮는다)
	local layers = {
		{ y0 = 18.8, y1 = 27, x = 60, front = -100.5 },
		{ y0 = 27, y1 = 36, x = 56, front = -102.5 },
		{ y0 = 36, y1 = F.top, x = 50, front = -101 },
	}
	for i, layer in layers do
		local back = -164
		put(
			zone,
			"Rock" .. i,
			Vector3.new(layer.x, layer.y1 - layer.y0, layer.front - back),
			CFrame.new(O + Vector3.new(cx, (layer.y0 + layer.y1) / 2, (layer.front + back) / 2)),
			if i == 2 then CLIFF:Lerp(DARK, 0.4) else CLIFF
		)
	end
	-- 앞면의 울퉁불퉁한 바위 (물줄기 양옆)
	local rng = TerrainShape.rng(4242)
	for _, side in { -1, 1 } do
		for k = 0, 8 do
			local s = Vector3.new(rng.range(8, 13), rng.range(8, 13), rng.range(7, 10))
			local x = cx + side * (F.width / 2 + 5 + rng.range(0, 11))
			local y = 18 + k * 2.6
			crag(
				zone,
				"Crag",
				s,
				CFrame.new(O + Vector3.new(x, y, cz - 3 - rng.range(0, 2)))
					* CFrame.Angles(rng.range(-0.2, 0.2), rng.range(-0.6, 0.6), rng.range(-0.2, 0.2)),
				CLIFF:Lerp(if k % 2 == 0 then STONE else DARK, rng.range(0.1, 0.5)),
				k + side + 1
			)
		end
		-- 처마를 받치는 바위 기둥 (길은 서쪽에서 물줄기 뒤로 들어온다)
		if side > 0 then
			crag(
				zone,
				"RockFoot",
				Vector3.new(9, 22, 10),
				CFrame.new(O + Vector3.new(cx + 25, 9, cz - 6)) * CFrame.Angles(0, 0.2, 0),
				CLIFF,
				1
			)
		end
	end
	for i, o in { { -16, -8, 14 }, { 15, -10, 16 }, { 0, -30, 40 }, { -14, -46, 18 }, { 16, -44, 16 } } do
		moss(zone, CFrame.new(O + Vector3.new(cx + o[1], F.top, cz + o[2])), o[3], 10, i + 60, 5)
	end
	local stream = deco(
		zone,
		"Stream",
		Vector3.new(F.width - 4, 0.8, 40),
		CFrame.new(O + Vector3.new(cx, F.top + 0.5, cz - 21)),
		WATER,
		Enum.Material.SmoothPlastic
	)
	stream.Transparency = 0.2
	curtain(zone, cx, cz, F.width, L.WATER_LEVEL, F.top + 0.6, 13)
	-- 폭포 소리는 가까이에서만 들린다
	local spring =
		deco(zone, "FallsSound", Vector3.one, CFrame.new(O + Vector3.new(cx, 4, cz)), FOAM, Enum.Material.SmoothPlastic)
	spring.Transparency = 1
	local sound = Instance.new("Sound")
	sound.Name = "Roar"
	sound.SoundId = "rbxassetid://9120551109"
	sound.Volume = 0.35
	sound.Looped = true
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 14
	sound.RollOffMaxDistance = 95
	sound.Playing = true
	sound.Parent = spring

	-- 동굴 안
	local cave = folder(geometry, "Cave")
	local room = ROOM.Cave
	local c, y0, y1 = shell(cave, room, CLIFF:Lerp(DARK, 0.45), DARK)
	local hx, hz = room.half.X, room.half.Z
	for i = 1, 26 do -- 벽 위쪽의 울퉁불퉁한 바위
		local side = if sides == "Z" then i % 2 * 2 elseif sides == "X" then i % 2 * 2 + 1 else i % 4

		local t = rng.range(-0.9, 0.9)
		local at = if side == 0
			then Vector3.new(t * hx, 0, -hz)
			elseif side == 1 then Vector3.new(hx, 0, t * hz)
			elseif side == 2 then Vector3.new(-hx, 0, t * hz)
			else Vector3.new(if t < 0 then -hx + 4 else hx - 4, 0, hz)
		crag(
			cave,
			"WallRock",
			Vector3.new(rng.range(4, 7), rng.range(3, 6), rng.range(3, 5)),
			CFrame.new(c.X + at.X, y0 + rng.range(9, 14), c.Z + at.Z)
				* CFrame.Angles(rng.range(-0.3, 0.3), rng.range(0, 3), rng.range(-0.3, 0.3)),
			CLIFF:Lerp(DARK, rng.range(0.2, 0.8)),
			i
		)
	end
	for i = 1, 16 do -- 종유석
		local x = -13.5 + (i % 4) * 9 + rng.range(-2, 2)
		local z = -15 + math.floor((i - 1) / 4) * 10 + rng.range(-2, 2)
		local long = rng.range(1.6, 3.6)
		for k = 0, 2 do
			disc(
				cave,
				"Stalactite",
				Vector3.new(c.X + x, y1 - long * (k + 0.5) / 2.4, c.Z + z),
				1.9 - k * 0.6,
				long / 2.2,
				trim({ Color = CLIFF:Lerp(DARK, 0.3 + (i % 3) * 0.2), Material = SLATE })
			)
		end
	end
	-- 천장을 가로지르는 등불 줄 두 개
	for _, line in { { -15, 16, 14, -16 }, { 15, 15, -14, -14 } } do
		local a = Vector3.new(c.X + line[1], y1 - 2.2, c.Z + line[2])
		local b = Vector3.new(c.X + line[3], y1 - 2.2, c.Z + line[4])
		local prev = a
		for k = 1, 8 do
			local t = k / 8
			local at = a:Lerp(b, t) - Vector3.new(0, 8 * t * (1 - t) * 0.8, 0)
			rod(cave, "Rope", prev, at, 0.18, ROPE, Enum.Material.Fabric)
			if k == 2 or k == 6 or (k == 4 and line[1] < 0) then
				lantern(cave, at, 0.7, 22, 1.1)
			end
			prev = at
		end
	end
	-- 빛나는 샘
	local pool = Vector3.new(c.X + 9, y0, c.Z - 7)
	disc(cave, "PoolRim", up(pool, 0.12), 10.4, 0.5, { Color = STONE2, Material = SLATE })
	local shine = disc(
		cave,
		"PoolWater",
		up(pool, 0.4),
		8.8,
		0.3,
		trim({ Color = Color3.fromRGB(70, 200, 200), Material = NEON })
	)
	shine.Transparency = 0.25
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(110, 230, 220)
	glow.Range = 14
	glow.Brightness = 0.7
	glow.Shadows = false
	glow.Parent = shine
	for i = 1, 6 do -- 빛나는 버섯
		local a = i * 1.05
		local at = pool + Vector3.new(math.cos(a) * 5.7, 0, math.sin(a) * 5.7)
		disc(cave, "MushroomStem", up(at, 0.5), 0.35, 1, trim({ Color = FOAM, Material = SLATE }))
		disc(cave, "MushroomCap", up(at, 1.05), 1.3, 0.35, trim({ Color = JADE, Material = NEON }))
	end
end

---------------------------------------------------------------------------
-- 수로 아치
---------------------------------------------------------------------------
local function buildAqueduct(geometry: Instance)
	local zone = folder(geometry, "Aqueduct")
	local A = L.AQUEDUCT
	local top, d = A.top, A.depth
	for i, x in A.pillars do
		local bottom = math.min(L.groundHeight(x, A.z), 0) - 3
		put(
			zone,
			"Pillar",
			Vector3.new(6, top - 7 - bottom, d),
			CFrame.new(O + Vector3.new(x, (top - 7 + bottom) / 2, A.z)),
			if i % 2 == 0 then STONE2 else STONE
		)
		put(zone, "PillarFoot", Vector3.new(8, 3, d + 2), CFrame.new(O + Vector3.new(x, 0.3, A.z)), DARK)
		put(zone, "Shoulder", Vector3.new(10.5, 3.4, d + 0.6), CFrame.new(O + Vector3.new(x, top - 7.2, A.z)), STONE2)
		for _, side in { -1, 1 } do
			local turn = if side > 0 then 0 else math.pi
			face(zone, CFrame.new(O + Vector3.new(x, 10.5, A.z - side * d / 2)) * CFrame.Angles(0, turn, 0), 0.95)
		end
	end
	local x0, x1 = A.pillars[1] - 8, A.pillars[#A.pillars] + 22
	put(
		zone,
		"Channel",
		Vector3.new(x1 - x0, 5.6, d - 0.5),
		CFrame.new(O + Vector3.new((x0 + x1) / 2, top - 2.8, A.z)),
		STONE
	)
	put(
		zone,
		"ChannelBand",
		Vector3.new(x1 - x0 - 3, 1, d + 0.2),
		CFrame.new(O + Vector3.new((x0 + x1) / 2, top - 1.6, A.z)),
		RUST
	)
	for i = 1, #A.pillars - 1 do
		local mid = (A.pillars[i] + A.pillars[i + 1]) / 2
		-- 물이 넘쳐흐르는 홈
		deco(
			zone,
			"Spout",
			Vector3.new(9.4, 0.7, d + 1.6),
			CFrame.new(O + Vector3.new(mid, top + 0.1, A.z)),
			WATER,
			Enum.Material.SmoothPlastic
		)
		curtain(zone, mid, A.z + d / 2 + 0.7, 9, L.WATER_LEVEL, top, 5)
	end
	for i, x in { x0 + 5, 142, 162, 182, 196 } do
		moss(zone, CFrame.new(O + Vector3.new(x, top, A.z)), 8, d - 0.5, i + 80, 7)
	end
end

---------------------------------------------------------------------------
-- 항아리 마당
---------------------------------------------------------------------------
local function bigJar(parent: Instance, base: Vector3, k: number, tipped: boolean?)
	local m = model(parent, "BigJar")
	local cf = CFrame.new(base)
		* (if tipped then CFrame.new(0, 2.1 * k, 0) * CFrame.Angles(0, 0.7, 1.35) else CFrame.new())
	local lift = if tipped then -2.2 * k else 0
	local function ring(name: string, y: number, dia: number, h: number, color: Color3, solid: boolean?)
		local props = {
			Size = Vector3.new(h, dia, dia) * k,
			CFrame = cf * CFrame.new(0, y * k + lift, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = color,
			Material = SLATE,
		}
		make("Part", m, name, if solid then props else trim(props), Enum.PartType.Cylinder)
	end
	ring("Foot", 0.4, 2.4, 0.9, CLAY, true)
	ball(m, "Belly", {
		Size = Vector3.one * 4.6 * k,
		CFrame = cf * CFrame.new(0, 2.5 * k + lift, 0),
		Color = CLAY,
		Material = SLATE,
	})
	ring("Stripe", 2.5, 4.72, 0.5, Color3.fromRGB(240, 220, 180))
	ring("Stripe2", 3.4, 4.32, 0.25, RUST)
	ring("Neck", 4.7, 2.3, 1, CLAY, true)
	ring("Rim", 5.2, 3, 0.45, Color3.fromRGB(240, 220, 180))
	ring("Hole", 5.42, 2, 0.3, Color3.fromRGB(50, 36, 28))
end

local function buildPottery(geometry: Instance)
	local zone = folder(geometry, "Pottery")
	-- 둥근 가마
	local k = ground(L.KILN.X, L.KILN.Z)
	for i, tier in { { 9.6, 3 }, { 8.4, 2 }, { 6.4, 1.8 }, { 4, 1.4 } } do
		local y = ({ 1.3, 3.8, 5.7, 7.3 })[i]
		disc(zone, "Kiln" .. i, up(k, y), tier[1], tier[2], {
			Color = if i % 2 == 0 then CLAY:Lerp(DARK, 0.3) else CLAY,
			Material = COBBLE,
		})
	end
	disc(zone, "Chimney", up(k, 9), 2, 2.6, { Color = DARK, Material = COBBLE })
	put(zone, "KilnMouth", Vector3.new(1, 3, 4), CFrame.new(up(k, 1.6) + Vector3.new(4.6, 0, 0)), DARK)
	local ember =
		deco(zone, "Ember", Vector3.new(0.4, 1.8, 2.6), CFrame.new(up(k, 1.5) + Vector3.new(5, 0, 0)), FLAME, NEON)
	light(ember, 16, 1, true)
	for i, at in L.BIG_JARS do
		bigJar(zone, ground(at.X, at.Z), 0.95 + (i % 2) * 0.25, i == 3)
	end
	for i, wall in L.POTTERY_WALLS do
		local n = math.floor(wall.length / 3.5)
		for j = 1, n do
			local along = (j - (n + 1) / 2) * 3.5
			local h = 3 + ((i * 3 + j * 5) % 4) * 1.5
			local lx = wall.center.X + math.cos(wall.yaw) * along
			local lz = wall.center.Z - math.sin(wall.yaw) * along
			local cf = CFrame.new(ground(lx, lz)) * CFrame.Angles(0, wall.yaw, 0)
			put(
				zone,
				"RuinWall",
				Vector3.new(3.45, h + 1, 2),
				cf * CFrame.new(0, h / 2 - 0.5, 0),
				if j % 2 == 0 then STONE else STONE2
			)
			moss(zone, cf * CFrame.new(0, h, 0), 3.2, 2, i * 10 + j, 2, "Z")
		end
	end
end

---------------------------------------------------------------------------
-- 큰 나무
---------------------------------------------------------------------------
local function buildGiantTree(geometry: Instance)
	local zone = folder(geometry, "GiantTree")
	local g = L.GIANT_TREE
	local base = ground(g.center.X, g.center.Z)
	local bark = Color3.fromRGB(112, 80, 54)
	rod(zone, "Trunk", up(base, -2), up(base, 20), g.radius * 2, bark, WOOD, true)
	rod(zone, "TrunkTop", up(base, 18), up(base, 40), g.radius * 1.5, bark, WOOD, true)
	for i = 1, 8 do
		-- 판처럼 넓게 뻗은 뿌리
		local a = i * math.pi / 4 + 0.2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		make("WedgePart", zone, "Root", {
			Size = Vector3.new(1.5, 8 + (i % 3) * 2, 6.5),
			CFrame = CFrame.lookAt(up(base, 3.4 + (i % 3)) + dir * 7, up(base, 3.4 + (i % 3)) + dir * 20),
			Color = bark:Lerp(DARK, 0.3),
			Material = WOOD,
		})
		local tip = up(base, 34 + (i % 3) * 3) + dir * (16 + (i % 2) * 5)
		rod(zone, "Bough", up(base, 26 + (i % 3) * 3), tip, 2.2, bark, WOOD)
		ellipsoid(zone, "Canopy", Vector3.new(24, 8, 24), CFrame.new(up(tip, 3)), if i % 2 == 0 then MOSS else MOSS2)
		-- 늘어진 덩굴
		for k = 0, 1 do
			local from = up(base, 34) + dir * (12 + k * 7) + Vector3.new(k * 2, 0, 0)
			local long = 12 + (i * 5 + k * 7) % 12
			rod(zone, "Liana", from, from - Vector3.new(0, long, 0), 0.4, MOSS2, GRASS)
		end
	end
	ellipsoid(zone, "CanopyTop", Vector3.new(38, 14, 38), CFrame.new(up(base, 43)), MOSS)
	-- 나무에 매단 등불
	for i = 1, 4 do
		local a = i * math.pi / 2 + 0.6
		lantern(zone, up(base, 24) + Vector3.new(math.cos(a) * 10, 0, math.sin(a) * 10), 13, 20, 0.8)
	end
end

---------------------------------------------------------------------------
-- 탐험대 캠프, 다리, 횃불
---------------------------------------------------------------------------
local function buildCamp(geometry: Instance)
	local zone = folder(geometry, "Camp")
	local canvas = { Color3.fromRGB(214, 192, 142), Color3.fromRGB(150, 164, 112) }
	for i, tent in L.TENTS do
		local cf = CFrame.new(ground(tent.position.X, tent.position.Z)) * CFrame.Angles(0, tent.yaw, 0)
		for _, side in { -1, 1 } do
			local panel = cf * CFrame.new(side * 2.05, 2.7, 0) * CFrame.Angles(0, 0, side * math.rad(38))
			put(zone, "Canvas", Vector3.new(0.3, 7, 9), panel, canvas[i], FABRIC)
			rod(
				zone,
				"TentPole",
				(cf * CFrame.new(0, 0, side * 4.4)).Position,
				(cf * CFrame.new(0, 5.9, side * 4.4)).Position,
				0.35,
				TIMBER
			)
		end
		rod(zone, "Ridge", (cf * CFrame.new(0, 5.6, -5)).Position, (cf * CFrame.new(0, 5.6, 5)).Position, 0.35, TIMBER)
		deco(zone, "BedRoll", Vector3.new(2.4, 0.5, 6), cf * CFrame.new(0, 0.3, 0.6), RUST, Enum.Material.Fabric)
	end
	local f = ground(L.CAMPFIRE.X, L.CAMPFIRE.Z)
	for i = 1, 8 do
		local a = i * math.pi / 4
		ball(
			zone,
			"FireStone",
			trim({
				Size = Vector3.one * 1.1,
				CFrame = CFrame.new(up(f, 0.3) + Vector3.new(math.cos(a) * 2, 0, math.sin(a) * 2)),
				Color = DARK,
				Material = SLATE,
			})
		)
	end
	for i = 1, 3 do
		local a = i * 2.1
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		rod(zone, "Log", up(f, 0.2) + dir * 1.5, up(f, 1.5) - dir * 0.4, 0.5, TIMBER)
	end
	local ember = deco(zone, "Ember", Vector3.new(1.2, 0.4, 1.2), CFrame.new(up(f, 0.4)), FLAME, NEON)
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 7
	fire.Parent = ember
	light(ember, 24, 1.1)
	-- 지도 탁자
	local t = CFrame.new(ground(L.CAMP_TABLE.X, L.CAMP_TABLE.Z)) * CFrame.Angles(0, 0.4, 0)
	put(zone, "TableTop", Vector3.new(6, 0.4, 3.4), t * CFrame.new(0, 3, 0), TIMBER, PLANKS)
	for _, x in { -2.6, 2.6 } do
		put(zone, "TableLeg", Vector3.new(0.4, 2.9, 2.8), t * CFrame.new(x, 1.35, 0), TIMBER, WOOD)
	end
	deco(zone, "Map", Vector3.new(3.4, 0.08, 2.4), t * CFrame.new(-0.6, 3.26, 0), Color3.fromRGB(240, 222, 176), FABRIC)
	deco(zone, "MapMark", Vector3.new(0.5, 0.08, 0.5), t * CFrame.new(-0.2, 3.4, 0.3), RUST, FABRIC)
	lantern(zone, (t * CFrame.new(2.2, 5.4, 0)).Position, 0.2, 14, 0.7)
	rod(
		zone,
		"LampPost",
		(t * CFrame.new(2.2, 3.2, 0.9)).Position,
		(t * CFrame.new(2.2, 5.6, 0)).Position,
		0.25,
		TIMBER
	)
	-- 통나무배
	local c = CFrame.new(up(ground(L.CANOE.X, L.CANOE.Z), 0.6)) * CFrame.Angles(0, 0.5, 0)
	put(zone, "CanoeBottom", Vector3.new(2.6, 0.5, 9), c, TIMBER, WOOD)
	for _, side in { -1, 1 } do
		put(
			zone,
			"CanoeSide",
			Vector3.new(0.4, 1.5, 9.2),
			c * CFrame.new(side * 1.45, 0.6, 0) * CFrame.Angles(0, 0, -side * 0.25),
			TIMBER,
			WOOD
		)
		put(
			zone,
			"CanoeEnd",
			Vector3.new(3.5, 1.7, 0.5),
			c * CFrame.new(0, 0.75, side * 4.6) * CFrame.Angles(side * 0.45, 0, 0),
			RUST,
			WOOD
		)
	end
	rod(zone, "Paddle", (c * CFrame.new(1, 0.6, -3)).Position, (c * CFrame.new(-0.6, 1.8, 3)).Position, 0.25, ROPE)
end

local function buildBridges(geometry: Instance)
	local bridges = folder(geometry, "Bridges")
	for _, bridge in L.BRIDGES do
		local m = H.buildBridge(bridges, O, bridge, L.groundHeight)
		if bridge.style == "Wood" then
			-- 밧줄과 덩굴을 감은 난간
			for _, part in m:GetChildren() do
				if part.Name == "Rail" or part.Name == "RailPost" then
					part.Color = ROPE
				elseif part.Name == "Deck" or part.Name == "Ramp" then
					part.Color = Color3.fromRGB(136, 98, 62)
				end
			end
			local base = CFrame.new(O + bridge.center) * CFrame.Angles(0, bridge.yaw, 0)
			for i = 1, 8 do
				local side = if i % 2 == 0 then 1 else -1
				local z = -bridge.length / 2 + 6 + i * 3
				local long = 1.2 + (i * 3 % 4) * 0.5
				deco(
					m,
					"Vine",
					Vector3.new(0.7, long, 0.9),
					base * CFrame.new(side * (bridge.width / 2 - 0.25), bridge.deckTop + 2.9 - long / 2, z),
					if i % 3 == 0 then MOSS2 else MOSS,
					GRASS
				)
			end
		end
	end
end

local function buildTorches(geometry: Instance)
	local torches = folder(geometry, "Torches")
	for _, spot in L.lampSpots() do
		local m = model(torches, "Torch")
		local g = ground(spot.X, spot.Z)
		put(m, "Foot", Vector3.new(1.6, 1, 1.6), CFrame.new(up(g, 0.2)), DARK)
		rod(m, "Post", up(g, 0.5), up(g, 6.6), 0.55, TIMBER, WOOD, true)
		disc(m, "Cup", up(g, 6.8), 1.5, 0.8, trim({ Color = DARK, Material = SLATE }))
		local glow = ball(
			m,
			"Flame",
			trim({
				Size = Vector3.one * 1.1,
				CFrame = CFrame.new(up(g, 7.5)),
				Color = FLAME,
				Material = NEON,
			})
		)
		light(glow, 26, 1.2)
	end
end

---------------------------------------------------------------------------
-- 밀림 나무와 땅 꾸밈
---------------------------------------------------------------------------
local function buildTrees(geometry: Instance)
	local trees = folder(geometry, "Trees")
	local models = NatureKit.on(L.ID)
	local plantTree = H.mapTree(L.ID)
	local plantPalm = if models then NatureKit.palm else BeachBuilder.palm
	for i, t in L.sceneryTrees() do
		-- 비탈에서도 뿌리가 뜨지 않게 조금 묻는다
		local at = ground(t.position.X, t.position.Z) - Vector3.new(0, 0.7, 0)
		local plant = if t.kind == "Palm" then plantPalm else plantTree
		-- 맵 안 나무의 절반은 먼 나무 모델로 심고 줄기에만 부딪히게 한다 (밀림답게 빽빽하지만 휴대폰에 가볍게)
		local light = models and t.inside and i % 2 == 0
		plant(trees, t.kind .. i, at, t.scale, not t.inside or light)
		if light then
			block(trees[t.kind .. i], "Trunk", {
				Size = Vector3.new(1.6, 9, 1.6) * t.scale,
				CFrame = CFrame.new(up(at, 4.5 * t.scale)),
				Transparency = 1,
				CastShadow = false,
			})
		end
	end
end

local function buildDetails(geometry: Instance)
	local details = folder(geometry, "Details")
	local avoid = DetailKit.avoidFor(L)
	local function open(r: number)
		return function(x: number, z: number): boolean
			return L.riverDistance(x, z) > 3
				and L.pathDistance(x, z) > r
				and not L.inStructure(x, z, r)
				and L.groundHeight(x, z) < 45
				and avoid:free(O + Vector3.new(x, 0, z), r + 1)
		end
	end
	local greens = { MOSS, MOSS2, Color3.fromRGB(116, 172, 62), Color3.fromRGB(58, 122, 66) }
	-- 고사리: 사방으로 휘어진 긴 잎
	local ferns = folder(details, "Ferns")
	DetailKit.scatter(L, 7101, 120, open(1.6), function(i, g, rng)
		local m = model(ferns, "Fern")
		local size = rng.range(0.8, 1.5)
		for k = 1, 5 do
			local turn = CFrame.new(g) * CFrame.Angles(0, k * math.pi * 0.4 + i, 0)
			deco(
				m,
				"Frond",
				Vector3.new(0.75, 0.12, 2.6) * size,
				turn * CFrame.Angles(math.rad(38), 0, 0) * CFrame.new(0, 0.1, -1.2 * size),
				greens[(i + k) % 2 + 1 + (i % 2) * 2],
				GRASS
			)
		end
	end)
	-- 사람 키만 한 넓은 잎
	local leaves = folder(details, "BroadLeaves")
	DetailKit.scatter(L, 7102, 70, open(2.2), function(i, g, rng)
		local m = model(leaves, "BroadLeaf")
		for k = 1, 4 do
			local h = rng.range(2.4, 4.6)
			local turn = CFrame.new(g) * CFrame.Angles(0, k * math.pi / 2 + i, 0) * CFrame.Angles(math.rad(-24), 0, 0)
			rod(m, "Stalk", g, (turn * CFrame.new(0, h, 0)).Position, 0.2, MOSS2, GRASS)
			ellipsoid(
				m,
				"Leaf",
				Vector3.new(2, 0.3, 3.2),
				turn * CFrame.new(0, h, 0.5) * CFrame.Angles(math.rad(50), 0, 0),
				greens[(i + k) % 4 + 1]
			)
		end
	end)
	-- 밀림 꽃과 버섯
	local flowers = folder(details, "Flowers")
	local petals = { Color3.fromRGB(250, 90, 110), Color3.fromRGB(255, 160, 60), Color3.fromRGB(240, 120, 220) }
	DetailKit.scatter(L, 7103, 60, open(1), function(i, g)
		if i % 4 == 0 then
			DetailKit.mushroom(flowers, g, petals[i % 3 + 1])
		else
			DetailKit.flower(flowers, g, petals[i % 3 + 1], 1.6)
		end
	end)
	local tufts = folder(details, "Tufts")
	DetailKit.scatter(L, 7104, 110, open(1), function(i, g)
		DetailKit.grassTuft(tufts, g, greens[i % 4 + 1], 1.8)
	end)
end

function JungleBuilder.build(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild(L.ID)
	if existing and H.isOutdated(existing, L.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Folder
	end
	local land = Instance.new("Folder")
	land.Name = L.ID
	land:SetAttribute(H.BUILT_ATTRIBUTE, true)
	land:SetAttribute("MapVersion", L.VERSION)

	TerrainBuilder.clear(L)
	TerrainBuilder.build(L)

	local geometry = folder(land, "Geometry")
	buildTemple(geometry)
	buildStairs(geometry)
	buildIdols(geometry)
	buildTreasury(geometry)
	buildFalls(geometry)
	buildAqueduct(geometry)
	buildPottery(geometry)
	buildGiantTree(geometry)
	buildCamp(geometry)
	buildBridges(geometry)
	buildTorches(geometry)
	buildTrees(geometry)
	buildDetails(geometry)

	H.buildBoundary(folder(land, "Boundary"), O, L.HALF_SIZE, TIMBER, WOOD, {
		groundHeight = L.groundHeight,
		isWater = L.isWater,
		skipFence = { North = true, South = true, West = true, East = true }, -- 산이 울타리다
	})
	H.buildStartLine(land, O, L.START_LINE_Z, {
		postColor = DARK,
		postMaterial = SLATE,
		bannerColor = Color3.fromRGB(226, 206, 156),
	})
	folder(land, "ActiveLayout")

	land.Parent = maps
	return land
end

return JungleBuilder
