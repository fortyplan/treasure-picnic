-- LobbyBuilder: 대기실을 진짜 유치원 놀이터처럼 코드로 만든다 (기획서 3.5절)
--
--   Workspace/Lobby/
--     Floor, Paths, Mats            잔디 바닥, 산책길, 놀이기구 밑 고무 매트
--     Kindergarten                  유치원 건물 (간판, 창문, 문, 지붕, 풍선)
--     Trampolines                   트램펄린 3개 (태그 "Trampoline" — 밟으면 튕김)
--     PlayTower                     놀이탑: 사다리, 계단, 미끄럼틀 (태그 "SlideRamp" — 앉아서 미끄러짐)
--     Seesaws / Horses / Swings / Spinner
--                                   시소, 흔들말, 그네, 뺑뺑이 (태그 "PlayRide" — 앉으면 움직임)
--     Sandbox, Stumps, Decor        모래놀이터, 징검다리 그루터기, 나무·벤치·꽃
--
-- 움직이는 놀이기구는 각 클라이언트(LobbyController)가 부드럽게 움직인다.
-- 놀이기구 모델 구조: Model(태그 PlayRide, 속성 RideKind) / Pivot(회전 중심) / Moving(움직이는 파트, Seat 포함)
-- Seat를 가만히 둔 서버와 달리 클라이언트가 Moving 파트를 돌리면 앉은 캐릭터도 같이 움직인다.

local CollectionService = game:GetService("CollectionService")

local MapBuilder = require(script.Parent.MapBuilder)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign

local LobbyBuilder = {}

-- 대기실 모양을 바꾸면 올린다. 예전 버전으로 코드가 만든 대기실은 지우고 새로 만든다.
LobbyBuilder.VERSION = 5

type Props = { [string]: any }

-- 대기실 시작 자리 10개 (대기실 중심 기준 x, z). 5스터드 간격 2줄, 가운데부터.
LobbyBuilder.SPOTS = {
	{ 0, 18 },
	{ -5, 18 },
	{ 5, 18 },
	{ 0, 24 },
	{ -5, 24 },
	{ 5, 24 },
	{ -10, 18 },
	{ 10, 18 },
	{ -10, 24 },
	{ 10, 24 },
}

local WHITE = Color3.fromRGB(250, 250, 250)
local WOOD = Color3.fromRGB(165, 115, 70)
local METAL = Color3.fromRGB(200, 205, 215)
local BRIGHT = {
	Color3.fromRGB(240, 85, 95), -- 빨강
	Color3.fromRGB(255, 190, 50), -- 노랑
	Color3.fromRGB(80, 170, 240), -- 파랑
	Color3.fromRGB(110, 200, 110), -- 초록
	Color3.fromRGB(180, 120, 230), -- 보라
	Color3.fromRGB(255, 140, 60), -- 주황
}

local center: Vector3 -- 대기실 중심 (build 때 정함)

local function P(x: number, y: number, z: number): Vector3
	return center + Vector3.new(x, y, z)
end

-- a에서 b까지 이어지는 원기둥 (봉, 쇠사슬, 다리 등)
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, diameter: number, props: Props): BasePart
	local delta = b - a
	local mid = (a + b) / 2
	local cf
	if math.abs(delta.Unit.Y) > 0.99 then
		cf = CFrame.new(mid) * CFrame.Angles(0, 0, math.rad(90))
	else
		-- lookAt은 -Z가 b를 본다. Y축으로 90도 돌리면 원기둥 길이 방향(X)이 b를 본다.
		cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
	end
	props.Size = Vector3.new(delta.Magnitude, diameter, diameter)
	props.CFrame = cf
	return make("Part", parent, name, props, Enum.PartType.Cylinder)
end

-- 앉으면 캐릭터가 Seat의 LookVector 쪽을 본다
local function seat(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3): Seat
	local s = make("Seat", parent, name, {
		Size = size,
		CFrame = cf,
		Color = color,
		Material = Enum.Material.SmoothPlastic,
	}) :: Seat
	return s
end

