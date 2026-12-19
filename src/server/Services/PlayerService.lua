-- PlayerService: 플레이어 접속, 캐릭터 설정 (기획서 7절)
--
-- Task 1 범위
--   * 캐릭터 이동값(속도, 점프)을 모든 참가자에게 동일하게 적용
--   * 3인칭 카메라 줌 범위 적용 (1인칭 진입 방지)
--   * 캐릭터끼리 충돌 끄기 (Collision Group "Characters"), 환경과의 충돌은 유지
--   * 캐릭터 생성을 서버가 직접 관리 (맵이 준비된 뒤 대기실에서 생성)
-- Task 4에서 라운드 참가자 관리, 추락·사망 처리가 추가된다.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)

local PlayerService = {}

local COLLISION_GROUP = GameConfig.CHARACTER_COLLISION_GROUP
local RESPAWN_DELAY = 3

local function setupCollisionGroup()
	if not PhysicsService:IsCollisionGroupRegistered(COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(COLLISION_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, COLLISION_GROUP, false)
end

-- 사람 캐릭터와 봇(Task 5) 모두 이 함수를 쓴다
function PlayerService.applyCharacterCollision(character: Model)
	local function apply(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = COLLISION_GROUP
		end
	end
	for _, descendant in character:GetDescendants() do
		apply(descendant)
	end
	character.DescendantAdded:Connect(apply)
end

function PlayerService.applyMovement(humanoid: Humanoid)
	humanoid.WalkSpeed = GameConfig.WALK_SPEED
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = GameConfig.JUMP_HEIGHT
end

-- 캐릭터를 특정 위치로 옮긴다. 발판(마커) 위 3스터드에 세운다.
function PlayerService.teleportCharacter(player: Player, target: CFrame): boolean
	local character = player.Character
	if not character or not character.PrimaryPart then
		return false
	end
	character:PivotTo(target + Vector3.new(0, 3, 0))
	return true
end

local function onCharacterAdded(player: Player, character: Model)
	PlayerService.applyCharacterCollision(character)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	PlayerService.applyMovement(humanoid)
	humanoid.Died:Connect(function()
		task.delay(RESPAWN_DELAY, function()
			if player.Parent == Players and player.Character == character then
				player:LoadCharacter()
			end
		end)
	end)
end

local function onPlayerAdded(player: Player)
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMinZoomDistance = GameConfig.CAMERA_MIN_ZOOM
	player.CameraMaxZoomDistance = GameConfig.CAMERA_MAX_ZOOM

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	else
		player:LoadCharacter()
	end
end

function PlayerService.init()
	-- default.project.json에서도 끄지만, 혹시 몰라 여기서도 끈다
	Players.CharacterAutoLoads = false
	setupCollisionGroup()

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return PlayerService
