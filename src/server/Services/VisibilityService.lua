-- VisibilityService: 반경 기반 보물 노출 (기획서 4.5절)
--   * 0.25초마다 각 참가자(사람)와 보물의 거리를 계산
--   * 60스터드 안에 들어온 보물만 그 사람에게 TreasureVisible로 알리고, 벗어나면 TreasureHidden
--   * 대기실에 있는 사람(비참가자)과 Playing이 아닐 때는 아무것도 보내지 않는다

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local TreasureConfig = require(Shared.TreasureConfig)
local Remotes = require(Shared.Remotes)

local Modules = script.Parent.Parent.Modules
local RoundState = require(Modules.RoundState)

local Services = script.Parent
local PlayerService = require(Services.PlayerService)
local ScoreService = require(Services.ScoreService)
local TreasureService = require(Services.TreasureService)

local VisibilityService = {}

local known: { [Player]: { [string]: boolean } } = {}

local function hideAll(player: Player)
	local set = known[player]
	if not set then
		return
	end
	local ids = {}
	for id in set do
		table.insert(ids, id)
	end
	known[player] = {}
	if #ids > 0 and player.Parent == Players then
		Remotes.get("TreasureHidden"):FireClient(player, ids)
	end
end

function VisibilityService.clearAll()
	for player in known do
		hideAll(player)
	end
end

local function update()
	local active = RoundState.get() == "Playing"
	local available = if active then TreasureService.getAvailable() else {}
	local radius = GameConfig.VISIBILITY_RADIUS
	for _, player in Players:GetPlayers() do
		local set = known[player]
		if not set then
			set = {}
			known[player] = set
		end
		local root = active and ScoreService.isParticipant(player) and PlayerService.getRoot(player)
		if not root then
			if next(set) then
				hideAll(player)
			end
			continue
		end
		local position = root.Position
		local visibleNow = {}
		local added = {}
		for _, t in available do
			if (t.position - position).Magnitude <= radius then
				visibleNow[t.id] = true
				if not set[t.id] then
					-- 꽝 쪽지는 일반 쪽지로 보낸다. 주울 때까지 클라이언트도 모른다 (4.6절)
					table.insert(added, {
						id = t.id,
						type = TreasureConfig.publicType(t.type),
						position = t.position,
						pose = t.pose,
						yaw = t.yaw,
					})
				end
			end
		end
		local removed = {}
		for id in set do
			if not visibleNow[id] then
				table.insert(removed, id)
			end
		end
		known[player] = visibleNow
		if #removed > 0 then
			Remotes.get("TreasureHidden"):FireClient(player, removed)
		end
		if #added > 0 then
			Remotes.get("TreasureVisible"):FireClient(player, added)
		end
	end
end

function VisibilityService.init()
	-- 획득된 보물은 모두의 목록에서 지운다 (클라이언트는 TreasureCollected로 지움)
	TreasureService.onClaimed(function(treasure)
		for _, set in known do
			set[treasure.id] = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
	RoundState.onChanged(function(state)
		if state ~= "Playing" then
			VisibilityService.clearAll()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(GameConfig.VISIBILITY_UPDATE_INTERVAL)
			local ok, err = pcall(update)
			if not ok then
				warn("[VisibilityService] " .. tostring(err))
			end
		end
	end)
end

return VisibilityService
