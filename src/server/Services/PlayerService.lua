-- PlayerService: 플레이어 접속, 캐릭터 설정 (기획서 3.6, 7절)
--   * 이동값(속도, 점프)을 모든 사람에게 동일하게 적용, 3인칭 카메라 줌 범위
--   * 캐릭터끼리 충돌 끄기 (Collision Group "Characters"), 환경과의 충돌은 유지
--   * 캐릭터 생성을 서버가 직접 관리 (맵 준비 뒤, 사망 시 RESPAWN_DELAY 후)
--   * 생성·추락 시 어디에 둘지는 RoundService가 정한다 (setSpawnResolver)
--   * 추락 감시: FALL_HEIGHT 아래로 떨어지면 죽이지 않고 바로 안전한 곳으로 옮김 (점수 유지)

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)
local PicnicGear = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").PicnicGear)

local PlayerService = {}

local COLLISION_GROUP = GameConfig.CHARACTER_COLLISION_GROUP

-- (player) -> CFrame? : nil이면 기본 스폰(대기실)
local spawnResolver: ((Player) -> CFrame?)? = nil
local characterAddedCallbacks: { (Player, Model) -> () } = {}
local lastTeleport: { [Player]: number } = {}

local function setupCollisionGroup()
	if not PhysicsService:IsCollisionGroupRegistered(COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(COLLISION_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, COLLISION_GROUP, false)
end

-- 사람 캐릭터와 봇 모두 이 함수를 쓴다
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

function PlayerService.applyMovement(humanoid: Humanoid, speedRatio: number?)
	humanoid.WalkSpeed = GameConfig.WALK_SPEED * (speedRatio or 1)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = GameConfig.JUMP_HEIGHT
end

function PlayerService.freezeMovement(humanoid: Humanoid)
	humanoid.WalkSpeed = 0
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
end

function PlayerService.getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 캐릭터를 특정 위치로 옮긴다. 발판(마커) 위 3스터드에 세운다.
-- 대기실 놀이기구(흔들말, 시소, 그네, 뺑뺑이)나 벤치에 앉아 있으면 먼저 내린다.
-- 앉은 채로 옮기면 출발선에서도 앉은 자세로 남는다.
function PlayerService.unseat(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local seat = humanoid.SeatPart
	if seat then
		for _, child in seat:GetChildren() do
			if child:IsA("Weld") and child.Name == "SeatWeld" then
				child:Destroy()
			end
		end
	end
	humanoid.Sit = false
end

-- 앉아 있던 캐릭터는 놀이기구(고정 파트)에 붙어 있어서 서버가 위치를 정하다가,
-- 내리는 순간 다시 플레이어 기기가 위치를 정한다. 그때 기기가 옛 위치(대기실)를 다시 보내면
-- 순간이동이 덮어써져 대기실에 남는다. 그래서 잠시 뒤 옛 자리에 남아 있으면 다시 옮긴다.
local TELEPORT_RECHECKS = { 0.25, 0.5, 1, 2 } -- 앞 확인에서 몇 초 뒤에 다시 볼지
local TELEPORT_TOLERANCE = 10 -- 이만큼 떨어져 있으면 덮어써진 것으로 본다
local teleportToken: { [Player]: number } = {}

local function placeAt(character: Model, target: CFrame)
	PlayerService.unseat(character)
	character:PivotTo(target + Vector3.new(0, 3, 0))
	local root = character.PrimaryPart
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

function PlayerService.teleportCharacter(player: Player, target: CFrame): boolean
	local character = player.Character
	if not character or not character.PrimaryPart then
		return false
	end
	lastTeleport[player] = os.clock()
	local origin = character.PrimaryPart.CFrame.Position
	local token = (teleportToken[player] or 0) + 1
	teleportToken[player] = token
	placeAt(character, target)
	-- 내 기기도 같은 자리로 스스로 옮기게 알린다 (TeleportController)
	player:SetAttribute("TeleportTarget", target + Vector3.new(0, 3, 0))
	player:SetAttribute("TeleportSeq", token)
	task.spawn(function()
		-- 목적지 주변을 기기에 미리 불러오게 한다 (스트리밍). 시뮬레이터에는 없어서 pcall
		pcall(function()
			(player :: any):RequestStreamAroundAsync(target.Position, 2)
		end)
		for _, delay in TELEPORT_RECHECKS do
			task.wait(delay)
			-- 그사이 다른 곳으로 옮겼거나 캐릭터가 바뀌었으면 그만
			if teleportToken[player] ~= token or player.Character ~= character or not character.Parent then
				return
			end
			local root = character.PrimaryPart
			if not root then
				return
			end
			-- 옛 자리로 되돌아가 있을 때만 다시 옮긴다 (출발 후 걸어간 것은 건드리지 않음)
			local here = root.Position
			local backAtOrigin = (here - origin).Magnitude < TELEPORT_TOLERANCE
			local farFromTarget = (here - target.Position).Magnitude > TELEPORT_TOLERANCE
			if backAtOrigin and farFromTarget then
				lastTeleport[player] = os.clock()
				placeAt(character, target)
			end
		end
	end)
	return true
end

-- 최근에 서버가 순간이동시켰는지 (이동 속도 검사에서 제외하려고)
function PlayerService.secondsSinceTeleport(player: Player): number
	local t = lastTeleport[player]
	return if t then os.clock() - t else math.huge
end

function PlayerService.setSpawnResolver(fn: (Player) -> CFrame?)
	spawnResolver = fn
end

function PlayerService.onCharacterAdded(fn: (Player, Model) -> ())
	table.insert(characterAddedCallbacks, fn)
end

local function moveToResolvedSpawn(player: Player)
	if not spawnResolver then
		return
	end
	local target = spawnResolver(player)
	if target then
		PlayerService.teleportCharacter(player, target)
	end
end

local function onCharacterAdded(player: Player, character: Model)
	PlayerService.applyCharacterCollision(character)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)
	PlayerService.applyMovement(humanoid)
	PicnicGear.equipPlayer(player, character) -- 노란 유치원 모자 + 작은 가방
	-- 기본 스폰(대기실)이 아니면 라운드 위치로
	task.defer(moveToResolvedSpawn, player)
	for _, fn in characterAddedCallbacks do
		task.spawn(fn, player, character)
	end
	humanoid.Died:Connect(function()
		task.delay(GameConfig.RESPAWN_DELAY, function()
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

-- 추락 감시: 죽이지 않고 바로 옮긴다 (기획서 3.6절 "점수는 유지")
local function fallWatchLoop()
	while true do
		task.wait(0.25)
		for _, player in Players:GetPlayers() do
			local root = PlayerService.getRoot(player)
			if root and root.Position.Y < GameConfig.FALL_HEIGHT then
				local target = spawnResolver and spawnResolver(player)
				if not target then
					local lobbySpawn = workspace:FindFirstChild("Lobby")
						and workspace.Lobby:FindFirstChild("LobbySpawn")
					target = lobbySpawn and lobbySpawn.CFrame
				end
				if target then
					PlayerService.teleportCharacter(player, target)
				end
			end
		end
	end
end

function PlayerService.init()
	-- default.project.json에서도 끄지만, 혹시 몰라 여기서도 끈다
	Players.CharacterAutoLoads = false
	setupCollisionGroup()

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		lastTeleport[player] = nil
		teleportToken[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(fallWatchLoop)
end

return PlayerService
