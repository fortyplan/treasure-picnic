-- LobbyController: 대기실 놀이터 (기획서 3.5절)
--   * 트램펄린: 태그 "Trampoline"이 붙은 매트를 밟으면 위로 튕겨 준다
--   * 미끄럼틀: 태그 "SlideRamp" 위에 서 있으면 아래쪽으로 쭉 밀어 준다
--   * 시소·흔들말·그네·뺑뺑이: 태그 "PlayRide" 모델에 누가 앉아 있으면 움직인다
--   * 놀이공원 맵의 대관람차·회전목마·커피잔·롤러코스터 기차: 속성 AlwaysOn이면 늘 움직인다 (탈 수는 없음)
-- 캐릭터 물리는 각자의 클라이언트가 계산하므로 놀이기구도 클라이언트에서 움직인다.
-- (서버의 Seat는 가만히 있고, 앉은 캐릭터는 Seat에 붙어 있으니 각 화면에서 같이 움직인다)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LobbyController = {}

local player = Players.LocalPlayer
local BOUNCE_COOLDOWN = 0.4
local lastBounce = 0

local SLIDE_SPEED = 42
local RIDE_DRAW_DISTANCE = 160 -- 이보다 멀리 있는 놀이기구는 움직이지 않는다 (휴대폰 배려)

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- 트램펄린

local function onTouched(pad: BasePart, hit: BasePart)
	local character = player.Character
	if not character or not hit:IsDescendantOf(character) then
		return
	end
	local now = os.clock()
	if now - lastBounce < BOUNCE_COOLDOWN then
		return
	end
	local root = rootPart()
	if not root then
		return
	end
	lastBounce = now
	local power = pad:GetAttribute("BouncePower") or 90
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, power, velocity.Z)
end

local function setupPad(pad: Instance)
	if pad:IsA("BasePart") then
		pad.Touched:Connect(function(hit)
			onTouched(pad, hit)
		end)
	end
end

---------------------------------------------------------------------------
-- 미끄럼틀

-- 서버가 순간이동하며 자리에서 내려 줬는데 앉은 자세가 남아 있으면 일으켜 세운다
-- (막 앉는 순간을 잘못 잡지 않게 0.3초 넘게 그 상태일 때만)
local strandedSince: number? = nil
local function standUpIfUnseated()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not humanoid.Sit or humanoid.SeatPart ~= nil then
		strandedSince = nil
		return
	end
	local now = os.clock()
	strandedSince = strandedSince or now
	if now - (strandedSince :: number) > 0.3 then
		strandedSince = nil
		humanoid.Sit = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function slideStep()
	local root = rootPart()
	if not root then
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
	local ramp = hit.Instance :: BasePart
	local down = ramp.CFrame.LookVector -- 미끄럼틀은 LookVector가 아래쪽을 본다
	local v = root.AssemblyLinearVelocity
	if v.Y > 5 then
		return -- 점프 중에는 건드리지 않는다
	end
	root.AssemblyLinearVelocity = down * SLIDE_SPEED
end

---------------------------------------------------------------------------
-- 움직이는 놀이기구

type Ride = {
	model: Model,
	kind: string,
	pivot: CFrame,
	parts: { { part: BasePart, offset: CFrame } },
	seats: { Seat },
	amount: number, -- 0(멈춤) ~ 1(신나게)
	phase: number,
	spin: number,
	alwaysOn: boolean,
	speed: number,
	drawDistance: number,
	-- 대관람차 곤돌라: 매달린 점만 바퀴를 따라 돌고, 곤돌라는 똑바로 선 채로 옮겨진다
	hanging: { { part: BasePart, start: CFrame, hang: Vector3, hangWorld: Vector3 } },
	-- 회전목마 말: 위아래로 오르내린다 (offset은 pivot 기준)
	bobbing: { { part: BasePart, offset: CFrame, phase: number } },
	-- 롤러코스터 기차: 트랙 점을 따라 달린다
	track: { Vector3 }?,
	trackLength: number,
	cars: { { parts: { { part: BasePart, offset: CFrame } }, gap: number } },
	distance: number,
}

