--[[
	클라이언트 UI 실행 점검 (Lune)
	  lune run tests/sim/client.luau build/sim.rbxlx
	클라이언트 컨트롤러를 실제로 초기화하고 서버 신호를 흉내 내서 보내 본다.
	UI 속성 이름 오타, nil 접근 같은 실행 오류를 잡는다. 화면 모양은 확인하지 못한다 (Studio 테스트 필요).
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Vector3 = roblox.Vector3
local Enum = roblox.Enum

local H = require("./harness")
H.boot(process.args[1] or "build/sim.rbxlx")

local place = H.place
local RS = place:GetService("ReplicatedStorage")
local Signal = H.Signal
local GameConfig = H.require(RS.Shared.GameConfig)

local failures = {}
local function check(cond, name, detail)
	if cond then
		print("  ✓ " .. name)
	else
		print("  ✗ " .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
		table.insert(failures, name)
	end
end

-- 클라이언트용 가짜 서비스
local playerGui = roblox.Instance.new("PlayerGui")
local attributes = { InRound = true }
local localPlayer = {
	Name = "Tester",
	UserId = 42,
	LocaleId = process.env.SIM_LOCALE or "ko-kr",
	Character = nil,
}
function localPlayer:WaitForChild(name)
	assert(name == "PlayerGui")
	return playerGui
end
function localPlayer:GetAttribute(k)
	return attributes[k]
end
localPlayer.CharacterAdded = Signal.new()
local inRoundChanged = Signal.new()
function localPlayer:GetAttributeChangedSignal()
	return inRoundChanged
end
H.Players.LocalPlayer = localPlayer
H.Players.list = { localPlayer }

local renderStepped, heartbeat = Signal.new(), Signal.new()
H.overrideService("RunService", {
	IsStudio = function()
		return true
	end,
	IsServer = function()
		return false
	end,
	IsClient = function()
		return true
	end,
	RenderStepped = renderStepped,
	Heartbeat = heartbeat,
})
H.overrideService("TweenService", {
	Create = function()
		return { Play = function() end }
	end,
})
H.overrideService("ContextActionService", {
	BindAction = function()
		H.bound = true
	end,
	UnbindAction = function()
		H.bound = false
	end,
})
H.overrideService(
	"UserInputService",
	{ TouchEnabled = process.env.SIM_TOUCH == "1", KeyboardEnabled = process.env.SIM_TOUCH ~= "1" }
)
local played = {}
roblox.implementMethod("SoundService", "PlayLocalSound", function(_, sound)
	table.insert(played, sound.Name)
end)
roblox.implementMethod("Sound", "Play", function(sound)
	table.insert(played, sound.Name)
end)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
H.overrideService("StarterGui", {
	SetCore = function() end,
})
H.overrideService("LocalizationService", { RobloxLocaleId = "ko-kr" })

-- 서버가 만들어 두는 Remote 폴더 흉내
local remotesFolder = roblox.Instance.new("Folder")
remotesFolder.Name = "Remotes"
for _, name in H.require(RS.Shared.RemoteNames) do
	local r = roblox.Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotesFolder
end
remotesFolder.Parent = RS

local function serverSends(name, payload)
	H.instanceSignal(remotesFolder[name], "OnClientEvent"):Fire(payload)
	task.wait(0.02)
end
local function frames(n)
	for _ = 1, n do
		renderStepped:Fire(1 / 60)
		heartbeat:Fire(1 / 60)
		task.wait(0.005)
	end
end

local camera = H.workspace.CurrentCamera or roblox.Instance.new("Camera")
camera.ViewportSize =
	roblox.Vector2.new(tonumber(process.env.SIM_WIDTH) or 1280, tonumber(process.env.SIM_HEIGHT) or 720)
local portrait = process.env.SIM_TOUCH == "1" and camera.ViewportSize.Y > camera.ViewportSize.X
H.workspace:SetAttribute("MapIds", "PicnicPark,SunnyBeach")
H.workspace:SetAttribute("CurrentMap", "PicnicPark")
-- 서버가 세워 두는 힌트 NPC 흉내 (4.7절)
local npcModel = roblox.Instance.new("Model")
npcModel.Name = "PP_Teacher1"
npcModel:SetAttribute("NpcId", "PP_Teacher1")
npcModel:SetAttribute("HasHint", true)
local npcHead = roblox.Instance.new("Part")
npcHead.Name = "Head"
npcHead.Parent = npcModel
local npcPrompt = roblox.Instance.new("ProximityPrompt")
npcPrompt:SetAttribute("ActionTextKey", "Npc.Talk")
npcPrompt:SetAttribute("ObjectTextKey", "Npc.Role.Teacher")
npcPrompt.Parent = npcHead
npcModel.Parent = H.workspace
-- 스트리밍 흉내: 파트가 아직 안 온 NPC 모델 (Studio 기본 설정에서 생기는 경우)
local streamedNpc = roblox.Instance.new("Model")
streamedNpc.Name = "PP_Mom"
streamedNpc:SetAttribute("NpcId", "PP_Mom")
streamedNpc.Parent = H.workspace
local ok, err = pcall(function()
	H.runScript(place:GetService("StarterPlayer").StarterPlayerScripts.Client.ClientMain)
end)
check(ok, "ClientMain 초기화", err)
task.wait(0.1)
frames(3)

local function gui(name)
	return playerGui:FindFirstChild(name)
end
check(
	gui("GameGui") and gui("PickupGui") and gui("ResultGui") and gui("CollectionGui") and gui("ProximityGlow"),
	"화면 GUI 생성"
)
check(gui("DevPanel") ~= nil, "Studio 개발 패널")
do
	-- 휴대폰: 가로·세로 모두, HUD는 위쪽 한 줄로 작게 (시야 가림 줄이기)
	local touch = process.env.SIM_TOUCH == "1"
	local hudGui = gui("GameGui").HUD
	local bottom = hudGui:FindFirstChild("Bottom", true)
	local topBox = hudGui:FindFirstChild("Top", true)
	check(
		playerGui.ScreenOrientation == roblox.Enum.ScreenOrientation.Sensor,
		"휴대폰 가로·세로 회전 허용",
		tostring(playerGui.ScreenOrientation)
	)
	if touch then
		local bar = hudGui:FindFirstChild("Bar")
		check(
			bar ~= nil and bar.Size.Y.Offset <= 36 and bottom.Parent == bar and gui("GameGui").IgnoreGuiInset,
			"휴대폰 HUD 맨 위 얇은 한 줄"
		)
		check(gui("PickupGui").Pickup.Size.X.Offset <= 64, "휴대폰 줍기 버튼 작게")
	else
		check(bottom.Position.Y.Scale == 1 and topBox.Size.Y.Offset == 70, "PC HUD 배치 그대로")
	end
end
-- 화면을 돌리면 배치와 시야가 바뀐다 (11.2절). 점검이 끝나면 처음 방향으로 돌려 놓는다
do
	local ViewController =
		H.require(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.ViewController)
	local original = camera.ViewportSize
	local function turn(x, y)
		camera.ViewportSize = roblox.Vector2.new(x, y)
		frames(3)
	end
	local V2 = roblox.Vector2.new
	check(ViewController.fovFor(V2(844, 390)) == 70, "가로 화면 시야각은 그대로")
	check(ViewController.fovFor(V2(390, 844)) == 90, "세로 휴대폰은 시야각을 넓힘")
	local tablet = ViewController.fovFor(V2(820, 1180))
	check(tablet >= 70 and tablet < 90, "세로 태블릿은 조금만", tablet)
	if process.env.SIM_TOUCH == "1" then
		local bar = gui("GameGui").HUD.Bar
		local standings = gui("GameGui").HUD.Standings
		local pickup = gui("PickupGui").Pickup
		camera.CameraType = Enum.CameraType.Custom
		turn(390, 844)
		check(bar.Position.Y.Offset >= 58, "세로: HUD가 Roblox 버튼 줄 아래", bar.Position)
		local barRight = bar.Position.X.Offset + bar.Size.X.Offset
		check(barRight <= 390 - 12 - standings.Size.X.Offset, "세로: HUD와 순위표가 안 겹침", barRight)
		H.instanceSignal(standings.Toggle, "Activated"):Fire()
		barRight = bar.Position.X.Offset + bar.Size.X.Offset
		check(barRight <= 390 - 12 - standings.Size.X.Offset, "세로: 순위표를 펼쳐도 안 겹침", barRight)
		H.instanceSignal(standings.Toggle, "Activated"):Fire()
		check(camera.FieldOfView == 90, "세로: 시야 넓힘", camera.FieldOfView)
		-- 눌리는 자리의 아래 끝이 이동 조작 자리(화면 아래 40%)보다 위. 버튼 줄 58, 홈 바 34를 뺀 화면 기준
		local touchArea = pickup.TouchArea
		local bottom = 58
			+ pickup.Position.Y.Scale * (844 - 58 - 34)
			+ pickup.Position.Y.Offset
			+ touchArea.Size.Y.Offset
			+ touchArea.Position.Y.Offset
		check(bottom < 844 * 0.6, "세로: 줍기 버튼이 이동 조작 자리와 안 겹침", bottom)
		turn(844, 390)
		check(
			bar.Position.Y.Offset == 16 and bar.Size.X.Offset == 236 and bar.AnchorPoint.X == 0.5,
			"가로로 돌리면 배치 원래대로"
		)
		check(camera.FieldOfView == 70, "가로로 돌리면 시야각 원래대로", camera.FieldOfView)
		check(pickup.Position.X.Offset == -112, "휴대폰 줍기 버튼 자리 그대로")
		turn(1180, 820)
		check(pickup.Position.X.Offset <= -170, "태블릿: 줍기 버튼이 큰 점프 버튼을 비켜남")

		-- 카메라 거리: 최소 거리를 잠깐 올려 뒤로 밀고, 도착하면 풀어 준다
		local subject = roblox.Instance.new("Humanoid")
		subject.Parent = H.workspace -- 부모가 없으면 Lune에서 CameraSubject가 비어 버린다
		camera.CameraSubject = subject
		camera.Focus = roblox.CFrame.new(0, 0, 0)
		camera.CFrame = roblox.CFrame.new(0, 0, 12.5)
		turn(390, 844)
		check(localPlayer.CameraMinZoomDistance == GameConfig.PORTRAIT.ZOOM, "세로: 카메라를 뒤로 민다")
		camera.CFrame = roblox.CFrame.new(0, 0, GameConfig.PORTRAIT.ZOOM)
		frames(2)
		check(
			localPlayer.CameraMinZoomDistance == GameConfig.CAMERA_MIN_ZOOM,
			"도착하면 확대·축소를 다시 마음대로"
		)
		turn(844, 390)
		check(localPlayer.CameraMaxZoomDistance == GameConfig.CAMERA_ZOOM, "가로: 카메라를 다시 가까이")
		camera.CFrame = roblox.CFrame.new(0, 0, GameConfig.CAMERA_ZOOM)
		frames(2)
		check(localPlayer.CameraMaxZoomDistance == GameConfig.CAMERA_MAX_ZOOM, "가로: 도착하면 풀림")
		subject:Destroy()
	else
		turn(700, 1000)
		check(camera.FieldOfView == 70, "PC 창은 세로로 길어도 그대로", camera.FieldOfView)
	end
	turn(original.X, original.Y)
end
local isEnglish = string.sub(process.env.SIM_LOCALE or "ko", 1, 2) == "en"
check(
	npcPrompt.ActionText == (if isEnglish then "Talk" else "말 걸기"),
	"NPC 말 걸기 버튼 번역",
	npcPrompt.ActionText
)
local NpcController = H.require(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.NpcController)
check(NpcController.isMarkerShown("PP_Teacher1"), "힌트 NPC 머리 위 ? 표시")
serverSends("NpcSpoke", {
	npcId = "PP_Teacher1",
	roleKey = "Npc.Role.Teacher",
	lineKey = "Npc.Hint1",
	zoneKey = "Hint.Zone.Pond",
	spotKey = "Hint.Spot.Bush",
})
local bubble = NpcController.getDialogText()
print("    NPC 대화: " .. tostring(bubble))
check(
	bubble
		== (
			if isEnglish
				then "Teacher: Try looking by the bushes near the pond!"
				else "선생님: 연못 근처 수풀 쪽을 한번 살펴봐!"
		),
	"NPC 힌트 대화 문장",
	bubble
)
check(not NpcController.isMarkerShown("PP_Teacher1"), "힌트를 받으면 내 화면에서 ? 끄기")
serverSends("NpcSpoke", { npcId = "PP_Mom", roleKey = "Npc.Role.Mom", lineKey = "Npc.Chat2" })
local streamedText = NpcController.getDialogText()
check(
	streamedText == (if isEnglish then "Mom: Good luck finding notes!" else "엄마: 쪽지 찾기 화이팅!"),
	"NPC 파트가 아직 안 와도 대화가 보임 (스트리밍)",
	streamedText
)
check(table.find(played, "NpcHint") ~= nil, "힌트 효과음")
do
	-- 대화가 떠 있을 때 알림이 겹치지 않는지 (휴대폰 가로에서 겹치던 문제)
	frames(1)
	local label = gui("GameGui").Announce
	if process.env.SIM_TOUCH ~= "1" then
		check(math.abs(label.Position.Y.Scale - 0.3) < 0.001, "PC 알림 자리 그대로")
	else
		local height = camera.ViewportSize.Y
		local top = label.Position.Y.Scale * height + label.Position.Y.Offset - label.Size.Y.Scale * height / 2
		local dialog = gui("NpcGui").NpcDialog
		local bottom = 58 + dialog.Position.Y.Offset + dialog.Size.Y.Offset
		check(top >= bottom, "휴대폰: 알림이 NPC 대화 상자 아래", ("%d / %d"):format(top, bottom))
	end
end
serverSends(
	"NpcSpoke",
	{ npcId = "PP_Teacher1", roleKey = "Npc.Role.Teacher", lineKey = "Npc.Hint2", zoneKey = "Hint.Zone.Hill" }
)
bubble = NpcController.getDialogText()
check(
	bubble ~= nil and string.find(bubble, if isEnglish then "on the hill" else "언덕 쪽에서", 1, true) ~= nil,
	"장소 물건이 없으면 구역만",
	bubble
)
local mapButtons = 0
for _, b in gui("DevPanel").Panel:GetChildren() do
	if b:IsA("TextButton") and (string.find(b.Text, "Sunny Beach") or string.find(b.Text, "햇살 해변")) then
		mapButtons += 1
	end
end
check(mapButtons == 1, "개발 패널: 다음 판 맵 버튼")

local SoundService = place:GetService("SoundService")
local AmbienceController =
	H.require(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.AmbienceController)
local function ambience(name)
	return SoundService.TP_Ambience:FindFirstChild(name)
end
check(AmbienceController.current() == "Lobby/Day" and ambience("Kids") ~= nil, "처음에는 대기실 배경 소리")

-- 캐릭터
local character = roblox.Instance.new("Model")
local root = roblox.Instance.new("Part")
root.Name = "HumanoidRootPart"
root.CFrame = roblox.CFrame.new(0, 3, 100)
root.Parent = character
character.Parent = H.workspace
localPlayer.Character = character

local now = H.workspace:GetServerTimeNow()
serverSends("RoundStateChanged", { state = "Waiting", endsAt = now + 15, humans = 1, participants = 0 })
attributes.InRound = nil
frames(3)
local lobbyTitle = gui("GameGui").LobbyPanel:FindFirstChildOfClass("TextLabel")
print("    대기실 문구: " .. lobbyTitle.Text)
check(
	string.find(lobbyTitle.Text, "15") ~= nil or string.find(lobbyTitle.Text, "14") ~= nil,
	"대기실 남은 시간 표시"
)

attributes.InRound = true
serverSends(
	"RoundStateChanged",
	{ state = "Countdown", endsAt = now + 3, humans = 1, participants = 10, mapId = "SunnyBeach", timeOfDay = "Day" }
)
frames(5)
local announce = gui("GameGui"):FindFirstChild("Announce", true)
print("    맵 안내: " .. (announce and announce.Text or "-"))
check(
	announce and (string.find(announce.Text, "Sunny Beach") or string.find(announce.Text, "햇살 해변")) ~= nil,
	"카운트다운에 이번 맵 이름 안내"
)
check(gui("GameGui").HUD.Visible == true, "카운트다운에 HUD 표시")
check(
	AmbienceController.current() == "SunnyBeach/Day",
	"해변 판이면 해변 배경 소리",
	AmbienceController.current()
)
check(
	ambience("Waves") and ambience("Waves").Looped and ambience("Gull1") and table.find(played, "Waves") ~= nil,
	"해변: 파도 반복 + 갈매기"
)
do
	-- 발소리: 기본 Running이 재생 중일 때만, 걸은 거리만큼
	local FootstepController =
		H.require(place:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.FootstepController)
	local walkerRoot = roblox.Instance.new("Part")
	walkerRoot.Name = "HumanoidRootPart"
	walkerRoot.AssemblyLinearVelocity = Vector3.new(16, 0, 0)
	local running = roblox.Instance.new("Sound")
	running.Name = "Running"
	running.Parent = walkerRoot
	local walker = roblox.Instance.new("Model")
	walkerRoot.Parent = walker
	walker.Parent = H.workspace
	localPlayer.CharacterAdded:Fire(walker)
	task.wait(0.05)
	check(
		walkerRoot:FindFirstChild("Step4") ~= nil and running:FindFirstChild("Muffle") ~= nil,
		"둔탁한 발소리 준비"
	)
	-- Lune에는 이 두 값이 없어서 직접 정해 준다
	for i = 1, 4 do
		walkerRoot["Step" .. i].IsLoaded = true
	end
	running.IsPlaying = false
	local before = #played
	local okStep, stepErr = pcall(FootstepController.step, 0.1)
	check(okStep and #played == before, "서 있으면 발소리 없음", stepErr)
	running.IsPlaying = true
	okStep, stepErr = pcall(function()
		for _ = 1, 20 do
			FootstepController.step(0.1) -- 2초 동안 초당 16스터드
		end
	end)
	check(
		okStep and #played - before >= 5 and #played - before <= 7,
		"걸으면 한 발씩 발소리",
		stepErr or (#played - before)
	)
	check(running.Volume == 0, "새 발소리가 준비되면 기본 발소리는 끔")
	walker.Parent = nil
end
serverSends("RoundStateChanged", { state = "Playing", endsAt = now + 180, humans = 1, participants = 10 })
local standings = {}
for i = 1, 10 do
	table.insert(standings, {
		participantId = if i == 3 then "user:42" else ("bot:" .. i),
		name = if i == 3 then "Tester" else ("[BOT] B" .. i),
		isBot = i ~= 3,
		score = 100 - i * 10,
		count = 10 - i,
		rank = i,
	})
end
serverSends("ScoreUpdated", standings)
frames(3)
local hud = gui("GameGui").HUD
local texts = {}
for _, d in hud:GetDescendants() do
	if d:IsA("TextLabel") and d.Text ~= "" then
		table.insert(texts, d.Text)
	end
end
print("    HUD: " .. table.concat(texts, " | "))
check(table.find(texts, "3위 / 10명") or table.find(texts, "#3 of 10"), "내 순위 표시")

-- 줍기·찾아보기 버튼에 손가락(PC는 마우스)이 닿은 순간. 손을 떼는 Activated는 일부러 부르지 않는다
local function pressPickup(state)
	local isTouch = process.env.SIM_TOUCH == "1"
	local pickup = gui("PickupGui").Pickup
	H.instanceSignal(if isTouch then pickup.TouchArea else pickup, "InputBegan"):Fire({
		UserInputState = Enum.UserInputState[state or "Begin"],
		UserInputType = if isTouch then Enum.UserInputType.Touch else Enum.UserInputType.MouseButton1,
	})
end

-- 보물이 보이고 가까이 가면 줍기 버튼
serverSends("TreasureVisible", { { id = "T1_01", type = "Golden", position = Vector3.new(0, 0.35, 96) } })
frames(10)
local localTreasures = H.workspace:FindFirstChild("LocalTreasures")
check(localTreasures and localTreasures:FindFirstChild("T1_01"), "받은 보물만 로컬로 그림")
local noteModel = localTreasures:FindFirstChild("T1_01")
check(
	noteModel:IsA("Model") and noteModel:FindFirstChild("Strip") and noteModel:FindFirstChild("Crease1"),
	"쪽지는 접은 모양 (몸통 + 접은 자국 + 띠)"
)
check(gui("PickupGui").Pickup.Visible == true, "5스터드 안이면 줍기 버튼 표시")
check(H.bound == true, "E 키 바인딩")
local glow = gui("ProximityGlow"):FindFirstChild("Edge1")
check(glow and glow.BackgroundTransparency < 1, "가까우면 화면 가장자리 빛")
check(table.find(played, "Chime") ~= nil, "매우 가까우면 종소리")
pressPickup("Change")
task.wait(0.02)
check(#H.events("RequestPickup", "server") == 0, "누른 채 미끄러져 들어온 손가락은 무시")
pressPickup()
task.wait(0.02)
local fired = H.events("RequestPickup", "server")
check(#fired == 1 and fired[1].payload[1] == "T1_01", "줍기 버튼 → 보물 ID만 서버로")
serverSends("TreasureCollected", {
	treasureId = "T1_01",
	treasureType = "Golden",
	score = 30,
	collectorId = "user:42",
	collectorName = "Tester",
	isBot = false,
})
frames(3)
check(table.find(played, "CollectGolden") ~= nil, "획득 효과음")
local announce = gui("GameGui").Announce
local reveal = gui("NoteRevealGui").Holder
local sheet = reveal.Sheet
print("    펼친 쪽지: " .. sheet.Title.Text .. " / " .. sheet.Score.Text)
check(reveal.Visible and reveal:FindFirstChild("Folded") ~= nil, "주우면 접힌 쪽지가 화면에 나타남")
check(string.find(sheet.Score.Text, "30") ~= nil, "펼친 쪽지에 +30")
task.wait(0.6)
check(
	table.find(played, "NoteSlide") ~= nil and table.find(played, "NoteUnfold") ~= nil,
	"쪽지 펼치는 종이 소리"
)
check(sheet.Title.Text ~= "", "펼친 쪽지에 쪽지 이름")

root.CFrame = roblox.CFrame.new(0, 3, 50)
frames(5)
check(gui("PickupGui").Pickup.Visible == false, "멀어지면 줍기 버튼 숨김")

-- 놀이대 위처럼 높이 차가 커서 서버가 거절할 자리에서는 버튼을 띄우지 않는다 (6.3절)
serverSends("TreasureVisible", { { id = "T1_02", type = "Normal", position = Vector3.new(0, 0.12, 50) } })
root.CFrame = roblox.CFrame.new(0, 7, 50)
frames(10)
check(gui("PickupGui").Pickup.Visible == false, "쪽지 바로 위 높은 곳에서는 줍기 버튼 없음")
root.CFrame = roblox.CFrame.new(0, 3, 50)
frames(10)
check(gui("PickupGui").Pickup.Visible == true, "땅으로 내려오면 줍기 버튼 표시")
do
	-- 점프 중에 누름: 버튼이 남아 있고, 내려와 손이 닿으면 줍는다
	local pickup = gui("PickupGui").Pickup
	local function count()
		return #H.events("RequestPickup", "server")
	end
	local before = count()
	root.CFrame = roblox.CFrame.new(0, 9, 50)
	frames(8)
	check(pickup.Visible == true, "제자리 점프 중에도 줍기 버튼이 남음")
	pressPickup()
	frames(1)
	check(count() == before, "손이 안 닿는 동안은 보내지 않음")
	root.CFrame = roblox.CFrame.new(0, 3, 50)
	frames(8)
	check(count() == before + 1, "점프 중에 누른 것은 내려오면 처리", count() - before)
	-- 서버가 거절하면 답이 없다. 바로 다시 눌러도 먹통이 되지 않는다
	pressPickup()
	frames(1)
	check(count() == before + 1, "답을 기다리는 동안은 또 보내지 않음")
	task.wait(0.4)
	frames(3)
	check(count() == before + 2, "답이 없으면 다시 누른 것을 곧 다시 보냄", count() - before)
	root.CFrame = roblox.CFrame.new(0, 9, 50)
	task.wait(0.6)
	frames(8)
	check(pickup.Visible == false, "높은 곳에 계속 서 있으면 버튼을 숨김")
	root.CFrame = roblox.CFrame.new(0, 3, 50)
	frames(8)
end
serverSends("TreasureHidden", { "T1_02" })
frames(5)

-- 뒤져서 찾기 (4.10절): 가까이 가면 돋보기, 더 가까우면 찾아보기 버튼
do
	local maps = roblox.Instance.new("Folder")
	maps.Name = "Maps"
	local map = roblox.Instance.new("Folder")
	map.Name = "PicnicPark"
	map.Parent = maps
	local layout = roblox.Instance.new("Folder")
	layout.Name = "ActiveLayout"
	layout.Parent = map
	local function prop(id, x)
		local model = roblox.Instance.new("Model")
		model.Name = "Crate" .. x
		model:SetAttribute("SearchId", id)
		model:SetAttribute("SearchPos", Vector3.new(x, 2.1, 20))
		model:SetAttribute("Hinge", roblox.CFrame.new(x, 1.6, 21.2))
		local lid = roblox.Instance.new("Part")
		lid.Name = "Lid"
		lid.CFrame = roblox.CFrame.new(x, 1.75, 20)
		lid:SetAttribute("Lid", true)
		lid.Parent = model
		model.Parent = layout
		return model
	end
	local crate = prop("PP_L1_001", 0)
	prop("PP_L1_002", 14)
	local existing = H.workspace:FindFirstChild("Maps")
	if existing then
		existing.Name = "MapsReal"
	end
	maps.Parent = H.workspace
	local pickup = gui("PickupGui").Pickup
	local icons = H.workspace.LocalSearch
	root.CFrame = roblox.CFrame.new(0, 3, 32)
	frames(15)
	check(#icons:GetChildren() == 2, "가까이 가면 돋보기가 뜸", #icons:GetChildren())
	check(pickup.Visible == false, "아직 멀면 버튼 없음")
	root.CFrame = roblox.CFrame.new(0, 3, 25)
	frames(15)
	print("    버튼: " .. string.gsub(pickup.Text, "\n", "/"))
	check(
		pickup.Visible and (string.find(pickup.Text, "찾아") or string.find(pickup.Text, "Search")) ~= nil,
		"옆에 서면 찾아보기 버튼"
	)
	local before = #H.events("RequestSearch", "server")
	pressPickup()
	pressPickup()
	frames(5)
	local sent = H.events("RequestSearch", "server")
	check(#sent == before + 1 and sent[#sent].payload[1] == "PP_L1_001", "자리 ID만 한 번 보냄")
	check(pickup.Visible == false, "결과를 기다리는 동안 버튼 숨김")
	check(root.Anchored == true, "뒤지는 동안 제자리에 멈춤")
	task.wait(GameConfig.SEARCH.SECONDS)
	frames(2)
	check(root.Anchored == false, "0.5초가 지나면 답이 늦어도 다시 움직임")
	serverSends("SearchResult", { spotId = "PP_L1_001", result = "cancelled" })
	frames(15)
	check(root.Anchored == false, "취소되면 바로 움직일 수 있음")
	check(pickup.Visible, "취소되면 다시 누를 수 있음")
	pressPickup()
	serverSends("SearchResult", { spotId = "PP_L1_001", result = "empty" })
	frames(3)
	local emptyText
	for _, d in icons:GetDescendants() do
		if d:IsA("TextLabel") then
			emptyText = d.Text
		end
	end
	print("    빈 곳: " .. tostring(emptyText))
	check(emptyText ~= nil and table.find(played, "SearchEmpty") ~= nil, "빈 곳이면 말풍선과 소리")
	task.wait(0.5)
	check(crate.Lid.CFrame.Position.Y > 2.2, "뒤진 상자는 뚜껑이 열림", crate.Lid.CFrame.Position)
	check(pickup.Visible == false, "이미 뒤진 곳은 다시 안 나옴")
	serverSends("TreasureVisible", { { id = "T1_09", type = "Normal", position = Vector3.new(14, 0.35, 20) } })
	root.CFrame = roblox.CFrame.new(14, 3, 22)
	frames(15)
	check(
		(string.find(pickup.Text, "줍기") or string.find(pickup.Text, "Pick")) ~= nil,
		"보이는 쪽지가 있으면 줍기가 먼저",
		pickup.Text
	)
	serverSends("TreasureHidden", { "T1_09" })
	frames(15)
	check(
		(string.find(pickup.Text, "찾아") or string.find(pickup.Text, "Search")) ~= nil,
		"줍고 나면 찾아보기"
	)
	maps:Destroy()
	if existing then
		existing.Name = "Maps"
	end
	root.CFrame = roblox.CFrame.new(0, 3, 50)
	frames(15)
	task.wait(1)
	check(#icons:GetChildren() == 0, "멀어지면 돋보기 정리", #icons:GetChildren())
end

-- 꽝 쪽지: 일반 쪽지처럼 보였다가, 주우면 웃긴 문구와 효과음
serverSends("TreasureVisible", { { id = "T1_03", type = "Normal", position = Vector3.new(0, 0.35, 52) } })
frames(3)
serverSends("TreasureCollected", {
	treasureId = "T1_03",
	treasureType = "Dud",
	score = 0,
	collectorId = "user:42",
	collectorName = "Tester",
	isBot = false,
})
frames(3)
print("    펼친 쪽지: " .. sheet.Title.Text .. " / " .. sheet.Message.Text)
check(table.find(played, "CollectDud") ~= nil, "꽝 효과음")
local dudText = if string.find(string.lower(process.env.SIM_LOCALE or "ko"), "en") then "dud" else "꽝"
check(reveal.Visible and string.find(string.lower(sheet.Title.Text), dudText) ~= nil, "꽝 쪽지를 펼치면 꽝")
check(sheet.Message.Text ~= "", "꽝 쪽지에 웃긴 문구")
check(sheet.Score.Text == "", "꽝은 +0 표시 없음")

serverSends("TreasureVisible", { { id = "T1_02", type = "Special", position = Vector3.new(10, 0.35, 60) } })
serverSends("TreasureCollected", {
	treasureId = "T1_02",
	treasureType = "Special",
	score = 50,
	collectorId = "bot:1",
	collectorName = "[BOT] Pip",
	isBot = true,
	position = Vector3.new(10, 0.35, 60),
	skyCenter = Vector3.new(0, 0, 0),
	skyHalf = 220,
})
frames(2)
print("    알림: " .. announce.Text)
check(string.find(announce.Text, "Pip") ~= nil, "특별 쪽지 전체 알림 (이름만)")
check(localTreasures:FindFirstChild("T1_02") == nil, "남이 주운 보물은 바로 사라짐")
task.wait(0.6)
local fireworks = H.workspace:FindFirstChild("FireworksLocal")
check(fireworks ~= nil and #fireworks:GetChildren() > 0, "남이 특별 쪽지를 주우면 불꽃놀이 시작")
task.wait(2.2)
local highBursts, spreadX = 0, {}
for _, part in (fireworks and fireworks:GetChildren() or {}) do
	if part.Name == "Burst" and part.CFrame.Position.Y > 70 then
		highBursts += 1
		table.insert(spreadX, math.floor(part.CFrame.Position.X))
	end
end
print("    하늘 불꽃 " .. highBursts .. "개, x: " .. table.concat(spreadX, ","))
check(highBursts >= 1, "불꽃이 맵 하늘 높이(70스터드 위)에서 크게 터짐", highBursts)
local paleBursts = 0
for _, part in (fireworks and fireworks:GetChildren() or {}) do
	local sparks = part.Name == "Burst" and part:FindFirstChild("Sparks")
	if sparks then
		local c = sparks.Color.Keypoints[1].Value
		if math.min(c.R, c.G, c.B) > 0.6 or sparks.LightEmission > 0.5 then
			paleBursts += 1
		end
	end
end
check(paleBursts == 0, "불꽃이 진한 색 (겹쳐도 하얗게 날아가지 않게)", paleBursts)
local showSound = place:GetService("SoundService"):FindFirstChild("FireworksShowSound")
check(
	showSound ~= nil and string.find(showSound.SoundId, "rbxassetid") ~= nil,
	"불꽃놀이 분위기 소리 (공식 음원)"
)
check(gui("SpecialMomentGui") == nil, "남이 주우면 내 화면 장면은 없음")

-- 내가 특별 쪽지를 주우면: 폭죽 + 내 아바타를 도는 슬로우모션 장면 (6.6절)
serverSends("TreasureVisible", { { id = "T1_04", type = "Special", position = Vector3.new(1, 0.35, 52) } })
frames(2)
camera.CameraType = Enum.CameraType.Custom
local oldFov = camera.FieldOfView
serverSends("TreasureCollected", {
	treasureId = "T1_04",
	treasureType = "Special",
	score = 50,
	collectorId = "user:42",
	collectorName = "Tester",
	isBot = false,
	position = Vector3.new(1, 0.35, 52),
})
serverSends("RewardEarned", { itemId = "Crown" })
frames(30)
local moment = gui("SpecialMomentGui")
check(
	moment ~= nil and moment:FindFirstChild("Skip") ~= nil,
	"내가 특별 쪽지를 주우면 장면 시작 (건너뛰기 버튼)"
)
check(camera.CameraType == Enum.CameraType.Scriptable, "장면 카메라")
local momentWorld = H.workspace:FindFirstChild("SpecialMomentLocal")
check(momentWorld and momentWorld:FindFirstChild("T1_04") ~= nil, "화면의 쪽지를 장면이 넘겨받음")
check(root.Anchored == true, "장면 동안 제자리")
local camBefore = camera.CFrame
frames(120) -- 2초쯤
check((camera.CFrame.Position - camBefore.Position).Magnitude > 1, "카메라가 아바타 둘레를 돈다")
local momentSheet = momentWorld and momentWorld:FindFirstChild("Sheet")
check(momentSheet and momentSheet.Transparency == 0 and momentSheet.Size.X > 1, "쪽지를 펼친다")
check(
	not (reveal.Visible and string.find(sheet.Title.Text, "특별") ~= nil),
	"장면 중에는 화면 가운데 쪽지 펼치기를 미룬다"
)
H.instanceSignal(moment.Skip, "Activated"):Fire()
task.wait(0.05)
frames(2)
check(
	gui("SpecialMomentGui") == nil and H.workspace:FindFirstChild("SpecialMomentLocal") == nil,
	"건너뛰면 장면 정리"
)
check(camera.CameraType == Enum.CameraType.Custom and camera.FieldOfView == oldFov, "카메라 원래대로")
check(root.Anchored == false, "다시 움직일 수 있음")
print("    장면 뒤 쪽지: " .. sheet.Title.Text .. " / " .. sheet.Message.Text)
check(reveal.Visible and string.find(sheet.Score.Text, "50") ~= nil, "장면이 끝나면 쪽지 펼치기 (+50)")
check(sheet.GiftView.Visible and sheet.Message.Text ~= "", "미뤄 둔 선물 그림도 보여 줌")
serverSends("FinalEventStarted", { endsAt = now + 30, count = 3 })
frames(2)
print("    알림: " .. announce.Text)
check(string.find(announce.Text, "30") ~= nil, "마지막 30초 알림")

local rows = {}
for i, s in standings do
	table.insert(rows, {
		participantId = s.participantId,
		name = s.name,
		isBot = s.isBot,
		rank = i,
		score = s.score,
		count = s.count,
		normal = 1,
		golden = 1,
		special = 0,
		event = 1,
		isWinner = false,
	})
end
do
	-- 기록 버튼이 "그만! 라운드 종료" 글자와 겹치던 문제: 경기가 끝나는 동안에도 숨긴다
	local open = gui("CollectionGui").Open
	check(open.Visible == false, "보물찾기 중에는 기록 버튼 숨김")
	attributes.InRound = nil
	inRoundChanged:Fire()
	check(open.Visible, "참가하지 않은 사람에게는 기록 버튼 보임")
	attributes.InRound = true
	inRoundChanged:Fire()
	check(open.Visible == false, "참가 표시가 늦게 와도 기록 버튼 숨김")
	serverSends("RoundStateChanged", { state = "Ending", endsAt = now + 3, humans = 1, participants = 10 })
	frames(1)
	check(gui("GameGui").Big.Visible and open.Visible == false, "경기 끝 문구가 뜰 때 기록 버튼 숨김")
end
serverSends("RoundStateChanged", { state = "Results", endsAt = now + 15, humans = 1, participants = 10 })
frames(1)
check(gui("CollectionGui").Open.Visible == false, "시상식·결과 화면에서도 기록 버튼 숨김")
check(H.workspace:FindFirstChild("FireworksLocal") == nil, "라운드가 끝나면 남은 불꽃놀이 정리")
-- 시상식 (10.5절): 결과표보다 먼저 와서 카메라를 시상대로
local slots = {}
for i = 1, 3 do
	table.insert(slots, {
		place = i,
		rank = i,
		participantId = rows[i].participantId,
		name = rows[i].name,
		isBot = rows[i].isBot,
		score = rows[i].score,
		top = Vector3.new(i * 9, 5, -700),
	})
end
camera.CameraType = Enum.CameraType.Custom
serverSends("PodiumShown", {
	slots = slots,
	duration = 7,
	cameraFrom = Vector3.new(0, 9.5, -668),
	cameraTo = Vector3.new(0, 8.5, -677),
	cameraLook = Vector3.new(0, 8, -700),
	floorY = 1,
})
check(gui("PodiumGui") ~= nil, "시상식 화면 표시")
local soundFolder = SoundService.TP_Sounds
check(
	soundFolder:FindFirstChild("PodiumApplausePlaying") and soundFolder:FindFirstChild("PodiumCheerPlaying"),
	"시상식 박수와 환호성"
)
check(AmbienceController.current() == nil, "시상식에는 배경 소리 끔")
check(camera.CameraType == Enum.CameraType.Scriptable, "시상식 카메라")
if portrait then
	check(
		camera.FieldOfView > 45 and camera.CFrame.Position.Z > -668,
		"세로: 시상식 카메라가 물러나 1·2·3등이 다 보임",
		camera.FieldOfView
	)
else
	check(camera.FieldOfView == 45, "시상식 시야각", camera.FieldOfView)
end
local tags = H.workspace:FindFirstChild("PodiumLocal")
check(tags and #tags:GetChildren() == 4, "1·2·3등 이름표 + 색종이", tags and #tags:GetChildren())
serverSends("ResultUpdated", { rows = rows, winnerCount = 0, winsCounted = false })
frames(2)
local panel = gui("ResultGui").Panel
check(panel.Visible == false, "시상식 중에는 결과표 대기")
H.instanceSignal(gui("PodiumGui").Skip, "Activated"):Fire()
task.wait(0.05)
frames(2)
check(gui("PodiumGui") == nil, "결과 보기 누르면 시상식 끝")
check(camera.CameraType == Enum.CameraType.Custom, "카메라 원래대로")
check(H.workspace:FindFirstChild("PodiumLocal") == nil, "시상식 이름표 정리")
check(panel.Visible, "결과 화면 표시")
local rowCount = 0
for _, d in panel:GetDescendants() do
	if d:IsA("Frame") and d.Parent and d.Parent:IsA("ScrollingFrame") then
		rowCount += 1
	end
end
check(rowCount == 10, "결과 10줄", rowCount)
serverSends("RoundStateChanged", { state = "Intermission", endsAt = now + 5, humans = 1, participants = 10 })
frames(1)
check(panel.Visible == false, "다음 단계에서 결과 화면 닫힘")
check(gui("CollectionGui").Open.Visible, "대기실로 돌아오면 기록 버튼 다시 보임")
task.wait(1)
check(soundFolder:FindFirstChild("PodiumCheerPlaying") == nil, "시상식이 끝나면 환호성 정리")
check(AmbienceController.current() == "Lobby/Day", "대기실로 돌아오면 대기실 배경 소리")
-- 내가 주운 보물 2개(황금, 꽝)의 사라지는 연출은 1초 뒤에 지워지므로 남아 있을 수 있다
check(#localTreasures:GetChildren() <= 2, "라운드 끝나면 로컬 보물 정리")

serverSends("RecordUpdated", {
	roundsPlayed = 3,
	wins = 1,
	bestScore = 120,
	totalCollected = 12,
	normalFound = 8,
	goldenFound = 3,
	specialFound = 1,
	eventFound = 0,
})
H.instanceSignal(gui("CollectionGui").Open, "Activated"):Fire()
task.wait(0.02)
check(gui("CollectionGui").Panel.Visible, "기록·도감 열기")
local bookTexts = {}
for _, d in gui("CollectionGui").Panel:GetDescendants() do
	if d:IsA("TextLabel") and d.Text ~= "" then
		table.insert(bookTexts, d.Text)
	end
end
print("    도감: " .. table.concat(bookTexts, " | "))
check(table.find(bookTexts, "120") ~= nil, "최고 점수 표시")

for _, w in H.warnings do
	print("    [경고] " .. w)
end
print(if #failures == 0 then "\n클라이언트 점검 통과" else ("\n실패 " .. #failures))
process.exit(if #failures == 0 then 0 else 1)
