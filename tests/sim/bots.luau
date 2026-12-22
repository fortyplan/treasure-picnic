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

if failures > 0 then
	print(("실패 %d개"):format(failures))
	process.exit(1)
end
print("봇 점검 통과")
process.exit(0)
