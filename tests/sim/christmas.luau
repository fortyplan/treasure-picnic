--[[
	크리스마스 에디션 점검 (Lune)
	  lune run tests/sim/christmas.luau build/sim.rbxlx
	  * 맵 3개와 대기실에 트리·눈사람 등 장식이 들어가는지
	  * 눈 지형이 군데군데(너무 적지도 많지도 않게) 덮이고, 쪽지 자리 둘레에는 눈이 없는지
	  * 선생님 NPC가 산타 옷을 입고 "산타 할아버지"로 불리는지
	  * 끝나는 시각이 지나거나 스위치를 끄면 장식이 치워지는지
	XMAS_DUMP=폴더 를 주면 맵마다 눈 격자와 장식 파트를 JSON으로 저장한다 (미리보기 그림용).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Vector3 = roblox.Vector3

local H = require("./harness")
H.verbose = process.env.SIM_VERBOSE == "1"
H.boot(process.args[1] or "build/sim.rbxlx")

local place = H.place
local RS = place:GetService("ReplicatedStorage")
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

local GameConfig = H.require(RS.Shared.GameConfig)
local EventTheme = H.require(RS.Shared.EventTheme)
local Modules = SSS.Server.Modules
local ChristmasDecor = H.require(Modules.ChristmasDecor)
local MapRegistry = H.require(Modules.MapRegistry)
local MapBuilder = H.require(Modules.MapBuilder)
local SantaLook = H.require(Modules.SantaLook)
local CharacterRig = H.require(Modules.CharacterRig)

-- 실제 날짜와 상관없이 크리스마스 기간으로 (CI가 1월 7일 뒤에 돌아도 통과하게)
local realNow = EventTheme.now
EventTheme.now = function()
	return GameConfig.CHRISTMAS_UNTIL - 86400
end

print("▶ 켜고 끄기")
check(EventTheme.christmas(), "기간 안에는 켜짐")
EventTheme.now = function()
	return GameConfig.CHRISTMAS_UNTIL + 1
end
check(not EventTheme.christmas(), "끝나는 시각이 지나면 저절로 꺼짐")
EventTheme.now = function()
	return GameConfig.CHRISTMAS_UNTIL - 86400
end
GameConfig.CHRISTMAS_EDITION = false
check(not EventTheme.christmas(), "스위치를 끄면 꺼짐")
GameConfig.CHRISTMAS_EDITION = true
local _ = realNow

MapRegistry.buildAll()

local function markersOf(mapId: string)
	local list = {}
	for _, d in ServerStorage.MapData[mapId]:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("SpawnId") then
			table.insert(list, d)
		end
	end
	return list
end

local function count(folder, name)
	local n = 0
	for _, d in folder:GetDescendants() do
		if d.Name == name then
			n += 1
		end
	end
	return n
end

local LayoutBuilder = H.require(Modules.LayoutBuilder)
LayoutBuilder.buildAll()

for _, entry in MapRegistry.MAPS do
	local def = entry.def
	print("▶ " .. def.ID)
	local map = H.workspace.Maps[def.ID]
	local decor = map.Geometry.Details:FindFirstChild(ChristmasDecor.FOLDER)
	check(decor ~= nil, "크리스마스 장식 폴더")
	if not decor then
		continue
	end
	check(
		map:GetAttribute(ChristmasDecor.ATTRIBUTE) == true,
		"맵에 크리스마스 표시 (끄면 새로 만들기용)"
	)
	local parts = 0
	for _, d in decor:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	local trees, snowmen, canes, small, caps =
		count(decor, "ChristmasTree"),
		count(decor, "Snowman"),
		count(decor, "CandyCane"),
		count(decor, "SmallTree"),
		count(decor, "TreeSnow")
	print(
		("    파트 %d개: 큰 트리 %d, 작은 트리 %d, 눈사람 %d, 사탕 %d, 나무 위 눈 %d"):format(
			parts,
			trees,
			small,
			snowmen,
			canes,
			caps
		)
	)
	check(trees == 1, "큰 크리스마스트리 1그루", trees)
	check(snowmen >= 4, "눈사람 4개 이상", snowmen)
	check(small >= 4, "작은 트리 4개 이상", small)
	check(canes >= 4, "지팡이 사탕 4개 이상", canes)
	check(parts < 700, "장식 파트 수가 휴대폰에 무리 없음", parts)

	-- 눈 지형: 땅(물 아님) 칸 중 눈 비율
	local land, snowy = 0, 0
	local grid = {}
	local half = def.HALF_SIZE
	for x = -half, half, 4 do
		local row = {}
		for z = -half, half, 4 do
			local h = def.groundHeight(x, z)
			local mat = def.terrainMaterial(x, z, h, 0)
			local s = false
			if not (def.isWater and def.isWater(x, z)) then
				land += 1
				s = h >= (def.WATER_LEVEL or -math.huge) + 0.5 and ChristmasDecor.snowAt(def, x, z, mat)
				if s then
					snowy += 1
				end
			end
			table.insert(row, if s then 1 else 0)
		end
		table.insert(grid, row)
	end
	local ratio = snowy / math.max(land, 1)
	print(("    눈 덮인 땅 %.0f%%"):format(ratio * 100))
	check(ratio > 0.08 and ratio < 0.5, "눈이 군데군데 (8~50%)", ratio)

	-- 쪽지 자리 둘레(4스터드 안)에는 눈이 없다
	local onSnow = {}
	for _, marker in markersOf(def.ID) do
		local p = marker.CFrame.Position - def.ORIGIN
		for _, o in { { 0, 0 }, { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } } do
			if ChristmasDecor.snowAt(def, p.X + o[1], p.Z + o[2], nil) then
				table.insert(onSnow, marker.Name)
				break
			end
		end
	end
	check(
		#onSnow == 0,
		"쪽지 자리 둘레에는 눈이 없음",
		table.concat(onSnow, ", ", 1, math.min(#onSnow, 10))
	)

	if process.env.XMAS_DUMP then
		local out = { snow = grid, half = half, origin = { def.ORIGIN.X, def.ORIGIN.Y, def.ORIGIN.Z }, parts = {} }
		for _, d in decor:GetDescendants() do
			if d:IsA("BasePart") then
				local p = d.CFrame.Position
				table.insert(out.parts, { n = d.Parent.Name, p = { p.X, p.Y, p.Z }, s = math.max(d.Size.X, d.Size.Z) })
			end
		end
		fs.writeFile(process.env.XMAS_DUMP .. "/" .. def.ID .. ".json", serde.encode("json", out))
	end
end

print("▶ 대기실")
local lobby = H.workspace.Lobby
local lobbyDecor = lobby:FindFirstChild(ChristmasDecor.FOLDER)
check(lobbyDecor ~= nil, "대기실 크리스마스 장식")
if lobbyDecor then
	check(count(lobbyDecor, "ChristmasTree") == 1, "대기실 트리")
	check(count(lobbyDecor, "Snowman") >= 2, "대기실 눈사람", count(lobbyDecor, "Snowman"))
	check(count(lobbyDecor, "SnowPatch") >= 5, "대기실 눈 무더기", count(lobbyDecor, "SnowPatch"))
	local spawnPos = lobby.LobbySpawn.CFrame.Position
	local blocked = false
	for _, d in lobbyDecor:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			local p = d.CFrame.Position
			if Vector3.new(p.X - spawnPos.X, 0, p.Z - spawnPos.Z).Magnitude < 6 then
				blocked = true
			end
		end
	end
	check(not blocked, "대기실 스폰을 막지 않음")
end
check(MapBuilder.buildLobby() == lobby, "대기실 다시 불러도 그대로")

print("▶ 산타 선생님")
local santa = CharacterRig.buildFallback()
SantaLook.dress(santa)
check(santa:FindFirstChild("SantaHat") ~= nil, "산타 모자")
check(santa:FindFirstChild("SantaBeard") ~= nil, "하얀 수염")
check(santa:FindFirstChild("SantaBelt") ~= nil, "허리띠")
check(santa:GetAttribute("Santa") == true, "산타 표시")
local welded = true
for _, name in { "SantaHat", "SantaBeard", "SantaBelt" } do
	for _, p in santa[name]:GetChildren() do
		if p:IsA("BasePart") and not (p:FindFirstChild("SantaWeld") and not p.CanCollide) then
			welded = false
		end
	end
end
check(welded, "산타 옷은 몸에 붙어 있고 부딪히지 않음")
check(santa.Torso.Color == SantaLook.SUIT, "빨간 옷")
local hairLeft = false
for _, c in santa:GetChildren() do
	if c:IsA("Accessory") then
		hairLeft = true
	end
end
check(not hairLeft, "머리카락 장신구를 뗌")
if process.env.XMAS_DUMP then
	local out = { parts = {} }
	for _, d in santa:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(out.parts, {
				n = d.Name,
				s = if d:FindFirstChildOfClass("SpecialMesh")
					then "Ball"
					elseif d:IsA("Part") then d.Shape.Name
					else d.ClassName,
				cf = { d.CFrame:GetComponents() },
				sz = { d.Size.X, d.Size.Y, d.Size.Z },
				c = { d.Color.R, d.Color.G, d.Color.B },
			})
		end
	end
	fs.writeFile(process.env.XMAS_DUMP .. "/Santa.json", serde.encode("json", out))
end

local NpcService = H.require(SSS.Server.Services.NpcService)
check(NpcService.displayRole("Teacher") == "Santa", "선생님 → 산타 할아버지")
check(NpcService.displayRole("Mom") == "Mom", "다른 NPC는 그대로")
local Strings = H.require(RS.Shared.Strings)
check(Strings["Npc.Role.Santa"] and Strings["Npc.Role.Santa"].ko == "산타 할아버지", "산타 이름 번역")

print("▶ 기간이 끝나면")
EventTheme.now = function()
	return GameConfig.CHRISTMAS_UNTIL + 1
end
check(NpcService.displayRole("Teacher") == "Teacher", "끝나면 다시 선생님")
local park = H.workspace.Maps.PicnicPark
ChristmasDecor.decorateMap(MapRegistry.get("PicnicPark"), park)
check(park.Geometry.Details:FindFirstChild(ChristmasDecor.FOLDER) == nil, "끝나면 장식을 치움")
ChristmasDecor.decorateLobby(lobby, MapBuilder.LOBBY_CENTER, MapBuilder.LOBBY_HALF_SIZE)
check(lobby:FindFirstChild(ChristmasDecor.FOLDER) == nil, "끝나면 대기실 장식도 치움")
check(not ChristmasDecor.snowAt(MapRegistry.get("PicnicPark"), 0, 0, "Grass"), "끝나면 새 지형에 눈 없음")

for _, w in H.warnings do
	print("    [경고] " .. w)
end
print(if #failures == 0 then "\n크리스마스 점검 통과" else ("\n실패 " .. #failures))
process.exit(if #failures == 0 then 0 else 1)
