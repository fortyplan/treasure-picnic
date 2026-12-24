--[[
	미끄럼틀 점검 (Lune)
	  lune run tests/sim/slide.luau build/sim.rbxlx
	대기실·공원·과자 나라를 코드로 만들고, 미끄럼틀마다 클라이언트 코드(SlideController)로 직접 타 본다.
	앉은 자세로 면에 붙어 내려오는지, 벽·난간에 걸리지 않는지, 끝에서 일어서는지, 도중에 순간이동하면 그만두는지 본다.
	앉은 동작 자체(애니메이션)와 실제 물리는 게임에서 확인해야 한다.
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local CFrame, Vector3, Enum = roblox.CFrame, roblox.Vector3, roblox.Enum

local H = require("./harness")
H.verbose = process.env.SIM_VERBOSE == "1"
H.boot(process.args[1] or "build/sim.rbxlx")

local failures = {}
local function check(cond, name, detail)
	if cond then
		print("  ✓ " .. name)
	else
		print("  ✗ " .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
		table.insert(failures, name)
	end
end

print("미끄럼틀 점검")
local place = H.place
local Modules = place:GetService("ServerScriptService").Server.Modules
H.require(Modules.MapBuilder).buildLobby()
H.require(Modules.MapRegistry).buildAll()

local probe = roblox.Instance.new("ModuleScript")
probe.Source = 'return game:GetService("CollectionService")'
local ramps = H.require(probe):GetTagged("SlideRamp")
check(#ramps == 1 + 1 + 6, "대기실 1개, 공원 1개, 과자집 6개", #ramps)

local solids = {}
for _, d in H.workspace:GetDescendants() do
	if d:IsA("BasePart") and d.CanCollide then
		table.insert(solids, d)
	end
end

-- 미끄럼틀 윗면의 높이로 아래쪽 광선을 흉내 낸다
local Client = place:GetService("StarterPlayer").StarterPlayerScripts.Client
local SlidePath = H.require(Client.SlidePath)
local rampHere
H.raycast = function(origin)
	local path = SlidePath.of(rampHere.CFrame, rampHere.Size, rampHere:IsA("WedgePart"))
	local rel = origin - path.top
	local height = rel:Dot(path.normal) / path.normal.Y
	local position = origin - Vector3.new(0, height, 0)
	local along = (position - path.top):Dot(path.down)
	local side = math.abs((position - path.top):Dot(rampHere.CFrame.RightVector))
	if height < 0 or height > 6 or along < 0 or along > path.length or side > rampHere.Size.X / 2 then
		return nil
	end
	return { Instance = rampHere, Position = position }
end

local heartbeat = H.Signal.new()
H.overrideService("RunService", { Heartbeat = heartbeat })
local localPlayer = { Name = "Tester" }
H.Players.LocalPlayer = localPlayer
local SlideController = H.require(Client.Controllers.SlideController)
SlideController.init()

-- 가짜 캐릭터
local character, humanoid, root
local function newCharacter(cframe)
	character = {}
	humanoid = {
		Sit = false,
		Health = 100,
		HipHeight = 2,
		WalkSpeed = 16,
		RigType = Enum.HumanoidRigType.R15,
		jumping = true,
		SetStateEnabled = function(self, _, on)
			self.jumping = on
		end,
		ChangeState = function(self, state)
			self.state = state
		end,
	}
	root = setmetatable({
		Parent = character,
		Size = Vector3.new(2, 2, 1),
		CFrame = cframe,
		Anchored = false,
		AssemblyLinearVelocity = Vector3.zero,
	}, {
		__index = function(self, key)
			return if key == "Position" then rawget(self, "CFrame").Position else nil
		end,
	})
	function character:FindFirstChildOfClass()
		return humanoid
	end
	function character:FindFirstChild()
		return root
	end
	localPlayer.Character = character
end

local DT = 1 / 60
local function untilReady() -- 한 번 타고 나면 잠깐 쉰다 (COOLDOWN)
	local from = os.clock()
	while os.clock() - from < 0.45 do
	end
end

local function hitAt(point, pad)
	for _, part in solids do
		if part ~= rampHere then
			local q = part.CFrame:PointToObjectSpace(point)
			local s = part.Size / 2
			if math.abs(q.X) < s.X + pad and math.abs(q.Y) < s.Y + pad and math.abs(q.Z) < s.Z + pad then
				return part
			end
		end
	end
	return nil
end

for i, ramp in ramps do
	rampHere = ramp
	local name = ("%d번 미끄럼틀 (%s)"):format(i, ramp.Parent.Name)
	local path = SlidePath.of(ramp.CFrame, ramp.Size, ramp:IsA("WedgePart"))
	check(path.down.Y < -0.2 and path.normal.Y > 0.5, name .. " 아래로 기울어 있음")

	untilReady()
	newCharacter(CFrame.new(path.top + path.down * 0.5 + Vector3.new(0, 3, 0)))
	heartbeat:Fire(DT)
	check(humanoid.Sit and SlideController.isSliding() and not humanoid.jumping, name .. " 올라서면 앉는다")

	local time, lowest, highest, blocked, lastY, wentUp = 0, math.huge, -math.huge, nil, math.huge, false
	while SlideController.isSliding() and time < 5 do
		heartbeat:Fire(DT)
		time += DT
		if SlideController.isSliding() then
			if not humanoid.Sit then
				blocked = "앉은 자세가 풀림"
			end
			wentUp = wentUp or root.Position.Y > lastY + 1e-3
			lastY = root.Position.Y
			if time > 0.25 then
				local height = (root.Position - path.top):Dot(path.normal)
				lowest, highest = math.min(lowest, height), math.max(highest, height)
			end
			local up = root.CFrame.UpVector
			for _, y in { 0, 1.5, 2 } do
				local part = hitAt(root.Position + up * y, 0.7)
				blocked = blocked or (part and part.Name)
			end
		end
	end
	check(blocked == nil, name .. " 내려오는 동안 걸리는 것이 없음", blocked)
	check(not wentUp and lowest > 1.4 and highest < 1.6, name .. " 면에 붙어 내려옴", lowest .. "~" .. highest)
	check(time > 0.6 and time < 2, name .. " 타는 시간", time)
	check(not humanoid.Sit and humanoid.jumping, name .. " 끝에서 일어섬")
	check(root.CFrame.UpVector.Y > 0.999, name .. " 똑바로 섬")
	local exit = hitAt(root.Position, 0.7) or hitAt(root.Position + Vector3.new(0, 1.5, 0), 0.7)
	check(exit == nil, name .. " 내리는 자리가 비어 있음", exit and exit.Name)
end

-- 아래 끝에서 걸어 들어오면 앉지 않는다
do
	untilReady()
	local path = SlidePath.of(rampHere.CFrame, rampHere.Size, false)
	newCharacter(CFrame.new(path.top + path.down * (path.length - 2) + Vector3.new(0, 3, 0)))
	heartbeat:Fire(DT)
	check(not humanoid.Sit, "아래 끝에서는 앉지 않음")

	-- 타는 도중 라운드가 시작되어 다른 곳으로 옮겨지면 그 자리를 지킨다
	newCharacter(CFrame.new(path.top + path.down + Vector3.new(0, 3, 0)))
	for _ = 1, 20 do
		heartbeat:Fire(DT)
	end
	check(SlideController.isSliding(), "타는 중")
	local away = CFrame.new(500, 20, 500)
	root.CFrame = away
	heartbeat:Fire(DT)
	check(
		not SlideController.isSliding() and not humanoid.Sit and humanoid.jumping and root.CFrame == away,
		"순간이동하면 자세를 풀고 새 자리에 남음"
	)
end

print()
if #failures > 0 then
	print("미끄럼틀 점검 실패 " .. #failures .. "개")
	process.exit(1)
end
print("미끄럼틀 점검 모두 통과")
