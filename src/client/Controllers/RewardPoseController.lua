-- RewardPoseController: 쪽지 선물을 입은 캐릭터를 자연스럽게 움직인다 (기획서 4.8절)
--
--   * 손 선물(왕사탕·솜사탕·풍선)을 든 캐릭터: 오른팔을 "팔꿈치를 굽혀 앞으로 든" 자세로 고정한다.
--     걷기·뛰기 동작이 오른팔을 흔들지 않아서 사탕이 주먹 위에 똑바로 서 있다.
--   * 망토: 달리는 빠르기에 맞춰 뒤로 젖히고, 아래 조각일수록 크게 물결치며 펄럭인다.
--
-- 모든 캐릭터(나와 다른 사람)를 각자의 화면에서 움직인다. 관절 값과 Weld.C0을 화면에서만 바꾸므로
-- 서버나 다른 사람에게 보내지 않는다 (각 화면이 같은 규칙으로 직접 움직인다).
-- 관절(Motor6D.Transform)은 걷기 동작이 적용된 다음(PreSimulation/Stepped)에 덮어써야 남는다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RewardGear = require(ReplicatedStorage:WaitForChild("Shared").RewardGear)

local RewardPoseController = {}

-- 오른팔 드는 자세 (어깨를 조금 앞으로, 팔꿈치를 굽혀 아래팔이 앞으로 수평)
RewardPoseController.SHOULDER_FORWARD = 20
RewardPoseController.ELBOW_BEND = 70
local SHOULDER = CFrame.Angles(math.rad(RewardPoseController.SHOULDER_FORWARD), 0, 0)
local ELBOW = CFrame.Angles(math.rad(RewardPoseController.ELBOW_BEND), 0, 0)

local function motor(character: Model, partName: string, motorName: string): Motor6D?
	local p = character:FindFirstChild(partName)
	local m = p and p:FindFirstChild(motorName)
	return if m and m:IsA("Motor6D") then m else nil
end

local function holdPose(character: Model)
	local shoulder = motor(character, "RightUpperArm", "RightShoulder")
	local elbow = motor(character, "RightLowerArm", "RightElbow")
	local wrist = motor(character, "RightHand", "RightWrist")
	if not (shoulder and elbow) then
		return -- R6 대체 모델은 자세를 바꾸지 않는다
	end
	shoulder.Transform = SHOULDER
	elbow.Transform = ELBOW
	if wrist then
		wrist.Transform = CFrame.new()
	end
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
	local root = character:FindFirstChild("HumanoidRootPart")
	local speed = 0
	if root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		speed = Vector3.new(v.X, 0, v.Z).Magnitude
	end
	local frames = RewardGear.capeFrames(hinge, segLength, RewardPoseController.capeAngles(n, speed, t))
	for i, frame in frames do
		local seg = look:FindFirstChild("CapeSeg" .. i)
		local weld = seg and seg:FindFirstChild("GearWeld")
		if weld and weld:IsA("Weld") then
			weld.C0 = frame
		end
	end
end

local function step()
	local t = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			if character:GetAttribute(RewardGear.HOLD_ATTRIBUTE) then
				holdPose(character)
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
