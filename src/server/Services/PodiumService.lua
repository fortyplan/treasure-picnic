-- PodiumService: 라운드 결과 때 1·2·3등을 시상대에 세운다 (기획서 10.5절)
--
--   * 1~3등(사람·봇 모두)을 시상대 위로, 나머지 참가자(사람)는 시상대 옆 관객 자리로 옮긴다
--   * 봇은 서버에서 환호 동작을 재생한다 (사람은 자기 클라이언트가 재생)
--   * 옮긴 사람마다 PodiumShown을 보내면 클라이언트가 카메라를 시상대로 돌린다
--   * 0점인 자리는 비워 둔다. 모두 0점이면 시상식을 하지 않는다.
--   * 대기실에서 기다리던 사람(참가자가 아님)은 옮기지 않고 결과표만 본다
--   * 결과가 끝나면 RoundService가 평소처럼 모두 대기실로 보낸다 (봇은 지워짐)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Parent.Modules
local PodiumBuilder = require(Modules.PodiumBuilder)

local Services = script.Parent
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)

local PodiumService = {}

-- Roblox 기본 환호(cheer) 동작
PodiumService.CHEER = { R15 = 507770677, R6 = 129423030 }

local function modelOf(participant): Model?
	if participant.isBot then
		return participant.botModel
	end
	local player = participant.player
	return player and player.Character
end

local function hasBody(model: Model?): boolean
	if not model or not model.Parent or not model.PrimaryPart then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function place(participant, cf: CFrame)
	if participant.isBot then
		local model = participant.botModel
		if model then
			model:PivotTo(cf + Vector3.new(0, 3, 0))
			local root = model.PrimaryPart
			if root then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:MoveTo(cf.Position) -- 예전 목적지로 걸어가지 않게
			end
		end
	elseif participant.player then
		PlayerService.teleportCharacter(participant.player, cf)
	end
end

local function cheer(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not animator then
		return
	end
	local id = if humanoid.RigType == Enum.HumanoidRigType.R6 then PodiumService.CHEER.R6 else PodiumService.CHEER.R15
	pcall(function()
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local track = (animator :: Animator):LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		track:Play(0.2)
	end)
end

-- result: ScoreService.resultPayload()의 결과
-- 반환: 클라이언트에 보낸 내용 (시상식을 안 하면 nil), 카메라를 돌린 사람 목록
function PodiumService.stage(result): (any?, { Player })
	local rows = result.rows or {}
	local slots = {}
	local onPodium: { [string]: boolean } = {}
	for i = 1, math.min(3, #rows) do
		local row = rows[i]
		if row.score > 0 then
			local top = PodiumBuilder.standTop(i)
			table.insert(slots, {
				place = i,
				rank = row.rank,
				participantId = row.participantId,
				name = row.name,
				isBot = row.isBot,
				score = row.score,
				isWinner = row.isWinner,
				top = top,
			})
			onPodium[row.participantId] = true
		end
	end
	if #slots == 0 then
		return nil, {}
	end

	PodiumBuilder.build()
	local center = PodiumBuilder.CENTER
	local floorY = center.Y + PodiumBuilder.FLOOR_TOP

	-- 시상대 위로
	for _, slot in slots do
		local participant = ScoreService.get(slot.participantId)
		if participant and not participant.left and hasBody(modelOf(participant)) then
			local top = slot.top
			place(participant, CFrame.lookAt(top, top + Vector3.new(0, 0, 1)))
			if participant.isBot then
				cheer(participant.botModel)
			end
		end
	end

	-- 나머지 사람은 관객 자리로
	local viewers = {}
	local seat = 0
	for _, participant in ScoreService.list() do
		if participant.isBot or not participant.player or not hasBody(modelOf(participant)) then
			continue
		end
		if not onPodium[participant.participantId] then
			seat += 1
			local spot = PodiumBuilder.AUDIENCE[(seat - 1) % #PodiumBuilder.AUDIENCE + 1]
			local at = center + Vector3.new(spot[1], PodiumBuilder.FLOOR_TOP, spot[2])
			place(participant, CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z + 2)))
		end
		table.insert(viewers, participant.player)
	end

	local payload = {
		slots = slots,
		duration = GameConfig.PODIUM_SECONDS,
		cameraFrom = center + PodiumBuilder.CAMERA_FROM,
		cameraTo = center + PodiumBuilder.CAMERA_TO,
		cameraLook = center + PodiumBuilder.CAMERA_LOOK,
		floorY = floorY,
	}
	local remote = Remotes.get("PodiumShown")
	for _, player in viewers do
		remote:FireClient(player, payload)
	end
	return payload, viewers
end

function PodiumService.init()
	PodiumBuilder.build() -- 미리 만들어 두면 시상식 때 클라이언트에 이미 와 있다
end

return PodiumService
