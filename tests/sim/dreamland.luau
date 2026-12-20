--[[
	꿈나라 놀이공원 맵 점검 (Lune)
	  lune run tests/sim/dreamland.luau build/sim.rbxlx
	맵을 코드로 만들어 보고 파트 수·좌표·놀이기구 구조를 확인한 뒤,
	클라이언트 코드(LobbyController)로 대관람차·회전목마·커피잔·코스터 기차가 늘 움직이는지 본다.
	곤돌라는 바퀴가 돌아도 똑바로 서 있어야 한다.
	DREAM_DUMP=파일.json 을 주면 파트 목록을 저장한다 (미리보기 그림용).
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

print("꿈나라 놀이공원 점검")
local DreamBuilder = H.require(SSS.Server.Modules.DreamBuilder)
local DreamLayout = H.require(SSS.Server.Modules.DreamLayout)
local land = DreamBuilder.build()
local probe = roblox.Instance.new("ModuleScript")
probe.Source = 'return game:GetService("CollectionService")'
local ServerTags = H.require(probe)
local function tagged(tag)
	local list = {}
	for _, d in ServerTags:GetTagged(tag) do
		if d:IsDescendantOf(land) then
			table.insert(list, d)
		end
	end
	return list
end

check(land.Parent == H.workspace.Maps, "맵 폴더가 Workspace/Maps에 생김")
check(DreamBuilder.build() == land, "두 번 불러도 다시 만들지 않음")
check(land:FindFirstChild("StartLine") and #land.StartLine.StartPositions:GetChildren() == 10, "출발 위치 10개")

-- 소품 배치 1번을 꺼내 놓는다 (꽃 화분·쓰레기통 등 놀이공원 소품도 만들어지는지)
local LayoutBuilder = H.require(SSS.Server.Modules.LayoutBuilder)
LayoutBuilder.build(DreamLayout)
local layout1 = LayoutBuilder.mapFolder(DreamLayout.ID).Layouts.Layout1
local propKinds = {}
for _, prop in layout1.Props:GetChildren() do
	propKinds[string.gsub(prop.Name, "%d", "")] = true
	prop:Clone().Parent = land.ActiveLayout
end
check(#land.ActiveLayout:GetChildren() == DreamLayout.PROPS_PER_LAYOUT, "소품 40개 배치")
check(propKinds.Planter and propKinds.Bin, "꽃 화분·쓰레기통 소품")

local o = DreamLayout.ORIGIN
local half = DreamLayout.HALF_SIZE
local parts, bad, outside, dump = 0, {}, {}, {}
for _, d in land:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
		local p = d.CFrame.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then
			table.insert(bad, d:GetFullName())
		end
		if
			not d:IsDescendantOf(land.Geometry.Trees)
			and not d:IsDescendantOf(land.Boundary)
			and (math.abs(p.X - o.X) > half or math.abs(p.Z - o.Z) > half)
		then
			table.insert(outside, d:GetFullName())
		end
		table.insert(dump, {
			name = d:GetFullName(),
			class = d.ClassName,
			shape = if d:IsA("Part") then d.Shape.Name else d.ClassName,
			cf = { d.CFrame:GetComponents() },
			size = { d.Size.X, d.Size.Y, d.Size.Z },
			color = { d.Color.R, d.Color.G, d.Color.B },
			transparency = d.Transparency,
		})
	end
end
print("    파트 " .. parts .. "개")
check(#bad == 0, "좌표가 모두 정상", table.concat(bad, ", "))
check(#outside == 0, "구조물이 모두 울타리 안", table.concat(outside, ", ", 1, math.min(#outside, 5)))
check(parts < 4500, "파트 수가 휴대폰에 무리 없음", parts)
check(#tagged("NightLight") >= 20, "밤에 켜지는 불빛", #tagged("NightLight"))

local rides = tagged("PlayRide")
local kinds = {}
local byName = {}
for _, r in rides do
	kinds[r:GetAttribute("RideKind")] = r
	byName[r.Name] = r
	check(r:GetAttribute("AlwaysOn") == true, r.Name .. " 늘 움직임 표시")
	check(r:FindFirstChild("Pivot") and r:FindFirstChild("Moving"), r.Name .. " 구조 (Pivot, Moving)")
	local solid = {}
	for _, d in r.Moving:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			table.insert(solid, d.Name)
		end
	end
	check(#solid == 0, r.Name .. " 움직이는 파트는 부딪히지 않음", table.concat(solid, ", "))
end
check(
	kinds.Wheel and kinds.Carousel and kinds.Spinner and kinds.Train,
	"대관람차·회전목마·커피잔·코스터 기차"
)

---------------------------------------------------------------------------
-- 클라이언트: 늘 움직인다
---------------------------------------------------------------------------
local heartbeat = Signal.new()
H.overrideService("RunService", {
	IsClient = function()
		return true
	end,
	Heartbeat = heartbeat,
})
H.overrideService("CollectionService", {
	GetTagged = function(_, tag)
		return if tag == "PlayRide" then rides else {}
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

local gondola = kinds.Wheel.Moving:FindFirstChild("Gondola1")
local cabin = gondola.Cabin
local cabinBefore = cabin.CFrame
local horsePart = kinds.Carousel.Moving:FindFirstChild("Horse1").Body
local horseBefore = horsePart.CFrame.Position
local cup = byName.TeacupRide.Moving.Cup1
local cupBefore = cup.CFrame.Position
local car = kinds.Train.Moving.Car1.Body
local carBefore = car.CFrame.Position
frames(150)
local cabinMoved = (cabin.CFrame.Position - cabinBefore.Position).Magnitude
check(cabinMoved > 1, "대관람차 곤돌라가 돈다", cabinMoved)
local tilt = cabin.CFrame.UpVector:Dot(cabinBefore.UpVector)
check(tilt > 0.999, "곤돌라는 똑바로 서 있음", tilt)
local hangerGap = (gondola.Hanger.CFrame.Position - kinds.Wheel.Pivot.CFrame.Position).Magnitude
check(math.abs(hangerGap - DreamLayout.WHEEL.radius) < 0.05, "곤돌라가 바퀴 테에 매달려 있음", hangerGap)
check((horsePart.CFrame.Position - horseBefore).Magnitude > 0.5, "회전목마 말이 돈다")
check((cup.CFrame.Position - cupBefore).Magnitude > 0.5, "커피잔이 돈다")
local carMoved = (car.CFrame.Position - carBefore).Magnitude
check(carMoved > 5, "코스터 기차가 달린다", carMoved)
local car2 = kinds.Train.Moving.Car2.Body
local gap = (car.CFrame.Position - car2.CFrame.Position).Magnitude
check(gap > 3 and gap < 6, "기차 칸이 붙어서 달린다", gap)
-- 한 바퀴 넘게 돌려도 트랙을 벗어나지 않는다
local maxOff = 0
local path = DreamLayout.coasterPath()
for _ = 1, 40 do
	frames(30)
	local anchor = kinds.Train.Moving.Car1.Anchor.CFrame.Position - o
	local best = math.huge
	for i = 1, #path do
		local a, b = path[i], path[i % #path + 1]
		local ab = b - a
		local t = math.clamp((anchor - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (a + ab * t - anchor).Magnitude)
	end
	maxOff = math.max(maxOff, best)
end
check(maxOff < 0.05, "기차가 트랙 위에 있음", maxOff)

if process.env.DREAM_DUMP then
	fs.writeFile(process.env.DREAM_DUMP, serde.encode("json", dump))
	print("    파트 목록 저장: " .. process.env.DREAM_DUMP)
end

print()
if #failures > 0 then
	print("놀이공원 점검 실패 " .. #failures .. "개")
	process.exit(1)
end
print("놀이공원 점검 통과")