-- "x,y,z;x,y,z;..." → 점 목록
local function parsePath(text: string): { Vector3 }
	local list = {}
	for x, y, z in string.gmatch(text, "([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)") do
		table.insert(list, Vector3.new(tonumber(x) :: number, tonumber(y) :: number, tonumber(z) :: number))
	end
	return list
end

-- 닫힌 트랙에서 distance만큼 간 곳의 위치와 방향
local function alongTrack(track: { Vector3 }, distance: number): CFrame
	local n = #track
	local d = distance
	for i = 1, n do
		local a, b = track[i], track[i % n + 1]
		local len = (b - a).Magnitude
		if d <= len and len > 0 then
			local p = a:Lerp(b, d / len)
			return CFrame.lookAt(p, p + (b - a))
		end
		d -= len
	end
	return CFrame.lookAt(track[1], track[2])
end

local rides: { [Model]: Ride } = {}

local function addRide(model: Instance)
	if not model:IsA("Model") or rides[model] then
		return
	end
	local pivotPart = model:FindFirstChild("Pivot")
	local moving = model:FindFirstChild("Moving")
	if not pivotPart or not pivotPart:IsA("BasePart") or not moving then
		return
	end
	local pivot = pivotPart.CFrame
	local ride: Ride = {
		model = model,
		kind = model:GetAttribute("RideKind") or "Seesaw",
		pivot = pivot,
		parts = {},
		seats = {},
		amount = 0,
		phase = math.random() * math.pi * 2,
		spin = 0,
		alwaysOn = model:GetAttribute("AlwaysOn") == true,
		speed = model:GetAttribute("Speed") or 1,
		drawDistance = model:GetAttribute("DrawDistance") or RIDE_DRAW_DISTANCE,
		hanging = {},
		bobbing = {},
		track = nil,
		trackLength = 0,
		cars = {},
		distance = 0,
	}
	if ride.kind == "Train" then
		local track = parsePath(model:GetAttribute("Path") or "")
		if #track < 3 then
			return
		end
		local length = 0
		for i = 1, #track do
			length += (track[i % #track + 1] - track[i]).Magnitude
		end
		ride.track, ride.trackLength = track, length
		for _, car in moving:GetChildren() do
			if car:IsA("Model") then
				local base = car:GetPivot()
				local entry = { parts = {}, gap = car:GetAttribute("Gap") or 0 }
				for _, d in car:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(entry.parts, { part = d, offset = base:ToObjectSpace(d.CFrame) })
					end
				end
				table.insert(ride.cars, entry)
			end
		end
		rides[model] = ride
		return
	end
	for _, d in moving:GetDescendants() do
		if d:IsA("BasePart") then
			local holder = d.Parent
			local hanger = holder and holder:IsA("Model") and holder:FindFirstChild("Hanger")
			if hanger and hanger:IsA("BasePart") then
				table.insert(ride.hanging, {
					part = d,
					start = d.CFrame,
					hang = pivot:PointToObjectSpace(hanger.CFrame.Position),
					hangWorld = hanger.CFrame.Position,
				})
				continue
			end
			local bob = d:GetAttribute("Bob") or (holder and holder:GetAttribute("Bob"))
			if type(bob) == "number" then
				table.insert(ride.bobbing, { part = d, offset = pivot:ToObjectSpace(d.CFrame), phase = bob })
				continue
			end
			table.insert(ride.parts, { part = d, offset = pivot:ToObjectSpace(d.CFrame) })
			if d:IsA("Seat") then
				table.insert(ride.seats, d)
			end
		end
	end
	rides[model] = ride
end

local function occupied(ride: Ride): boolean
	for _, s in ride.seats do
		if s.Occupant ~= nil then
			return true
		end
	end
	return false
end

-- 놀이기구 종류별 움직임: 회전 중심 기준으로 얼마나 돌릴지
local function poseFor(ride: Ride): CFrame
	local a = ride.amount
	if ride.kind == "Seesaw" then
		return CFrame.Angles(0, 0, math.rad(16) * a * math.sin(ride.phase * 1.8))
	elseif ride.kind == "Horse" then
		return CFrame.Angles(math.rad(12) * a * math.sin(ride.phase * 4.5), 0, 0)
	elseif ride.kind == "Swing" then
		return CFrame.Angles(math.rad(35) * a * math.sin(ride.phase * 2.2), 0, 0)
	elseif ride.kind == "Spinner" or ride.kind == "Carousel" then
		return CFrame.Angles(0, ride.spin, 0)
	elseif ride.kind == "Wheel" then
		return CFrame.Angles(0, 0, ride.spin)
	end
	return CFrame.identity
end

-- 롤러코스터 기차: 높은 곳에서는 느리게, 내려가면 빠르게 (정거장 앞에서 잠깐 쉰다)
local function trainStep(ride: Ride, dt: number)
	local track = ride.track :: { Vector3 }
	local head = alongTrack(track, ride.distance)
	local top = ride.model:GetAttribute("TopY") or head.Position.Y
	local speed = 8 + math.max(0, top - head.Position.Y) * 0.8
	if ride.distance < 6 then
		speed = 4 -- 정거장
	end
	ride.distance = (ride.distance + speed * dt * ride.speed) % ride.trackLength
	for _, car in ride.cars do
		local d = (ride.distance - car.gap) % ride.trackLength
		local cf = alongTrack(track, d)
		for _, item in car.parts do
			item.part.CFrame = cf * item.offset
		end
	end
end

local function rideStep(dt: number)
	local root = rootPart()
	local here = root and root.Position
	for model, ride in rides do
		if not model.Parent then
			rides[model] = nil
			continue
		end
		if here and (ride.pivot.Position - here).Magnitude > ride.drawDistance then
			continue
		end
		if ride.track then
			trainStep(ride, dt)
			continue
		end
		local target = if ride.alwaysOn or occupied(ride) then 1 else 0
		local before = ride.amount
		-- 천천히 시작하고 천천히 멈춘다
		ride.amount += math.clamp(target - ride.amount, -dt * 0.8, dt * 0.8)
		if ride.amount <= 0 and before <= 0 then
			continue
		end
		ride.phase += dt
		ride.spin = (ride.spin + dt * 1.4 * ride.amount * ride.speed) % (math.pi * 2)
		local pose = ride.pivot * poseFor(ride)
		for _, item in ride.parts do
			item.part.CFrame = pose * item.offset
		end
		for _, item in ride.hanging do
			local moved = pose:PointToWorldSpace(item.hang)
			item.part.CFrame = item.start + (moved - item.hangWorld)
		end
		for _, item in ride.bobbing do
			local lift = 0.9 * ride.amount * math.sin(ride.phase * 2.4 + item.phase)
			item.part.CFrame = (pose * item.offset) + Vector3.new(0, lift, 0)
		end
	end
end

---------------------------------------------------------------------------

function LobbyController.init()
	for _, pad in CollectionService:GetTagged("Trampoline") do
		setupPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("Trampoline"):Connect(setupPad)

	for _, model in CollectionService:GetTagged("PlayRide") do
		addRide(model)
	end
	CollectionService:GetInstanceAddedSignal("PlayRide"):Connect(addRide)

	-- 물리 계산 직전에 움직여야 앉은 캐릭터가 한 박자 늦지 않는다
	local stepped = (RunService :: any).PreSimulation or RunService.Heartbeat
	stepped:Connect(function(dt)
		rideStep(dt)
		slideStep()
		standUpIfUnseated()
	end)
end

return LobbyController
