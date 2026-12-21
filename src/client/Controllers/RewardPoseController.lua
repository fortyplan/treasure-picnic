-- RewardPoseController: 쪽지 선물을 입은 캐릭터를 자연스럽게 움직인다 (기획서 4.8절)
--
--   * 손 선물은 손에 붙어 걷기·뛰기 동작대로 팔과 함께 흔들린다 (자세를 고정하지 않음).
--     바람개비는 여기서 돌린다 (뛰면 빨리).
--   * 망토: 달리는 빠르기에 맞춰 뒤로 젖히고, 아래 조각일수록 크게 물결치며 펄럭인다.
--
-- 모든 캐릭터(나와 다른 사람)를 각자의 화면에서 움직인다. 관절 값과 Weld.C0을 화면에서만 바꾸므로
-- 서버나 다른 사람에게 보내지 않는다 (각 화면이 같은 규칙으로 직접 움직인다).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RewardGear = require(ReplicatedStorage:WaitForChild("Shared").RewardGear)

local RewardPoseController = {}

-- 바람개비: 가만히 있어도 천천히, 뛰면 빨리 돈다. 축(Hub)의 처음 C0을 기억해 두고 그 위에 회전을 더한다
local spinBase = setmetatable({}, { __mode = "k" }) -- Weld → 처음 C0
local spinAngle = setmetatable({}, { __mode = "k" }) -- Weld → 지금 각도
RewardPoseController.SPIN_IDLE = 1.5 -- 초당 라디안
RewardPoseController.SPIN_PER_SPEED = 0.7

local function horizontalSpeed(character: Model): number
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		return Vector3.new(v.X, 0, v.Z).Magnitude
	end
	return 0
end

local function spin(character: Model, held: Instance, dt: number)
	local hub = held:FindFirstChild("Hub")
	local weld = hub and hub:FindFirstChild("GearWeld")
	if not (weld and weld:IsA("Weld")) then
		return
	end
	if not spinBase[weld] then
		spinBase[weld] = weld.C0
		spinAngle[weld] = 0
	end
	local rate = RewardPoseController.SPIN_IDLE + horizontalSpeed(character) * RewardPoseController.SPIN_PER_SPEED
	local angle = (spinAngle[weld] + rate * dt) % (math.pi * 2)
	spinAngle[weld] = angle
	weld.C0 = spinBase[weld] * CFrame.Angles(0, 0, angle)
end

-- 망토 조각 각도: 빠를수록 뒤로 젖히고 끝이 크게 물결친다
function RewardPoseController.capeAngles(n: number, speed: number, t: number): { number }
	local amount = math.clamp(speed / 16, 0, 1) -- 걷기 빠르기(16)면 최대
	local angles = {}
	for i = 1, n do
		local wave = math.sin(t * (5 + 4 * amount) - i * 0.9) * (1.5 + 6 * amount) * (i / n)
		if i == 1 then
			angles[i] = RewardGear.CAPE_REST_ANGLE + 2 + 28 * amount + wave * 0.3
		else
			angles[i] = RewardGear.CAPE_REST_ANGLE * 0.4 + 6 * amount + wave
		end
	end
	return angles
end

local function flutterCape(character: Model, look: Instance, t: number)
	local hinge = look:GetAttribute("CapeHinge")
	local segLength = look:GetAttribute("CapeSegLength")
	local n = look:GetAttribute("CapeSegments")
	if typeof(hinge) ~= "CFrame" or typeof(segLength) ~= "number" or typeof(n) ~= "number" then
		return
	end
	local speed = horizontalSpeed(character)
	local frames = RewardGear.capeFrames(hinge, segLength, RewardPoseController.capeAngles(n, speed, t))
	for i, frame in frames do
		local seg = look:FindFirstChild("CapeSeg" .. i)
		local weld = seg and seg:FindFirstChild("GearWeld")
		if weld and weld:IsA("Weld") then
			weld.C0 = frame
		end
	end
end

local lastStep = os.clock()
local function step()
	local t = os.clock()
	local dt = math.min(t - lastStep, 0.1)
	lastStep = t
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			local held = character:FindFirstChild(RewardGear.HELD_NAME)
			if held and held:GetAttribute("Spinner") then
				spin(character, held, dt)
			end
			local look = character:FindFirstChild(RewardGear.LOOK_NAME)
			if look and look:GetAttribute("Cape") then
				flutterCape(character, look, t)
			end
		end
	end
end

function RewardPoseController.init()
	-- 걷기 동작이 적용된 다음 신호 (PreSimulation, 예전 이름 Stepped). 없으면 Heartbeat
	for _, name in { "PreSimulation", "Stepped", "Heartbeat" } do
		local ok, signal = pcall(function()
			return (RunService :: any)[name]
		end)
		if ok and signal ~= nil then
			signal:Connect(step)
			return
		end
	end
end

return RewardPoseController
