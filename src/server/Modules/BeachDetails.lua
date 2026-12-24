-- BeachDetails: 햇살 해변을 더 자세하게 꾸민다 (Geometry/Details)
--
-- 부두 가로등·갈매기·밧줄, 파라솔과 비치 타월, 배구장, 조개·불가사리·미역, 떠밀려 온 나무,
-- 오두막 창문·서핑보드·샤워기, 매점 아이스크림 간판·의자, 먼 바다 등대와 돛단배, 모래 울타리 등.
-- 쪽지 후보 지점·소품·NPC 자리는 피한다 (DetailKit.avoidFor). BeachBuilder.build가 부른다.

local CollectionService = game:GetService("CollectionService")

local BeachLayout = require(script.Parent.BeachLayout)
local NatureKit = require(script.Parent.NatureKit)
local DetailKit = require(script.Parent.DetailKit)
local TerrainShape = require(script.Parent.TerrainShape)

local K = DetailKit
local block, ball, cylinder, post, trim, model = K.block, K.ball, K.cylinder, K.post, K.trim, K.model

local BeachDetails = {}

local O = BeachLayout.ORIGIN
local Z = BeachLayout.ZONES
local rgb = Color3.fromRGB

-- 로컬 (x, z) → 땅 위 월드 위치
local function ground(x: number, z: number): Vector3
	return O + Vector3.new(x, BeachLayout.groundHeight(x, z), z)
end

local function dry(x: number, z: number): boolean
	return BeachLayout.groundHeight(x, z) > BeachLayout.WATER_LEVEL + 0.4
end

-- 쪽지 자리·소품을 피하고 데크 길도 막지 않는 자리인지 (월드 위치)
local function free(avoid, at: Vector3, radius: number): boolean
	local x, z = at.X - O.X, at.Z - O.Z
	return avoid:free(at, radius) and BeachLayout.pathDistance(x, z) > radius + 1.5
end

local function nightLight(part: BasePart, range: number, color: Color3)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = 1.4
	light.Color = color
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	CollectionService:AddTag(light, "NightLight")
end

local function seagull(parent: Instance, at: Vector3, yaw: number)
	local m = model(parent, "Seagull")
	local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	ball(
		m,
		"Body",
		trim({ Size = Vector3.new(0.6, 0.6, 1.2), CFrame = cf * CFrame.new(0, 0.3, 0), Color = rgb(250, 250, 250) })
	)
	ball(
		m,
		"Head",
		trim({
			Size = Vector3.new(0.45, 0.45, 0.45),
			CFrame = cf * CFrame.new(0, 0.7, -0.45),
			Color = rgb(250, 250, 250),
		})
	)
	block(
		m,
		"Beak",
		trim({
			Size = Vector3.new(0.12, 0.12, 0.35),
			CFrame = cf * CFrame.new(0, 0.66, -0.8),
			Color = rgb(250, 190, 50),
		})
	)
	for _, side in { -1, 1 } do
		block(
			m,
			"Wing",
			trim({
				Size = Vector3.new(0.1, 0.4, 0.9),
				CFrame = cf * CFrame.new(side * 0.32, 0.38, 0.1),
				Color = rgb(150, 155, 165),
			})
		)
	end
end

local function surfboard(parent: Instance, base: Vector3, lean: CFrame, color: Color3)
	ball(
		parent,
		"Surfboard",
		trim({
			Size = Vector3.new(1.6, 6, 0.25),
			CFrame = CFrame.new(base) * lean * CFrame.new(0, 3, 0),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
		})
	)
end

---------------------------------------------------------------------------