-- 움직이는 놀이기구 틀
local function ride(parent: Instance, name: string, kind: string, pivotAt: CFrame): (Model, Model)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("RideKind", kind)
	-- 스트리밍 중에도 파트가 한꺼번에 도착하게
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	local pivot = block(model, "Pivot", {
		Size = Vector3.one,
		CFrame = pivotAt,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	model.PrimaryPart = pivot
	local moving = Instance.new("Model")
	moving.Name = "Moving"
	moving.Parent = model
	model.Parent = parent
	CollectionService:AddTag(model, "PlayRide")
	return model, moving
end

---------------------------------------------------------------------------

local function buildGround(lobby: Instance, half: number)
	block(lobby, "Floor", {
		Size = Vector3.new(half * 2, 4, half * 2),
		CFrame = CFrame.new(P(0, -2, 0)),
		Color = Color3.fromRGB(150, 210, 120),
		Material = Enum.Material.Grass,
	})
	local paths = folder(lobby, "Paths")
	local pathColor = Color3.fromRGB(235, 215, 175)
	-- 출발점에서 유치원 문까지, 그리고 가로 길
	block(paths, "MainPath", {
		Size = Vector3.new(8, 0.2, 80),
		CFrame = CFrame.new(P(0, 0.1, -16)),
		Color = pathColor,
		Material = Enum.Material.Pavement,
	})
	block(paths, "CrossPath", {
		Size = Vector3.new(130, 0.2, 7),
		CFrame = CFrame.new(P(0, 0.1, 6)),
		Color = pathColor,
		Material = Enum.Material.Pavement,
	})

	-- 놀이기구 밑 알록달록 고무 매트
	local mats = folder(lobby, "Mats")
	local zones = {
		{ "SeesawMat", -46, -33, 26, 34, BRIGHT[6] },
		{ "HorseMat", 0, -32, 40, 18, BRIGHT[3] },
		{ "TowerMat", 47, -30, 34, 40, BRIGHT[4] },
		{ "TrampolineMat", -44, 42, 40, 36, BRIGHT[5] },
		{ "SwingMat", 24, 48, 26, 22, BRIGHT[1] },
		{ "SpinnerMat", 55, 26, 18, 18, BRIGHT[2] },
	}
	for _, z in zones do
		block(mats, z[1], {
			Size = Vector3.new(z[4], 0.3, z[5]),
			CFrame = CFrame.new(P(z[2], 0.15, z[3])),
			Color = z[6]:Lerp(WHITE, 0.25),
			Material = Enum.Material.Rubber,
		})
	end
end

local function buildKindergarten(lobby: Instance)
	local house = Instance.new("Model")
	house.Name = "Kindergarten"
	block(house, "Walls", {
		Size = Vector3.new(56, 14, 10),
		CFrame = CFrame.new(P(0, 7, -61)),
		Color = Color3.fromRGB(255, 240, 200),
		Material = Enum.Material.Plaster,
	})
	-- 박공 지붕: WedgePart는 +Z 쪽이 높으므로 앞쪽(+Z) 절반은 뒤집는다
	local roofColor = Color3.fromRGB(225, 90, 70)
	make("WedgePart", house, "RoofBack", {
		Size = Vector3.new(58, 6, 6.5),
		CFrame = CFrame.new(P(0, 17, -64.25)),
		Color = roofColor,
		Material = Enum.Material.ClayRoofTiles,
	})
	make("WedgePart", house, "RoofFront", {
		Size = Vector3.new(58, 6, 6.5),
		CFrame = CFrame.new(P(0, 17, -57.75)) * CFrame.Angles(0, math.rad(180), 0),
		Color = roofColor,
		Material = Enum.Material.ClayRoofTiles,
	})
	block(house, "Door", {
		Size = Vector3.new(6, 8, 0.4),
		CFrame = CFrame.new(P(0, 4, -55.9)),
		Color = Color3.fromRGB(120, 180, 90),
		Material = Enum.Material.Wood,
	})
	ball(house, "DoorKnob", {
		Size = Vector3.one * 0.5,
		CFrame = CFrame.new(P(2, 4, -55.6)),
		Color = BRIGHT[2],
	})
	for i, x in { -21, -11, 11, 21 } do
		block(house, "WindowFrame" .. i, {
			Size = Vector3.new(7, 6, 0.3),
			CFrame = CFrame.new(P(x, 6, -55.9)),
			Color = BRIGHT[(i % #BRIGHT) + 1],
		})
		block(house, "Window" .. i, {
			Size = Vector3.new(6, 5, 0.3),
			CFrame = CFrame.new(P(x, 6, -55.75)),
			Color = Color3.fromRGB(170, 220, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
		})
	end
	local signPart = block(house, "Sign", {
		Size = Vector3.new(26, 4, 0.6),
		CFrame = CFrame.new(P(0, 11.2, -55.5)),
		Color = Color3.fromRGB(255, 250, 235),
		Material = Enum.Material.WoodPlanks,
	})
	sign(signPart, "Sign.Lobby", "Treasure Picnic")

	-- 지붕 양쪽 풍선
	for side, x in { -30, 30 } do
		for i = 1, 3 do
			local top = P(x + (i - 2) * 1.6, 17 + i * 1.2, -55)
			ball(house, "Balloon" .. side .. i, {
				Size = Vector3.new(2, 2.4, 2),
				CFrame = CFrame.new(top),
				Color = BRIGHT[(side * 3 + i) % #BRIGHT + 1],
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
			rod(house, "String" .. side .. i, top - Vector3.new(0, 1.2, 0), P(x, 8, -55.8), 0.08, {
				Color = WHITE,
				CanCollide = false,
			})
		end
	end
	house.Parent = lobby
end

local function buildTrampolines(lobby: Instance)
	local trampolines = folder(lobby, "Trampolines")
	local spots = { { -50, 30 }, { -33, 46 }, { -54, 54 } }
	for i, s in spots do
		local model = Instance.new("Model")
		model.Name = "Trampoline" .. i
		local x, z = s[1], s[2]
		-- 다리 4개
		for k = 0, 3 do
			local a = math.rad(45 + k * 90)
			local foot = P(x + math.cos(a) * 5.4, 0, z + math.sin(a) * 5.4)
			rod(model, "Leg" .. k, foot, foot + Vector3.new(0, 2.2, 0), 0.4, {
				Color = METAL,
				Material = Enum.Material.Metal,
			})
		end
		disc(model, "Pad", P(x, 2.2, z), 12, 0.6, {
			Color = BRIGHT[(i + 1) % #BRIGHT + 1],
			Material = Enum.Material.SmoothPlastic,
		})
		-- 매트가 패드보다 살짝 위에 있어서 밟는 곳은 매트다
		local mat = disc(model, "Mat", P(x, 2.31, z), 9.6, 0.6, {
			Color = Color3.fromRGB(45, 45, 60),
			Material = Enum.Material.Fabric,
		})
		mat:SetAttribute("BouncePower", 90)
		CollectionService:AddTag(mat, "Trampoline")
		-- 올라가기 쉬운 작은 계단
		block(model, "Step", {
			Size = Vector3.new(3, 1.2, 2),
			CFrame = CFrame.new(P(x + 7, 0.6, z)),
			Color = WHITE,
		})
		model.Parent = trampolines
	end
end

local function buildPlayTower(lobby: Instance)
	local tower = Instance.new("Model")
	tower.Name = "PlayTower"
	local tx, tz = 44, -42
	local floorY = 10
	local postColor = BRIGHT[3]
	for k, c in { { -4.7, -4.7 }, { 4.7, -4.7 }, { -4.7, 4.7 }, { 4.7, 4.7 } } do
		block(tower, "Post" .. k, {
			Size = Vector3.new(0.8, 17, 0.8),
			CFrame = CFrame.new(P(tx + c[1], 8.5, tz + c[2])),
			Color = postColor,
		})
	end
	block(tower, "Platform", {
		Size = Vector3.new(10, 1, 10),
		CFrame = CFrame.new(P(tx, floorY - 0.5, tz)),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	})
	-- 지붕
	make("WedgePart", tower, "RoofBack", {
		Size = Vector3.new(11.5, 3, 5.75),
		CFrame = CFrame.new(P(tx, 18.5, tz - 2.875)),
		Color = BRIGHT[1],
	})
	make("WedgePart", tower, "RoofFront", {
		Size = Vector3.new(11.5, 3, 5.75),
		CFrame = CFrame.new(P(tx, 18.5, tz + 2.875)) * CFrame.Angles(0, math.rad(180), 0),
		Color = BRIGHT[1],
	})
	-- 난간 (서쪽=사다리, 동쪽=계단, 남쪽=미끄럼틀 자리는 비운다)
	local railColor = BRIGHT[2]
	local function panel(name: string, from: Vector3, to: Vector3)
		local mid = (from + to) / 2
		local length = (to - from).Magnitude
		local alongX = math.abs(to.X - from.X) > 0.1
		block(tower, name, {
			Size = if alongX then Vector3.new(length, 2.6, 0.4) else Vector3.new(0.4, 2.6, length),
			CFrame = CFrame.new(P(tx + mid.X, floorY + 1.3, tz + mid.Z)),
			Color = railColor,
		})
	end
	panel("RailNorth", Vector3.new(-5, 0, -5), Vector3.new(5, 0, -5))
	panel("RailSouthW", Vector3.new(-5, 0, 5), Vector3.new(-2.3, 0, 5))
	panel("RailSouthE", Vector3.new(2.3, 0, 5), Vector3.new(5, 0, 5))
	panel("RailWestN", Vector3.new(-5, 0, -5), Vector3.new(-5, 0, -1.6))
	panel("RailWestS", Vector3.new(-5, 0, 1.6), Vector3.new(-5, 0, 5))
	panel("RailEastN", Vector3.new(5, 0, -5), Vector3.new(5, 0, -1.8))
	panel("RailEastS", Vector3.new(5, 0, 1.8), Vector3.new(5, 0, 5))

	-- 서쪽 사다리
	make("TrussPart", tower, "Ladder", {
		Size = Vector3.new(2, 10, 2),
		CFrame = CFrame.new(P(tx - 6, 5, tz)),
		Color = WHITE,
	})
	-- 동쪽 계단 (1스터드씩 올라감)
	for i = 1, floorY do
		local x0 = tx + 5 + (floorY - i) * 1.2
		block(tower, "Stair" .. i, {
			Size = Vector3.new(1.2, i, 3.2),
			CFrame = CFrame.new(P(x0 + 0.6, i / 2, tz)),
			Color = if i % 2 == 0 then BRIGHT[2] else BRIGHT[6],
		})
	end

	-- 남쪽 미끄럼틀: 올라서면 SlideController가 앉혀서 아래로 미끄러뜨린다
	local top = P(tx, floorY, tz + 5)
	local bottom = P(tx, 0.9, tz + 25)
	local length = (bottom - top).Magnitude
	local look = CFrame.lookAt((top + bottom) / 2, bottom)
	local bed = block(tower, "SlideBed", {
		Size = Vector3.new(4, 0.4, length),
		CFrame = look * CFrame.new(0, -0.2, 0),
		Color = BRIGHT[2],
		Material = Enum.Material.SmoothPlastic,
		CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0.3, 100, 1),
	})
	CollectionService:AddTag(bed, "SlideRamp")
	for i, side in { -1, 1 } do
		block(tower, "SlideRail" .. i, {
			Size = Vector3.new(0.4, 1.4, length),
			CFrame = look * CFrame.new(side * 2.2, 0.5, 0),
			Color = BRIGHT[1],
		})
	end
	block(tower, "SlideEnd", {
		Size = Vector3.new(4, 0.4, 4),
		CFrame = CFrame.new(bottom + Vector3.new(0, -0.2, 2)),
		Color = BRIGHT[2],
		Material = Enum.Material.SmoothPlastic,
	})
	tower.Parent = lobby
end

local function buildSeesaws(lobby: Instance)
	local parent = folder(lobby, "Seesaws")
	for i, s in { { -46, -42 }, { -46, -24 } } do
		local x, z = s[1], s[2]
		local pivotAt = CFrame.new(P(x, 3.2, z))
		local model, moving = ride(parent, "Seesaw" .. i, "Seesaw", pivotAt)
		block(model, "Base", {
			Size = Vector3.new(1.6, 3, 3),
			CFrame = CFrame.new(P(x, 1.5, z)),
			Color = METAL,
			Material = Enum.Material.Metal,
		})
		rod(model, "Axle", P(x, 3.2, z - 1.6), P(x, 3.2, z + 1.6), 0.6, { Color = METAL })
		local color = BRIGHT[i * 2]
		block(moving, "Plank", {
			Size = Vector3.new(18, 0.6, 2),
			CFrame = pivotAt * CFrame.new(0, 0.5, 0),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
		})
		for k, dx in { -8, 8 } do
			-- 서로 마주 보게 앉는다
			local seatCf = CFrame.lookAt(P(x + dx, 3.25 + 0.5 + 0.35, z), P(x, 3.25 + 0.5 + 0.35, z))
			seat(moving, "Seat" .. k, seatCf, Vector3.new(1.7, 0.5, 1.8), WHITE)
			local hx = dx - math.sign(dx) * 1.8
			block(moving, "HandlePost" .. k, {
				Size = Vector3.new(0.4, 1.8, 0.4),
				CFrame = pivotAt * CFrame.new(hx, 1.7, 0),
				Color = METAL,
			})
			rod(
				moving,
				"Handle" .. k,
				(pivotAt * CFrame.new(hx, 2.6, -0.9)).Position,
				(pivotAt * CFrame.new(hx, 2.6, 0.9)).Position,
				0.35,
				{ Color = BRIGHT[1] }
			)
		end
	end
end

local function buildHorses(lobby: Instance)
	local parent = folder(lobby, "Horses")
	local bodies = { Color3.fromRGB(255, 170, 200), Color3.fromRGB(150, 200, 255), Color3.fromRGB(255, 215, 110) }
	for i, x in { -12, 0, 12 } do
		local z = -32
		local base = P(x, 0.3, z)
		local model, moving = ride(parent, "Horse" .. i, "Horse", CFrame.new(base))
		disc(model, "BasePlate", P(x, 0.25, z), 3, 0.3, { Color = METAL, Material = Enum.Material.Metal })
		-- 스프링 (작은 고리를 쌓은 모양)
		for k = 1, 5 do
			disc(model, "Spring" .. k, P(x, 0.4 + k * 0.38, z), 1.4, 0.18, {
				Color = Color3.fromRGB(70, 70, 80),
				Material = Enum.Material.Metal,
			})
		end
		local body = bodies[i]
		local function part(name: string, size: Vector3, offset: CFrame, color: Color3?)
			block(moving, name, {
				Size = size,
				CFrame = CFrame.new(base) * offset,
				Color = color or body,
				Material = Enum.Material.SmoothPlastic,
			})
		end
		-- 말은 +Z(출발점 쪽)를 본다
		part("Body", Vector3.new(1.8, 1.5, 3.6), CFrame.new(0, 2.9, 0))
		part("Neck", Vector3.new(1.1, 2.2, 1.1), CFrame.new(0, 4, 1.5) * CFrame.Angles(math.rad(25), 0, 0))
		part("Head", Vector3.new(1.1, 1.1, 2), CFrame.new(0, 5, 2.3))
		part("Nose", Vector3.new(0.85, 0.64, 0.6), CFrame.new(0, 4.9, 3.3), WHITE)
		for k, dx in { -0.35, 0.35 } do
			part("Ear" .. k, Vector3.new(0.3, 0.6, 0.3), CFrame.new(dx, 5.8, 1.8))
			ball(moving, "Eye" .. k, {
				Size = Vector3.one * 0.3,
				CFrame = CFrame.new(base) * CFrame.new(dx * 1.6, 5.2, 2.9),
				Color = Color3.fromRGB(30, 30, 40),
			})
		end
		part("Mane", Vector3.new(0.4, 2.4, 0.8), CFrame.new(0, 4.6, 1.1) * CFrame.Angles(math.rad(25), 0, 0), BRIGHT[5])
		part(
			"Tail",
			Vector3.new(0.4, 1.6, 0.5),
			CFrame.new(0, 2.8, -2.1) * CFrame.Angles(math.rad(-30), 0, 0),
			BRIGHT[5]
		)
		for k, leg in { { -0.6, 1.2 }, { 0.6, 1.2 }, { -0.6, -1.2 }, { 0.6, -1.2 } } do
			part("Leg" .. k, Vector3.new(0.5, 0.9, 0.5), CFrame.new(leg[1], 1.85, leg[2]))
		end
		block(moving, "Saddle", {
			Size = Vector3.new(2.1, 0.2, 1.6),
			CFrame = CFrame.new(base) * CFrame.new(0, 3.7, -0.3),
			Color = BRIGHT[1],
		})
		rod(
			moving,
			"Handle",
			(CFrame.new(base) * CFrame.new(-1, 4.7, 1.6)).Position,
			(CFrame.new(base) * CFrame.new(1, 4.7, 1.6)).Position,
			0.3,
			{ Color = BRIGHT[2] }
		)
		local seatPos = base + Vector3.new(0, 3.95, -0.3)
		seat(moving, "Seat", CFrame.lookAt(seatPos, seatPos + Vector3.new(0, 0, 1)), Vector3.new(1.6, 0.3, 1.6), body)
	end
end

local function buildSwings(lobby: Instance)
	local parent = folder(lobby, "Swings")
	local sx, sz, barY = 24, 48, 11
	local frame = Instance.new("Model")
	frame.Name = "SwingFrame"
	for k, ex in { sx - 9, sx + 9 } do
		for j, dz in { -4.5, 4.5 } do
			rod(frame, "Leg" .. k .. j, P(ex, barY, sz), P(ex, 0, sz + dz), 0.6, {
				Color = BRIGHT[3],
				Material = Enum.Material.Metal,
			})
		end
	end
	rod(frame, "TopBar", P(sx - 9, barY, sz), P(sx + 9, barY, sz), 0.7, {
		Color = BRIGHT[1],
		Material = Enum.Material.Metal,
	})
	frame.Parent = parent
	for i, dx in { -4, 4 } do
		local x = sx + dx
		local pivotAt = CFrame.new(P(x, barY, sz))
		local _, moving = ride(parent, "Swing" .. i, "Swing", pivotAt)
		for k, cx in { -0.9, 0.9 } do
			rod(moving, "Chain" .. k, P(x + cx, barY, sz), P(x + cx, 2.7, sz), 0.15, {
				Color = Color3.fromRGB(150, 150, 160),
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
		end
		local seatPos = P(x, 2.5, sz)
		seat(
			moving,
			"Seat",
			CFrame.lookAt(seatPos, seatPos + Vector3.new(0, 0, 1)),
			Vector3.new(2.2, 0.3, 1.2),
			BRIGHT[i * 2]
		)
	end
end

local function buildSpinner(lobby: Instance)
	local x, z = 55, 26
	local pivotAt = CFrame.new(P(x, 0.5, z))
	local model, moving = ride(lobby, "Spinner", "Spinner", pivotAt)
	disc(model, "Base", P(x, 0.4, z), 4, 0.8, { Color = METAL, Material = Enum.Material.Metal })
	disc(moving, "Deck", P(x, 1, z), 12, 0.5, { Color = BRIGHT[2], Material = Enum.Material.SmoothPlastic })
	rod(moving, "Pole", P(x, 1.2, z), P(x, 5, z), 0.6, { Color = BRIGHT[1] })
	ball(moving, "Cap", { Size = Vector3.one * 1.2, CFrame = CFrame.new(P(x, 5.1, z)), Color = BRIGHT[1] })
	for k = 1, 4 do
		local a = math.rad(k * 90)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		-- 손잡이: 가운데 봉에서 바깥으로
		rod(moving, "Bar" .. k, P(x, 3.6, z), P(x, 3.6, z) + dir * 4.6, 0.3, { Color = BRIGHT[k + 1] })
		rod(moving, "BarPost" .. k, P(x, 1.25, z) + dir * 4.6, P(x, 3.6, z) + dir * 4.6, 0.3, {
			Color = BRIGHT[k + 1],
		})
		-- 자리: 손잡이와 손잡이 사이(45도 돌린 곳)에 두고 가운데를 보고 앉는다.
		-- 손잡이와 같은 방향에 두면 손잡이가 앉은 사람 가슴을 지나간다.
		local between = math.rad(k * 90 + 45)
		local seatDir = Vector3.new(math.cos(between), 0, math.sin(between))
		local seatPos = P(x, 1.45, z) + seatDir * 3.2
		seat(moving, "Seat" .. k, CFrame.lookAt(seatPos, P(x, 1.45, z)), Vector3.new(1.6, 0.4, 1.6), WHITE)
	end
end

local function buildSandbox(lobby: Instance)
	local box = Instance.new("Model")
	box.Name = "Sandbox"
	local x, z, w, d = -6, 50, 20, 14
	block(box, "Sand", {
		Size = Vector3.new(w - 0.4, 0.6, d - 0.4),
		CFrame = CFrame.new(P(x, 0.3, z)),
		Color = Color3.fromRGB(240, 220, 160),
		Material = Enum.Material.Sand,
	})
	for k, e in
		{
			{ 0, -d / 2, w + 1, 1 },
			{ 0, d / 2, w + 1, 1 },
			{ -w / 2, 0, 1, d },
			{ w / 2, 0, 1, d },
		}
	do
		block(box, "Edge" .. k, {
			Size = Vector3.new(e[3], 1, e[4]),
			CFrame = CFrame.new(P(x + e[1], 0.5, z + e[2])),
			Color = WOOD,
			Material = Enum.Material.Wood,
		})
	end
	-- 모래성
	local sandColor = Color3.fromRGB(225, 195, 130)
	block(box, "CastleBase", {
		Size = Vector3.new(4, 1.6, 4),
		CFrame = CFrame.new(P(x - 4, 1.4, z)),
		Color = sandColor,
		Material = Enum.Material.Sand,
	})
	for k, c in { { -1.5, -1.5 }, { 1.5, -1.5 }, { -1.5, 1.5 }, { 1.5, 1.5 } } do
		disc(
			box,
			"CastleTower" .. k,
			P(x - 4 + c[1], 2.8, z + c[2]),
			1.2,
			1.4,
			{ Color = sandColor, Material = Enum.Material.Sand }
		)
	end
	-- 양동이와 삽
	disc(box, "Bucket", P(x + 4, 1.2, z + 2), 1.6, 1.6, { Color = BRIGHT[1] })
	block(box, "ShovelHandle", {
		Size = Vector3.new(0.3, 0.3, 2.4),
		CFrame = CFrame.new(P(x + 5, 0.75, z - 2)) * CFrame.Angles(0, math.rad(30), 0),
		Color = BRIGHT[3],
	})
	block(box, "ShovelHead", {
		Size = Vector3.new(1, 0.2, 1.2),
		CFrame = CFrame.new(P(x + 5, 0.7, z - 2)) * CFrame.Angles(0, math.rad(30), 0) * CFrame.new(0, 0, 1.6),
		Color = BRIGHT[3],
	})
	box.Parent = lobby
end

-- 서쪽 징검다리 그루터기 (예전 장애물 코스 자리)
local function buildStumps(lobby: Instance)
	local stumps = folder(lobby, "Stumps")
	for i = 1, 9 do
		local t = (i - 1) / 8
		local x = -62 + t * 26
		local z = 2 + math.sin(t * math.pi * 2) * 7
		local h = 1 + math.sin(t * math.pi) * 3.5
		disc(stumps, "Stump" .. i, P(x, h / 2, z), 3, h, {
			Color = BRIGHT[(i - 1) % #BRIGHT + 1],
			Material = Enum.Material.SmoothPlastic,
		})
	end
end

local function buildDecor(lobby: Instance)
	local decor = folder(lobby, "Decor")
	for i, t in { { -62, -62 }, { 62, -62 }, { -62, 64 }, { 62, 64 }, { -30, -60 }, { 30, -60 }, { 40, 64 } } do
		H.tree(decor, "Tree" .. i, P(t[1], 0, t[2]), 0.9)
	end
	H.bench(decor, "Bench1", CFrame.new(P(-12, 0, 14)))
	H.bench(decor, "Bench2", CFrame.new(P(12, 0, 14)))
	H.bench(decor, "Bench3", CFrame.new(P(-20, 0, -22)) * CFrame.Angles(0, math.rad(180), 0))
	H.bench(decor, "Bench4", CFrame.new(P(20, 0, -22)) * CFrame.Angles(0, math.rad(180), 0))
	-- 건물 앞 꽃밭
	for i = 1, 16 do
		local x = -26 + (i - 1) * 3.4
		if math.abs(x) > 5 then
			ball(decor, "Flower" .. i, {
				Size = Vector3.one * 1.2,
				CFrame = CFrame.new(P(x, 0.6, -53.5)),
				Color = BRIGHT[i % #BRIGHT + 1],
				CanCollide = false,
			})
		end
	end
end

---------------------------------------------------------------------------

function LobbyBuilder.build(): Folder
	local existing = workspace:FindFirstChild("Lobby")
	if existing and H.isOutdated(existing, LobbyBuilder.VERSION) then
		existing:Destroy()
		existing = nil
	end
	if existing then
		return existing :: Folder
	end
	center = MapBuilder.LOBBY_CENTER
	local half = MapBuilder.LOBBY_HALF_SIZE

	local lobby = Instance.new("Folder")
	lobby.Name = "Lobby"
	lobby:SetAttribute(H.BUILT_ATTRIBUTE, true)
	lobby:SetAttribute("MapVersion", LobbyBuilder.VERSION)

	buildGround(lobby, half)

	-- 시작 발판: 최대 10명이 겹치지 않게 서는 넓은 발판 (자리는 LobbySpots)
	local spawnAt = P(0, 0.5, 21)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- 포스필드 없음
	spawn.Size = Vector3.new(24, 1, 10)
	spawn.CFrame = CFrame.lookAt(spawnAt, spawnAt + Vector3.new(0, 0, -1))
	spawn.Color = Color3.fromRGB(255, 230, 150)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn:SetAttribute(H.BUILT_ATTRIBUTE, true)
	spawn.Parent = lobby

	-- 사람마다 다른 시작 자리 (MapService.lobbyCFrameFor가 비어 있는 자리부터 쓴다). 가운데부터 바깥으로.
	local spots = folder(lobby, "LobbySpots")
	for i, xz in LobbyBuilder.SPOTS do
		local at = P(xz[1], 0.5, xz[2])
		block(spots, string.format("Spot%02d", i), {
			Size = Vector3.new(2, 1, 2),
			CFrame = CFrame.lookAt(at, at + Vector3.new(0, 0, -1)),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		-- 발판 위 작은 동그라미 표시
		disc(lobby, "SpotMark" .. i, P(xz[1], 1.01, xz[2]), 2.6, 0.2, {
			Color = BRIGHT[(i - 1) % #BRIGHT + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	buildKindergarten(lobby)
	buildTrampolines(lobby)
	buildPlayTower(lobby)
	buildSeesaws(lobby)
	buildHorses(lobby)
	buildSwings(lobby)
	buildSpinner(lobby)
	buildSandbox(lobby)
	buildStumps(lobby)
	buildDecor(lobby)

	H.buildBoundary(folder(lobby, "Boundary"), center, half, WHITE, Enum.Material.WoodPlanks)

	lobby.Parent = workspace
	return lobby
end

return LobbyBuilder
