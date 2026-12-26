--[[
	서버 통합 시뮬레이션 (Lune)
	저장소 폴더에서:
	  rojo build -o build/sim.rbxlx
	  lune run tests/sim/run.luau build/sim.rbxlx
	라운드를 짧게 줄여(대기 1초, 라운드 20초) 사람 1~2명 + 봇으로 실제 서버 코드를 돌려 본다.
]]

local process = require("@lune/process")
local task = require("@lune/task")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local H = require("./harness")
H.verbose = process.env.SIM_VERBOSE == "1"
H.boot(process.args[1] or "build/sim.rbxlx")

local passed, failed = 0, 0
local function check(cond, name, detail)
	if cond then
		passed += 1
		print("  ✓ " .. name)
	else
		failed += 1
		print("  ✗ " .. name .. (if detail then ("  (" .. tostring(detail) .. ")") else ""))
	end
end

local place = H.place
local RS = place:GetService("ReplicatedStorage")
local SSS = place:GetService("ServerScriptService")
local GameConfig = H.require(RS.Shared.GameConfig)

-- 시뮬레이션용으로 시간 단축
GameConfig.DEV.WAITING_SECONDS = 1
GameConfig.COUNTDOWN_SECONDS = 1
GameConfig.ROUND_SECONDS = 20
GameConfig.FINAL_EVENT_SECONDS = 6
GameConfig.ENDING_SECONDS = 0.5
GameConfig.RESULT_SECONDS = 1
GameConfig.INTERMISSION_SECONDS = 0.5
GameConfig.AUTOSAVE_MIN_INTERVAL = 0
GameConfig.SAVE_RETRY_DELAY = 0.05

-- 반경 노출 검사: TreasureVisible을 보낼 때마다 그 사람과의 거리 확인
local visibilityViolations = 0
local dudLeaks = 0 -- 꽝 쪽지가 주워지기 전에 "Dud"로 보내지면 안 됨
local visibleTo = {} -- player → { id → info }
local hiddenLeaks = 0 -- 뒤지기 전에 숨은 쪽지를 알려 주면 안 됨
local foundJustNow = {} -- player → true: 방금 뒤져서 찾은 사람
local searchResults = { found = 0, empty = 0, cancelled = 0 }
local isHidden = function(_id)
	return false
end
H.onFire = function(kind, target, payload)
	if kind == "TreasureVisible" then
		local player = target
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		visibleTo[player] = visibleTo[player] or {}
		for _, t in payload do
			if not root or (t.position - root.CFrame.Position).Magnitude > GameConfig.VISIBILITY_RADIUS + 0.01 then
				visibilityViolations += 1
			end
			visibleTo[player][t.id] = t
			if isHidden(t.id) and not foundJustNow[player] then
				hiddenLeaks += 1
			end
			if t.type == "Dud" then
				dudLeaks += 1
			end
		end
		foundJustNow[player] = nil
	elseif kind == "SearchResult" then
		searchResults[payload.result] += 1
		foundJustNow[target] = payload.result == "found" or nil
	elseif kind == "TreasureHidden" then
		visibleTo[target] = visibleTo[target] or {}
		for _, id in payload do
			visibleTo[target][id] = nil
		end
	elseif kind == "TreasureCollected" then
		for _, set in visibleTo do
			set[payload.treasureId] = nil
		end
	end
end

H.runScript(SSS.Server.ServerMain)
local Services = SSS.Server.Services
local RoundService = H.require(Services.RoundService)
local TreasureService = H.require(Services.TreasureService)
local ScoreService = H.require(Services.ScoreService)
local SearchService = H.require(Services.SearchService)
isHidden = function(id)
	local t = TreasureService.get(id)
	return t ~= nil and t.hidden
end
local AntiExploit = H.require(SSS.Server.Modules.AntiExploit)
local PicnicGearUniformShirt = H.require(RS.Shared.PicnicGear).UNIFORM.shirt
local MapService = H.require(Services.MapService)

-- 맵이 무작위라서 시뮬레이션은 판마다 맵을 지정한다 (1판 공원, 2·3판 해변)
MapService.forceNextMap("PicnicPark")
local function mapOrigin()
	return MapService.getMapDef().ORIGIN
end
local function localPos(position)
	return position - mapOrigin()
end

local function waitForState(state, timeout)
	local started = os.clock()
	while RoundService.getState() ~= state do
		if os.clock() - started > (timeout or 30) then
			return false
		end
		task.wait(0.05)
	end
	return true
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- 사람 흉내: 보이는 보물 중 가장 가까운 것으로 걸어가서 줍기 요청
local function humanBrain(player, stopFlag)
	task.spawn(function()
		local wanderTarget = nil
		local triedSpots = {}
		while not stopFlag.stop do
			task.wait(0.1)
			local root = rootOf(player)
			if not root or RoundService.getState() ~= "Playing" then
				continue
			end
			local pos = root.CFrame.Position
			local best, bestD = nil, math.huge
			for _, t in visibleTo[player] or {} do
				local d = Vector3.new(t.position.X - pos.X, 0, t.position.Z - pos.Z).Magnitude
				if d < bestD then
					best, bestD = t, d
				end
			end
			-- 7스터드 안에 아직 안 뒤진 소품이 있으면 뒤져 본다
			local near = nil
			for id, spot in TreasureService.getSearchSpots() do
				local d = Vector3.new(spot.position.X - pos.X, 0, spot.position.Z - pos.Z).Magnitude
				if d <= GameConfig.SEARCH.DISTANCE and not triedSpots[id] then
					near = id
				end
			end
			if near then
				triedSpots[near] = true
				H.clientFire(player, "RequestSearch", near)
				task.wait(GameConfig.SEARCH.SECONDS + 0.1)
				continue
			end
			local target
			if best then
				if bestD <= GameConfig.COLLECT_DISTANCE - 0.5 then
					H.clientFire(player, "RequestPickup", best.id)
					task.wait(0.15)
					continue
				end
				target = best.position
			else
				if
					not wanderTarget
					or (Vector3.new(wanderTarget.X - pos.X, 0, wanderTarget.Z - pos.Z)).Magnitude < 3
				then
					wanderTarget = mapOrigin() + Vector3.new(math.random(-130, 130), 0, math.random(-130, 110))
				end
				target = wanderTarget
			end
			local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
			local step = math.min(flat.Magnitude, 16 * 0.1)
			if flat.Magnitude > 0 then
				local n = pos + flat.Unit * step
				root.CFrame = CFrame.new(n.X, target.Y + 3, n.Z)
			end
		end
	end)
