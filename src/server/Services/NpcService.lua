-- NpcService: 꾸밈 NPC와 힌트 NPC (기획서 v1.6, 4.7절)
--
--   * 맵마다 선생님·돗자리 가족(공원), 안전요원·피서객(해변)을 세워 둔다. 움직이지 않는다.
--   * 라운드마다 이번 맵 NPC 중 GameConfig.NPC.HINT_GIVERS명을 힌트 NPC로 고른다 (머리 위 "?")
--   * 말을 걸면(ProximityPrompt) 라운드 시작 때 숨긴 쪽지 하나의 "장소"만 말해 준다
--     이미 주운 쪽지일 수도 있다 (헛걸음 가능). 꽝·반짝 쪽지는 고르지 않는다.
--   * 같은 NPC의 힌트는 한 사람이 한 판에 한 번만. 다시 물으면 "다른 사람한테 물어봐"
--   * 좌표는 보내지 않는다. 클라이언트에는 번역 키(구역·장소)만 간다.
--   * Studio에서 Maps/<MapId>/Npcs에 같은 이름(NpcId)의 모델을 꾸며 두면 그 모델을 그대로 쓴다

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local EventTheme = require(Shared.EventTheme)
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Parent.Modules
local AntiExploit = require(Modules.AntiExploit)
local CharacterRig = require(Modules.CharacterRig)
local MapRegistry = require(Modules.MapRegistry)
local NpcAnimator = require(Modules.NpcAnimator)
local NpcHints = require(Modules.NpcHints)
local RoundState = require(Modules.RoundState)
local SantaLook = require(Modules.SantaLook)
local SpawnPlan = require(Modules.SpawnPlan)
local StoryLook = require(Modules.StoryLook)
local TerrainBuilder = require(Modules.TerrainBuilder)

local Services = script.Parent
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)
local TreasureService = require(Services.TreasureService)

local NpcService = {}

local NPC = GameConfig.NPC

-- 역할별 옷 색과 몸 (피부색은 NPC마다 돌아가며, 머리카락은 무작위)
local ROLE_LOOKS = {
	Teacher = { shirt = Color3.fromRGB(90, 140, 200), pants = Color3.fromRGB(60, 60, 70) },
	Mom = {
		body = "Man",
		hair = 2956239660,
		shirt = Color3.fromRGB(245, 150, 180),
		pants = Color3.fromRGB(90, 110, 160),
	},
	Dad = { body = "Man", shirt = Color3.fromRGB(110, 175, 110), pants = Color3.fromRGB(150, 120, 90) },
	Kid = { shirt = Color3.fromRGB(255, 210, 80), pants = Color3.fromRGB(80, 150, 220), scale = 0.75 },
	Lifeguard = { shirt = Color3.fromRGB(225, 55, 55), pants = Color3.fromRGB(250, 220, 90) },
	Beachgoer = { shirt = Color3.fromRGB(90, 210, 210), pants = Color3.fromRGB(250, 140, 90) },
	Staff = { shirt = Color3.fromRGB(235, 70, 90), pants = Color3.fromRGB(45, 50, 70) }, -- 놀이공원 직원
	-- 과자 나라 (모자는 StoryLook)
	Hansel = { body = "Man", shirt = Color3.fromRGB(90, 160, 90), pants = Color3.fromRGB(130, 86, 52), scale = 0.8 },
	Gretel = { body = "Man", shirt = Color3.fromRGB(240, 110, 130), pants = Color3.fromRGB(250, 235, 215), scale = 0.8 },
	Witch = { body = "Man", shirt = Color3.fromRGB(110, 70, 150), pants = Color3.fromRGB(56, 42, 76) },
	Baker = { body = "Man", shirt = Color3.fromRGB(250, 248, 242), pants = Color3.fromRGB(120, 78, 52) },
	-- 밀림 유적지 (모자는 StoryLook)
	Explorer = { body = "Man", shirt = Color3.fromRGB(214, 188, 136), pants = Color3.fromRGB(120, 96, 62) },
	Archaeologist = { body = "Man", shirt = Color3.fromRGB(120, 150, 110), pants = Color3.fromRGB(96, 78, 58) },
}

-- 크리스마스 에디션 (기획서 v1.12, 4.9절): 선생님은 산타클로스 옷을 입고 "산타 할아버지"로 불린다
local SANTA = { shirt = Color3.fromRGB(200, 30, 40), pants = Color3.fromRGB(200, 30, 40), body = "Man" }

