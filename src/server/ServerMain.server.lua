-- ServerMain: 서버 시작점. 서비스들을 순서대로 초기화한다.
-- 순서가 중요하다: Remote 생성 → 맵 준비 → 플레이어(캐릭터 생성) → 개발 도구

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Services = script.Parent.Services
local MapService = require(Services.MapService)
local PlayerService = require(Services.PlayerService)
local DevService = require(Services.DevService)

Remotes.init()
MapService.init()
PlayerService.init()
DevService.init()

print("[TreasurePicnic] 서버 준비 완료")
