-- SlideController: 미끄럼틀 (기획서 3.5절)
--   태그 "SlideRamp" 위에 올라서면 앉은 자세로 아래까지 미끄러지고, 끝에서 일어선다.
--   대기실 놀이터, 공원 놀이터, 과자집 2층 뒷문 미끄럼틀이 모두 같은 규칙이다.
-- 앉은 동작은 기본 동작(Humanoid.Sit)이라 다른 사람 화면에도 그대로 보인다.
-- 앉은 채로 넘어지거나 걸리지 않도록, 타는 동안 내 캐릭터의 위치와 방향을 매 프레임 정해 준다.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SlidePath = require(script.Parent.Parent.SlidePath)

local SlideController = {}

local player = Players.LocalPlayer
local BLEND_TIME = 0.2 -- 선 자세에서 앉은 자리로 부드럽게 옮기는 시간
local LOST_DISTANCE = 10 -- 이만큼 어긋나면 서버가 다른 곳으로 옮긴 것으로 보고 그만둔다
local COOLDOWN = 0.4

type Ride = {
	humanoid: Humanoid,
	root: BasePart,
	ramp: BasePart,
	path: SlidePath.Path,
	distance: number,
	speed: number,
	time: number,
	from: CFrame,
	expected: Vector3, -- 지난 프레임에 둔 자리
}

local current: Ride? = nil
local readyAt = 0

function SlideController.isSliding(): boolean
	return current ~= nil
end

local function release(ride: Ride)
	current = nil
	readyAt = os.clock() + COOLDOWN
	ride.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	ride.humanoid.Sit = false
end

local function finish(ride: Ride)
	local humanoid, root = ride.humanoid, ride.root
	release(ride)
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	-- R15는 HipHeight가 다리 길이, R6는 0이라 다리 길이(2)를 직접 쓴다
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	local stand = SlidePath.standing(ride.path, legs + root.Size.Y / 2)
	root.CFrame = stand
	root.AssemblyAngularVelocity = Vector3.zero
	root.AssemblyLinearVelocity = stand.LookVector * humanoid.WalkSpeed
end

local function tryStart()
	if os.clock() < readyAt then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.Sit or root.Anchored then
		return
	end
	local ramps = CollectionService:GetTagged("SlideRamp")
	if #ramps == 0 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = ramps
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -6, 0), params)
	if not hit or not hit.Instance then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	if velocity.Y > 5 then
		return -- 점프해 오르는 중에는 앉히지 않는다
	end
	local ramp = hit.Instance :: BasePart
	local path = SlidePath.of(ramp.CFrame, ramp.Size, ramp:IsA("WedgePart"))
	local distance = SlidePath.distanceAt(path, hit.Position)
	if path.length - distance < SlidePath.MIN_LENGTH then
		return
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid.Sit = true
	current = {
		humanoid = humanoid,
		root = root,
		ramp = ramp,
		path = path,
		distance = distance,
		speed = math.clamp(velocity:Dot(path.down), SlidePath.START_SPEED, SlidePath.MAX_SPEED),
		time = 0,
		from = root.CFrame,
		expected = root.Position,
	}
end

local function rideOn(ride: Ride, dt: number)
	local humanoid, root = ride.humanoid, ride.root
	if
		root.Parent == nil
		or root.Parent ~= player.Character
		or ride.ramp.Parent == nil
		or humanoid.Health <= 0
		or humanoid.SeatPart ~= nil
		or root.Anchored
		or (root.Position - ride.expected).Magnitude > LOST_DISTANCE
	then
		release(ride) -- 라운드 시작 순간이동 등: 자리는 건드리지 않고 자세만 푼다
		return
	end
	ride.time += dt
	ride.speed = SlidePath.nextSpeed(ride.speed, dt)
	ride.distance += ride.speed * dt
	if ride.distance >= ride.path.length then
		finish(ride)
		return
	end
	if not humanoid.Sit then
		humanoid.Sit = true
	end
	local target = SlidePath.seated(ride.path, ride.distance, root.Size.Y)
	if ride.time < BLEND_TIME then
		target = ride.from:Lerp(target, ride.time / BLEND_TIME)
	end
	root.CFrame = target
	root.AssemblyAngularVelocity = Vector3.zero
	root.AssemblyLinearVelocity = ride.path.down * ride.speed
	ride.expected = target.Position
end

function SlideController.init()
	-- 물리 계산이 끝난 뒤에 자리를 정해야 화면에 정확한 자리가 그려진다
	RunService.Heartbeat:Connect(function(dt)
		if current then
			rideOn(current, math.min(dt, 0.1))
		else
			tryStart()
		end
	end)
end

return SlideController
