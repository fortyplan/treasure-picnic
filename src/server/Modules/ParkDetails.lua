-- ParkDetails: 소풍 공원을 더 자세하게 꾸민다 (Geometry/Details)
--
-- 구역마다 소품을 더하고(분수 물줄기, 정자 난간, 시소·흔들말·뺑뺑이, 돗자리 위 도시락, 해바라기, 돔 텐트 등)
-- 공원 전체에 잔디 포기·들꽃·조약돌·버섯을 흩뿌린다. 쪽지 후보 지점·소품·NPC 자리는 피한다 (DetailKit.avoidFor).
-- MapBuilder.buildPark가 부른다.

local CollectionService = game:GetService("CollectionService")

local DetailKit = require(script.Parent.DetailKit)
local MapLayout = require(script.Parent.MapLayout)
local TerrainShape = require(script.Parent.TerrainShape)

local K = DetailKit
local block, ball, cylinder, post, trim, model = K.block, K.ball, K.cylinder, K.post, K.trim, K.model

local ParkDetails = {}

local Z = MapLayout.ZONES
local rgb = Color3.fromRGB

local PETALS = {
	rgb(240, 90, 120),
	rgb(250, 210, 70),
	rgb(170, 110, 230),
	rgb(255, 255, 255),
	rgb(255, 150, 60),
	rgb(120, 170, 255),
}

local function ground(x: number, z: number): Vector3
	return Vector3.new(x, MapLayout.groundHeight(x, z), z)
end

-- 쪽지 자리·소품을 피하고 산책로도 막지 않는 자리인지
local function free(avoid, at: Vector3, radius: number): boolean
	return avoid:free(at, radius) and MapLayout.pathDistance(at.X, at.Z) > radius + 1.5
end

local function yawTo(from: Vector3, to: Vector3): number
	return math.atan2(to.Z - from.Z, to.X - from.X)
end

---------------------------------------------------------------------------

-- 광장: 분수 물줄기, 분수 테두리 갓돌, 광장 둘레석, 쓰레기통, 길 안내 표지판
local function plaza(parent: Instance, avoid, H)
	local zone = DetailKit.folder(parent, "Plaza")
	local c = Z.Plaza
	local r = MapLayout.FOUNTAIN_RADIUS
	-- 갓돌 (분수 테두리 위 밝은 띠)
	for i = 1, 12 do
		local a = math.rad(i * 30)
		local at = c + Vector3.new(math.cos(a) * (r - 0.4), 1.7, math.sin(a) * (r - 0.4))
		block(
			zone,
			"RimCap",
			trim({
				Size = Vector3.new(1.2, 0.3, 2 * r * math.sin(math.rad(15)) + 0.4),
				CFrame = CFrame.new(at) * CFrame.Angles(0, -a, 0),
				Color = rgb(225, 220, 210),
				Material = Enum.Material.Concrete,
			})
		)
	end
	-- 물을 뿜는 작은 물고기 분수 4개
	for i = 1, 4 do
		local a = math.rad(i * 90 + 45)
		local at = c + Vector3.new(math.cos(a) * 6.2, 1.6, math.sin(a) * 6.2)
		local spout = ball(
			zone,
			"Spout" .. i,
			trim({
				Size = Vector3.new(1.1, 0.9, 1.6),
				CFrame = CFrame.lookAt(at + Vector3.new(0, 0.4, 0), c + Vector3.new(0, 4, 0)),
				Color = rgb(200, 200, 195),
				Material = Enum.Material.Marble,
			})
		)
		local spray = Instance.new("ParticleEmitter")
		spray.Name = "Spray"
		spray.Rate = 22
		spray.Lifetime = NumberRange.new(0.8, 1.1)
		spray.Speed = NumberRange.new(9, 10)
		spray.SpreadAngle = Vector2.new(4, 4)
		spray.Acceleration = Vector3.new(0, -24, 0)
		spray.EmissionDirection = Enum.NormalId.Front
		spray.Size = NumberSequence.new(0.35, 0.15)
		spray.Transparency = NumberSequence.new(0.2, 0.7)
		spray.Color = ColorSequence.new(rgb(200, 235, 255))
		spray.LightEmission = 0.3
		spray.Parent = spout
	end
	-- 광장 둘레석 (길이 지나가는 곳은 비움)
	local R = MapLayout.PLAZA_COBBLE_RADIUS
	for i = 1, 28 do
		local a = math.rad(i * 360 / 28)
		local x, z = c.X + math.cos(a) * R, c.Z + math.sin(a) * R
		if MapLayout.pathDistance(x, z) > 1.5 then
			block(
				zone,
				"Curb",
				trim({
					Size = Vector3.new(0.8, 0.35, 2 * R * math.sin(math.pi / 28) + 0.2),
					CFrame = CFrame.new(ground(x, z) + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, -a, 0),
					Color = rgb(150, 145, 138),
					Material = Enum.Material.Concrete,
				})
			)
		end
	end
	for _, angle in { 30, 150, 210, 330 } do
		local a = math.rad(angle)
		local at = ground(c.X + math.cos(a) * 21, c.Z + math.sin(a) * 21)
		if free(avoid, at, 1.2) then
			DetailKit.trashBin(zone, at)
		end
	end
	-- 길 안내 표지판 (광장 남쪽 입구, 큰길 동쪽)
	local at = ground(7, 84)
	if free(avoid, at, 1) then
		DetailKit.signpost(zone, at, {
			{ "Sign.Flowers", "Flower Garden", yawTo(at, Z.Flowers) },
			{ "Sign.Playground", "Playground", yawTo(at, Z.Playground) },
			{ "Sign.Pond", "Pond", yawTo(at, Z.Pond) },
			{ "Sign.Picnic", "Picnic Area", yawTo(at, Z.Picnic) },
		}, H.sign)
	end
