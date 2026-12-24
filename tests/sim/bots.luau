--[[
	봇이 닿지 못하는 목표를 포기하는지 확인 (Lune)
	  lune run tests/sim/bots.luau build/sim.rbxlx
	놀이대 위에 선 봇처럼 가로로는 가깝지만 높이가 안 맞거나 막혀서 못 움직이는 상황을 만든다.
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local H = require("./harness")
H.boot(process.args[1] or "build/sim.rbxlx")
local RS = H.place:GetService("ReplicatedStorage")
local Server = H.place:GetService("ServerScriptService").Server
local Modules, Services = Server.Modules, Server.Services

local failures = 0
local function check(cond, name, detail)
	print((if cond then "  ✓ " else "  ✗ ") .. name .. (if detail then "  (" .. tostring(detail) .. ")" else ""))
	if not cond then
		failures += 1
	end
end

local GameConfig = H.require(RS.Shared.GameConfig)
local BOT = GameConfig.BOT
for _, skill in BOT.SKILLS do
	skill.SIGHT_RADIUS = 30
	skill.REACTION_DELAY_MIN, skill.REACTION_DELAY_MAX = 0, 0
	skill.SEARCH_CHANCE = 0
end
BOT.THINK_INTERVAL = 0.05
BOT.STUCK_SECONDS = 0.3
BOT.GIVE_UP_SECONDS = 1

-- 봇이 어디로 가려 하는지만 기록하고 실제로는 움직이지 않는다 (막혀서 제자리인 봇)
local goals = {}
H.overrideService("PathfindingService", {
	CreatePath = function()
		return {
			Status = roblox.Enum.PathStatus.NoPath,
			ComputeAsync = function(_, _, to)
				table.insert(goals, to)
			end,
		}
	end,
})
H.moveStep = nil

H.require(RS.Shared.Remotes).init()
H.require(Modules.TerrainBuilder).build = function() -- 지형은 필요 없다
	return false
end
H.require(Modules.MapRegistry).buildAll()
H.require(Modules.LayoutBuilder).buildAll()
local MapService = H.require(Services.MapService)
local TreasureService = H.require(Services.TreasureService)
local BotService = H.require(Services.BotService)
local RoundState = H.require(Modules.RoundState)
MapService.setMap("PicnicPark")
MapService.pickNextLayout()

local refused = 0
local tryClaim = TreasureService.tryClaim
TreasureService.tryClaim = function(...)
	local ok, reason = tryClaim(...)
	if not ok then
		refused += 1
	end
	return ok, reason
end

-- 봇 1명을 쪽지 옆 height 높이에 세운다. 다른 쪽지는 모두 치운다
local function runBot(height: number, seconds: number)
	RoundState.set("Preparing")
	TreasureService.prepareRound()
	local note = TreasureService.getExposed()[1]
	for _, t in TreasureService.getAvailable() do
		if t ~= note then
			t.status = "Removed"
		end
	end
	BotService.spawnBots(1, 0)
	local bot = H.workspace.Bots:GetChildren()[1]
	bot.PrimaryPart.CFrame = CFrame.new(note.position + Vector3.new(1, height, 0))
	table.clear(goals)
	refused = 0
	RoundState.set("Playing")
	task.wait(seconds)
	local toNote, others = 0, 0
	for _, goal in goals do
		if (goal - note.approach).Magnitude < 0.1 then
			toNote += 1
		else
			others += 1
		end
	end
	local claimed = note.status ~= "Available"
	BotService.removeAll()
	return claimed, toNote, others
end

print("▶ 봇이 닿지 못하는 쪽지")
local claimed, toNote, others = runBot(3, 0.5)
check(claimed and refused == 0, "땅에 선 봇은 옆 쪽지를 줍는다")
claimed, toNote, others = runBot(7, 3)
check(not claimed and refused == 0, "너무 높은 곳에서는 줍기를 되풀이하지 않는다", refused)
check(toNote >= 1 and others >= 1, "막혀 있으면 포기하고 다른 곳으로 간다", toNote .. "/" .. others)

-- 아래층 봇은 바로 위층 가구를 뒤지러 멈추지 않는다 (과자집 2층)
print("▶ 봇과 다른 층")
for _, skill in BOT.SKILLS do
	skill.SEARCH_CHANCE = 1
end
local SearchService = H.require(Services.SearchService)
local begin = SearchService.begin
local function searchesFrom(height: number): (number, number)
	RoundState.set("Preparing")
	TreasureService.prepareRound()
	for _, t in TreasureService.getAvailable() do
		t.status = "Removed"
	end
	local id, spot = next(TreasureService.getSearchSpots())
	BotService.spawnBots(1, 0)
	H.workspace.Bots:GetChildren()[1].PrimaryPart.CFrame = CFrame.new(spot.approach + Vector3.new(0, height, 0))
	local started, refusedSearch = 0, 0
	SearchService.begin = function(participant, spotId, ...)
		local ok, reason = begin(participant, spotId, ...)
		if ok and spotId == id then
			started += 1
		elseif reason == "too_far" then
			refusedSearch += 1
		end
		return ok, reason
	end
	RoundState.set("Playing")
	task.wait(0.6)
	SearchService.begin = begin
	BotService.removeAll()
	return started, refusedSearch
end
local started, refusedSearch = searchesFrom(3)
check(started == 1, "같은 층 가구는 뒤진다", started)
started, refusedSearch = searchesFrom(3 - 15)
check(started == 0 and refusedSearch == 0, "다른 층 가구는 헛되이 뒤지지 않는다", refusedSearch)

-- 과자집 가구는 벽 바깥에서 뒤질 수 없다
print("▶ 벽 너머 가구")
do
	MapService.setMap("SweetsLand")
	MapService.pickNextLayout()
	RoundState.set("Preparing")
	TreasureService.prepareRound()
	local def = MapService.getMapDef()
	local indoors, inside, through = 0, 0, 0
	for _, spot in TreasureService.getSearchSpots() do
		if spot.indoor then
			indoors += 1
			inside += if SearchService.inReach(spot.approach + Vector3.new(0, 3, 0), spot) then 1 else 0
			for a = 0, 350, 10 do
				for r = 1, 8 do
					local p = spot.position + Vector3.new(math.cos(math.rad(a)) * r, 1, math.sin(math.rad(a)) * r)
					if not def.isIndoors(p.X - def.ORIGIN.X, p.Z - def.ORIGIN.Z) then
						through += if SearchService.inReach(p, spot) then 1 else 0
					end
				end
			end
		end
	end
	check(
		indoors == 48 and inside == indoors,
		"집 안에 서면 가구 48개를 모두 뒤질 수 있다",
		inside .. "/" .. indoors
	)
	check(through == 0, "벽 바깥에서는 하나도 못 뒤진다", through)
end

if failures > 0 then
	print(("실패 %d개"):format(failures))
	process.exit(1)
end
print("봇 점검 통과")
process.exit(0)
