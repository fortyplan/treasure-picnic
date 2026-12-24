-- ServerMain: 서버 시작점. 서비스들을 순서대로 초기화한다.
-- 순서가 중요하다: Remote 생성 → 맵·배치 준비 → 플레이어 → 점수·보물·노출 → 봇·저장 → 라운드 시작

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Modules
local AntiExploit = require(Modules.AntiExploit)

local Services = script.Parent.Services
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)
local TreasureService = require(Services.TreasureService)
local VisibilityService = require(Services.VisibilityService)
local SearchService = require(Services.SearchService)
local NpcService = require(Services.NpcService)
local BotService = require(Services.BotService)
local PodiumService = require(Services.PodiumService)
local RewardService = require(Services.RewardService)
local DataService = require(Services.DataService)
local WaterService = require(Services.WaterService)
local RoundService = require(Services.RoundService)
local DevService = require(Services.DevService)

Remotes.init()
MapService.init()
PlayerService.init()
ScoreService.init()
TreasureService.init()
VisibilityService.init()
SearchService.init()
NpcService.init()
BotService.init()
PodiumService.init()
RewardService.init()
DataService.init()
WaterService.init()
RoundService.init()
DevService.init()

AntiExploit.startMovementWatch(PlayerService.getRoot, PlayerService.secondsSinceTeleport, ScoreService.isParticipant)

RoundService.start()

print("[TreasurePicnic] 서버 준비 완료")