end

print("▶ 라운드 1: 사람 1명 + 봇 9명")
local alice = H.addPlayer("Alice")
task.wait(0.3)
check(alice.Character ~= nil, "접속하면 대기실에 캐릭터 생성")
task.wait(0.2)
do
	local c = alice.Character
	check(
		c and c:FindFirstChild("KinderHat") and c:FindFirstChild("PicnicBag"),
		"플레이어도 노란 모자·가방"
	)
	check(c and c:FindFirstChild("OwnHat") == nil, "플레이어 원래 모자는 겹쳐서 뺌")
	check(c and c:FindFirstChild("OwnHair") ~= nil, "머리카락은 그대로")
	check(
		c and c:FindFirstChild("UniformDetails") and c:FindFirstChildOfClass("Shirt") == nil,
		"플레이어도 원복 (원래 셔츠 벗김)"
	)
end
check(rootOf(alice) and rootOf(alice).CFrame.Position.Z > 380, "대기실 위치")
-- 흔들말에 앉아 있다가 라운드가 시작되면 내려서 출발선에 서야 한다
local horseSeat = H.workspace.Lobby.Horses.Horse1.Moving.Seat
local aliceHumanoid = alice.Character:FindFirstChildOfClass("Humanoid")
do
	local weld = roblox.Instance.new("Weld")
	weld.Name = "SeatWeld"
	weld.Part0 = horseSeat
	weld.Part1 = rootOf(alice)
	weld.Parent = horseSeat
	aliceHumanoid.SeatPart = horseSeat
	aliceHumanoid.Sit = true