end

-- 큰길 옆 벤치와 쓰레기통, 출발선 풍선과 깃발
local function paths(parent: Instance, avoid, H)
	local zone = DetailKit.folder(parent, "Paths")
	for i, spot in { { 7.5, 135 }, { -7.5, 92 }, { 7.5, -20 }, { -7.5, -55 }, { 7.5, 15 } } do
		local at = ground(spot[1], spot[2])
		local face = Vector3.new(0, at.Y, spot[2])
		if avoid:free(at, 3.5) and MapLayout.pathDistance(at.X, at.Z) > 2.5 then
			H.bench(zone, "PathBench" .. i, CFrame.lookAt(at, face))
			local bin = ground(spot[1] * 1.05, spot[2] + 4.5)
			if free(avoid, bin, 1.2) then
				DetailKit.trashBin(zone, bin)
			end
		end
	end
	DetailKit.startLineDecor(zone, MapLayout.ORIGIN, MapLayout.START_LINE_Z)
end

-- 연못: 꽃 핀 연잎, 개구리, 물가·시냇가 갈대와 돌
local function pond(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Pond")
	local water = MapLayout.WATER_LEVEL
	for i = 1, 9 do
		local p = MapLayout.pondPoint(0.35 + (i % 5) * 0.11, i * 41 + 19)
		if math.abs(p.X - Z.Pond.X) > 7 then
			local at = Vector3.new(p.X, water + 0.06, p.Z)
			K.make(
				"Part",
				zone,
				"Pad",
				trim({
					Size = Vector3.new(0.1, 3, 3),
					CFrame = CFrame.new(at) * CFrame.Angles(0, math.rad(i * 33), math.rad(90)),
					Color = rgb(80, 160, 75),
					Material = Enum.Material.SmoothPlastic,
				}),
				Enum.PartType.Cylinder
			)
			if i % 3 == 0 then
				-- 개구리
				local frog = model(zone, "Frog")
				ball(
					frog,
					"Body",
					trim({
						Size = Vector3.new(0.9, 0.6, 1),
						CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)),
						Color = rgb(90, 170, 60),
					})
				)
				for _, dx in { -0.22, 0.22 } do
					ball(
						frog,
						"Eye",
						trim({
							Size = Vector3.new(0.28, 0.28, 0.28),
							CFrame = CFrame.new(at + Vector3.new(dx, 0.62, -0.3)),
							Color = rgb(250, 250, 240),
						})
					)
				end
			else
				ball(
					zone,
					"Lotus",
					trim({
						Size = Vector3.new(0.9, 0.7, 0.9),
						CFrame = CFrame.new(at + Vector3.new(0.5, 0.3, 0.3)),
						Color = if i % 2 == 0 then rgb(250, 160, 200) else rgb(255, 250, 250),
						Material = Enum.Material.SmoothPlastic,
					})
				)
			end
		end
	end
	-- 물가 갈대 포기 (기존 갈대 수풀 사이)
	for angle = 0, 359, 14 do
		local p = MapLayout.pondPoint(1.12, angle)
		local at = ground(p.X, p.Z)
		if math.abs(p.X - Z.Pond.X) > 6 and avoid:free(at, 1) then
			DetailKit.grassTuft(zone, at, rgb(110, 150, 70), 3.2)
		end
	end
	-- 시냇가: 갈대와 돌 (다리 근처는 비움)
	local i = 0
	for x = -60, 230, 8 do
		i += 1
		local nearBridge = false
		for _, bridge in MapLayout.BRIDGES do
			if math.abs(x - bridge.center.X) < bridge.width / 2 + 6 then
				nearBridge = true
			end
		end
		if not nearBridge then
			local side = if i % 2 == 0 then 1 else -1
			local z = MapLayout.streamZ(x) + side * (6.5 + (i % 3))
			local at = ground(x, z)
			if avoid:free(at, 1.2) and math.abs(x) < MapLayout.HALF_SIZE - 3 then
				if i % 3 == 0 then
					DetailKit.pebbles(zone, at, rgb(135, 132, 125), i)
				else
					DetailKit.grassTuft(zone, at, rgb(105, 150, 68), 2.6)
				end
			end
		end
	end
end