-- 부두: 가로등, 벤치, 말뚝과 밧줄, 갈매기, 낚시 양동이
local function pier(parent: Instance, avoid, H)
	local zone = DetailKit.folder(parent, "Pier")
	local x = BeachLayout.PIER_X
	local top = BeachLayout.PIER_DECK_TOP
	local half = BeachLayout.PIER_WIDTH / 2
	local iron = rgb(45, 50, 55)
	for i, z in { -150, -172, -194 } do
		local side = if i % 2 == 0 then -1 else 1
		local at = O + Vector3.new(x + side * (half - 0.6), top, z)
		if avoid:free(at, 0.8) then
			local lamp = model(zone, "PierLamp")
			post(lamp, "Pole", at, 0.35, 7, { Color = iron, Material = Enum.Material.Metal })
			block(
				lamp,
				"Arm",
				trim({
					Size = Vector3.new(1.4, 0.2, 0.2),
					CFrame = CFrame.new(at + Vector3.new(-side * 0.6, 6.9, 0)),
					Color = iron,
				})
			)
			local glow = ball(
				lamp,
				"Globe",
				trim({
					Size = Vector3.new(0.9, 0.9, 0.9),
					CFrame = CFrame.new(at + Vector3.new(-side * 1.2, 6.4, 0)),
					Color = rgb(255, 235, 190),
					Material = Enum.Material.Neon,
				})
			)
			nightLight(glow, 24, rgb(255, 220, 170))
		end
	end
	-- 벤치 (난간 쪽, 바다를 바라봄)
	local benchAt = O + Vector3.new(x + half - 1.6, top, -162)
	if avoid:free(benchAt, 3.2) then
		H.bench(zone, "PierBench", CFrame.lookAt(benchAt, benchAt + Vector3.new(-1, 0, 0)))
	end
	-- 계선주와 밧줄 뭉치
	for k, z in { -200, -186 } do
		local at = O + Vector3.new(x - half + 1, top, z)
		if avoid:free(at, 1) then
			post(zone, "Bollard", at, 0.9, 1.1, { Color = rgb(60, 60, 65), Material = Enum.Material.Metal })
			post(zone, "BollardCap", at + Vector3.new(0, 1.1, 0), 1.2, 0.25, trim({ Color = rgb(60, 60, 65) }))
			if k == 1 then
				post(
					zone,
					"RopeCoil",
					at + Vector3.new(1.5, 0, 0.6),
					1.5,
					0.35,
					trim({ Color = rgb(200, 175, 120), Material = Enum.Material.Fabric })
				)
				post(
					zone,
					"RopeCoil2",
					at + Vector3.new(1.5, 0.35, 0.6),
					1.1,
					0.3,
					trim({ Color = rgb(200, 175, 120), Material = Enum.Material.Fabric })
				)
			end
		end
	end
	-- 난간 위 갈매기
	for k, z in { -146, -168, -191, -203 } do
		local side = if k % 2 == 0 then 1 else -1
		seagull(zone, O + Vector3.new(x + side * (half - 0.3), top + 2.8, z), math.rad(k * 70))
	end
	-- 낚시 양동이
	local bucketAt = O + Vector3.new(x + 3.6, top, BeachLayout.PIER_NORTH_Z + 6)
	if avoid:free(bucketAt, 0.8) then
		post(
			zone,
			"FishBucket",
			bucketAt,
			1.2,
			1.2,
			trim({ Color = rgb(80, 140, 210), Material = Enum.Material.SmoothPlastic })
		)
		post(
			zone,
			"Water",
			bucketAt + Vector3.new(0, 1.22, 0),
			1.05,
			0.1,
			trim({ Color = rgb(90, 170, 210), Material = Enum.Material.Glass, Transparency = 0.3 })
		)
	end
end

