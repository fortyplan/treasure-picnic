-- SweetsBuilder: 네 번째 맵 "과자 나라"를 코드로 만든다 (기획서 v1.23, 4.3절)
--
-- 만든 결과
--   Workspace.Terrain                         크림색 땅, 쿠키·초콜릿 길, 초콜릿 산, 초콜릿 강(물 지형, 색은 SweetsLayout.WATER)
--   Workspace/Maps/SweetsLand/Geometry/       지팡이 사탕 문, 2층 과자집 6채(SweetsHouses), 왕케이크, 초콜릿 폭포, 웨하스 다리,
--                                             아이스크림, 솜사탕 수레, 도넛 마당, 젤리 곰, 가로등, 사탕 나무
--   Workspace/Maps/SweetsLand/Geometry/Details/  땅에 뿌린 스프링클, 포장 사탕 (쪽지 자리는 피한다)
--   Boundary/, StartLine/, ActiveLayout/      다른 맵과 같음
--
-- 좌표 기준은 SweetsLayout에 있다. 이미 같은 이름의 폴더가 Workspace에 있으면 만들지 않는다.

local DetailKit = require(script.Parent.DetailKit)
local MapBuilder = require(script.Parent.MapBuilder)
local SweetsHouses = require(script.Parent.SweetsHouses)
local Kit = require(script.Parent.SweetsKit)
local SweetsLayout = require(script.Parent.SweetsLayout)
local TerrainBuilder = require(script.Parent.TerrainBuilder)

local H = MapBuilder.helpers
local folder, make, block, ball, disc, sign = H.folder, H.make, H.block, H.ball, H.disc, H.sign
local trim = DetailKit.trim

local SweetsBuilder = {}

local Z = SweetsLayout.ZONES
local O = SweetsLayout.ORIGIN
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

local CREAM, RED, COOKIE, DARK_COOKIE = Kit.CREAM, Kit.RED, Kit.COOKIE, Kit.DARK_COOKIE
local CHOCO, MILK_CHOCO, WAFER = Kit.CHOCO, Kit.MILK_CHOCO, Kit.WAFER
local CANDY, FLOSS = Kit.CANDY, Kit.FLOSS
local pick, ground, up, rod, ellipsoid = Kit.pick, Kit.ground, Kit.up, Kit.rod, Kit.ellipsoid
local nightLight, candyCane, lollipopHead = Kit.nightLight, Kit.candyCane, Kit.lollipopHead
local donut, creamRing = Kit.donut, Kit.creamRing

---------------------------------------------------------------------------
-- 지팡이 사탕 문과 큰길
---------------------------------------------------------------------------
local function buildGate(geometry: Instance)
	local zone = folder(geometry, "Gate")
	for i, side in { -1, 1 } do
		candyCane(zone, "GateCane" .. i, ground(side * 12, SweetsLayout.GATE_Z), 21, 2.4, Vector3.new(-side, 0, 0))
		candyCane(zone, "SmallCane" .. i, ground(side * 17, SweetsLayout.GATE_Z), 13, 1.6, Vector3.new(side, 0, 0))
	end
	local board = block(zone, "Sign", {
		Size = Vector3.new(17, 4.4, 1),
		CFrame = CFrame.new(up(ground(0, SweetsLayout.GATE_Z), 14.5)),
		Color = WAFER,
		Material = SMOOTH,
	})
	sign(board, "Map.SweetsLand", "Sweets Land")
	block(zone, "SignFrame", {
		Size = Vector3.new(18, 5.4, 0.7),
		CFrame = CFrame.new(up(ground(0, SweetsLayout.GATE_Z), 14.5)),
		Color = CHOCO,
		Material = SMOOTH,
	})
	for k = 0, 8 do
		ball(
			zone,
			"SignCandy",
			trim({
				Size = Vector3.one * 1.1,
				CFrame = CFrame.new(up(ground(-8.6 + k * 2.15, SweetsLayout.GATE_Z), 17.4)),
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
-- 왕케이크
---------------------------------------------------------------------------
local function buildCake(geometry: Instance)
	local zone = folder(geometry, "Cake")
	local c = ground(Z.Square.X, Z.Square.Z)
	local colors = { CANDY[1]:Lerp(CREAM, 0.35), Color3.fromRGB(140, 220, 190), Color3.fromRGB(196, 164, 250) }
	disc(zone, "Plate", up(c, 0.2), SweetsLayout.CAKE_TIERS[1][1] * 2 + 3, 0.8, { Color = CREAM, Material = SMOOTH })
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
		local foot = up(c, y + 0.6) + Vector3.new(math.cos(a) * 3.2, 0, math.sin(a) * 3.2)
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
			{ -15.2, 3, 3, 6, 9 },
			{ 15.2, 2.5, 3, 6, 8 },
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
					p.Size += Vector3.new(0.24, 0, 0.24) -- 난간과 옆면이 겹쳐 깜빡이지 않게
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
					Size = Vector3.new(bridge.width - 1, 0.3, 0.5),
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
		local s = if i == 2 then 1.4 else 1
		local g = ground(p.X, p.Z)
		-- 젤리집 쪽을 바라본다
		local look = ground(-78, 122)
		local cf = CFrame.lookAt(g, Vector3.new(look.X, g.Y, look.Z))
		Kit.gummyBear(zone, "GummyBear" .. i, cf, s, pick({ CANDY[1], CANDY[4], CANDY[3] }, i))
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
	DetailKit.scatter(SweetsLayout, 4101, 260, open(1), function(i, g, rng)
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
	DetailKit.scatter(SweetsLayout, 4102, 40, open(2), function(i, g, rng)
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
	SweetsHouses.build(geometry)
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
