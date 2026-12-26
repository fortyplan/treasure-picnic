--[[
	맵 꾸밈 점검 (Lune)
	  lune run tests/sim/maps.luau build/sim.rbxlx
	공원과 해변을 코드로 만들어 보고, 꾸밈(Geometry/Details)이 쪽지 숨김 자리를 가리거나
	봇이 서는 자리·소품을 막지 않는지, 파트 수가 휴대폰에 무리 없는지 확인한다.
	MAP_DUMP=폴더 를 주면 맵마다 파트·지형·후보 지점을 JSON으로 저장한다 (미리보기 그림용).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3 = roblox.Vector3

local H = require("./harness")
local flickers = require("./flicker")
H.verbose = process.env.SIM_VERBOSE == "1"
H.boot(process.args[1] or "build/sim.rbxlx")

local place = H.place
local SSS = place:GetService("ServerScriptService")
local ServerStorage = place:GetService("ServerStorage")

local failures = {}
local function check(cond, name, detail)
	if cond then
		print("  ✓ " .. name)
	else
		print("  ✗ " .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
		table.insert(failures, name)
	end
end

local Modules = SSS.Server.Modules
local MapRegistry = H.require(Modules.MapRegistry)
local LayoutBuilder = H.require(Modules.LayoutBuilder)
MapRegistry.buildAll()
LayoutBuilder.buildAll()

-- 휴대폰에서도 부드럽게: 맵 하나(지형 제외)의 파트 수 상한
local PART_LIMIT = 9000
-- 쪽지 둘레 이만큼(가로)은 꾸밈 파트가 덮지 않는다 (높이 8 위의 나뭇잎·지붕은 괜찮다)
local NOTE_CLEARANCE = 1.5
-- 꾸밈(Geometry/Details)이 꼭 들어 있어야 하는 맵
local DETAILED = { PicnicPark = true, SunnyBeach = true, JungleRuins = true }
-- 봇이 서는 자리 둘레 이만큼은 부딪히는 꾸밈이 없다
local APPROACH_CLEARANCE = 2

local function boxContains(part, point: any, pad: number, padY: number): boolean
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return math.abs(localPoint.X) <= half.X + pad
		and math.abs(localPoint.Y) <= half.Y + padY
		and math.abs(localPoint.Z) <= half.Z + pad
end

-- 미리보기 그림용 땅 기울기 (TerrainBuilder와 같은 뜻: 가로 1스터드에 오르는 높이)
local function slopeAt(def, x: number, z: number): number
	local dx = def.groundHeight(x + 2, z) - def.groundHeight(x - 2, z)
	local dz = def.groundHeight(x, z + 2) - def.groundHeight(x, z - 2)
	return math.sqrt(dx * dx + dz * dz) / 4
end

local function markersOf(mapId: string)
	local list = {}
	local root = ServerStorage.MapData[mapId]
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("SpawnId") then
			table.insert(list, d)
		end
	end
	return list
end

local function propsOf(mapId: string)
	local list = {}
	for _, layout in ServerStorage.MapData[mapId].Layouts:GetChildren() do
		for _, model in layout.Props:GetChildren() do
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(list, d)
				end
			end
		end
	end
	return list
end

-- 3D 모델(NatureKit)에 입힌 색 (미리보기 그림용)
local function lookColor(part)
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	return if look then { look.Color.R, look.Color.G, look.Color.B } else nil
end

for _, entry in MapRegistry.MAPS do
	local def = entry.def
	print(def.ID)
	local map = H.workspace.Maps[def.ID]
	local parts, details, bad = {}, {}, {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			local p = d.CFrame.Position
			if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then
				table.insert(bad, d:GetFullName())
			end
			if d:FindFirstAncestor("Details") then
				table.insert(details, d)
			end
		end
	end
	print(("    파트 %d개 (꾸밈 %d개)"):format(#parts, #details))
	check(#bad == 0, "좌표가 모두 정상", table.concat(bad, ", "))
	check(#parts < PART_LIMIT, "파트 수가 휴대폰에 무리 없음", #parts)
	if DETAILED[def.ID] then
		check(#details > 300, "꾸밈이 들어 있음", #details)
	end

	-- 쪽지 자리를 가리거나 봇 자리를 막는 꾸밈
	local markers = markersOf(def.ID)
	local covered, blocked = {}, {}
	for _, part in details do
		for _, marker in markers do
			local m = marker.CFrame.Position
			if boxContains(part, m, NOTE_CLEARANCE, 1) then
				table.insert(covered, part:GetFullName() .. " ↔ " .. marker.Name)
			end
			local approach = marker:GetAttribute("Approach")
			if
				part.CanCollide
				and approach
				and boxContains(part, approach + Vector3.new(0, 2.5, 0), APPROACH_CLEARANCE, 2.5)
			then
				table.insert(blocked, part:GetFullName() .. " ↔ " .. marker.Name)
			end
		end
	end
	check(
		#covered == 0,
		"꾸밈이 쪽지 자리를 덮지 않음 (" .. #markers .. "곳)",
		table.concat(covered, "\n      ", 1, math.min(#covered, 15))
	)
	check(
		#blocked == 0,
		"꾸밈이 봇 서는 자리를 막지 않음",
		table.concat(blocked, "\n      ", 1, math.min(#blocked, 15))
	)

	-- 라운드마다 바뀌는 소품(나무·바위 등)과 부딪히는 꾸밈
	local props = propsOf(def.ID)
	local clash = {}
	for _, part in details do
		if part.CanCollide then
			for _, prop in props do
				if boxContains(prop, part.CFrame.Position, math.max(part.Size.X, part.Size.Z) / 2, part.Size.Y / 2) then
					table.insert(clash, part:GetFullName() .. " ↔ " .. prop.Parent.Name)
					break
				end
			end
		end
	end
	check(#clash == 0, "꾸밈이 소품과 겹치지 않음", table.concat(clash, "\n      ", 1, math.min(#clash, 15)))

	-- 부딪히는 꾸밈은 산책로를 막지 않는다
	if def.pathDistance then
		local onPath = {}
		for _, part in details do
			local p = part.CFrame.Position - def.ORIGIN
			if part.CanCollide and p.Y - def.groundHeight(p.X, p.Z) < 6 and def.pathDistance(p.X, p.Z) < 2 then
				table.insert(onPath, part:GetFullName())
			end
		end
		check(#onPath == 0, "산책로가 막히지 않음", table.concat(onPath, ", ", 1, math.min(#onPath, 10)))
	end

	if process.env.MAP_DUMP then
		local out = { parts = {}, markers = {}, terrain = {}, origin = { def.ORIGIN.X, def.ORIGIN.Y, def.ORIGIN.Z } }
		for _, d in parts do
			if d.Transparency < 1 then
				table.insert(out.parts, {
					n = d.Name,
					s = if d:IsA("Part") then d.Shape.Name else d.ClassName,
					cf = { d.CFrame:GetComponents() },
					sz = { d.Size.X, d.Size.Y, d.Size.Z },
					c = { d.Color.R, d.Color.G, d.Color.B },
					t = d.Transparency,
					m = d.Material.Name,
					mesh = if d:IsA("MeshPart") then d.MeshId else nil,
					tint = lookColor(d),
				})
			end
		end
		for _, prop in props do
			if prop:FindFirstAncestor("Layout1") then
				table.insert(out.parts, {
					n = prop.Name,
					s = if prop:IsA("Part") then prop.Shape.Name else prop.ClassName,
					cf = { prop.CFrame:GetComponents() },
					sz = { prop.Size.X, prop.Size.Y, prop.Size.Z },
					c = { prop.Color.R, prop.Color.G, prop.Color.B },
					t = prop.Transparency,
					m = prop.Material.Name,
					mesh = if prop:IsA("MeshPart") then prop.MeshId else nil,
					tint = lookColor(prop),
				})
			end
		end
		for _, marker in markers do
			local m = marker.CFrame.Position
			table.insert(out.markers, { m.X, m.Y, m.Z })
		end
		local step = 2
		local half = def.HALF_SIZE + 60
		local grid = {}
		local x = -half
		while x <= half do
			local row = {}
			local z = -half
			while z <= half do
				local h = def.groundHeight(x, z)
				table.insert(row, { math.floor(h * 100) / 100, def.terrainMaterial(x, z, h, slopeAt(def, x, z)) })
				z += step
			end
			table.insert(grid, row)
			x += step
		end
		out.terrain = { step = step, half = half, grid = grid, water = def.WATER_LEVEL }
		fs.writeFile(process.env.MAP_DUMP .. "/" .. def.ID .. ".json", serde.encode("json", out))
	end
end

-- 시상대 무대 (10.5절)
print("▶ 시상대 무대")
local PodiumBuilder = H.require(Modules.PodiumBuilder)
local stage = PodiumBuilder.build()
local tops = {}
for rank = 1, 3 do
	local stand = stage:FindFirstChild("Stand" .. rank)
	check(stand ~= nil and stage:FindFirstChild("Pedestal" .. rank) ~= nil, ("%d등 시상대"):format(rank))
	tops[rank] = PodiumBuilder.standTop(rank).Y
end
check(tops[1] > tops[2] and tops[2] > tops[3], "1등이 가장 높고 3등이 가장 낮음")
local farOk = true
for _, id in MapRegistry.ids() do
	local def = MapRegistry.get(id)
	local d = Vector3.new(def.ORIGIN.X - PodiumBuilder.CENTER.X, 0, def.ORIGIN.Z - PodiumBuilder.CENTER.Z).Magnitude
	if d < def.HALF_SIZE + 120 then
		farOk = false
	end
end
check(farOk, "시상대가 맵과 겹치지 않음")
check(PodiumBuilder.build() == stage, "다시 불러도 무대 하나")

-- 색이 다른 면이 겹쳐 깜빡이는 곳 (과자 나라는 sweets.luau). 성탄 장식이 켜져 있으면 장식까지 본다
print("▶ 겹친 면")
local function checkFlicker(name: string, root, layouts)
	local parts, layoutOf = {}, {}
	local function add(from, layoutName: string?)
		for _, d in from:GetDescendants() do
			-- 롤러코스터 칸(Gap)은 만들 때 한자리에 있다가 게임에서 떨어진다. 첫 칸만 본다
			if d:IsA("BasePart") and (d.Parent:GetAttribute("Gap") or 0) == 0 then
				table.insert(parts, d)
				layoutOf[d] = layoutName
			end
		end
	end
	add(root)
	for _, layout in if layouts then layouts:GetChildren() else {} do
		add(layout.Props, layout.Name)
	end
	local found = flickers(parts, layoutOf, function()
		return true -- 밑면은 땅이나 다른 파트에 닿아 있어 보지 않는다
	end)
	check(
		#found == 0,
		name .. ": 색이 다른 면이 겹쳐 깜빡이는 곳이 없음",
		#found .. "곳 " .. table.concat(found, ", ", 1, math.min(8, #found))
	)
end
checkFlicker("시상대", stage)
checkFlicker("대기실", H.workspace.Lobby)
for _, id in MapRegistry.ids() do
	if id ~= "SweetsLand" then
		checkFlicker(id, H.workspace.Maps[id], ServerStorage.MapData[id].Layouts)
	end
end

local lightsOk = true
for _, d in stage:GetDescendants() do
	if d:IsA("Light") and (d.Enabled or d.Brightness > 1) then
		lightsOk = false -- 낮에 캐릭터가 하얗게 날아가지 않게: 기본은 꺼짐, 밤에만 약하게
	end
end
check(lightsOk, "시상대 조명은 기본 꺼짐·약하게")
if process.env.MAP_DUMP then
	local out = { parts = {} }
	for _, d in stage:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(out.parts, {
				n = d.Name,
				s = if d:IsA("Part") then d.Shape.Name else d.ClassName,
				cf = { d.CFrame:GetComponents() },
				sz = { d.Size.X, d.Size.Y, d.Size.Z },
				c = { d.Color.R, d.Color.G, d.Color.B },
				m = d.Material.Name,
			})
		end
	end
	fs.writeFile(process.env.MAP_DUMP .. "/Podium.json", serde.encode("json", out))
end

-- 맵별 조명 보정: 해변 낮은 시간대 기본값보다 어둡고, 다른 맵으로 바꾸면 기본값으로 돌아온다
do
	print("맵별 조명")
	local MapService = H.require(SSS.Server.Services.MapService)
	local LightingPresets = H.require(Modules.LightingPresets)
	local BeachLayout = H.require(Modules.BeachLayout)
	local Lighting = place:GetService("Lighting")
	MapService.setMap("PicnicPark")
	MapService.setTimeOfDay("Day")
	check(
		Lighting.Brightness == LightingPresets.Day.lighting.Brightness,
		"공원 낮은 기본 밝기",
		Lighting.Brightness
	)
	MapService.setMap(BeachLayout.ID)
	check(
		math.abs(Lighting.Brightness - BeachLayout.LIGHTING.Day.lighting.Brightness) < 0.01,
		"해변 낮은 덜 눈부시게",
		Lighting.Brightness
	)
	check(Lighting.ExposureCompensation < 0, "해변 낮 노출 낮춤", Lighting.ExposureCompensation)
	MapService.setTimeOfDay("Night")
	check(
		Lighting.Brightness == LightingPresets.Night.lighting.Brightness,
		"해변 밤은 기본값",
		Lighting.Brightness
	)
	MapService.setTimeOfDay("Day")
	MapService.setMap("PicnicPark")
	check(
		Lighting.Brightness == LightingPresets.Day.lighting.Brightness,
		"공원으로 바꾸면 기본 밝기로",
		Lighting.Brightness
	)
end

if #failures > 0 then
	print(("실패 %d개"):format(#failures))
	process.exit(1)
end
print("맵 꾸밈 점검 통과")