-- 망루: 깃대와 깃발, 구조 보드
local function lifeguard(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Lifeguard")
	local c = Z.Lifeguard
	local flagAt = ground(c.X - 6, c.Z + 9)
	if free(avoid, flagAt, 0.6) then
		post(zone, "FlagPole", flagAt, 0.3, 12, { Color = rgb(240, 240, 240), Material = Enum.Material.Metal })
		block(
			zone,
			"FlagRed",
			trim({
				Size = Vector3.new(0.08, 1.5, 3.2),
				CFrame = CFrame.new(flagAt + Vector3.new(0, 11.1, 1.7)),
				Color = rgb(230, 50, 50),
				Material = Enum.Material.Fabric,
			})
		)
		block(
			zone,
			"FlagYellow",
			trim({
				Size = Vector3.new(0.08, 1.5, 3.2),
				CFrame = CFrame.new(flagAt + Vector3.new(0, 9.6, 1.7)),
				Color = rgb(255, 210, 40),
				Material = Enum.Material.Fabric,
			})
		)
	end
	local h = BeachLayout.TOWER_HALF
	-- 지붕을 받치는 기둥 (망루 바닥에서 지붕까지)
	local base = ground(c.X, c.Z)
	local height = BeachLayout.TOWER_HEIGHT
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		block(
			zone,
			"RoofPost",
			trim({
				Size = Vector3.new(0.4, 5.6, 0.4),
				CFrame = CFrame.new(base + corner * (h + 0.6) + Vector3.new(0, height + 3.2, 0)),
				Color = rgb(245, 245, 245),
				Material = Enum.Material.Wood,
			})
		)
	end
	local boardAt = ground(c.X + h + 0.9, c.Z + 1)
	if avoid:free(boardAt, 0.8) then
		ball(
			zone,
			"RescueBoard",
			trim({
				Size = Vector3.new(0.3, 7, 1.8),
				CFrame = CFrame.new(boardAt + Vector3.new(0, 3.3, 0)) * CFrame.Angles(0, 0, math.rad(-12)),
				Color = rgb(240, 80, 50),
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
end

-- 매점: 아이스크림 간판, 메뉴판, 의자, 서핑보드, 쓰레기통
local function kiosk(parent: Instance, avoid, H)
	local zone = DetailKit.folder(parent, "Kiosk")
	local k = BeachLayout.KIOSK
	local c = ground(k.X, k.Z)
	-- 지붕 위 아이스크림 간판
	local cone = c + Vector3.new(0, 7.7, 0)
	K.make(
		"Part",
		zone,
		"Cone",
		trim({
			Size = Vector3.new(2.6, 1.6, 1.6),
			CFrame = CFrame.new(cone + Vector3.new(0, -0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = rgb(215, 160, 90),
			Material = Enum.Material.SmoothPlastic,
		}),
		Enum.PartType.Cylinder
	)
	for i, color in { rgb(255, 160, 190), rgb(250, 245, 230), rgb(140, 90, 60) } do
		ball(
			zone,
			"Scoop" .. i,
			trim({
				Size = Vector3.new(1.9, 1.7, 1.9),
				CFrame = CFrame.new(cone + Vector3.new((i - 2) * 0.4, 1.3 + (i - 1) * 1.05, 0)),
				Color = color,
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
	ball(
		zone,
		"Cherry",
		trim({
			Size = Vector3.new(0.6, 0.6, 0.6),
			CFrame = CFrame.new(cone + Vector3.new(0.2, 4.4, 0)),
			Color = rgb(220, 30, 40),
		})
	)
	-- 메뉴판 (앞면 벽)
	local menu = block(
		zone,
		"Menu",
		trim({
			Size = Vector3.new(4.5, 2, 0.15),
			CFrame = CFrame.new(c + Vector3.new(0, 4.6, 3.08)),
			Color = rgb(60, 90, 70),
			Material = Enum.Material.SmoothPlastic,
		})
	)
	H.sign(menu, "Sign.Kiosk", "Snack Bar")
	-- 높은 의자 3개
	for i, dx in { -1, 1.5, 4 } do
		local at = c + Vector3.new(dx, 0, 5.2)
		if avoid:free(at, 0.6) then
			post(
				zone,
				"StoolLeg" .. i,
				at,
				0.25,
				2.3,
				trim({ Color = rgb(200, 200, 205), Material = Enum.Material.Metal })
			)
			post(
				zone,
				"Stool" .. i,
				at + Vector3.new(0, 2.3, 0),
				1.2,
				0.3,
				trim({ Color = rgb(240, 90, 90), Material = Enum.Material.SmoothPlastic })
			)
		end
	end
	-- 옆벽에 기댄 서핑보드
	local colors = { rgb(255, 200, 60), rgb(80, 190, 220), rgb(240, 110, 150) }
	for i = 1, 3 do
		local at = c + Vector3.new(-4.4, 0, -1.6 + (i - 1) * 1.4)
		surfboard(zone, at + Vector3.new(-0.6, 0, 0), CFrame.Angles(0, math.rad(90), math.rad(-10)), colors[i])
	end
	local bin = ground(k.X + 6, k.Z + 6)
	if free(avoid, bin, 1.2) then
		DetailKit.trashBin(zone, bin, rgb(70, 140, 200))
	end
end

-- 오두막: 뒷벽 창문, 문 앞 계단, 지붕 띠, 기댄 서핑보드, 야외 샤워기
local function huts(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Huts")
	local c = ground(Z.Huts.X, Z.Huts.Z)
	local size = BeachLayout.HUT_SIZE
	local stripe = { rgb(255, 255, 255), rgb(255, 230, 120), rgb(255, 255, 255), rgb(255, 180, 200) }
	local boards = { rgb(255, 200, 60), rgb(80, 190, 220), rgb(240, 110, 150), rgb(130, 220, 120) }
	for i, offset in BeachLayout.HUTS do
		local p = c + offset
		local wallZ = (size.Z - 2) / 2
		-- 뒷벽 창문 (파란 유리 + 흰 창틀)
		block(
			zone,
			"WindowFrame",
			trim({
				Size = Vector3.new(2.4, 2.4, 0.2),
				CFrame = CFrame.new(p + Vector3.new(0, 4.5, -wallZ - 0.1)),
				Color = rgb(255, 255, 255),
			})
		)
		block(
			zone,
			"Window",
			trim({
				Size = Vector3.new(1.9, 1.9, 0.2),
				CFrame = CFrame.new(p + Vector3.new(0, 4.5, -wallZ - 0.2)),
				Color = rgb(150, 210, 240),
				Material = Enum.Material.Glass,
				Transparency = 0.2,
			})
		)
		-- 문에 둥근 창과 손잡이
		K.make(
			"Part",
			zone,
			"Porthole",
			trim({
				Size = Vector3.new(0.1, 1, 1),
				CFrame = CFrame.new(p + Vector3.new(0, 3.8, wallZ + 0.26)) * CFrame.Angles(0, math.rad(90), 0),
				Color = rgb(150, 210, 240),
				Material = Enum.Material.Glass,
			}),
			Enum.PartType.Cylinder
		)
		ball(
			zone,
			"Knob",
			trim({
				Size = Vector3.new(0.3, 0.3, 0.3),
				CFrame = CFrame.new(p + Vector3.new(0.8, 2.4, wallZ + 0.3)),
				Color = rgb(230, 190, 60),
			})
		)
		-- 지붕 아래 띠
		block(
			zone,
			"Trim",
			trim({
				Size = Vector3.new(size.X - 2.6, 0.5, size.Z - 1.6),
				CFrame = CFrame.new(p + Vector3.new(0, size.Y - 2.4, 0)),
				Color = stripe[i],
				Material = Enum.Material.Wood,
			})
		)
		-- 뒷벽에 기댄 서핑보드
		surfboard(zone, p + Vector3.new(-1.8, 0, -wallZ - 1.3), CFrame.Angles(math.rad(-10), 0, 0), boards[i])
	end
	-- 야외 샤워기
	local showerAt = ground(Z.Huts.X - 28, Z.Huts.Z + 6)
	if free(avoid, showerAt, 1.2) then
		local m = model(zone, "Shower")
		block(m, "Tray", {
			Size = Vector3.new(3, 0.3, 3),
			CFrame = CFrame.new(showerAt + Vector3.new(0, 0.15, 0)),
			Color = rgb(170, 125, 80),
			Material = Enum.Material.WoodPlanks,
		})
		post(
			m,
			"Pipe",
			showerAt + Vector3.new(0, 0, -1.2),
			0.3,
			7,
			trim({ Color = rgb(200, 200, 205), Material = Enum.Material.Metal })
		)
		block(
			m,
			"Arm",
			trim({
				Size = Vector3.new(0.25, 0.25, 1.2),
				CFrame = CFrame.new(showerAt + Vector3.new(0, 6.9, -0.6)),
				Color = rgb(200, 200, 205),
			})
		)
		post(m, "Head", showerAt + Vector3.new(0, 6.5, 0), 0.9, 0.3, trim({ Color = rgb(200, 200, 205) }))
	end
end

-- 모래성 마당: 양동이와 삽
local function sandcastles(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Sandcastles")
	local c = Z.Sandcastles
	local colors = { rgb(255, 90, 90), rgb(80, 170, 255), rgb(255, 210, 60), rgb(130, 220, 120) }
	for i, spot in
		{
			Vector3.new(-8, 0, 2),
			Vector3.new(10, 0, -4),
			Vector3.new(3, 0, 15),
			Vector3.new(-14, 0, -2),
			Vector3.new(17, 0, -2),
		}
	do
		local at = ground(c.X + spot.X, c.Z + spot.Z)
		if avoid:free(at, 0.8) then
			local color = colors[i % #colors + 1]
			if i % 2 == 1 then
				post(zone, "Pail", at, 1.2, 1.1, trim({ Color = color, Material = Enum.Material.SmoothPlastic }))
				block(
					zone,
					"PailHandle",
					trim({
						Size = Vector3.new(1.2, 0.1, 0.1),
						CFrame = CFrame.new(at + Vector3.new(0, 1.6, 0)),
						Color = color,
					})
				)
			else
				-- 엎어 놓은 양동이 모양 성 탑
				post(zone, "Turret", at, 1.4, 1.2, trim({ Color = rgb(225, 195, 135), Material = Enum.Material.Sand }))
			end
			block(
				zone,
				"Spade",
				trim({
					Size = Vector3.new(0.2, 1.6, 0.6),
					CFrame = CFrame.new(at + Vector3.new(1, 0.5, 0.4))
						* CFrame.Angles(0, math.rad(i * 50), math.rad(60)),
					Color = colors[(i + 1) % #colors + 1],
					Material = Enum.Material.SmoothPlastic,
				})
			)
		end
	end
end

-- 배구장: 기둥 두 개, 그물, 공, 모래 위 줄
local function volleyball(parent: Instance, avoid, H)
	local zone = DetailKit.folder(parent, "Volleyball")
	for _, spot in
		{ Vector3.new(25, 0, -78), Vector3.new(-50, 0, -75), Vector3.new(120, 0, -85), Vector3.new(-30, 0, -60) }
	do
		local c = ground(spot.X, spot.Z)
		local ok = true
		for dx = -10, 10, 5 do
			for dz = -5, 5, 5 do
				local q = ground(spot.X + dx, spot.Z + dz)
				if
					not avoid:free(q, 1.5)
					or BeachLayout.pathDistance(spot.X + dx, spot.Z + dz) < 3
					or not dry(spot.X + dx, spot.Z + dz)
				then
					ok = false
				end
			end
		end
		if ok then
			local m = model(zone, "Court")
			for _, dx in { -4.5, 4.5 } do
				post(
					m,
					"NetPost",
					c + Vector3.new(dx, -0.3, 0),
					0.4,
					6.2,
					{ Color = rgb(240, 240, 240), Material = Enum.Material.Metal }
				)
			end
			block(
				m,
				"Net",
				trim({
					Size = Vector3.new(9, 1.8, 0.08),
					CFrame = CFrame.new(c + Vector3.new(0, 4.7, 0)),
					Color = rgb(250, 250, 250),
					Material = Enum.Material.Fabric,
					Transparency = 0.45,
				})
			)
			block(
				m,
				"NetTape",
				trim({
					Size = Vector3.new(9, 0.25, 0.3),
					CFrame = CFrame.new(c + Vector3.new(0, 5.6, 0)),
					Color = rgb(255, 255, 255),
				})
			)
			for _, line in { { 0, -8, 16, 0.2 }, { 0, 8, 16, 0.2 }, { -8, 0, 0.2, 16 }, { 8, 0, 0.2, 16 } } do
				block(
					m,
					"Line",
					trim({
						Size = Vector3.new(line[3], 0.08, line[4]),
						CFrame = CFrame.new(ground(spot.X + line[1], spot.Z + line[2]) + Vector3.new(0, 0.05, 0)),
						Color = rgb(60, 120, 220),
					})
				)
			end
			ball(
				m,
				"Ball",
				trim({
					Size = Vector3.new(1.2, 1.2, 1.2),
					CFrame = CFrame.new(c + Vector3.new(2.5, 0.6, 3.5)),
					Color = rgb(255, 230, 90),
				})
			)
			local signAt = c + Vector3.new(-6.5, 0, 0)
			local board = block(
				m,
				"SignBoard",
				trim({
					Size = Vector3.new(3.4, 1.2, 0.2),
					CFrame = CFrame.new(signAt + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, math.rad(90), 0),
					Color = rgb(250, 240, 215),
					Material = Enum.Material.WoodPlanks,
				})
			)
			post(m, "SignPost", signAt, 0.3, 2.2, trim({ Color = rgb(140, 100, 62) }))
			H.sign(board, "Sign.Volleyball", "Volleyball")
			return
		end
	end
end

-- 파라솔과 비치 타월 (모래사장에 듬성듬성)
local function sunbathing(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Sunbathing")
	local sets = {
		{ rgb(255, 255, 255), rgb(240, 80, 80) },
		{ rgb(255, 255, 255), rgb(60, 150, 230) },
		{ rgb(255, 230, 90), rgb(255, 140, 50) },
		{ rgb(255, 255, 255), rgb(90, 200, 140) },
	}
	local towels = { rgb(255, 120, 150), rgb(90, 190, 230), rgb(255, 210, 70), rgb(160, 120, 230) }
	DetailKit.scatter(BeachLayout, 7301, 9, function(x, z)
		local shore = BeachLayout.shoreZ(x)
		if z < shore + 10 or z > shore + 75 or not dry(x, z) then
			return false
		end
		if TerrainShape.slope(BeachLayout.groundHeight, x, z) > 0.25 then
			return false
		end
		return free(avoid, O + Vector3.new(x, 0, z), 4.5)
	end, function(i, at)
		local colors = sets[i % #sets + 1]
		DetailKit.parasol(zone, at, colors[1], colors[2], 4.5, math.rad(6))
		local towelAt = at + Vector3.new(2.2, 0, 1.5)
		block(
			zone,
			"Towel",
			trim({
				Size = Vector3.new(2.6, 0.1, 5),
				CFrame = CFrame.new(towelAt + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, math.rad(i * 23), 0),
				Color = towels[i % #towels + 1],
				Material = Enum.Material.Fabric,
			})
		)
		block(
			zone,
			"TowelStripe",
			trim({
				Size = Vector3.new(2.8, 0.3, 0.6),
				CFrame = CFrame.new(towelAt + Vector3.new(0, 0.1, 0))
					* CFrame.Angles(0, math.rad(i * 23), 0)
					* CFrame.new(0, 0, 1.4),
				Color = rgb(255, 255, 255),
				Material = Enum.Material.Fabric,
			})
		)
		if i % 3 == 0 then
			-- 비치볼 (줄무늬 대신 반반 색)
			local b = at + Vector3.new(-2.5, 0.7, 2)
			ball(
				zone,
				"BeachBall",
				trim({ Size = Vector3.new(1.4, 1.4, 1.4), CFrame = CFrame.new(b), Color = rgb(255, 255, 255) })
			)
			ball(
				zone,
				"BeachBallColor",
				trim({ Size = Vector3.new(1.42, 1.42, 0.7), CFrame = CFrame.new(b), Color = rgb(240, 70, 70) })
			)
		end
	end)
end

-- 먼 바다: 등대 섬, 돛단배 두 척, 바위
local function sea(parent: Instance)
	local zone = DetailKit.folder(parent, "Sea")
	local water = BeachLayout.WATER_LEVEL
	local isle = O + Vector3.new(170, water, -330)
	ball(
		zone,
		"Islet",
		trim({
			Size = Vector3.new(34, 12, 28),
			CFrame = CFrame.new(isle),
			Color = rgb(120, 115, 105),
			Material = Enum.Material.Slate,
		})
	)
	ball(
		zone,
		"IsletGrass",
		trim({
			Size = Vector3.new(22, 4, 18),
			CFrame = CFrame.new(isle + Vector3.new(-2, 4.4, 1)),
			Color = rgb(110, 160, 80),
			Material = Enum.Material.Grass,
		})
	)
	local base = isle + Vector3.new(2, 5, -2)
	for i = 0, 3 do
		post(
			zone,
			"Tower",
			base + Vector3.new(0, i * 4, 0),
			5 - i * 0.5,
			4,
			trim({
				Color = if i % 2 == 0 then rgb(250, 250, 250) else rgb(220, 50, 50),
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end
	post(zone, "Gallery", base + Vector3.new(0, 16, 0), 4.6, 0.4, trim({ Color = rgb(50, 50, 55) }))
	local lamp = post(
		zone,
		"Lamp",
		base + Vector3.new(0, 16.4, 0),
		2.4,
		2.4,
		trim({
			Color = rgb(255, 240, 180),
			Material = Enum.Material.Neon,
		})
	)
	nightLight(lamp, 60, rgb(255, 240, 190))
	post(zone, "Cap", base + Vector3.new(0, 18.8, 0), 3, 0.8, trim({ Color = rgb(220, 50, 50) }))
	ball(
		zone,
		"CapTop",
		trim({
			Size = Vector3.new(1.6, 1.6, 1.6),
			CFrame = CFrame.new(base + Vector3.new(0, 20, 0)),
			Color = rgb(220, 50, 50),
		})
	)
	for i, spot in { Vector3.new(60, 0, -290), Vector3.new(-170, 0, -380) } do
		local b = O + Vector3.new(spot.X, water, spot.Z)
		local m = model(zone, "Sailboat" .. i)
		block(
			m,
			"Hull",
			trim({
				Size = Vector3.new(4.5, 2, 13),
				CFrame = CFrame.new(b + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.rad(i * 40), 0),
				Color = if i == 1 then rgb(240, 90, 80) else rgb(70, 120, 200),
			})
		)
		block(
			m,
			"Mast",
			trim({
				Size = Vector3.new(0.4, 13, 0.4),
				CFrame = CFrame.new(b + Vector3.new(0, 7.5, 0)),
				Color = rgb(120, 85, 55),
			})
		)
		K.wedge(
			m,
			"Sail",
			trim({
				Size = Vector3.new(0.2, 11, 7),
				CFrame = CFrame.new(b + Vector3.new(0, 7.5, 0))
					* CFrame.Angles(0, math.rad(i * 40), 0)
					* CFrame.new(0, 0, 3.4),
				Color = rgb(255, 250, 235),
				Material = Enum.Material.Fabric,
			})
		)
	end
	-- 바다 위 바위 몇 개
	for i, spot in { Vector3.new(-205, 0, -225), Vector3.new(-170, 0, -236), Vector3.new(210, 0, -215) } do
		local rock = ball(
			zone,
			"SeaRock" .. i,
			trim({
				Size = Vector3.new(8 + i * 2, 5, 7 + i),
				CFrame = CFrame.new(O + Vector3.new(spot.X, water + 0.5, spot.Z)) * CFrame.Angles(0, i, 0.1),
				Color = rgb(115, 110, 105),
				Material = Enum.Material.Slate,
			})
		)
		if NatureKit.on(BeachLayout.ID) then
			NatureKit.coverRock(rock, i)
		end
	end
end

-- 모래 언덕 앞 모래 울타리 (얇은 나무 살)
local function duneFences(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "DuneFences")
	for i, dune in BeachLayout.DUNES do
		if i % 2 == 1 then
			local a0 = math.rad(250 + i * 9)
			local m = model(zone, "SandFence" .. i)
			local count = 0
			for k = 0, 11 do
				local a = a0 + k * 0.07
				local x, z =
					dune.center.X + math.cos(a) * (dune.radius + 1), dune.center.Z + math.sin(a) * (dune.radius + 1)
				local at = ground(x, z)
				if avoid:free(at, 0.6) and BeachLayout.pathDistance(x, z) > 2 and dry(x, z) then
					block(
						m,
						"Slat",
						trim({
							Size = Vector3.new(0.35, 2.4 + (k % 2) * 0.3, 0.12),
							CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
								* CFrame.Angles(0, -a, math.rad(k % 3 - 1) * 3),
							Color = rgb(190, 155, 110),
							Material = Enum.Material.Wood,
						})
					)
					count += 1
				end
			end
			if count == 0 then
				m:Destroy()
			end
		end
	end
end

-- 흩뿌리기: 조개, 불가사리, 미역, 떠밀려 온 나무, 게, 잔디와 들꽃 (남쪽 잔디밭)
local function scatter(parent: Instance, avoid)
	local zone = DetailKit.folder(parent, "Nature")
	local def = BeachLayout
	local function open(x: number, z: number, r: number): boolean
		return dry(x, z) and BeachLayout.pathDistance(x, z) > 1 and avoid:free(O + Vector3.new(x, 0, z), r)
	end
	local function material(x: number, z: number): string
		local h = BeachLayout.groundHeight(x, z)
		return BeachLayout.terrainMaterial(x, z, h, TerrainShape.slope(BeachLayout.groundHeight, x, z))
	end
	-- 크림색 쪽지와 헷갈리지 않게 진한 색만
	local shellColors = { rgb(240, 150, 140), rgb(225, 140, 95), rgb(185, 150, 205), rgb(200, 120, 120) }
	DetailKit.scatter(def, 7411, 110, function(x, z)
		local shore = BeachLayout.shoreZ(x)
		return z > shore + 1 and z < shore + 45 and material(x, z) == "Sand" and open(x, z, 0.8)
	end, function(i, at)
		ball(
			zone,
			"Shell",
			trim({
				Size = Vector3.new(0.7, 0.25, 0.6),
				CFrame = CFrame.new(at + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, i, 0),
				Color = shellColors[i % #shellColors + 1],
				Material = Enum.Material.SmoothPlastic,
			})
		)
	end)
	DetailKit.scatter(def, 7523, 16, function(x, z)
		local shore = BeachLayout.shoreZ(x)
		return z > shore + 1 and z < shore + 25 and open(x, z, 0.8)
	end, function(i, at)
		local m = model(zone, "Starfish")
		for k = 1, 5 do
			block(
				m,
				"Arm",
				trim({
					Size = Vector3.new(0.3, 0.12, 0.7),
					CFrame = CFrame.new(at + Vector3.new(0, 0.06, 0))
						* CFrame.Angles(0, math.rad(k * 72 + i * 11), 0)
						* CFrame.new(0, 0, 0.3),
					Color = if i % 2 == 0 then rgb(255, 130, 80) else rgb(240, 90, 120),
				})
			)
		end
	end)
	-- 물가 미역
	DetailKit.scatter(def, 7631, 40, function(x, z)
		local shore = BeachLayout.shoreZ(x)
		return z > shore - 0.5
			and z < shore + 4
			and BeachLayout.pathDistance(x, z) > 1
			and avoid:free(O + Vector3.new(x, 0, z), 0.8)
	end, function(_, at)
		DetailKit.grassTuft(zone, at + Vector3.new(0, -0.3, 0), rgb(60, 100, 50), 0.9)
	end)
	-- 떠밀려 온 나무
	DetailKit.scatter(def, 7741, 7, function(x, z)
		local shore = BeachLayout.shoreZ(x)
		return z > shore + 3 and z < shore + 30 and open(x, z, 4)
	end, function(i, at)
		local m = model(zone, "Driftwood")
		cylinder(
			m,
			"Log",
			trim({
				Size = Vector3.new(5 + i % 3, 0.9, 0.9),
				CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, i * 1.7, 0),
				Color = rgb(190, 175, 150),
				Material = Enum.Material.Wood,
			})
		)
		cylinder(
			m,
			"Branch",
			trim({
				Size = Vector3.new(2, 0.4, 0.4),
				CFrame = CFrame.new(at + Vector3.new(0, 0.5, 0))
					* CFrame.Angles(0, i * 1.7 + 0.6, 0.3)
					* CFrame.new(1.2, 0, 0),
				Color = rgb(190, 175, 150),
				Material = Enum.Material.Wood,
			})
		)
	end)
	-- 게
	DetailKit.scatter(def, 7853, 8, function(x, z)
		local shore = BeachLayout.shoreZ(x)
		return z > shore + 1 and z < shore + 20 and open(x, z, 1)
	end, function(i, at)
		local m = model(zone, "Crab")
		local cf = CFrame.new(at + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, i * 0.9, 0)
		ball(m, "Body", trim({ Size = Vector3.new(1.3, 0.6, 1), CFrame = cf, Color = rgb(230, 80, 60) }))
		for _, side in { -1, 1 } do
			ball(
				m,
				"Claw",
				trim({
					Size = Vector3.new(0.5, 0.35, 0.5),
					CFrame = cf * CFrame.new(side * 0.8, 0.1, -0.5),
					Color = rgb(230, 80, 60),
				})
			)
			ball(
				m,
				"Eye",
				trim({
					Size = Vector3.new(0.18, 0.18, 0.18),
					CFrame = cf * CFrame.new(side * 0.2, 0.4, -0.35),
					Color = rgb(20, 20, 20),
				})
			)
		end
	end)
	-- 남쪽 잔디밭
	local grassColors = { rgb(95, 160, 70), rgb(80, 145, 60), rgb(110, 170, 75) }
	DetailKit.scatter(def, 7967, 260, function(x, z)
		return material(x, z) == "Grass" and open(x, z, 1.2)
	end, function(i, at)
		DetailKit.grassTuft(zone, at, grassColors[i % #grassColors + 1], 1.3 + (i % 3) * 0.3)
	end)
	local petals = { rgb(255, 230, 90), rgb(255, 255, 255), rgb(240, 120, 170), rgb(255, 150, 60) }
	DetailKit.scatter(def, 8071, 35, function(x, z)
		return material(x, z) == "Grass" and open(x, z, 2.5)
	end, function(i, at, rng)
		for _ = 1, 3 do
			local a, r = rng.range(0, math.pi * 2), rng.range(0.3, 1.5)
			local x, z = at.X - O.X + math.cos(a) * r, at.Z - O.Z + math.sin(a) * r
			DetailKit.flower(zone, ground(x, z), petals[i % #petals + 1], 1 + rng.range(0, 0.6))
		end
	end)
end

-- 해변 꾸밈 전체. H = MapBuilder.helpers
function BeachDetails.build(geometry: Instance, H)
	local details = DetailKit.folder(geometry, "Details")
	local avoid = DetailKit.avoidFor(BeachLayout)
	pier(details, avoid, H)
	lifeguard(details, avoid)
	kiosk(details, avoid, H)
	huts(details, avoid)
	sandcastles(details, avoid)
	volleyball(details, avoid, H)
	sunbathing(details, avoid)
	sea(details)
	duneFences(details, avoid)
	scatter(details, avoid)
	-- 길 안내 표지판 (큰 갈림길)
	local signAt = ground(-7, 45)
	if free(avoid, signAt, 1) then
		local function yawTo(target: Vector3): number
			local t = O + target
			return math.atan2(t.Z - signAt.Z, t.X - signAt.X)
		end
		DetailKit.signpost(details, signAt, {
			{ "Sign.Pier", "Pier", yawTo(Z.Pier) },
			{ "Sign.Lifeguard", "Lifeguard", yawTo(Z.Lifeguard) },
			{ "Sign.Huts", "Beach Huts", yawTo(Z.Huts) },
			{ "Sign.Kiosk", "Snack Bar", yawTo(BeachLayout.KIOSK) },
		}, H.sign)
	end
	DetailKit.startLineDecor(DetailKit.folder(details, "StartLine"), O, BeachLayout.START_LINE_Z)
	return details
end

return BeachDetails
