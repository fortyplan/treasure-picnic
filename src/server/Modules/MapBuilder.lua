-- MapBuilder: 소풍 공원과 대기실을 코드로 만든다.
--
-- 만든 결과 (기획서 15절 구조)
--   Workspace/Lobby/                      대기실 (유치원 놀이터) — LobbyBuilder
--   Workspace.Terrain                      공원 지형 (언덕, 연못, 시냇물, 산책로, 바깥 둔덕) — TerrainBuilder
--   Workspace/Maps/PicnicPark/Geometry/   고정 구조 (다리, 동상 광장, 정자, 놀이터, 소풍존, 꽃밭, 캠핑존, 가로등, 숲)
--   Workspace/Maps/PicnicPark/Geometry/Details/  꾸밈 (잔디·들꽃·분수 물줄기·시소·도시락·해바라기 등) — ParkDetails
--   Workspace/Maps/PicnicPark/Boundary/   보이지 않는 경계벽 + 땅을 따라가는 나무 울타리
--   Workspace/Maps/PicnicPark/StartLine/  출발선, 출발 위치 10개(Start01~10), 안전 지점(SafeSpawn)
--
-- 보물 후보 지점과 소품 배치(Layout)는 LayoutBuilder가 ServerStorage에 만든다 (클라이언트가 볼 수 없게).
--
-- 이미 같은 이름의 폴더가 Workspace에 있으면 그 부분은 만들지 않는다.
-- 그래서 Studio에서 직접 꾸민 맵이 있으면 그대로 쓴다.
-- 단, 코드가 만든 예전 버전 맵(속성 MapVersion이 다름)은 지우고 새로 만든다.
--
-- 편집 모드에서 맵을 실제 파트로 남기고 싶다면 Studio 명령 바(View > Command Bar)에서:
--   require(game.ServerScriptService.Server.Modules.MapBuilder).build()
-- 를 한 번 실행하고 place 파일을 저장한다. 그다음부터는 그 파트를 직접 꾸미면 된다.

local CollectionService = game:GetService("CollectionService")

local MapLayout = require(script.Parent.MapLayout)
local NatureKit = require(script.Parent.NatureKit)
local ParkDetails = require(script.Parent.ParkDetails)
local TerrainBuilder = require(script.Parent.TerrainBuilder)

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
-- opts.groundHeight(localX, localZ)가 있으면 울타리가 땅 높이를 따라간다.
-- opts.skipFence = { North = true } 처럼 울타리를 빼는 쪽 (해변 바다 쪽 등)
-- opts.isWater(localX, localZ)가 있으면 물 위에는 울타리를 세우지 않는다
local function buildBoundary(
	parent: Instance,
	center: Vector3,
	half: number,
	fenceColor: Color3,
	fenceMaterial: Enum.Material,
	opts: { [string]: any }?
)
	local o = opts or {}
	local wallHeight = 100
	local wallBottom = -20 -- 물 밑으로 헤엄쳐 빠져나가지 못하게 땅 아래까지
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
		local bottom = if o.groundHeight then wallBottom else 0
		invisibleWall(
			parent,
			"Wall" .. name,
			CFrame.new(center + offset + Vector3.new(0, bottom + wallHeight / 2, 0)),
			Vector3.new(footprint.X, wallHeight, footprint.Z)
		)
		if o.skipFence and o.skipFence[name] then
			continue
		end
		if not o.groundHeight then
			block(parent, "Fence" .. name, {
				CFrame = CFrame.new(center + offset + Vector3.new(0, 1.5, 0)),
				Size = Vector3.new(footprint.X, 3, footprint.Z),
				Color = fenceColor,
				Material = fenceMaterial,
			})
			continue
		end
		-- 땅을 따라가는 나무 울타리: 8스터드마다 기둥, 기둥 사이에 가로대 2개
		local fence = Instance.new("Model")
		fence.Name = "Fence" .. name
		local alongX = footprint.X > footprint.Z
		local step = 8
		local function spot(d: number): Vector3
			local lx = if alongX then d else offset.X
			local lz = if alongX then offset.Z else d
			return Vector3.new(lx, o.groundHeight(lx, lz), lz)
		end
		local d = -half
		while d < half do
			local a, b = spot(d), spot(math.min(d + step, half))
			local wet = o.isWater and (o.isWater(a.X, a.Z) or o.isWater(b.X, b.Z))
			if not wet then
				block(fence, "Post", {
					Size = Vector3.new(0.6, 3.6, 0.6),
					CFrame = CFrame.new(center + a + Vector3.new(0, 1.3, 0)),
					Color = fenceColor,
					Material = fenceMaterial,
				})
				for _, y in { 1.0, 2.4 } do
					local p, q = center + a + Vector3.new(0, y, 0), center + b + Vector3.new(0, y, 0)
					block(fence, "Rail", {
						Size = Vector3.new(0.3, 0.4, (q - p).Magnitude + 0.3),
						CFrame = CFrame.lookAt((p + q) / 2, q),
						Color = fenceColor,
						Material = fenceMaterial,
					})
				end
			end
			d += step
		end
		fence.Parent = parent
	end
