-- RewardService: 쪽지 선물 (기획서 4.8절)
--
--   * 사람이 특별 쪽지를 주우면 머리·등 선물, 황금 쪽지를 주우면 손 선물을 하나 받는다 (무작위)
--   * 받은 선물은 "다음 판 선물"로 보관했다가, 그 사람이 참가하는 다음 라운드가 준비될 때 입힌다
--   * 그 라운드가 끝나 대기실로 돌아가면 벗기고 노란 모자·가방으로 되돌린다 (한 판만)
--   * 같은 칸 선물을 한 판에 또 받으면 나중 것으로 바뀐다 (머리·등 1개 + 손 1개까지)
--   * 서버 메모리에만 보관한다. 게임을 나가면 받아 둔 선물은 사라진다
--   * 봇은 선물을 받지 않는다 (봇은 판마다 새로 만들어진다)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RewardConfig = require(Shared.RewardConfig)

local Modules = script.Parent.Parent.Modules
local PicnicGear = require(Modules.PicnicGear)
local RewardGear = require(Modules.RewardGear)

local Services = script.Parent
local ScoreService = require(Services.ScoreService)
local TreasureService = require(Services.TreasureService)

local RewardService = {}

type Items = { look: string?, held: string? }

local pending: { [Player]: Items } = {} -- 다음 판에 입을 선물
local active: { [Player]: Items } = {} -- 이번 판에 입고 있는 선물

local function isEmpty(items: Items?): boolean
	return items == nil or (items.look == nil and items.held == nil)
end

local function dress(player: Player, character: Model)
	local items = active[player]
	if isEmpty(items) or not character.Parent then
		return
	end
	RewardGear.apply(character, items :: Items, PicnicGear.hatLift(character))
	-- 떠다니는 풍선은 플레이어 기기가 움직이게 한다 (캐릭터와 같이 부드럽게)
	local held = character:FindFirstChild(RewardGear.HELD_NAME)
	local balloon = held and held:FindFirstChild("Balloon")
	if balloon and balloon:IsA("BasePart") then
		pcall(function()
			balloon:SetNetworkOwner(player)
		end)
	end
end

local function undress(player: Player)
	local character = player.Character
	if character then
		RewardGear.clear(character)
		PicnicGear.restorePlayerGear(player, character)
	end
end

-- 쪽지를 주운 사람에게 다음 판 선물을 준다. 받은 선물 id를 돌려준다 (테스트용)
function RewardService.grant(player: Player, treasureType: string): string?
	local mine = pending[player] or {}
	local probe = RewardConfig.poolFor(treasureType)
	if not probe then
		return nil
	end
	local group = RewardConfig.groupOf(probe[1].slot)
	local item = RewardConfig.pick(treasureType, math.random, (mine :: any)[group])
	if not item then
		return nil
	end
	(mine :: any)[group] = item.id
	pending[player] = mine
	Remotes.get("RewardEarned"):FireClient(player, { itemId = item.id, slot = item.slot })
	return item.id
end

function RewardService.getPending(player: Player): Items?
	return pending[player]
end

function RewardService.getActive(player: Player): Items?
	return active[player]
end

-- 라운드 준비: 이번 판 참가자 중 받아 둔 선물이 있는 사람에게 입힌다
function RewardService.startRound()
	for player in active do
		undress(player)
	end
	active = {}
	for _, participant in ScoreService.list() do
		local player = participant.player
		if not participant.isBot and player and not isEmpty(pending[player]) then
			active[player] = pending[player]
			pending[player] = nil
			local character = player.Character
			-- 아직 원복을 다 입지 않은 캐릭터는 PicnicGear가 다 입힌 뒤 입힌다 (onPlayerEquipped)
			if character and character:GetAttribute("GearReady") then
				dress(player, character)
			end
			Remotes.get("RewardEquipped"):FireClient(player, active[player])
		end
	end
end

-- 라운드 끝 (대기실로 돌아갈 때): 선물을 벗기고 노란 모자·가방으로 되돌린다
function RewardService.endRound()
	for player in active do
		undress(player)
	end
	active = {}
end

function RewardService.init()
	TreasureService.onClaimed(function(treasure, participant)
		if participant.isBot or not participant.player then
			return
		end
		if RewardConfig.poolFor(treasure.type) then
			RewardService.grant(participant.player, treasure.type)
		end
	end)
	-- 라운드 중 다시 태어난 캐릭터에도 이번 판 선물을 다시 입힌다
	PicnicGear.onPlayerEquipped(function(player, character)
		if active[player] then
			dress(player, character)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		active[player] = nil
	end)
end

return RewardService