local function isSanta(role: string): boolean
	return role == "Teacher" and EventTheme.christmas()
end

-- 화면에 보이는 역할 이름 (번역 키 Npc.Role.<이름>)
function NpcService.displayRole(role: string): string
	return if isSanta(role) then "Santa" else role
end

type NpcInfo = { id: string, role: string, mapId: string, position: Vector3, model: Model }

local npcs: { [string]: NpcInfo } = {}
local givers: { [string]: boolean } = {}
local asked: { [Player]: { [string]: boolean } } = {} -- 힌트를 받은 NPC
local hinted: { [Player]: { [string]: boolean } } = {} -- 이 사람에게 알려 준 보물 (같은 쪽지를 또 알려 주지 않게)
local lastTalk: { [Player]: number } = {}

local rng = {
	next = function()
		return math.random()
	end,
}

-- 몸 중심(HumanoidRootPart)만 고정: 제자리에 서 있되 숨쉬는 동작은 재생되게
local function setAnchored(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root or root == nil
		end
	end
end

-- 모델 발이 땅(groundY)에 닿게 세운다
local function standAt(model: Model, feet: Vector3, lookAt: Vector3)
	local facing = Vector3.new(lookAt.X, feet.Y, lookAt.Z)
	if (facing - feet).Magnitude < 0.1 then
		facing = feet + Vector3.new(0, 0, -1)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local lift = (if humanoid then humanoid.HipHeight else 2) + 1
	model:PivotTo(CFrame.lookAt(feet + Vector3.new(0, lift, 0), facing + Vector3.new(0, lift, 0)))
	local ok, box, size = pcall(function()
		return model:GetBoundingBox()
	end)
	if ok and box and size then
		local bottom = box.Position.Y - size.Y / 2
		model:PivotTo(model:GetPivot() + Vector3.new(0, feet.Y - bottom, 0))
	end
end

local function addPrompt(model: Model, role: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkPrompt"
	prompt.ActionText = "Talk"
	local shown = NpcService.displayRole(role)
	prompt.ObjectText = shown
	prompt:SetAttribute("ActionTextKey", "Npc.Talk") -- 클라이언트 NpcController가 번역
	prompt:SetAttribute("ObjectTextKey", "Npc.Role." .. shown)
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- E는 줍기
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = NPC.TALK_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model
	return prompt
end

local function buildNpc(entry, index: number): Model
	local look = if isSanta(entry.role) then SANTA else ROLE_LOOKS[entry.role] or ROLE_LOOKS.Teacher
	local model = CharacterRig.build({
		skin = CharacterRig.SKIN_COLORS[(index - 1) % #CharacterRig.SKIN_COLORS + 1],
		shirt = look.shirt,
		pants = look.pants,
		body = look.body,
		hair = look.hair,
	}, "NpcService")
	model.Name = entry.id
	if look.scale then
		pcall(function()
			model:ScaleTo(look.scale)
		end)
	end
	if isSanta(entry.role) then
		SantaLook.dress(model)
	else
		StoryLook.dress(model, entry.role)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
	end
	setAnchored(model)
	-- 계산한 땅 높이와 실제 지형 표면이 조금 달라서 다리가 땅에 묻히지 않게, 실제 지형 표면에 세운다
	local feet = entry.position
	feet = Vector3.new(feet.X, TerrainBuilder.surfaceY(feet, feet.Y), feet.Z)
	standAt(model, feet, entry.lookAt)
	-- Studio 기본 설정(스트리밍)에서도 NPC가 통째로, 항상 클라이언트에 있도록 ("?" 표시용)
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	NpcAnimator.attach(model, { stillOnly = true }) -- 서 있는 동작
	model:SetAttribute("NpcId", entry.id)
	model:SetAttribute("Role", entry.role)
	addPrompt(model, entry.role)
	return model
end

local function npcFolder(mapId: string): Folder?
	local maps = workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(mapId)
	if not map then
		return nil
	end
	local folder = map:FindFirstChild("Npcs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Npcs"
		folder.Parent = map
	end
	return folder :: Folder
end

local function rootPosition(model: Model): Vector3
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return model:GetPivot().Position
end

local function send(player: Player, info: NpcInfo, lineKey: string, extra: { [string]: any }?)
	local payload = {
		npcId = info.id,
		roleKey = "Npc.Role." .. NpcService.displayRole(info.role),
		lineKey = lineKey,
	}
	for k, v in extra or {} do
		payload[k] = v
	end
	Remotes.get("NpcSpoke"):FireClient(player, payload)
end

local function chatLine(info: NpcInfo): string
	-- 산타는 가끔 "호호호! 메리 크리스마스!"
	if isSanta(info.role) and math.random() < 0.5 then
		return NPC.SANTA_LINES[math.random(1, #NPC.SANTA_LINES)]
	end
	local own = NPC.ROLE_LINES[info.role]
	if own and math.random() < 0.6 then
		return own[math.random(1, #own)]
	end
	return NPC.CHAT_LINES[math.random(1, #NPC.CHAT_LINES)]
end

-- 말 걸기 처리 (ProximityPrompt.Triggered, 테스트에서도 직접 부른다)
function NpcService.talk(player: Player, npcId: string)
	local info = npcs[npcId]
	if not info then
		return
	end
	local t = os.clock()
	if lastTalk[player] and t - lastTalk[player] < NPC.TALK_COOLDOWN then
		return
	end
	lastTalk[player] = t
	local root = PlayerService.getRoot(player)
	if not root then
		return
	end
	local here = root.Position
	local flat = Vector3.new(here.X - info.position.X, 0, here.Z - info.position.Z).Magnitude
	if flat > NPC.TALK_DISTANCE + NPC.TALK_TOLERANCE then
		AntiExploit.flag(player, "npc_too_far", npcId)
		return
	end

	local inRound = RoundState.get() == "Playing"
		and ScoreService.getByPlayer(player) ~= nil
		and info.mapId == MapService.getMapId()
	if not (inRound and givers[npcId]) then
		send(player, info, chatLine(info))
		return
	end
	asked[player] = asked[player] or {}
	if asked[player][npcId] then
		send(player, info, "Npc.AlreadyAsked")
		return
	end
	hinted[player] = hinted[player] or {}
	local target = NpcHints.pickTarget(TreasureService.getRoundTreasures(), hinted[player], rng)
	if not target then
		send(player, info, "Npc.NoHint")
		return
	end
	asked[player][npcId] = true
	hinted[player][target.id] = true
	local words = NpcHints.describe(target)
	send(player, info, NPC.HINT_LINES[math.random(1, #NPC.HINT_LINES)], {
		zoneKey = words.zoneKey,
		spotKey = words.spotKey,
	})
end

local function setGivers(chosen: { [string]: boolean })
	givers = chosen
	for id, info in npcs do
		info.model:SetAttribute("HasHint", chosen[id] == true)
	end
end

-- 라운드 준비 (TreasureService.prepareRound 다음에 부른다)
function NpcService.prepareRound()
	asked = {}
	hinted = {}
	local mapId = MapService.getMapId()
	local ids = {}
	for id, info in npcs do
		if info.mapId == mapId then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	setGivers(NpcHints.chooseGivers(ids, NPC.HINT_GIVERS, rng))
end

-- 라운드 끝: "?" 표시를 모두 끈다
function NpcService.clear()
	asked = {}
	hinted = {}
	setGivers({})
end

function NpcService.getGivers(): { string }
	local list = {}
	for id in givers do
		table.insert(list, id)
	end
	table.sort(list)
	return list
end

function NpcService.get(npcId: string)
	return npcs[npcId]
end

function NpcService.list(mapId: string?): { NpcInfo }
	local list = {}
	for _, info in npcs do
		if mapId == nil or info.mapId == mapId then
			table.insert(list, info)
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function register(model: Model, role: string, mapId: string)
	local id = model:GetAttribute("NpcId") or model.Name
	npcs[id] = { id = id, role = role, mapId = mapId, position = rootPosition(model), model = model }
	model:SetAttribute("HasHint", false)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		prompt = addPrompt(model, role)
	end
	prompt.Triggered:Connect(function(player: Player)
		NpcService.talk(player, id)
	end)
end

function NpcService.init()
	for _, entry in MapRegistry.MAPS do
		local def = entry.def
		local folder = npcFolder(def.ID)
		if not folder then
			continue
		end
		local existing = {}
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				existing[child:GetAttribute("NpcId") or child.Name] = child
			end
		end
		for i, npc in SpawnPlan.npcs(def) do
			local model = existing[npc.id]
			if not model then
				model = buildNpc(npc, i)
				model.Parent = folder
			end
			register(model, model:GetAttribute("Role") or npc.role, def.ID)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		asked[player] = nil
		hinted[player] = nil
		lastTalk[player] = nil
	end)
end

return NpcService
