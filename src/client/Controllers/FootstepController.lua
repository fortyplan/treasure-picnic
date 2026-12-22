-- FootstepController: 발소리를 잔디·흙을 밟는 것처럼 둔탁하게 (기획서 7.2절)
--
--   * Roblox 기본 발소리("Running")는 소리를 끄고, 걸은 거리에 맞춰 한 발씩 둔탁한 소리를 낸다.
--   * 걷는 중인지(땅 위에서 움직이는지)는 기본 스크립트가 Running을 재생하는지로 판단한다.
--   * 새 소리를 아직 못 받았으면 기본 발소리를 낮고 먹먹하게 바꿔 대신 쓴다.
-- 모든 사람 캐릭터에 적용하고, 다른 사람 발소리는 가까이에서만 들린다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AudioConfig = require(ReplicatedStorage:WaitForChild("Shared").AudioConfig)

local FootstepController = {}

FootstepController.STRIDE = 5.5 -- 한 발에 가는 거리 (스터드)
local STEPS = { "Step1", "Step2", "Step3", "Step4" }

type Walker = { root: BasePart, running: Sound, steps: { Sound }, volume: number, travelled: number, index: number }
local walkers: { [Model]: Walker } = {}

local function setup(character: Model, root: BasePart, running: Sound)
	local volume = running.Volume
	running.PlaybackSpeed = 1.3 -- 기본은 1.85배속이라 딱딱거린다
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = "Muffle"
	eq.HighGain = -30
	eq.MidGain = -8
	eq.LowGain = 4
	eq.Parent = running
	local steps = {}
	for _, name in STEPS do
		local info = AudioConfig[name]
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = info.id
		sound.Volume = info.volume or 0.5
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 14
		sound.RollOffMaxDistance = 60
		sound.Parent = root
		table.insert(steps, sound)
	end
	walkers[character] = { root = root, running = running, steps = steps, volume = volume, travelled = 0, index = 0 }
end

function FootstepController.step(dt: number)
	for character, w in walkers do
		if not character.Parent or not w.root.Parent then
			walkers[character] = nil
			continue
		end
		local ready = true
		for _, sound in w.steps do
			ready = ready and sound.IsLoaded
		end
		w.running.Volume = if ready then 0 else w.volume
		if not ready or not w.running.IsPlaying then
			w.travelled = FootstepController.STRIDE * 0.6 -- 다시 걷기 시작하면 첫 발이 금방 들리게
			continue
		end
		local v = w.root.AssemblyLinearVelocity
		w.travelled += Vector3.new(v.X, 0, v.Z).Magnitude * dt
		if w.travelled >= FootstepController.STRIDE then
			w.travelled %= FootstepController.STRIDE
			w.index = w.index % #w.steps + 1
			local sound = w.steps[w.index]
			sound.PlaybackSpeed = 0.92 + math.random() * 0.16
			sound:Play()
		end
	end
end

local function onCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local running = root and root:WaitForChild("Running", 10)
	if root and running and running:IsA("Sound") and not walkers[character] then
		setup(character, root :: BasePart, running)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function FootstepController.init()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	RunService.Heartbeat:Connect(FootstepController.step)
end

return FootstepController