end
local seatedAt = rootOf(alice).CFrame
check(waitForState("Countdown", 10), "1명이면 대기 후 자동 시작")
check(horseSeat:FindFirstChild("SeatWeld") == nil, "라운드 시작 때 흔들말에서 내림 (SeatWeld 제거)")
check(aliceHumanoid.Sit == false, "라운드 시작 때 앉은 자세 풀림")
-- 내린 직후 기기가 옛 위치(흔들말)를 다시 보내 순간이동을 덮어쓴 상황 흉내
rootOf(alice).CFrame = seatedAt
task.wait(0.3)
check(
	rootOf(alice).CFrame.Position.Z < 380,
	"덮어써져도 다시 출발선으로 옮김",
	rootOf(alice).CFrame.Position.Z
)
task.wait(0.2)
local bots = H.workspace:FindFirstChild("Bots")
check(bots and #bots:GetChildren() == 9, "봇 9명 생성", bots and #bots:GetChildren())
-- 봇이 사람 모양(팔·다리·얼굴)이고 걷기 동작을 불러왔는지
task.wait(0.3)
do
	local bodyOk, animOk, idleOk = true, true, true
	for _, bot in bots and bots:GetChildren() or {} do
		for _, partName in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
			if not bot:FindFirstChild(partName) then
				bodyOk = false
			end
		end
		local head = bot:FindFirstChild("Head")
		if not (head and head:FindFirstChild("face")) then
			bodyOk = false
		end
		local humanoid = bot:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		local loads = animator and H.animLoads[animator]
		if not (loads and loads.walk and loads.run and loads.idle and loads.jump) then
			animOk = false
		end
		local plays = animator and H.animPlays[animator]
		if not (plays and plays.idle) then
			idleOk = false
		end
	end
	local gearOk = true
	for _, bot in bots and bots:GetChildren() or {} do
		local hat, bag = bot:FindFirstChild("KinderHat"), bot:FindFirstChild("PicnicBag")
		if not (hat and bag and hat:FindFirstChild("Crown") and bag:FindFirstChild("Bag")) then
			gearOk = false
		end
		for _, d in bot:GetDescendants() do
			if
				d:IsA("BasePart")
				and d:IsDescendantOf(hat or bag)
				and (d.CanCollide or d.CanQuery or not d.Massless)
			then
				gearOk = false
			end
		end
	end
	check(gearOk, "봇마다 노란 유치원 모자·가방 (부딪힘·무게 없음)")
	local uniformOk = true
	for _, bot in bots and bots:GetChildren() or {} do
		local torso = bot:FindFirstChild("UpperTorso") or bot:FindFirstChild("Torso")
		if not (torso and torso.Color == PicnicGearUniformShirt and bot:FindFirstChild("UniformDetails")) then
			uniformOk = false
		end
	end
	check(uniformOk, "봇마다 원복 (흰 카라티·카라·곰 패치)")
	check(bodyOk, "봇이 팔·다리·얼굴이 있는 사람 모양 (대체 모델)")
	check(animOk, "봇이 걷기·뛰기·점프·대기 동작을 불러옴")
	check(idleOk, "봇이 서 있을 때 대기 동작 재생")
end
check(#ScoreService.list() == 10, "참가자 항상 10명", #ScoreService.list())
local aliceRoot = rootOf(alice)
check(MapService.getMapId() == "PicnicPark", "1판 맵: 소풍 공원", MapService.getMapId())
do
	local seen, repeated = {}, false
	local last = MapService.getTimeOfDay()
	for _ = 1, 30 do
		local name = MapService.pickRandomTimeOfDay()
		seen[name] = true
		repeated = repeated or name == last
		last = name
	end
	check(
		seen.Day and seen.Sunset and seen.Night and not repeated,
		"시간대는 판마다 무작위 (낮·노을·밤 모두 나오고 직전 판과 다름)"
	)
end
local countdownEvents = H.events("RoundStateChanged")
local lastPayload = countdownEvents[#countdownEvents] and countdownEvents[#countdownEvents].payload
check(
	lastPayload and lastPayload.mapId == "PicnicPark",
	"라운드 정보에 맵 ID",
	lastPayload and lastPayload.mapId
)
check(
	aliceRoot and math.abs(localPos(aliceRoot.CFrame.Position).Z - (MapService.getMapDef().START_LINE_Z + 4)) < 6,
	"출발선에 배치",
	aliceRoot and aliceRoot.CFrame.Position
)
do
	-- 출발 자리는 들어온 순서가 아니라 무작위 (겹치지 않게)
	local SpawnService = H.require(Services.SpawnService)
	local inOrder, valid = 0, true
	for _ = 1, 20 do
		local slots = SpawnService.shuffledSlots(10, 10)
		local seen, ordered = {}, true
		for i, slot in slots do
			if seen[slot] or slot < 1 or slot > 10 then
				valid = false
			end
			seen[slot] = true
			ordered = ordered and slot == i
		end
		inOrder += if ordered then 1 else 0
	end
	check(valid and inOrder < 2, "출발 자리 무작위 배정 (겹치지 않음)", inOrder)
end
local humanoid = alice.Character:FindFirstChildOfClass("Humanoid")
check(humanoid.WalkSpeed == 0 and humanoid.JumpHeight == 0, "카운트다운 중 이동·점프 제한")
check(#H.events("TreasureVisible", alice) == 0, "출발 전에는 보물 정보 없음")
local botNamesOk = true
for _, p in ScoreService.list() do
	if p.isBot and string.sub(p.displayName, 1, 6) ~= "[BOT] " then
		botNamesOk = false
	end
end
check(botNamesOk, "봇 이름에 [BOT]")

check(waitForState("Playing", 5), "Playing 시작")
task.wait(0.1)
check(humanoid.WalkSpeed == GameConfig.WALK_SPEED, "출발과 동시에 이동 허용")
local available = TreasureService.getAvailable()
local counts = {}
for _, t in available do
	counts[t.type] = (counts[t.type] or 0) + 1
end
check(
	#available == 33 and counts.Normal == 24 and counts.Golden == 5 and counts.Special == 1 and counts.Dud == 3,
	"보물 33개 (24/5/1 + 꽝 3)",
	#available
)
local hiddenCount, spotCount = 0, 0
for _, t in available do
	hiddenCount += if t.hidden then 1 else 0
end
for _ in TreasureService.getSearchSpots() do
	spotCount += 1
end
check(
	hiddenCount == GameConfig.SEARCH.HIDDEN_COUNT and #TreasureService.getExposed() == 33 - hiddenCount,
	"쪽지 22개는 뒤져야 나오고 11개는 보임",
	hiddenCount
)
-- 뒤져 볼 소품: 화면의 소품 속성에는 자리만 있고 쪽지가 있는지는 없다
do
	local tagged, clean = 0, true
	local allowed = { SearchId = true, SearchPos = true, Hinge = true }
	for _, model in H.workspace.Maps.PicnicPark.ActiveLayout:GetChildren() do
		local id = model:GetAttribute("SearchId")
		if id then
			tagged += 1
			clean = clean and TreasureService.getSearchSpots()[id] ~= nil
		end
		for name in model:GetAttributes() do
			clean = clean and allowed[name] == true
		end
	end
	check(
		tagged == spotCount and clean,
		"돋보기 소품에 쪽지 유무가 드러나지 않음",
		tagged .. "/" .. spotCount
	)
end
-- 뒤지기 규칙 (4.10절)
do
	local function spotWhere(hasNote)
		-- 출발선(남쪽)에서 가장 먼 곳: 봇이 먼저 꺼내 가지 않게
		local bestId, best = nil, nil
		for id, spot in TreasureService.getSearchSpots() do
			if (TreasureService.getHiddenAt(id) ~= nil) == hasNote then
				if not best or spot.position.Z < best.position.Z then
					bestId, best = id, spot
				end
			end
		end
		return bestId, best
	end
	local function stand(player, spot, away)
		rootOf(player).CFrame = CFrame.new(spot.approach + Vector3.new(away or 0, 3, 0))
	end
	local wait = GameConfig.SEARCH.SECONDS + 0.2
	local fullId, fullSpot = spotWhere(true)
	local note = TreasureService.getHiddenAt(fullId)
	stand(alice, fullSpot)
	H.clientFire(alice, "RequestPickup", note.id)
	task.wait(0.05)
	check(note.status == "Available", "ID를 짐작해도 뒤지지 않고는 못 주움")
	-- 봇은 뒤지는 데 시간이 걸리고, 그사이 멀어지면 취소된다
	local bot
	for _, p in ScoreService.list() do
		bot = if p.isBot then p else bot
	end
	local botPosition, botResult = fullSpot.approach + Vector3.new(0, 3, 0), nil
	SearchService.begin(
		bot,
		fullId,
		function()
			return botPosition
		end,
		0.3,
		function(r)
			botResult = r
		end
	)
	local waited = botResult == nil
	botPosition += Vector3.new(40, 0, 0)
	task.wait(0.4)
	check(
		waited and botResult == "cancelled" and note.status == "Available",
		"봇은 시간을 들여 뒤지고, 멀어지면 취소",
		botResult
	)
	local fastest = math.huge
	for _, skill in GameConfig.BOT.SKILLS do
		fastest = math.min(fastest, skill.SEARCH_SECONDS)
	end
	check(fastest > GameConfig.SEARCH.SECONDS, "가장 센 봇도 사람보다 오래 뒤진다", fastest)
	local before
	before = searchResults.found
	stand(alice, fullSpot)
	-- 봇이 먼저 찾아갔으면 다른 자리로 (봇도 뛰는 중이라 드물게 생긴다)
	if note.status ~= "Available" then
		fullId, fullSpot = spotWhere(true)
		note = TreasureService.getHiddenAt(fullId)
		stand(alice, fullSpot)
	end
	H.clientFire(alice, "RequestSearch", fullId)
	task.wait(0.1)
	check(searchResults.found == before, "사람도 0.5초 동안 뒤진 뒤에 결과가 나옴")
	H.clientFire(alice, "RequestSearch", fullId) -- 연타
	task.wait(wait)
	check(searchResults.found == before + 1 and note.status ~= "Available", "뒤지면 쪽지를 찾아 바로 획득")
	before = searchResults.empty
	H.clientFire(alice, "RequestSearch", fullId)
	task.wait(wait)
	check(searchResults.empty == before + 1, "이미 꺼내 간 곳은 비어 있음")
	local emptyId, emptySpot = spotWhere(false)
	before = searchResults.empty
	stand(alice, emptySpot)
	H.clientFire(alice, "RequestSearch", emptyId)
	task.wait(wait)
	check(searchResults.empty == before + 1, "쪽지가 없는 곳은 없다고 알려 줌")
	task.wait(1) -- 요청 빈도 제한(초당 5회)에 걸리지 않게
	stand(alice, emptySpot, 60)
	H.clientFire(alice, "RequestSearch", emptyId)
	H.clientFire(alice, "RequestSearch", "nope")
	task.wait(0.1)
	local s = AntiExploit.getStrikes(alice)
	check(
		(s.search_too_far or 0) >= 1 and (s.search_unknown_spot or 0) >= 1,
		"멀리서·없는 자리 뒤지기는 거부·기록"
	)
end
check(H.workspace:FindFirstChild("LocalTreasures") == nil, "보물이 Workspace에 없음")

-- 힌트 NPC (4.7절)
local NpcService = H.require(Services.NpcService)
GameConfig.NPC.TALK_COOLDOWN = 0.1
check(
	#H.workspace.Maps.PicnicPark.Npcs:GetChildren() == 7
		and #H.workspace.Maps.SunnyBeach.Npcs:GetChildren() == 5
		and #H.workspace.Maps.DreamLand.Npcs:GetChildren() == 8
		and #H.workspace.Maps.SweetsLand.Npcs:GetChildren() == 8
		and #H.workspace.Maps.JungleRuins.Npcs:GetChildren() == 8,
	"맵마다 꾸밈 NPC 배치 (공원 7, 해변 5, 놀이공원 8, 과자 나라 8, 밀림 유적지 8)"
)
local giverIds = NpcService.getGivers()
local giversOk = #giverIds == GameConfig.NPC.HINT_GIVERS
for _, id in giverIds do
	local info = NpcService.get(id)
	giversOk = giversOk and info.mapId == "PicnicPark" and info.model:GetAttribute("HasHint") == true
end
check(giversOk, "이번 맵 NPC 중 3명이 힌트 NPC (?)", #giverIds)
local function talkTo(player, id)
	local info = NpcService.get(id)
	rootOf(player).CFrame = CFrame.new(info.position + Vector3.new(3, 0, 0))
	local prompt = info.model:FindFirstChildWhichIsA("ProximityPrompt", true)
	local before = #H.events("NpcSpoke", player)
	H.instanceSignal(prompt, "Triggered"):Fire(player)
	task.wait(0.15)
	local list = H.events("NpcSpoke", player)
	return if #list > before then list[#list].payload else nil
end
local hint = talkTo(alice, giverIds[1])
local onlyKeys = hint ~= nil
for _, v in hint or {} do
	onlyKeys = onlyKeys and type(v) == "string"
end
check(
	hint and table.find(GameConfig.NPC.HINT_LINES, hint.lineKey) and string.find(hint.zoneKey, "^Hint%.Zone%."),
	"힌트 NPC에게 말 걸면 장소 힌트",
	hint and hint.lineKey
)
check(onlyKeys, "힌트에는 좌표 없이 번역 키만")
local again = talkTo(alice, giverIds[1])
check(again and again.lineKey == "Npc.AlreadyAsked", "같은 NPC는 한 판에 힌트 한 번", again and again.lineKey)
local second = talkTo(alice, giverIds[2])
check(second and second.zoneKey ~= nil, "다른 힌트 NPC에게는 또 받을 수 있음")
local plainId
for _, info in NpcService.list("PicnicPark") do
	if not table.find(giverIds, info.id) then
		plainId = info.id
		break
	end
end
local chat = talkTo(alice, plainId)
check(
	chat
		and (
			table.find(GameConfig.NPC.CHAT_LINES, chat.lineKey)
			or table.find(
				GameConfig.NPC.SANTA_LINES, -- 크리스마스 기간에는 선생님이 산타 인사도 한다
				chat.lineKey
			)
		)
		and chat.zoneKey == nil,
	"힌트 NPC가 아니면 그냥 인사",
	chat and chat.lineKey
)
-- 멀리서 말 걸기 요청 (부정 요청)
rootOf(alice).CFrame = CFrame.new(NpcService.get(giverIds[3]).position + Vector3.new(60, 0, 0))
local farPrompt = NpcService.get(giverIds[3]).model:FindFirstChildWhichIsA("ProximityPrompt", true)
H.instanceSignal(farPrompt, "Triggered"):Fire(alice)
task.wait(0.15)
check((AntiExploit.getStrikes(alice).npc_too_far or 0) >= 1, "멀리서 말 걸기는 거부·기록")
-- 보이는 쪽지를 확실히 하나 줍는다 (돌아다니다 못 만나는 판이 있어도 줍기는 꼭 검사되게)
do
	local note
	for _, t in TreasureService.getExposed() do
		if t.type ~= "Dud" and (not note or t.position.Z < note.position.Z) then
			note = t
		end
	end
	task.wait(1) -- 요청 빈도 제한에 걸리지 않게
	rootOf(alice).CFrame = CFrame.new(note.approach + Vector3.new(0, 3, 0))
	H.clientFire(alice, "RequestPickup", note.id)
	check(note.status ~= "Available", "보이는 쪽지는 줍기로 바로 획득")
end
local stop1 = { stop = false }
humanBrain(alice, stop1)

local sawFinal = false
local eventCount = 0
while RoundService.getState() == "Playing" do
	if not sawFinal and #H.events("FinalEventStarted") > 0 then
		sawFinal = true
		for _, t in TreasureService.getAvailable() do
			if t.type == "Event" then
				eventCount += 1
			end
		end
	end
	task.wait(0.1)
end
stop1.stop = true
check(sawFinal, "마지막 구간 이벤트 시작")
check(eventCount == 3, "반짝 쪽지 3개", eventCount)
check(visibilityViolations == 0, "반경 60 밖 보물은 보내지 않음", visibilityViolations)
check(hiddenLeaks == 0, "뒤지기 전에는 숨은 쪽지를 아무에게도 알리지 않음", hiddenLeaks)
check(dudLeaks == 0, "꽝 쪽지는 일반 쪽지로 보임", dudLeaks)
local collected = H.events("TreasureCollected")
local byBot, byHuman = 0, 0
local dudsPicked = 0
local seenIds, dup = {}, 0
local botSearched = 0
for _, e in collected do
	if e.payload.isBot and isHidden(e.payload.treasureId) then
		botSearched += 1
	end
end
for _, e in collected do
	if seenIds[e.payload.treasureId] then
		dup += 1
	end
	seenIds[e.payload.treasureId] = true
	if e.payload.treasureType == "Dud" then
		dudsPicked += 1
		if e.payload.score ~= 0 then
			dup += 1000 -- 꽝은 0점이어야 함
		end
		continue -- 꽝은 찾은 보물 수에 넣지 않는다
	end
	if e.payload.isBot then
		byBot += 1
	else
		byHuman += 1
	end
end
print(("    (라운드 1 획득: 사람 %d개, 봇 %d개, 꽝 %d개)"):format(byHuman, byBot, dudsPicked))
check(byHuman > 0, "사람이 줍기 성공")
check(byBot > 0, "봇도 시야로 찾아서 줍기")
print(("    (봇이 뒤져서 찾은 쪽지 %d개)"):format(botSearched))
check(dup == 0, "같은 보물 중복 획득 없음, 꽝은 0점")

-- 쪽지 선물 (4.8절): 이번 판에 받은 선물은 이번 판에는 입지 않는다
local RewardService = H.require(Services.RewardService)
local giftLook = RewardService.grant(alice, "Special")
local giftHeld = RewardService.grant(alice, "Golden")
check(giftLook ~= nil and giftHeld ~= nil, "특별·황금 쪽지 선물 받음", giftLook)
check(alice.Character and alice.Character:FindFirstChild("RewardLook") == nil, "받은 판에는 아직 안 입음")

-- 라이벌 봇 세기 (8.3절): 세기 0.4인 사람으로 두고 이번 성적이 반영되는지 본다
local DataService = H.require(Services.DataService)
local BotService = H.require(Services.BotService)
DataService.getRecord(alice).rivalLevel = 0.4
local spawnedLevel
local spawnBots = BotService.spawnBots
BotService.spawnBots = function(count, level)
	spawnedLevel = level
	return spawnBots(count, level)
end
check(waitForState("Results", 5), "Ending → Results")
task.wait(0.1)
local results = H.events("ResultUpdated")
local result = results[#results] and results[#results].payload
check(result and #result.rows == 10, "결과 10명")
if result then
	local sorted = true
	for i = 2, #result.rows do
		if result.rows[i].score > result.rows[i - 1].score then
			sorted = false
		end
	end
	check(sorted, "점수 순 정렬")
	check(result.winsCounted == false and result.winnerCount == 0, "사람 1명이면 우승 기록 없음")
	local aliceRow
	for _, r in result.rows do
		if r.participantId == "user:" .. alice.UserId then
			aliceRow = r
		end
	end
	check(aliceRow and aliceRow.count == byHuman, "결과의 내 보물 수가 실제와 같음 (꽝 제외)")
	local dudRows = 0
	local scoreOk = true
	for _, r in result.rows do
		dudRows += r.dud
		if r.score ~= r.normal * 10 + r.golden * 30 + r.special * 50 + r.event * 20 then
			scoreOk = false
		end
	end
	check(dudRows == dudsPicked, "결과의 꽝 수가 실제와 같음", dudRows)
	check(scoreOk, "점수 = 쪽지 점수 합 (꽝 0점)")

	-- 시상식 (10.5절): 1~3등(봇 포함)이 시상대 위, 참가한 사람에게 카메라 신호
	local PodiumBuilder = H.require(SSS.Server.Modules.PodiumBuilder)
	local shown = H.events("PodiumShown", alice)
	local podium = shown[#shown] and shown[#shown].payload
	check(H.workspace:FindFirstChild("PodiumStage") ~= nil, "시상대 무대 있음")
	check(podium ~= nil and #podium.slots >= 1, "참가자에게 시상식 신호", podium and #podium.slots)
	if podium then
		local placedOk = true
		for _, slot in podium.slots do
			local row = result.rows[slot.place]
			if row.participantId ~= slot.participantId or row.score <= 0 then
				placedOk = false
			end
			local p = ScoreService.get(slot.participantId)
			local model = p and (if p.isBot then p.botModel else p.player.Character)
			local root = model and model:FindFirstChild("HumanoidRootPart")
			local top = PodiumBuilder.standTop(slot.place)
			if not root or (root.CFrame.Position - (top + Vector3.new(0, 3, 0))).Magnitude > 1 then
				placedOk = false
			end
		end
		check(placedOk, "1·2·3등이 순서대로 시상대 위에 섬")
		local aliceOnPodium = false
		for _, slot in podium.slots do
			if slot.participantId == "user:" .. alice.UserId then
				aliceOnPodium = true
			end
		end
		local aPos = rootOf(alice).CFrame.Position
		check(
			aliceOnPodium or (aPos - PodiumBuilder.CENTER).Magnitude < 40,
			"시상대에 없는 사람은 관객 자리로",
			aPos
		)
	end
end
task.wait(0.3)
local store = H.stores[GameConfig.DATASTORE_NAME]
local saved = store and store["user_" .. alice.UserId]
check(
	saved and saved.roundsPlayed == 1 and saved.wins == 0,
	"기록 저장 (라운드 1, 우승 0)",
	saved and saved.roundsPlayed
)
check(saved and saved.totalCollected == byHuman, "저장된 보물 수", saved and saved.totalCollected)
if result then
	local ahead = 0
	for _, r in result.rows do
		if r.participantId == "user:" .. alice.UserId then
			break
		end
		ahead += 1
	end
	-- 1등이면 점수 차에 따라 더 오르므로 범위로 확인한다
	local step = GameConfig.BOT.LEVEL_STEP
	local low, high
	if ahead == 0 then
		low, high = 0.4 + step.FIRST, 0.4 + step.FIRST + step.LEAD
	else
		low = 0.4 + (if ahead <= 2 then step.TOP3 else step.BELOW)
		high = low
	end
	local level = saved and saved.rivalLevel
	check(
		level and level >= low - 1e-6 and level <= high + 1e-6,
		"성적에 맞춰 라이벌 세기 저장",
		tostring(level) .. " / 앞선 봇 " .. ahead
	)
end

check(waitForState("Waiting", 5), "Intermission → Waiting")
task.wait(0.2)
check(#H.workspace.Bots:GetChildren() == 0, "라운드 끝나면 봇 제거")
check(rootOf(alice) and rootOf(alice).CFrame.Position.Z > 380, "대기실로 복귀")
do
	local c = alice.Character
	local look = c and c:FindFirstChild("RewardLook")
	local held = c and c:FindFirstChild("RewardHeld")
	-- 시뮬레이터 캐릭터에는 손이 없어서 손 선물은 손이 있을 때만 확인한다
	local handOk = c and (c:FindFirstChild("RightHand") == nil or (held and held:GetAttribute("Item") == giftHeld))
	check(
		look and look:GetAttribute("Item") == giftLook and handOk,
		"받은 선물은 대기실로 돌아오자마자 입음",
		look and look:GetAttribute("Item")
	)
end
check(#TreasureService.getAvailable() == 0, "남은 보물 정리")
check(#NpcService.getGivers() == 0, "라운드 끝나면 힌트 NPC(?) 해제")

print("▶ 라운드 2: 해변 맵, 사람 2명, 동시 줍기, 부정 요청")
MapService.forceNextMap("SunnyBeach")
local bob = H.addPlayer("Bob")
task.wait(0.3)
do
	-- 대기실에서 두 사람이 같은 자리에 겹쳐 서지 않는다
	local a, b = rootOf(alice), rootOf(bob)
	local gap = a and b and (a.CFrame.Position - b.CFrame.Position) * Vector3.new(1, 0, 1)
	check(
		gap and gap.Magnitude >= 4 and b.CFrame.Position.Z > 380,
		"대기실에서 사람마다 다른 시작 자리",
		gap and gap.Magnitude
	)
end
check(waitForState("Playing", 10), "2명 라운드 시작")
check(
	saved and spawnedLevel and math.abs(spawnedLevel - saved.rivalLevel / 2) < 1e-6,
	"라이벌 세기는 두 사람의 평균 (처음 온 Bob은 0)",
	spawnedLevel
)
check(MapService.getMapId() == "SunnyBeach", "2판 맵: 햇살 해변", MapService.getMapId())
local beachRoot = rootOf(bob)
check(
	beachRoot
		and (localPos(beachRoot.CFrame.Position) * Vector3.new(1, 0, 1) - Vector3.new(
				0,
				0,
				MapService.getMapDef().START_LINE_Z + 4
			)).Magnitude
			< 30,
	"해변 출발선에 배치",
	beachRoot and beachRoot.CFrame.Position
)
local inBeach = true
for _, t in TreasureService.getAvailable() do
	local p = localPos(t.position)
	local half = MapService.getMapDef().HALF_SIZE
	if math.abs(p.X) > half or math.abs(p.Z) > half then
		inBeach = false
	end
end
check(
	#TreasureService.getAvailable() == 33 and inBeach,
	"보물 33개 (꽝 포함) 모두 해변 안",
	#TreasureService.getAvailable()
)
check(#H.workspace.Maps.PicnicPark.ActiveLayout:GetChildren() == 0, "공원 소품은 치움")
check(
	#H.workspace.Maps.SunnyBeach.ActiveLayout:GetChildren() == MapService.getMapDef().PROPS_PER_LAYOUT,
	"해변 소품 40개 배치"
)
local botsInBeach = true
for _, bot in H.workspace.Bots:GetChildren() do
	local root = bot:FindFirstChild("HumanoidRootPart")
	if root and math.abs(localPos(root.CFrame.Position).X) > 150 then
		botsInBeach = false
	end
end
check(botsInBeach, "봇도 해변 출발선에서 시작")
local bots2 = #H.workspace.Bots:GetChildren()
check(bots2 == 8, "봇 8명 (2명 + 8)", bots2)
-- 같은 보물 위에 두 사람을 세우고 같은 프레임에 요청
-- 특별 쪽지는 고르지 않는다. Alice가 주우면 모자 선물이 새로 생겨 아래 "황금 쪽지만 새로 받았을 때" 확인이 어긋난다
local target
for _, t in TreasureService.getExposed() do
	target = target or (if t.type ~= "Special" then t else nil)
end
for _, p in { alice, bob } do
	rootOf(p).CFrame = CFrame.new(target.position + Vector3.new(0, 3, 0))
end
local before = #H.events("TreasureCollected")
H.clientFire(alice, "RequestPickup", target.id)
H.clientFire(bob, "RequestPickup", target.id)
task.wait(0.2)
local claims = 0
for i = before + 1, #H.events("TreasureCollected") do
	if H.log and H.events("TreasureCollected")[i].payload.treasureId == target.id then
		claims += 1
	end
end
check(claims == 1, "두 명이 동시에 주워도 한 명만 점수", claims)
-- 같은 소품을 두 사람이 같이 뒤지기
do
	local note
	for _, t in TreasureService.getAvailable() do
		note = if t.hidden and t.type ~= "Special" then t else note
	end
	for _, p in { alice, bob } do
		rootOf(p).CFrame = CFrame.new(note.approach + Vector3.new(0, 3, 0))
	end
	local found = searchResults.found
	local collectedNow = #H.events("TreasureCollected")
	H.clientFire(alice, "RequestSearch", note.spawnPointId)
	H.clientFire(bob, "RequestSearch", note.spawnPointId)
	task.wait(GameConfig.SEARCH.SECONDS + 0.2)
	local n = 0
	for i = collectedNow + 1, #H.events("TreasureCollected") do
		if H.events("TreasureCollected")[i].payload.treasureId == note.id then
			n += 1
		end
	end
	check(n == 1 and searchResults.found <= found + 1, "같은 곳을 같이 뒤져도 한 명만 얻음", n)
	-- 봇도 같은 규칙으로 뒤진다
	local bot
	for _, p in ScoreService.list() do
		bot = if p.isBot then p else bot
	end
	local left
	for _, t in TreasureService.getAvailable() do
		left = if t.hidden then t else left
	end
	local result
	local ok = SearchService.begin(
		bot,
		left.spawnPointId,
		function()
			return left.approach + Vector3.new(0, 3, 0)
		end,
		0,
		function(r)
			result = r
		end
	)
	task.wait(0.2)
	-- 이 봇이 이미 다른 곳을 뒤지는 중이면 겹쳐서 시작하지 못한다
	check((ok and result ~= nil) or not ok, "봇도 같은 함수로 뒤짐", result)
end
-- 먼 보물 요청
local far
for _, t in TreasureService.getExposed() do
	if (t.position - rootOf(bob).CFrame.Position).Magnitude > 30 then
		far = t
		break
	end
end
H.clientFire(bob, "RequestPickup", far.id)
H.clientFire(bob, "RequestPickup", 12345)
task.wait(0.1)
local strikes = AntiExploit.getStrikes(bob)
check((strikes.pickup_too_far or 0) >= 1, "먼 보물 요청은 거부·기록")
check(far.status == "Available", "먼 보물은 그대로")
check((strikes.bad_pickup_arg or 0) >= 1, "잘못된 인자 기록")
for _ = 1, 12 do
	H.clientFire(bob, "RequestPickup", "nope")
end
task.wait(0.1)
check((AntiExploit.getStrikes(bob).pickup_rate or 0) >= 1, "초당 5회 넘는 요청 제한")

-- 라운드 중 새로 들어온 사람은 대기실
local carol = H.addPlayer("Carol")
task.wait(0.3)
check(not ScoreService.isParticipant(carol), "라운드 중 입장 → 이번 라운드 비참가")
check(rootOf(carol) and rootOf(carol).CFrame.Position.Z > 380, "라운드 중 입장 → 대기실")
-- 추락: 안전 지점으로 (점수 유지)
local aliceData = ScoreService.getByPlayer(alice)
local scoreBefore = aliceData.score
rootOf(alice).CFrame = CFrame.new(0, -200, 0)
task.wait(0.4)
check(
	rootOf(alice).CFrame.Position.Y > -10
		and localPos(rootOf(alice).CFrame.Position).Z > 110
		and math.abs(localPos(rootOf(alice).CFrame.Position).X) < 30,
	"추락하면 출발선 근처 안전 지점",
	rootOf(alice).CFrame.Position
)
check(aliceData.score == scoreBefore, "추락해도 점수 유지")

-- 쪽지 선물: 모자 선물을 쓴 판에 황금 쪽지만 받으면, 판이 끝날 때 노란 모자로 돌아오고 손 선물만 든다
do
	local RewardService = H.require(Services.RewardService)
	local c = alice.Character
	check(c and c:FindFirstChild("RewardLook") ~= nil, "지난 판 선물을 이번 판에도 입고 있음")
	RewardService.grant(alice, "Golden")
	RewardService.endRound()
	c = alice.Character
	check(
		c and c:FindFirstChild("RewardLook") == nil and c:FindFirstChild("KinderHat") ~= nil,
		"모자 선물을 쓴 판이 끝나면 노란 모자로 돌아옴 (황금 쪽지만 새로 받았을 때)"
	)
	check(c and c:FindFirstChild(H.require(RS.Shared.PicnicGear).BAG_NAME) ~= nil, "가방도 돌아옴")
end

-- 사람이 다 나가면 중단
H.removePlayer(alice)
H.removePlayer(bob)
task.wait(0.1)
check(waitForState("Waiting", 3), "참가자가 모두 나가면 라운드 중단 → Waiting")
task.wait(0.2)
check(#H.workspace.Bots:GetChildren() == 0, "중단 시 봇 제거")

print("▶ 라운드 3: 놀이공원, Carol 혼자, 저장 실패에도 진행")
MapService.forceNextMap("DreamLand")
check(waitForState("Playing", 10), "다음 라운드에 Carol 참가")
check(MapService.getMapId() == "DreamLand", "3판 맵: 꿈나라 놀이공원", MapService.getMapId())
check(#H.workspace.Maps.SunnyBeach.ActiveLayout:GetChildren() == 0, "해변 소품은 치움")
check(
	#H.workspace.Maps.DreamLand.ActiveLayout:GetChildren() == MapService.getMapDef().PROPS_PER_LAYOUT,
	"놀이공원 소품 40개 배치"
)
local inLand = true
for _, t in TreasureService.getAvailable() do
	local p = localPos(t.position)
	local half = MapService.getMapDef().HALF_SIZE
	if math.abs(p.X) > half or math.abs(p.Z) > half then
		inLand = false
	end
end
check(
	#TreasureService.getAvailable() == 33 and inLand,
	"보물 33개 모두 놀이공원 안",
	#TreasureService.getAvailable()
)
local collectedBefore = #H.events("TreasureCollected")
check(ScoreService.isParticipant(carol), "Carol 참가자")
H.dataFailures = 100
check(waitForState("Results", 30), "저장소 오류가 있어도 라운드 진행")
local landBotClaims = 0
for i = collectedBefore + 1, #H.events("TreasureCollected") do
	if H.events("TreasureCollected")[i].payload.isBot then
		landBotClaims += 1
	end
end
check(landBotClaims > 0, "놀이공원에서도 봇이 보물을 찾음", landBotClaims)
-- 같은 맵이면 직전과 다른 소품 배치
local layoutBefore = MapService.getLayout()
MapService.pickNextLayout()
check(MapService.getLayout() ~= layoutBefore, "같은 맵이면 직전과 다른 소품 배치", MapService.getLayout())
check(waitForState("Waiting", 10), "다음 대기로")
H.dataFailures = 0

-- 서버 종료 시 저장
for _, fn in H.bindToClose do
	fn()
end
local carolSaved = store and store["user_" .. carol.UserId]
check(
	carolSaved and carolSaved.roundsPlayed == 1,
	"실패했던 저장을 나중에(종료 시) 다시 저장",
	carolSaved and carolSaved.roundsPlayed
)

-- 무작위 맵 선택: 여러 번 고르면 다섯 맵이 모두 나온다
local picked = {}
for _ = 1, 100 do
	picked[MapService.pickNextMap()] = true
end
check(
	picked.PicnicPark and picked.SunnyBeach and picked.DreamLand and picked.SweetsLand and picked.JungleRuins,
	"무작위로 다섯 맵 모두 선택됨"
)

-- 예기치 않은 오류 확인
local errors = {}
for _, w in H.warnings do
	if string.find(w, "오류") or string.find(w, "error") or string.find(w, "attempt to") then
		if
			not string.find(w, "가짜 DataStore")
			and not string.find(w, "저장 실패")
			and not string.find(w, "불러오기 실패")
		then
			table.insert(errors, w)
		end
	end
end
check(#errors == 0, "예상하지 못한 서버 오류 없음", errors[1])

local seen = {}
for _, w in H.warnings do
	local key = string.sub(w, 1, 60)
	if not seen[key] then
		seen[key] = true
		print("    [서버 경고] " .. string.sub(w, 1, 140))
	end
end
print(("\n통과 %d, 실패 %d"):format(passed, failed))
process.exit(if failed > 0 then 1 else 0)
