--[[
	대기실 놀이터 점검 (Lune)
	  lune run tests/sim/lobby.luau build/sim.rbxlx
	대기실을 코드로 만들어 보고, 놀이기구(시소·흔들말·그네·뺑뺑이)가 앉으면 움직이고
	내리면 제자리로 돌아오는지 클라이언트 코드(LobbyController)로 확인한다.
	LOBBY_DUMP=파일.json 을 주면 파트 목록을 저장한다 (미리보기 그림용).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local H = require("./harness")
H.verbose = process.env.SIM_VERBOSE == "1"
H.boot(process.args[1] or "build/sim.rbxlx")

local place = H.place
local RS = place:GetService("ReplicatedStorage")
local SSS = place:GetService("ServerScriptService")
local Signal = H.Signal

local failures = {}
local function check(cond, name, detail)
	if cond then
		print("  ✓ " .. name)
	else
		print("  ✗ " .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
		table.insert(failures, name)
	end
end

print("대기실 놀이터 점검")
local MapBuilder = H.require(SSS.Server.Modules.MapBuilder)
local lobby = MapBuilder.buildLobby()
-- 서버 코드가 쓰는 (가짜) CollectionService를 그대로 꺼내 온다
local probe = roblox.Instance.new("ModuleScript")
probe.Source = 'return game:GetService("CollectionService")'
local ServerTags = H.require(probe)
local function tagged(tag)
	local list = {}
	for _, d in ServerTags:GetTagged(tag) do
		if d:IsDescendantOf(lobby) then
			table.insert(list, d)
		end
	end
	return list
end

check(lobby.Parent == H.workspace, "대기실이 Workspace에 생김")
check(lobby:FindFirstChild("LobbySpawn") ~= nil, "대기실 스폰 있음")
do
	-- 시작 자리 10개: 서로 4스터드 넘게 떨어지고, 모두 시작 발판 위
	local spots = lobby.LobbySpots:GetChildren()
	local pad = lobby.LobbySpawn
	local minGap, onPad = math.huge, true
	for i, a in spots do
		local lp = pad.CFrame:PointToObjectSpace(a.CFrame.Position)
		if math.abs(lp.X) > pad.Size.X / 2 - 1 or math.abs(lp.Z) > pad.Size.Z / 2 - 1 then
			onPad = false
		end
		for j = i + 1, #spots do
			minGap = math.min(minGap, (a.CFrame.Position - spots[j].CFrame.Position).Magnitude)
		end
	end
	check(#spots == 10, "대기실 시작 자리 10개", #spots)
	check(minGap >= 4, "시작 자리끼리 안 겹침", minGap)
	check(onPad, "시작 자리가 모두 발판 위")
end
check(MapBuilder.buildLobby() == lobby, "두 번 불러도 다시 만들지 않음")

local center = MapBuilder.LOBBY_CENTER
local half = MapBuilder.LOBBY_HALF_SIZE
local parts, outside, bad = 0, {}, {}
local dump = {}
for _, d in lobby:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
		local p = d.CFrame.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then
			table.insert(bad, d:GetFullName())
		end
		local lx, lz = p.X - center.X, p.Z - center.Z
		if d.Parent.Name ~= "Boundary" and (math.abs(lx) > half or math.abs(lz) > half) then
			table.insert(outside, d:GetFullName())
		end
		local r = { d.CFrame:GetComponents() }
		table.insert(dump, {
			name = d:GetFullName(),
			class = d.ClassName,
			shape = if d:IsA("Part") then d.Shape.Name else d.ClassName,
			cf = r,
			size = { d.Size.X, d.Size.Y, d.Size.Z },
			color = { d.Color.R, d.Color.G, d.Color.B },
			transparency = d.Transparency,
		})
	end
end
print("    파트 " .. parts .. "개")
check(#bad == 0, "좌표가 모두 정상", table.concat(bad, ", "))
check(#outside == 0, "모든 놀이기구가 울타리 안", table.concat(outside, ", "))
check(parts < 900, "파트 수가 휴대폰에 무리 없음", parts)

local rides = tagged("PlayRide")
local kinds = {}
for _, r in rides do
	local k = r:GetAttribute("RideKind")
	kinds[k] = (kinds[k] or 0) + 1
end
check(
	kinds.Seesaw == 2 and kinds.Horse == 3 and kinds.Swing == 2 and kinds.Spinner == 1,
	"시소2·흔들말3·그네2·뺑뺑이1"
)
check(#tagged("Trampoline") == 3, "트램펄린 3개")
check(#tagged("SlideRamp") == 1, "미끄럼틀 1개")
local seats = 0
for _, r in rides do
	check(r:FindFirstChild("Pivot") and r:FindFirstChild("Moving"), r.Name .. " 구조 (Pivot, Moving)")
	for _, d in r.Moving:GetDescendants() do
		if d:IsA("Seat") then
			seats += 1
		end
	end
end
check(seats == 4 + 3 + 2 + 4, "놀이기구 자리 13개", seats)

-- 뺑뺑이: 손잡이(Bar)가 앉은 사람 몸을 지나가지 않아야 한다 (자리 중심에서 수평으로 1.5스터드 이상)
do
	local spinner = lobby:FindFirstChild("Spinner")
	local closest = math.huge
	for _, seatPart in spinner.Moving:GetChildren() do
		if seatPart:IsA("Seat") then
			local p = seatPart.CFrame.Position
			for _, bar in spinner.Moving:GetChildren() do
				if string.match(bar.Name, "^Bar%d") then
					-- 원기둥은 X축이 길이 방향
					local half = bar.Size.X / 2
					local a = bar.CFrame * roblox.CFrame.new(-half, 0, 0)
					local b = bar.CFrame * roblox.CFrame.new(half, 0, 0)
					local ax, az = a.Position.X, a.Position.Z
					local dx, dz = b.Position.X - ax, b.Position.Z - az
					local t = math.clamp(((p.X - ax) * dx + (p.Z - az) * dz) / (dx * dx + dz * dz), 0, 1)
					local cx, cz = ax + dx * t - p.X, az + dz * t - p.Z
					closest = math.min(closest, math.sqrt(cx * cx + cz * cz))
				end
			end
		end
	end
	check(closest >= 1.5, "뺑뺑이 손잡이가 앉은 사람과 겹치지 않음", closest)
end

if process.env.LOBBY_DUMP then
	fs.writeFile(process.env.LOBBY_DUMP, serde.encode("json", dump))
	print("    파트 목록 저장: " .. process.env.LOBBY_DUMP)
end

---------------------------------------------------------------------------
-- 클라이언트: 앉으면 움직이고 내리면 멈춘다
---------------------------------------------------------------------------
local heartbeat = Signal.new()
H.overrideService("RunService", {
	IsClient = function()
		return true
	end,
	Heartbeat = heartbeat,
})
local liveTags = {}
for _, tag in { "PlayRide", "Trampoline", "SlideRamp" } do
	liveTags[tag] = tagged(tag)
end
H.overrideService("CollectionService", {
	GetTagged = function(_, tag)
		return liveTags[tag] or {}
	end,
	GetInstanceAddedSignal = function()
		return Signal.new()
	end,
})
H.Players.LocalPlayer = { Name = "Tester", Character = nil }

local LobbyController =
	H.require(RS.Parent:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.LobbyController)
LobbyController.init()

local function frames(n)
	for _ = 1, n do
		heartbeat:Fire(1 / 30)
	end
	task.wait(0.01)
end

local rider = roblox.Instance.new("Humanoid")
rider.Parent = H.workspace -- 같은 place 안에 있어야 Ref 속성이 유지된다
for _, r in rides do
	local seat
	for _, d in r.Moving:GetDescendants() do
		if d:IsA("Seat") then
			seat = d
			break
		end
	end
	local before = seat.CFrame
	local ok = pcall(function()
		seat.Occupant = rider
	end)
	if not ok then
		print("    (Lune에서 Seat.Occupant를 바꿀 수 없어 움직임 점검은 건너뜀)")
		break
	end
	-- 흔들리는 놀이기구는 시작 위상이 무작위라 한 순간만 재면 우연히 제자리 근처일 수 있다.
	-- 45프레임 동안 가장 많이 움직인 거리를 본다.
	local moved = 0
	for _ = 1, 45 do
		frames(1)
		moved = math.max(moved, (seat.CFrame.Position - before.Position).Magnitude)
	end
	check(
		moved > 0.05 or r:GetAttribute("RideKind") == "Spinner" and moved > 0.01,
		r.Name .. " 앉으면 움직임",
		moved
	)
	seat.Occupant = nil
	frames(120)
	if r:GetAttribute("RideKind") ~= "Spinner" then
		local back = (seat.CFrame.Position - before.Position).Magnitude
		check(back < 0.01, r.Name .. " 내리면 제자리", back)
	end
end

print()
if #failures > 0 then
	print("대기실 점검 실패 " .. #failures .. "개")
	process.exit(1)
end
print("대기실 점검 통과")