end

local LEAF_COLORS = {
	Color3.fromRGB(80, 160, 70),
	Color3.fromRGB(70, 140, 60),
	Color3.fromRGB(95, 170, 75),
	Color3.fromRGB(60, 125, 55),
}

-- 나무: 뿌리 + 줄기 + 가지 2개 + 잎 뭉치 5개 (색과 모양을 조금씩 다르게)
-- simple=true면 멀리 울타리 밖 나무처럼 파트를 아낀 모양 (가끔 뾰족한 침엽수)
local function tree(parent: Instance, name: string, at: Vector3, scale: number, simple: boolean?)
	local model = Instance.new("Model")
	model.Name = name
	local seed = math.floor(math.abs(at.X * 7 + at.Z * 13)) % 97
	local leaf = LEAF_COLORS[seed % #LEAF_COLORS + 1]
	local bark = Color3.fromRGB(110, 80, 52)
	if simple and seed % 3 == 0 then
		-- 침엽수: 줄기 + 층층이 좁아지는 원판 3개
		block(model, "Trunk", {
			Size = Vector3.new(1.2, 6, 1.2) * scale,
			CFrame = CFrame.new(at + Vector3.new(0, 3 * scale - 0.4, 0)),
			Color = bark,
			Material = Enum.Material.Wood,
		})
		for i, layer in { { 3.5, 9 }, { 7, 6.8 }, { 10, 4.4 } } do
			disc(model, "Needles" .. i, at + Vector3.new(0, layer[1] * scale, 0), layer[2] * scale, 3.4 * scale, {
				Color = Color3.fromRGB(45, 105, 60),
				Material = Enum.Material.Grass,
				CanCollide = false,
			})
		end
		model.Parent = parent
		return
	end
	local turn = math.rad(seed * 37)
	local function spin(offset: Vector3): Vector3
		return Vector3.new(
			offset.X * math.cos(turn) - offset.Z * math.sin(turn),
			offset.Y,
			offset.X * math.sin(turn) + offset.Z * math.cos(turn)
		) * scale
	end
	block(model, "Trunk", {
		Size = Vector3.new(1.6, 9, 1.6) * scale,
		CFrame = CFrame.new(at + Vector3.new(0, 4.5 * scale - 0.4, 0)) * CFrame.Angles(0, turn, 0),
		Color = bark,
		Material = Enum.Material.Wood,
	})
	local blobs = {
		{ Vector3.new(0, 10.5, 0), 9 },
		{ Vector3.new(2.2, 8.6, 1.2), 6.5 },
		{ Vector3.new(-2, 9, -1.5), 6.5 },
	}
	if not simple then
		-- 뿌리 쪽이 살짝 넓은 밑동
		disc(model, "Roots", at + Vector3.new(0, 0.3, 0), 2.3 * scale, 1.2, {
			Color = Color3.fromRGB(100, 72, 48),
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
		-- 굵은 가지 두 개
		for i, dir in { Vector3.new(1, 1.1, 0.3), Vector3.new(-0.8, 1.2, -0.6) } do
			local from = at + spin(Vector3.new(0, 5.2 + i * 0.6, 0))
			local to = at + spin(Vector3.new(dir.X * 2.6, 5.2 + i * 0.6 + dir.Y * 2.2, dir.Z * 2.6))
			block(model, "Bough" .. i, {
				Size = Vector3.new(0.55, 0.55, (to - from).Magnitude) * Vector3.new(scale, scale, 1),
				CFrame = CFrame.lookAt((from + to) / 2, to),
				Color = bark,
				Material = Enum.Material.Wood,
				CanCollide = false,
			})
		end
		table.insert(blobs, { Vector3.new(0.6, 12.4, 1.6), 5.5 })
		table.insert(blobs, { Vector3.new(-1.2, 7.6, 2.2), 5 })
	end
	for i, b in blobs do
		local shade = if i % 2 == 0 then leaf:Lerp(Color3.fromRGB(40, 90, 40), 0.25) else leaf
		ball(model, "Leaves" .. i, {
			Size = Vector3.new(b[2], b[2] * 0.85, b[2]) * scale,
			CFrame = CFrame.new(at + spin(b[1])),
			Color = shade,
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
	end
	model.Parent = parent
end

-- 그 맵에서 쓸 나무: 3D 모델이 켜져 있으면 NatureKit, 아니면 도형 나무
local function mapTree(mapId: string)
	return if NatureKit.on(mapId) then NatureKit.tree else tree
end

-- 벤치: cf는 벤치 가운데 바닥 (앉는 쪽이 -Z). 나무 널 의자 + 등받이 널 2장 + 무쇠 다리·팔걸이
local function bench(parent: Instance, name: string, cf: CFrame)
	local model = Instance.new("Model")
	model.Name = name
	local wood = Color3.fromRGB(150, 105, 65)
	local iron = Color3.fromRGB(55, 55, 60)
	block(model, "Seat", {
		Size = Vector3.new(6, 0.5, 2),
		CFrame = cf * CFrame.new(0, 2, 0),
		Color = wood,
		Material = Enum.Material.WoodPlanks,
	})
	for i, y in { 2.75, 3.65 } do
		block(model, "Back" .. i, {
			Size = Vector3.new(6, 0.6, 0.25),
			CFrame = cf * CFrame.new(0, y, 0.95) * CFrame.Angles(math.rad(-8), 0, 0),
			Color = wood,
			Material = Enum.Material.WoodPlanks,
		})
	end
	for i, dx in { -2.6, 2.6 } do
		block(model, "Leg" .. i, {
			Size = Vector3.new(0.4, 1.8, 1.6),
			CFrame = cf * CFrame.new(dx, 0.9, 0),
			Color = iron,
			Material = Enum.Material.Metal,
		})
		block(model, "Arm" .. i, {
			Size = Vector3.new(0.35, 0.3, 1.8),
			CFrame = cf * CFrame.new(dx * 1.2, 3, 0.05),
			Color = iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		block(model, "ArmPost" .. i, {
			Size = Vector3.new(0.3, 2.1, 0.3),
			CFrame = cf * CFrame.new(dx * 1.2, 2.0, 0.9),
			Color = iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
	end
	model.Parent = parent
end

-- 다리: bridge = { id, center(로컬), length, width, deckTop, style("Stone"|"Wood"), yaw?(라디안) }
-- 길이 방향은 로컬 Z (yaw로 돌린다). 양 끝에 경사로가 있어 점프 없이 걸어서 오른다.
local function buildBridge(parent: Instance, origin: Vector3, bridge, groundHeight: (number, number) -> number)
	local model = Instance.new("Model")
	model.Name = bridge.id
	local stone = bridge.style == "Stone"
	local deckColor = if stone then Color3.fromRGB(165, 160, 150) else Color3.fromRGB(160, 115, 72)
	local deckMaterial = if stone then Enum.Material.Cobblestone else Enum.Material.WoodPlanks
	local railColor = if stone then Color3.fromRGB(150, 145, 135) else Color3.fromRGB(235, 225, 205)
	local yaw = bridge.yaw or 0
	local base = CFrame.new(origin + bridge.center) * CFrame.Angles(0, yaw, 0)
	local ramp = 6
	local deckLength = bridge.length - ramp * 2
	local top = bridge.deckTop
	block(model, "Deck", {
		Size = Vector3.new(bridge.width, 0.8, deckLength),
		CFrame = base * CFrame.new(0, top - 0.4, 0),
		Color = deckColor,
		Material = deckMaterial,
	})
	-- 경사로: WedgePart는 +Z 쪽이 높다. 북쪽(-Z) 끝은 그대로, 남쪽(+Z) 끝은 뒤집는다
	for _, dir in { -1, 1 } do
		local endLocal = base * CFrame.new(0, 0, dir * (bridge.length / 2))
		local g = groundHeight(endLocal.Position.X - origin.X, endLocal.Position.Z - origin.Z)
		local bottom = math.min(g, top) - 0.6
		local height = top - bottom
		local rampCf = base
			* CFrame.new(0, 0, dir * (deckLength / 2 + ramp / 2))
			* CFrame.Angles(0, if dir > 0 then math.pi else 0, 0)
		make("WedgePart", model, "Ramp", {
			Size = Vector3.new(bridge.width, height, ramp),
			CFrame = CFrame.new(rampCf.Position.X, bottom + height / 2, rampCf.Position.Z) * rampCf.Rotation,
			Color = deckColor,
			Material = deckMaterial,
		})
	end
	-- 난간
	for _, side in { -1, 1 } do
		local x = side * (bridge.width / 2 - 0.25)
		if stone then
			block(model, "Wall", {
				Size = Vector3.new(0.8, 2.2, deckLength),
				CFrame = base * CFrame.new(side * (bridge.width / 2 - 0.4), top + 1.1, 0),
				Color = railColor,
				Material = Enum.Material.Cobblestone,
			})
		else
			block(model, "Rail", {
				Size = Vector3.new(0.4, 0.4, deckLength),
				CFrame = base * CFrame.new(x, top + 2.6, 0),
				Color = railColor,
				Material = Enum.Material.Wood,
			})
			local z = -deckLength / 2
			while z <= deckLength / 2 + 0.01 do
				block(model, "RailPost", {
					Size = Vector3.new(0.4, 2.6, 0.4),
					CFrame = base * CFrame.new(x, top + 1.3, z),
					Color = railColor,
					Material = Enum.Material.Wood,
				})
				z += 6
			end
		end
	end
	-- 물속 기둥 (나무) / 아치 받침 (돌)
	if stone then
		block(model, "Arch", {
			Size = Vector3.new(bridge.width - 1, 1.6, deckLength - 6),
			CFrame = base * CFrame.new(0, top - 1.6, 0),
			Color = Color3.fromRGB(140, 135, 128),
			Material = Enum.Material.Cobblestone,
		})
	else
		local z = -deckLength / 2 + 4
		while z < deckLength / 2 - 2 do
			for _, side in { -1, 1 } do
				block(model, "Pile", {
					Size = Vector3.new(0.8, 8, 0.8),
					CFrame = base * CFrame.new(side * (bridge.width / 2 - 0.6), top - 4.6, z),
					Color = Color3.fromRGB(100, 72, 48),
					Material = Enum.Material.Wood,
				})
			end
			z += 10
		end
	end
	model.Parent = parent
	return model
end

---------------------------------------------------------------------------
-- 공원
---------------------------------------------------------------------------

local function groundAt(x: number, z: number): Vector3
	return Vector3.new(x, MapLayout.groundHeight(x, z), z)
end

local function buildPond(geometry: Instance)
	local zone = folder(geometry, "Pond")
	-- 갈대 수풀 ("연못 근처 수풀")
	for i, angle in MapLayout.REED_ANGLES do
		local p = MapLayout.pondPoint(MapLayout.REED_RATIO, angle)
		local at = groundAt(p.X, p.Z)
		local clump = Instance.new("Model")
		clump.Name = "Reeds" .. i
		for j, offset in { Vector3.new(0, 1.2, 0), Vector3.new(1.6, 0.9, 0.8), Vector3.new(-1.5, 0.9, -0.6) } do
			ball(clump, "Bush" .. j, {
				Size = Vector3.new(3.4, 2.8, 3.4),
				CFrame = CFrame.new(at + offset),
				Color = Color3.fromRGB(78, 128, 58),
				Material = Enum.Material.Grass,
			})
		end
		for j = 1, 7 do
			local a = math.rad(j * 51 + i * 13)
			local r = 0.6 + (j % 3) * 0.7
			local height = 4 + (j % 3)
			local stem = at + Vector3.new(math.cos(a) * r, height / 2, math.sin(a) * r)
			block(clump, "Reed" .. j, {
				Size = Vector3.new(0.25, height, 0.25),
				CFrame = CFrame.new(stem) * CFrame.Angles(math.rad((j % 3 - 1) * 6), 0, math.rad((j % 2) * 5)),
				Color = Color3.fromRGB(96, 140, 62),
				Material = Enum.Material.Grass,
				CanCollide = false,
			})
			if j % 2 == 0 then
				block(clump, "Cattail" .. j, {
					Size = Vector3.new(0.45, 1.1, 0.45),
					CFrame = CFrame.new(stem + Vector3.new(0, height / 2 + 0.3, 0)),
					Color = Color3.fromRGB(110, 70, 40),
					Material = Enum.Material.Fabric,
					CanCollide = false,
				})
			end
		end
		clump.Parent = zone
	end
	-- 물가 바위
	for i, angle in MapLayout.SHORE_ROCK_ANGLES do
		local p = MapLayout.pondPoint(MapLayout.SHORE_ROCK_RATIO, angle)
		local size = 4 + (i % 3)
		local rock = ball(zone, "Rock" .. i, {
			Size = Vector3.new(size, size * 0.6, size * 0.8),
			CFrame = CFrame.new(groundAt(p.X, p.Z) + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, math.rad(angle), 0.1),
			Color = Color3.fromRGB(135, 135, 128),
			Material = Enum.Material.Slate,
		})
		if NatureKit.on(MapLayout.ID) then
			NatureKit.coverRock(rock, i)
		end
	end
	-- 연잎과 오리 (물 위 장식)
	local water = MapLayout.WATER_LEVEL
	for i = 1, 12 do
		local p = MapLayout.pondPoint(0.55 + (i % 4) * 0.1, i * 29 + 7)
		if math.abs(p.X - MapLayout.ZONES.Pond.X) > 7 then -- 다리 밑은 비운다
			disc(zone, "LilyPad" .. i, Vector3.new(p.X, water + 0.05, p.Z), 2.6 + (i % 3) * 0.4, 0.1, {
				Color = Color3.fromRGB(70, 150, 70),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
		end
	end
	for i, spot in { { 0.45, 200 }, { 0.5, 215 }, { 0.6, 330 } } do
		local p = MapLayout.pondPoint(spot[1], spot[2])
		local duck = Instance.new("Model")
		duck.Name = "Duck" .. i
		local body = Vector3.new(p.X, water + 0.35, p.Z)
		local white = i == 3
		ball(duck, "Body", {
			Size = Vector3.new(1.4, 1, 2),
			CFrame = CFrame.new(body),
			Color = if white then Color3.fromRGB(250, 250, 245) else Color3.fromRGB(150, 110, 70),
			CanCollide = false,
		})
		ball(duck, "Head", {
			Size = Vector3.new(0.8, 0.8, 0.8),
			CFrame = CFrame.new(body + Vector3.new(0, 0.7, -0.8)),
			Color = if white then Color3.fromRGB(250, 250, 245) else Color3.fromRGB(40, 110, 60),
			CanCollide = false,
		})
		block(duck, "Beak", {
			Size = Vector3.new(0.3, 0.15, 0.4),
			CFrame = CFrame.new(body + Vector3.new(0, 0.6, -1.3)),
			Color = Color3.fromRGB(250, 170, 40),
			CanCollide = false,
		})
		duck.Parent = zone
	end
end

local function buildBridges(geometry: Instance)
	local bridges = folder(geometry, "Bridges")
	for _, bridge in MapLayout.BRIDGES do
		buildBridge(bridges, Vector3.zero, bridge, MapLayout.groundHeight)
	end
end

-- 동상 광장: 분수대 + 동상(보물 지도를 든 아이) + 벤치
local function buildPlaza(geometry: Instance)
	local zone = folder(geometry, "Plaza")
	local c = MapLayout.ZONES.Plaza
	local r = MapLayout.FOUNTAIN_RADIUS
	disc(zone, "FountainRim", c + Vector3.new(0, 0.8, 0), r * 2, 1.6, {
		Color = Color3.fromRGB(200, 195, 185),
		Material = Enum.Material.Concrete,
	})
	disc(zone, "FountainWater", c + Vector3.new(0, 1.66, 0), r * 2 - 1.6, 0.1, {
		Color = Color3.fromRGB(90, 170, 210),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		CanCollide = false,
	})
	local marble = Color3.fromRGB(225, 222, 215)
	local statue = Instance.new("Model")
	statue.Name = "Statue"
	block(statue, "Pedestal", {
		Size = Vector3.new(4.5, 5, 4.5),
		CFrame = CFrame.new(c + Vector3.new(0, 4, 0)),
		Color = Color3.fromRGB(170, 165, 155),
		Material = Enum.Material.Granite,
	})
	local feet = c + Vector3.new(0, 6.5, 0)
	for i, dx in { -0.55, 0.55 } do
		block(statue, "Leg" .. i, {
			Size = Vector3.new(0.9, 2.6, 0.9),
			CFrame = CFrame.new(feet + Vector3.new(dx, 1.3, 0)),
			Color = marble,
			Material = Enum.Material.Marble,
		})
	end
	block(statue, "Body", {
		Size = Vector3.new(2.2, 2.6, 1.2),
		CFrame = CFrame.new(feet + Vector3.new(0, 3.9, 0)),
		Color = marble,
		Material = Enum.Material.Marble,
	})
	ball(statue, "Head", {
		Size = Vector3.new(1.7, 1.7, 1.7),
		CFrame = CFrame.new(feet + Vector3.new(0, 5.9, 0)),
		Color = marble,
		Material = Enum.Material.Marble,
	})
	block(statue, "ArmUp", {
		Size = Vector3.new(0.6, 2.4, 0.6),
		CFrame = CFrame.new(feet + Vector3.new(1.3, 5.6, 0)) * CFrame.Angles(0, 0, math.rad(-20)),
		Color = marble,
		Material = Enum.Material.Marble,
	})
	block(statue, "Map", {
		Size = Vector3.new(1.8, 1.3, 0.1),
		CFrame = CFrame.new(feet + Vector3.new(1.8, 7.1, -0.2)) * CFrame.Angles(0, 0, math.rad(-10)),
		Color = marble,
		Material = Enum.Material.Marble,
	})
	block(statue, "ArmDown", {
		Size = Vector3.new(0.6, 2.2, 0.6),
		CFrame = CFrame.new(feet + Vector3.new(-1.4, 3.8, 0)),
		Color = marble,
		Material = Enum.Material.Marble,
	})
	statue.Parent = zone
	for i, angle in MapLayout.PLAZA_BENCH_ANGLES do
		local a = math.rad(angle)
		local at = c + Vector3.new(math.cos(a), 0, math.sin(a)) * MapLayout.PLAZA_BENCH_RADIUS
		-- 앉는 쪽(-Z)이 분수를 보게
		bench(zone, "Bench" .. i, CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z)))
	end
	-- 광장 꽃 화분
	for i = 1, 4 do
		local a = math.rad(i * 90)
		local at = c + Vector3.new(math.cos(a), 0, math.sin(a)) * (r + 7)
		disc(zone, "Planter" .. i, at + Vector3.new(0, 0.6, 0), 3, 1.2, {
			Color = Color3.fromRGB(170, 110, 80),
			Material = Enum.Material.Brick,
		})
		ball(zone, "Blossom" .. i, {
			Size = Vector3.new(2.6, 1.6, 2.6),
			CFrame = CFrame.new(at + Vector3.new(0, 1.6, 0)),
			Color = Color3.fromRGB(240, 110 + i * 25, 140),
			Material = Enum.Material.Grass,
			CanCollide = false,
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
	local towerCenter = c + MapLayout.PLAYGROUND_TOWER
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
	local ramp = make("WedgePart", zone, "SlideRamp", {
		Size = Vector3.new(4, 6, 14),
		CFrame = CFrame.new(towerCenter + Vector3.new(0, 3, -3 - 7)),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Plastic,
	})
	CollectionService:AddTag(ramp, "SlideRamp") -- 앉아서 미끄러진다 (SlideController)
	for i = 1, 5 do
		block(zone, "SlideStep" .. i, {
			Size = Vector3.new(4, i, 2),
			CFrame = CFrame.new(towerCenter + Vector3.new(0, i / 2, 3 + (6 - i) * 2 - 1)),
			Color = Color3.fromRGB(120, 180, 240),
			Material = Enum.Material.Plastic,
		})
	end

	-- 그네
	local swing = c + MapLayout.PLAYGROUND_SWING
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
	local gym = c + MapLayout.PLAYGROUND_GYM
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

-- 언덕 꼭대기 정자
local function buildHill(geometry: Instance)
	local zone = folder(geometry, "Hill")
	local hill = MapLayout.HILL
	local c = hill.center + Vector3.new(0, hill.height, 0)
	disc(zone, "GazeboFloor", c + Vector3.new(0, 0.25, 0), 15, 0.5, {
		Color = Color3.fromRGB(170, 125, 80),
		Material = Enum.Material.WoodPlanks,
	})
	for i = 1, 6 do
		local a = math.rad(i * 60)
		block(zone, "GazeboPost" .. i, {
			Size = Vector3.new(0.8, 8, 0.8),
			CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 6.4, 4.4, math.sin(a) * 6.4)),
			Color = Color3.fromRGB(245, 240, 230),
			Material = Enum.Material.Wood,
		})
	end
	local roofColor = Color3.fromRGB(180, 70, 60)
	disc(zone, "GazeboRoof1", c + Vector3.new(0, 8.8, 0), 18, 0.8, {
		Color = roofColor,
		Material = Enum.Material.WoodPlanks,
	})
	disc(zone, "GazeboRoof2", c + Vector3.new(0, 9.6, 0), 12, 0.8, {
		Color = roofColor,
		Material = Enum.Material.WoodPlanks,
	})
	disc(zone, "GazeboRoof3", c + Vector3.new(0, 10.4, 0), 6, 0.8, {
		Color = roofColor,
		Material = Enum.Material.WoodPlanks,
	})
	ball(zone, "GazeboTop", {
		Size = Vector3.new(1.4, 1.4, 1.4),
		CFrame = CFrame.new(c + Vector3.new(0, 11.3, 0)),
		Color = Color3.fromRGB(240, 200, 80),
		Material = Enum.Material.Metal,
	})
end

local function buildPicnic(geometry: Instance)
	local zone = folder(geometry, "Picnic")
	local c = MapBuilder.ZONES.Picnic
	local mats = {
		{ MapLayout.PICNIC_MATS[1], Color3.fromRGB(220, 70, 70) },
		{ MapLayout.PICNIC_MATS[2], Color3.fromRGB(80, 140, 220) },
		{ MapLayout.PICNIC_MATS[3], Color3.fromRGB(245, 205, 70) },
	}
	for i, m in mats do
		block(zone, "Mat" .. i, {
			Size = Vector3.new(9, 0.2, 9),
			CFrame = CFrame.new(c + m[1] + Vector3.new(0, 0.1, 0)),
			Color = m[2],
			Material = Enum.Material.Fabric,
		})
	end
	for i, offset in MapLayout.PICNIC_BENCHES do
		local at = c + offset
		bench(zone, "Bench" .. i, CFrame.new(at) * CFrame.Angles(0, math.rad(90), 0))
	end
	block(zone, "Basket", {
		Size = Vector3.new(2.5, 1.6, 1.8),
		CFrame = CFrame.new(c + Vector3.new(-12, 1, -8)),
		Color = Color3.fromRGB(180, 130, 70),
		Material = Enum.Material.Wood,
	})
	-- 그늘을 만드는 큰 나무
	mapTree(MapLayout.ID)(zone, "ShadeTree", c + Vector3.new(24, 0, -14), 1.8)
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
	for bed, offset in MapLayout.FLOWER_BEDS do
		local bedCenter = c + offset
		block(zone, "Bed" .. bed, {
			Size = MapLayout.FLOWER_BED_SIZE,
			CFrame = CFrame.new(bedCenter + Vector3.new(0, 0.4, 0)),
			Color = Color3.fromRGB(110, 75, 50),
			Material = Enum.Material.Ground,
		})
		local n = 0
		for fx = -5, 5, 2.5 do
			for fz = -2.5, 2.5, 2.5 do
				n += 1
				-- 줄기 + 잎 + 꽃송이 (튤립 모양)
				local h = 1.3 + ((n + bed) % 3) * 0.3
				local stemAt = bedCenter + Vector3.new(fx + (n % 2) * 0.4, 0.8, fz)
				block(zone, ("Stem%d_%d"):format(bed, n), {
					Size = Vector3.new(0.15, h, 0.15),
					CFrame = CFrame.new(stemAt + Vector3.new(0, h / 2, 0)),
					Color = Color3.fromRGB(80, 140, 60),
					Material = Enum.Material.Grass,
					CanCollide = false,
					CastShadow = false,
				})
				block(zone, ("Leaf%d_%d"):format(bed, n), {
					Size = Vector3.new(0.9, 0.1, 0.35),
					CFrame = CFrame.new(stemAt + Vector3.new(0.3, h * 0.35, 0))
						* CFrame.Angles(0, math.rad(n * 40), math.rad(25)),
					Color = Color3.fromRGB(90, 155, 65),
					Material = Enum.Material.Grass,
					CanCollide = false,
					CastShadow = false,
				})
				ball(zone, ("Flower%d_%d"):format(bed, n), {
					Size = Vector3.new(0.8, 1, 0.8),
					CFrame = CFrame.new(stemAt + Vector3.new(0, h + 0.3, 0)),
					Color = petalColors[(n + bed) % #petalColors + 1],
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
				})
			end
		end
	end
	-- 꽃 아치
	for i, dx in { -3, 3 } do
		block(zone, "ArchPost" .. i, {
			Size = Vector3.new(0.5, 7, 0.5),
			CFrame = CFrame.new(c + Vector3.new(dx, 3.5, 17)),
			Color = Color3.fromRGB(250, 250, 250),
			Material = Enum.Material.Wood,
		})
	end
	block(zone, "ArchTop", {
		Size = Vector3.new(7, 0.6, 1.4),
		CFrame = CFrame.new(c + Vector3.new(0, 7.1, 17)),
		Color = Color3.fromRGB(110, 170, 80),
		Material = Enum.Material.Grass,
	})
end

local function buildCamp(geometry: Instance)
	local zone = folder(geometry, "Camp")
	local c = MapBuilder.ZONES.Camp
	-- A자 텐트: 기울인 판 두 장
	local tentCenter = c + MapLayout.CAMP_TENT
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
	local fireAt = c + MapLayout.CAMP_FIRE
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
	for i, spot in MapLayout.lampSpots() do
		local at = groundAt(spot.X, spot.Z)
		local lamp = Instance.new("Model")
		lamp.Name = "Lamp" .. i
		local iron = Color3.fromRGB(45, 50, 55)
		disc(lamp, "Base", at + Vector3.new(0, 0.4, 0), 1.3, 1.2, {
			Color = iron,
			Material = Enum.Material.Metal,
		})
		block(lamp, "Post", {
			Size = Vector3.new(0.45, 9.6, 0.45),
			CFrame = CFrame.new(at + Vector3.new(0, 5, 0)),
			Color = iron,
			Material = Enum.Material.Metal,
		})
		disc(lamp, "Collar", at + Vector3.new(0, 9.85, 0), 0.9, 0.3, {
			Color = iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		local head = block(lamp, "Head", {
			Size = Vector3.new(1.1, 1.4, 1.1),
			CFrame = CFrame.new(at + Vector3.new(0, 10.7, 0)),
			Color = Color3.fromRGB(255, 235, 180),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		disc(lamp, "Roof", at + Vector3.new(0, 11.5, 0), 1.9, 0.25, {
			Color = iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		disc(lamp, "RoofTop", at + Vector3.new(0, 11.75, 0), 1.1, 0.3, {
			Color = iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		ball(lamp, "Finial", {
			Size = Vector3.new(0.4, 0.4, 0.4),
			CFrame = CFrame.new(at + Vector3.new(0, 12.05, 0)),
			Color = iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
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

-- 숲 (공원 안 숲 + 울타리 밖 숲)
local function buildForest(geometry: Instance)
	local trees = folder(geometry, "Forest")
	local plant = mapTree(MapLayout.ID)
	for i, t in MapLayout.sceneryTrees() do
		plant(trees, "Tree" .. i, groundAt(t.position.X, t.position.Z), t.scale, not t.inside)
	end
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

-- 코드가 만든 예전 버전 맵이면 지우고 true (새로 만들어야 함). 직접 꾸민 맵(속성 없음)은 그대로 둔다
local function isOutdated(existing: Instance, version: number): boolean
	return existing:GetAttribute(BUILT_ATTRIBUTE) == true and existing:GetAttribute("MapVersion") ~= version
end

function MapBuilder.buildPark(): Folder
	local maps = folder(workspace, "Maps")
	local existing = maps:FindFirstChild("PicnicPark")
	if existing and isOutdated(existing, MapLayout.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Folder
	end
	local park = Instance.new("Folder")
	park.Name = "PicnicPark"
	park:SetAttribute(BUILT_ATTRIBUTE, true)
	park:SetAttribute("MapVersion", MapLayout.VERSION)

	TerrainBuilder.clear(MapLayout)
	TerrainBuilder.build(MapLayout) -- 땅, 언덕, 연못, 시냇물, 산책로

	local geometry = folder(park, "Geometry")
	buildPond(geometry)
	buildBridges(geometry)
	buildPlaza(geometry)
	buildPlayground(geometry)
	buildHill(geometry)
	buildPicnic(geometry)
	buildFlowers(geometry)
	buildCamp(geometry)
	buildLamps(geometry)
	buildForest(geometry)
	ParkDetails.build(geometry, MapBuilder.helpers) -- 잔디·들꽃·놀이기구·도시락 등 꾸밈 (Geometry/Details)

	buildBoundary(
		folder(park, "Boundary"),
		Vector3.zero,
		MapBuilder.PARK_HALF_SIZE,
		Color3.fromRGB(120, 85, 55),
		Enum.Material.Wood,
		{ groundHeight = MapLayout.groundHeight, isWater = MapLayout.isWater }
	)
	buildStartLine(park, Vector3.zero, MapBuilder.START_LINE_Z)
	folder(park, "ActiveLayout") -- 라운드마다 고른 소품 배치가 여기에 복제된다 (MapService)

	park.Parent = maps
	return park
end

---------------------------------------------------------------------------
-- 대기실 (3.5절)
---------------------------------------------------------------------------

-- 대기실은 LobbyBuilder가 만든다 (유치원 놀이터). LobbyBuilder가 이 모듈의 도우미를 쓰므로 여기서 늦게 부른다.
function MapBuilder.buildLobby(): Folder
	return (require(script.Parent.LobbyBuilder) :: any).build()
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
	buildBridge = buildBridge,
	bench = bench,
	tree = tree,
	mapTree = mapTree,
	isOutdated = isOutdated,
	BUILT_ATTRIBUTE = BUILT_ATTRIBUTE,
}

function MapBuilder.build()
	MapBuilder.buildLobby()
	MapBuilder.buildPark()
end

return MapBuilder
