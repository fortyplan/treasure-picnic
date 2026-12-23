-- RewardService: 쪽지 선물 (기획서 4.8절)
--
--   * 사람이 특별 쪽지를 주우면 머리·등 선물, 황금 쪽지를 주우면 손 선물을 하나 받는다 (무작위)
--   * 받은 선물은 "다음 판 선물"로 보관하고, 그 판이 끝나 대기실로 돌아오는 순간부터 입힌다
--     (대기실 → 다음 라운드 내내 → 그 라운드가 끝나 대기실로 돌아가면 벗는다. 한 판만)
--   * 같은 칸 선물을 한 판에 또 받으면 나중 것으로 바뀐다 (머리·등 1개 + 손 1개까지)
--   * 서버 메모리에만 보관한다. 게임을 나가면 받아 둔 선물은 사라진다
--   * 봇은 선물을 받지 않는다 (봇은 판마다 새로 만들어진다)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local RewardConfig = require(Shared.RewardConfig)

local PicnicGear = require(Shared.PicnicGear)
local RewardGear = require(Shared.RewardGear)

local Services = script.Parent
local ScoreService = require(Services.ScoreService)
local TreasureService = require(Services.TreasureService)

local RewardService = {}

type Items = { look: string?, held: string? }

local pending: { [Player]: Items } = {} -- 다음 판에 입을 선물 (대기실에서부터 입는다)
local active: { [Player]: Items } = {} -- 이번 판에 입는 선물
local worn: { [Player]: Items } = {} -- 지금 캐릭터에 입혀 둔 선물 (다시 태어나도 이것을 입힌다)

local function isEmpty(items: Items?): boolean
	return items == nil or (items.look == nil and items.held == nil)
end

local function dress(player: Player, character: Model)
	local items = worn[player]
	if isEmpty(items) or not character.Parent then
		return
	end
	-- 먼저 예전 선물을 벗기고 노란 모자·가방을 되돌린 뒤 새 선물을 입힌다.
	-- (2026-12-23: 모자 선물을 쓴 판에 황금 쪽지만 받으면, 손 선물만 입히면서 노란 모자를 돌려주지 않았다)
	RewardGear.clear(character)
	PicnicGear.restorePlayerGear(player, character)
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

local function wear(player: Player, items: Items?)
	if isEmpty(items) then
		if worn[player] then
			worn[player] = nil
			undress(player)
		end
		return
	end
	worn[player] = items
	local character = player.Character
	-- 아직 원복을 다 입지 않은 캐릭터는 PicnicGear가 다 입힌 뒤 입힌다 (onPlayerEquipped)
	if character and character:GetAttribute("GearReady") then
		dress(player, character)
	end
end

-- 라운드 준비: 받아 둔 선물을 이번 판 선물로 (대기실에서 이미 입고 있다. 다시 태어난 캐릭터 대비로 한 번 더 입힘)
function RewardService.startRound()
	active = {}
	for _, participant in ScoreService.list() do
		local player = participant.player
		if not participant.isBot and player and not isEmpty(pending[player]) then
			active[player] = pending[player]
			pending[player] = nil
			if worn[player] ~= active[player] then
				wear(player, active[player])
			end
			Remotes.get("RewardEquipped"):FireClient(player, active[player])
		end
	end
	-- 선물이 없는 참가자가 혹시 입고 있으면 벗긴다
	for player in worn do
		if not active[player] and not pending[player] then
			wear(player, nil)
		end
	end
end

-- 라운드 끝 (대기실로 돌아갈 때): 이번 판 선물은 벗고, 이번 판에 받은 선물을 바로 입는다 (다음 판 전 대기실에서부터)
function RewardService.endRound()
	active = {}
	for player in worn do
		if not pending[player] then
			wear(player, nil)
		end
	end
	for player, items in pending do
		if player.Parent == Players then
			wear(player, items)
		end
	end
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
	-- 다시 태어난 캐릭터에도 입고 있던 선물을 다시 입힌다
	PicnicGear.onPlayerEquipped(function(player, character)
		if worn[player] then
			dress(player, character)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		active[player] = nil
		worn[player] = nil
	end)
end

return RewardService