-- 언덕 정자: 난간, 둥근 탁자와 의자, 망원경, 하늘의 연
local function hill(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Hill")
	local hillDef = MapLayout.HILL
	local c = hillDef.center + Vector3.new(0, hillDef.height, 0)
	local white = rgb(245, 240, 230)
	-- 난간: 기둥 사이 (산책로 쪽 한 칸은 입구로 비움)
	local entrance = math.deg(math.atan2(-108 - c.Z, 75 - c.X)) % 360
	for i = 1, 6 do
		local a0, a1 = math.rad(i * 60), math.rad(i * 60 + 60)
		local mid = (i * 60 + 30) % 360
		local diff = math.abs(((mid - entrance + 180) % 360) - 180)
		if diff > 30 then
			local p0 = c + Vector3.new(math.cos(a0) * 6.4, 0, math.sin(a0) * 6.4)
			local p1 = c + Vector3.new(math.cos(a1) * 6.4, 0, math.sin(a1) * 6.4)
			for _, y in { 1.6, 3 } do
				block(
					zone,
					"Rail",
					trim({
						Size = Vector3.new(0.3, 0.3, (p1 - p0).Magnitude),
						CFrame = CFrame.lookAt((p0 + p1) / 2 + Vector3.new(0, y, 0), p1 + Vector3.new(0, y, 0)),
						Color = white,
						Material = Enum.Material.Wood,
					})
				)
			end
			for k = 1, 3 do
				local q = p0:Lerp(p1, k / 4)
				block(
					zone,
					"Baluster",
					trim({
						Size = Vector3.new(0.25, 1.6, 0.25),
						CFrame = CFrame.new(q + Vector3.new(0, 2.3, 0)),
						Color = white,
						Material = Enum.Material.Wood,
					})
				)
			end
		end
	end
	-- 산책로 끝(정자 가운데)이라 부딪히지 않게 둔다
	post(
		zone,
		"TableLeg",
		c + Vector3.new(0, 0.5, 0),
		0.6,
		2.2,
		trim({ Color = rgb(150, 105, 65), Material = Enum.Material.Wood })
	)
	post(
		zone,
		"TableTop",
		c + Vector3.new(0, 2.7, 0),
		3.4,
		0.3,
		trim({ Color = rgb(170, 125, 80), Material = Enum.Material.WoodPlanks })
	)
	for k = 1, 3 do
		local a = math.rad(k * 120 + 20)
		post(
			zone,
			"Stool",
			c + Vector3.new(math.cos(a) * 2.8, 0.5, math.sin(a) * 2.8),
			1.2,
			1.4,
			trim({
				Color = rgb(150, 105, 65),
				Material = Enum.Material.Wood,
			})
		)
	end
	-- 동전 망원경 (남쪽 경치)
	local scopeAt = ground(c.X + 3, c.Z + 13)
	if free(avoid, scopeAt, 1.2) then
		local scope = model(zone, "Telescope")
		post(scope, "Stand", scopeAt, 0.5, 3.6, { Color = rgb(60, 110, 160), Material = Enum.Material.Metal })
		cylinder(
			scope,
			"Tube",
			trim({
				Size = Vector3.new(2.2, 0.9, 0.9),
				CFrame = CFrame.new(scopeAt + Vector3.new(0, 4.1, 0))
					* CFrame.Angles(0, math.rad(90), 0)
					* CFrame.Angles(0, 0, math.rad(12)),
				Color = rgb(60, 110, 160),
				Material = Enum.Material.Metal,
			})
		)
	end
	-- 하늘 높이 뜬 연 (언덕 위에 묶인 줄)
	local stake
	for angle = 200, 560, 20 do
		local a = math.rad(angle)
		local q = ground(c.X + math.cos(a) * 17, c.Z + math.sin(a) * 17)
		if free(avoid, q, 1) and MapLayout.pathDistance(q.X, q.Z) > 2 then
			stake = q
			break
		end
	end
	if not stake then
		return
	end
	local kiteAt = stake + Vector3.new(-25, 45, -30)
	local kite = model(zone, "Kite")
	block(
		kite,
		"Sail",
		trim({
			Size = Vector3.new(4, 4, 0.15),
			CFrame = CFrame.lookAt(kiteAt, stake) * CFrame.Angles(0, 0, math.rad(45)),
			Color = rgb(255, 80, 80),
			Material = Enum.Material.Fabric,
		})
	)
	block(
		kite,
		"Cross",
		trim({
			Size = Vector3.new(2.9, 2.9, 0.2),
			CFrame = CFrame.lookAt(kiteAt, stake) * CFrame.Angles(0, 0, math.rad(45)) * CFrame.new(0, 0, -0.05),
			Color = rgb(255, 220, 60),
			Material = Enum.Material.Fabric,
		})
	)
	block(
		kite,
		"Line",
		trim({
			Size = Vector3.new(0.06, 0.06, (kiteAt - stake).Magnitude),
			CFrame = CFrame.lookAt((kiteAt + stake) / 2, kiteAt),
			Color = rgb(250, 250, 250),
		})
	)
	DetailKit.bunting(
		kite,
		kiteAt - Vector3.new(0, 2.8, 0),
		kiteAt + Vector3.new(4, -9, 3),
		{ rgb(80, 160, 255), rgb(255, 220, 60) },
		0.5
	)
	post(kite, "Stake", stake - Vector3.new(0, 0.3, 0), 0.3, 1.2, trim({ Color = rgb(120, 85, 55) }))
end

-- 놀이터: 모래판 테두리, 시소, 흔들말 두 마리, 뺑뺑이, 바깥 벤치
local function playground(parent: Instance, avoid, H)
	local zone = DetailKit.folder(parent, "Playground")
	local c = Z.Playground
	local s = MapLayout.PLAYGROUND_SANDBOX_HALF + 0.6
	for i, side in { { 0, -s, true }, { 0, s, true }, { -s, 0, false }, { s, 0, false } } do
		block(
			zone,
			"SandboxEdge" .. i,
			trim({
				Size = if side[3] then Vector3.new(2 * s + 1, 0.8, 1) else Vector3.new(1, 0.8, 2 * s + 1),
				CFrame = CFrame.new(c + Vector3.new(side[1], 0.3, side[2])),
				Color = rgb(170, 120, 75),
				Material = Enum.Material.WoodPlanks,
			})
		)
	end
	-- 시소 (Z 방향)
	local saw = c + Vector3.new(-16, 0, -10)
	if avoid:free(saw, 3) and MapLayout.pathDistance(saw.X, saw.Z) > 2.5 then
		local m = model(zone, "Seesaw")
		block(m, "Pivot", {
			Size = Vector3.new(1.2, 1.6, 1.2),
			CFrame = CFrame.new(saw + Vector3.new(0, 0.8, 0)),
			Color = rgb(70, 120, 200),
			Material = Enum.Material.Metal,
		})
		block(m, "Plank", {
			Size = Vector3.new(1.2, 0.3, 10),
			CFrame = CFrame.new(saw + Vector3.new(0, 1.7, 0)) * CFrame.Angles(math.rad(12), 0, 0),
			Color = rgb(250, 200, 60),
			Material = Enum.Material.Plastic,
		})
		for _, dz in { -4.3, 4.3 } do
			block(
				m,
				"Handle",
				trim({
					Size = Vector3.new(1.2, 0.9, 0.2),
					CFrame = CFrame.new(saw + Vector3.new(0, 1.7, 0))
						* CFrame.Angles(math.rad(12), 0, 0)
						* CFrame.new(0, 0.6, dz),
					Color = rgb(230, 90, 80),
					Material = Enum.Material.Metal,
				})
			)
		end
	end
	-- 흔들말 (용수철 위)
	for i, spot in { Vector3.new(0, 0, -3), Vector3.new(4, 0, -16) } do
		local at = c + spot
		if avoid:free(at, 1.6) then
			local m = model(zone, "SpringRider" .. i)
			local color = if i == 1 then rgb(255, 150, 60) else rgb(120, 200, 240)
			post(m, "Spring", at, 0.6, 1.3, trim({ Color = rgb(120, 120, 125), Material = Enum.Material.Metal }))
			ball(
				m,
				"Body",
				trim({
					Size = Vector3.new(1.3, 1.3, 2.6),
					CFrame = CFrame.new(at + Vector3.new(0, 2, 0)),
					Color = color,
					Material = Enum.Material.Plastic,
				})
			)
			ball(
				m,
				"Head",
				trim({
					Size = Vector3.new(1, 1.2, 1.3),
					CFrame = CFrame.new(at + Vector3.new(0, 3.1, -1.2)),
					Color = color,
					Material = Enum.Material.Plastic,
				})
			)
			block(
				m,
				"Ears",
				trim({
					Size = Vector3.new(0.9, 0.5, 0.2),
					CFrame = CFrame.new(at + Vector3.new(0, 3.8, -1.1)),
					Color = color,
				})
			)
			block(
				m,
				"Handle",
				trim({
					Size = Vector3.new(1.4, 0.2, 0.2),
					CFrame = CFrame.new(at + Vector3.new(0, 3.1, -0.6)),
					Color = rgb(60, 60, 60),
				})
			)
		end
	end
	-- 뺑뺑이
	local spin = c + Vector3.new(-1, 0, 14)
	if avoid:free(spin, 3.2) then
		local m = model(zone, "Roundabout")
		post(m, "Base", spin, 1, 0.6, trim({ Color = rgb(90, 90, 95), Material = Enum.Material.Metal }))
		post(
			m,
			"Deck",
			spin + Vector3.new(0, 0.6, 0),
			6,
			0.4,
			{ Color = rgb(230, 80, 80), Material = Enum.Material.Plastic }
		)
		for k = 1, 4 do
			local a = math.rad(k * 90 + 45)
			local q = spin + Vector3.new(math.cos(a) * 2.3, 1, math.sin(a) * 2.3)
			block(
				m,
				"Bar",
				trim({
					Size = Vector3.new(0.2, 1.4, 0.2),
					CFrame = CFrame.new(q + Vector3.new(0, 0.7, 0)),
					Color = rgb(250, 210, 60),
				})
			)
		end
		post(m, "Hub", spin + Vector3.new(0, 1, 0), 0.4, 1.8, trim({ Color = rgb(250, 210, 60) }))
	end
	-- 모래판 밖 벤치 (아이들을 지켜보는 자리)
	for i, dz in { -10, 10 } do
		local at = ground(c.X - 26, c.Z + dz)
		if free(avoid, at, 3.5) then
			H.bench(zone, "Bench" .. i, CFrame.lookAt(at, Vector3.new(c.X, at.Y, at.Z)))
		end
	end
	local bin = ground(c.X - 26, c.Z)
	if free(avoid, bin, 1.2) then
		DetailKit.trashBin(zone, bin, rgb(70, 110, 190))
	end
end

-- 소풍 마당: 돗자리 위 도시락·수박·컵, 바구니 손잡이, 파라솔, 피크닉 테이블
local function picnic(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Picnic")
	local c = Z.Picnic
	for i, mat in MapLayout.PICNIC_MATS do
		local m = c + mat + Vector3.new(0, 0.2, 0)
		if not avoid:free(m, 1.2) then
			continue -- 바구니가 놓인 돗자리 등 쪽지 자리와 가까우면 비운다
		end
		local spread = model(zone, "Lunch" .. i)
		for k, off in { Vector3.new(-1.6, 0, 1), Vector3.new(1.6, 0, -1) } do
			post(
				spread,
				"Plate",
				m + off,
				1.6,
				0.12,
				trim({ Color = rgb(255, 255, 255), Material = Enum.Material.SmoothPlastic })
			)
			block(
				spread,
				"Sandwich",
				trim({
					Size = Vector3.new(0.9, 0.35, 0.9),
					CFrame = CFrame.new(m + off + Vector3.new(0, 0.3, 0))
						* CFrame.Angles(0, math.rad(20 * k + i * 15), 0),
					Color = rgb(245, 215, 150),
				})
			)
			block(
				spread,
				"Filling",
				trim({
					Size = Vector3.new(0.95, 0.08, 0.95),
					CFrame = CFrame.new(m + off + Vector3.new(0, 0.3, 0))
						* CFrame.Angles(0, math.rad(20 * k + i * 15), 0),
					Color = rgb(110, 190, 80),
				})
			)
		end
		-- 수박 한 조각
		K.wedge(
			spread,
			"Melon",
			trim({
				Size = Vector3.new(0.3, 0.9, 1.6),
				CFrame = CFrame.new(m + Vector3.new(0.4, 0.45, 1.6)) * CFrame.Angles(0, math.rad(80), 0),
				Color = rgb(235, 70, 80),
			})
		)
		block(
			spread,
			"Rind",
			trim({
				Size = Vector3.new(1.6, 0.18, 0.32),
				CFrame = CFrame.new(m + Vector3.new(0.4, 0.09, 1.6)) * CFrame.Angles(0, math.rad(-10), 0),
				Color = rgb(70, 150, 70),
			})
		)
		for k, off in { Vector3.new(-0.6, 0, -1.4), Vector3.new(0.3, 0, -1.9) } do
			post(
				spread,
				"Cup",
				m + off,
				0.5,
				0.75,
				trim({
					Color = if k == 1 then rgb(255, 160, 60) else rgb(120, 200, 255),
					Material = Enum.Material.SmoothPlastic,
				})
			)
		end
	end
	-- 바구니 손잡이와 덮개 천
	local basket = c + Vector3.new(-12, 1, -8)
	block(
		zone,
		"BasketCloth",
		trim({
			Size = Vector3.new(2.7, 0.15, 2),
			CFrame = CFrame.new(basket + Vector3.new(0, 0.85, 0)),
			Color = rgb(230, 70, 70),
			Material = Enum.Material.Fabric,
		})
	)
	for k, x in { -0.9, 0.9 } do
		block(
			zone,
			"Handle" .. k,
			trim({
				Size = Vector3.new(0.2, 1.3, 0.2),
				CFrame = CFrame.new(basket + Vector3.new(x, 1.45, 0)) * CFrame.Angles(0, 0, math.rad(-x * 22)),
				Color = rgb(150, 105, 60),
			})
		)
	end
	block(
		zone,
		"HandleTop",
		trim({
			Size = Vector3.new(1.1, 0.2, 0.2),
			CFrame = CFrame.new(basket + Vector3.new(0, 2.05, 0)),
			Color = rgb(150, 105, 60),
		})
	)
	-- 파라솔 두 개
	for k, spot in { Vector3.new(-3, 0, -1), Vector3.new(12, 0, 4) } do
		local at = ground(c.X + spot.X, c.Z + spot.Z)
		if free(avoid, at, 0.8) then
			DetailKit.parasol(zone, at, rgb(255, 255, 255), if k == 1 then rgb(240, 90, 90) else rgb(80, 150, 230), 4.2)
		end
	end
	-- 피크닉 테이블
	for k, spot in { Vector3.new(-18, 0, 4), Vector3.new(4, 0, 22) } do
		local at = ground(c.X + spot.X, c.Z + spot.Z)
		if free(avoid, at, 4.2) then
			DetailKit.picnicTable(zone, CFrame.new(at) * CFrame.Angles(0, math.rad(k * 70), 0))
		end
	end
end

-- 꽃밭: 화단 벽돌 테두리, 해바라기 줄, 나비, 물뿌리개·손수레, 아치 장미
local function flowers(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Flowers")
	local c = Z.Flowers
	local bedSize = MapLayout.FLOWER_BED_SIZE
	for _, bed in MapLayout.FLOWER_BEDS do
		local b = c + bed
		for _, side in { -1, 1 } do
			block(
				zone,
				"BedEdge",
				trim({
					Size = Vector3.new(bedSize.X, 1, 0.5),
					CFrame = CFrame.new(b + Vector3.new(0, 0.5, side * (bedSize.Z / 2 + 0.25))),
					Color = rgb(175, 95, 70),
					Material = Enum.Material.Brick,
				})
			)
		end
	end
	-- 해바라기 (북쪽 줄)
	for k = 0, 8 do
		local at = ground(c.X - 14 + k * 3.5, c.Z - 14.5)
		if free(avoid, at, 0.6) then
			local h = 5 + (k % 3) * 0.7
			local m = model(zone, "Sunflower")
			block(
				m,
				"Stem",
				trim({
					Size = Vector3.new(0.3, h, 0.3),
					CFrame = CFrame.new(at + Vector3.new(0, h / 2, 0)),
					Color = rgb(80, 140, 60),
				})
			)
			for _, side in { -1, 1 } do
				block(
					m,
					"Leaf",
					trim({
						Size = Vector3.new(1.4, 0.1, 0.8),
						CFrame = CFrame.new(at + Vector3.new(side * 0.7, h * 0.45 + side * 0.4, 0))
							* CFrame.Angles(0, 0, math.rad(side * 20)),
						Color = rgb(80, 150, 60),
					})
				)
			end
			local head = CFrame.new(at + Vector3.new(0, h, 0.2)) * CFrame.Angles(math.rad(-15), math.rad(90), 0)
			cylinder(m, "Petals", trim({ Size = Vector3.new(0.2, 2.6, 2.6), CFrame = head, Color = rgb(255, 205, 40) }))
			cylinder(
				m,
				"Seeds",
				trim({
					Size = Vector3.new(0.3, 1.3, 1.3),
					CFrame = head * CFrame.new(0.1, 0, 0),
					Color = rgb(110, 70, 35),
				})
			)
		end
	end
	-- 나비
	local rng = TerrainShape.rng(4242)
	for k = 1, 10 do
		local bed = MapLayout.FLOWER_BEDS[k % #MapLayout.FLOWER_BEDS + 1]
		local at = c + bed + Vector3.new(rng.range(-6, 6), 2.6 + rng.range(0, 1.6), rng.range(-3, 3))
		DetailKit.butterfly(zone, at, PETALS[k % #PETALS + 1], rng.range(0, math.pi * 2))
	end
	-- 아치 장미
	for k = 1, 9 do
		local x = -3.3 + (k - 1) * (6.6 / 8)
		ball(
			zone,
			"Rose",
			trim({
				Size = Vector3.new(0.7, 0.7, 0.7),
				CFrame = CFrame.new(c + Vector3.new(x, 7.6 - math.abs(x) * 0.05, 17 + (k % 2 - 0.5) * 0.9)),
				Color = if k % 3 == 0 then rgb(255, 255, 255) else rgb(240, 90, 130),
			})
		)
	end
	for _, dx in { -3, 3 } do
		for k = 1, 4 do
			ball(
				zone,
				"Vine",
				trim({
					Size = Vector3.new(0.9, 0.9, 0.9),
					CFrame = CFrame.new(c + Vector3.new(dx + (k % 2 - 0.5) * 0.5, 1 + k * 1.4, 17)),
					Color = if k % 2 == 0 then rgb(90, 150, 70) else rgb(240, 110, 150),
					Material = Enum.Material.Grass,
				})
			)
		end
	end
	-- 물뿌리개
	local canAt = ground(c.X - 22, c.Z + 2)
	if free(avoid, canAt, 1) then
		local m = model(zone, "WateringCan")
		post(m, "Body", canAt, 1.2, 1.2, trim({ Color = rgb(60, 160, 120), Material = Enum.Material.Metal }))
		block(
			m,
			"Spout",
			trim({
				Size = Vector3.new(0.2, 0.2, 1.4),
				CFrame = CFrame.new(canAt + Vector3.new(0, 1, -0.9)) * CFrame.Angles(math.rad(35), 0, 0),
				Color = rgb(60, 160, 120),
			})
		)
		block(
			m,
			"Handle",
			trim({
				Size = Vector3.new(0.15, 0.7, 0.7),
				CFrame = CFrame.new(canAt + Vector3.new(0, 1.4, 0.2)),
				Color = rgb(60, 160, 120),
			})
		)
	end
	-- 손수레 (흙 실은)
	local cartAt = ground(c.X + 25, c.Z)
	if free(avoid, cartAt, 2.2) then
		local m = model(zone, "Wheelbarrow")
		local base = CFrame.new(cartAt) * CFrame.Angles(0, math.rad(30), 0)
		block(
			m,
			"Tray",
			trim({
				Size = Vector3.new(2, 1, 2.8),
				CFrame = base * CFrame.new(0, 1.3, 0),
				Color = rgb(220, 70, 60),
				Material = Enum.Material.Metal,
			})
		)
		block(
			m,
			"Soil",
			trim({
				Size = Vector3.new(1.7, 0.2, 2.5),
				CFrame = base * CFrame.new(0, 1.85, 0),
				Color = rgb(100, 70, 45),
				Material = Enum.Material.Ground,
			})
		)
		K.make(
			"Part",
			m,
			"Wheel",
			trim({
				Size = Vector3.new(0.3, 1.2, 1.2),
				CFrame = base * CFrame.new(0, 0.6, -1.8),
				Color = rgb(40, 40, 40),
			}),
			Enum.PartType.Cylinder
		)
		for _, x in { -0.8, 0.8 } do
			block(
				m,
				"Handle",
				trim({
					Size = Vector3.new(0.15, 0.15, 2.4),
					CFrame = base * CFrame.new(x, 1.3, 2.2) * CFrame.Angles(math.rad(-10), 0, 0),
					Color = rgb(150, 105, 65),
				})
			)
		end
	end
end

-- 캠핑장: 돔 텐트, 모닥불 돌 테두리와 냄비, 장작 더미, 아이스박스, 랜턴
local function camp(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Camp")
	local c = Z.Camp
	local dome = ground(c.X - 8, c.Z - 14)
	if free(avoid, dome, 3.6) then
		local m = model(zone, "DomeTent")
		ball(m, "Dome", {
			Size = Vector3.new(7, 5.5, 7),
			CFrame = CFrame.new(dome),
			Color = rgb(80, 160, 220),
			Material = Enum.Material.Fabric,
		})
		ball(
			m,
			"Door",
			trim({
				Size = Vector3.new(2.4, 3.4, 0.4),
				CFrame = CFrame.new(dome + Vector3.new(0, 0.4, 3.35)),
				Color = rgb(40, 80, 120),
				Material = Enum.Material.Fabric,
			})
		)
		for _, a in { 45, 135 } do
			block(
				m,
				"Pole",
				trim({
					Size = Vector3.new(0.12, 0.12, 9.6),
					CFrame = CFrame.new(dome + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, math.rad(a), 0),
					Color = rgb(250, 250, 250),
				})
			)
		end
	end
	-- A자 텐트의 바닥 깔개와 줄
	local tent = c + MapLayout.CAMP_TENT
	block(
		zone,
		"Ridge",
		trim({
			Size = Vector3.new(0.25, 0.25, 8.4),
			CFrame = CFrame.new(tent + Vector3.new(0, 4.95, 0)),
			Color = rgb(200, 110, 40),
		})
	)
	-- 모닥불: 돌 테두리, 삼발이 냄비
	local fire = c + MapLayout.CAMP_FIRE
	for k = 1, 9 do
		local a = math.rad(k * 40)
		ball(
			zone,
			"FireStone",
			trim({
				Size = Vector3.new(1, 0.7, 0.9),
				CFrame = CFrame.new(fire + Vector3.new(math.cos(a) * 2.4, 0.2, math.sin(a) * 2.4))
					* CFrame.Angles(0, a, 0),
				Color = rgb(120 + (k % 3) * 10, 118, 112),
				Material = Enum.Material.Slate,
			})
		)
	end
	local top = fire + Vector3.new(0, 4, 0)
	for k = 1, 3 do
		local a = math.rad(k * 120)
		local foot = fire + Vector3.new(math.cos(a) * 2, 0, math.sin(a) * 2)
		block(
			zone,
			"TripodLeg",
			trim({
				Size = Vector3.new(0.18, 0.18, (top - foot).Magnitude),
				CFrame = CFrame.lookAt((top + foot) / 2, top),
				Color = rgb(60, 60, 60),
			})
		)
	end
	post(
		zone,
		"Pot",
		fire + Vector3.new(0, 2.2, 0),
		1.3,
		1.1,
		trim({ Color = rgb(50, 50, 55), Material = Enum.Material.Metal })
	)
	block(
		zone,
		"PotChain",
		trim({
			Size = Vector3.new(0.08, 0.8, 0.08),
			CFrame = CFrame.new(fire + Vector3.new(0, 3.6, 0)),
			Color = rgb(60, 60, 60),
		})
	)
	-- 장작 더미
	local pile = ground(c.X - 14, c.Z + 6)
	if free(avoid, pile, 2) then
		local m = model(zone, "Firewood")
		for row, n in { 3, 2, 1 } do
			for k = 1, n do
				cylinder(m, "Log", {
					Size = Vector3.new(3, 0.8, 0.8),
					CFrame = CFrame.new(pile + Vector3.new(0, 0.35 + (row - 1) * 0.68, (k - (n + 1) / 2) * 0.85)),
					Color = rgb(140 - row * 10, 100, 60),
					Material = Enum.Material.Wood,
					CanCollide = row == 1,
				})
			end
		end
	end
	-- 아이스박스
	local cooler = ground(c.X - 4, c.Z - 1)
	if free(avoid, cooler, 1.2) then
		local m = model(zone, "Cooler")
		block(m, "Box", {
			Size = Vector3.new(2, 1.3, 1.3),
			CFrame = CFrame.new(cooler + Vector3.new(0, 0.65, 0)),
			Color = rgb(230, 70, 60),
			Material = Enum.Material.SmoothPlastic,
		})
		block(
			m,
			"Lid",
			trim({
				Size = Vector3.new(2.1, 0.25, 1.4),
				CFrame = CFrame.new(cooler + Vector3.new(0, 1.4, 0)),
				Color = rgb(250, 250, 250),
			})
		)
	end
	-- 밤에 켜지는 랜턴 기둥
	local lanternAt = ground(c.X + 7, c.Z - 11)
	if free(avoid, lanternAt, 0.8) then
		local m = model(zone, "LanternPost")
		post(m, "Pole", lanternAt, 0.3, 5.5, { Color = rgb(110, 80, 52), Material = Enum.Material.Wood })
		block(
			m,
			"Arm",
			trim({
				Size = Vector3.new(1.4, 0.2, 0.2),
				CFrame = CFrame.new(lanternAt + Vector3.new(0.6, 5.4, 0)),
				Color = rgb(110, 80, 52),
			})
		)
		local glow = block(
			m,
			"Lantern",
			trim({
				Size = Vector3.new(0.7, 0.9, 0.7),
				CFrame = CFrame.new(lanternAt + Vector3.new(1.2, 4.8, 0)),
				Color = rgb(255, 210, 130),
				Material = Enum.Material.Neon,
			})
		)
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.2
		light.Color = rgb(255, 200, 120)
		light.Shadows = false
		light.Enabled = false
		light.Parent = glow
		CollectionService:AddTag(light, "NightLight")
	end
end

-- 공원 전체에 흩뿌리는 자연 장식
local function scatter(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Nature")
	local def = MapLayout
	local function open(x: number, z: number, needRadius: number): boolean
		if MapLayout.isWater(x, z) or MapLayout.groundHeight(x, z) < MapLayout.WATER_LEVEL + 0.5 then
			return false
		end
		if MapLayout.pathDistance(x, z) < 1 or TerrainShape.slope(MapLayout.groundHeight, x, z) > 0.7 then
			return false
		end
		return avoid:free(Vector3.new(x, 0, z), needRadius)
	end
	local function material(x: number, z: number): string
		local h = MapLayout.groundHeight(x, z)
		return MapLayout.terrainMaterial(x, z, h, TerrainShape.slope(MapLayout.groundHeight, x, z))
	end
	local grassColors = { rgb(95, 160, 70), rgb(80, 145, 60), rgb(110, 170, 75) }
	DetailKit.scatter(def, 9101, 560, function(x, z)
		local m = material(x, z)
		return (m == "Grass" or m == "LeafyGrass") and open(x, z, 1.2)
	end, function(i, at)
		DetailKit.grassTuft(zone, at, grassColors[i % #grassColors + 1], 1.3 + (i % 3) * 0.35)
	end)
	-- 들꽃: 작은 무리로
	DetailKit.scatter(def, 9203, 60, function(x, z)
		return material(x, z) == "Grass" and open(x, z, 2.5)
	end, function(i, at, rng)
		local color = PETALS[i % #PETALS + 1]
		for k = 1, 3 do
			local a = rng.range(0, math.pi * 2)
			local r = rng.range(0.3, 1.6)
			local x, z = at.X + math.cos(a) * r, at.Z + math.sin(a) * r
			DetailKit.flower(zone, ground(x, z), color, 1 + rng.range(0, 0.7))
		end
	end)
	-- 숲 바닥: 버섯, 쓰러진 통나무
	DetailKit.scatter(def, 9307, 30, function(x, z)
		return material(x, z) == "LeafyGrass" and open(x, z, 1.5)
	end, function(i, at)
		DetailKit.mushroom(zone, at, if i % 3 == 0 then rgb(240, 240, 230) else rgb(220, 60, 50))
	end)
	DetailKit.scatter(def, 9411, 6, function(x, z)
		local fh = MapLayout.FOREST_HILL.center
		return (Vector3.new(x, 0, z) - fh).Magnitude < MapLayout.FOREST_HILL.radius and open(x, z, 4.5)
	end, function(i, at)
		DetailKit.log(zone, at, i * 1.3, 6 + (i % 3))
	end)
	-- 조약돌
	DetailKit.scatter(def, 9519, 40, function(x, z)
		return MapLayout.pathDistance(x, z) > 1.2 and MapLayout.pathDistance(x, z) < 4 and open(x, z, 1.3)
	end, function(i, at)
		DetailKit.pebbles(zone, at, rgb(150, 145, 135), i)
	end)
end

-- 공원 꾸밈 전체. H = MapBuilder.helpers (벤치·표지판 도우미)
function ParkDetails.build(geometry: Instance, H)
	local details = DetailKit.folder(geometry, "Details")
	local avoid = DetailKit.avoidFor(MapLayout)
	plaza(details, avoid, H)
	paths(details, avoid, H)
	pond(details, avoid)
	hill(details, avoid)
	playground(details, avoid, H)
	picnic(details, avoid)
	flowers(details, avoid)
	camp(details, avoid)
	scatter(details, avoid)
	return details
end

return ParkDetails
