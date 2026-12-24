--!strict
-- RewardConfig: 쪽지 선물 (기획서 4.8절)
--
--   * 특별 쪽지를 주우면 "멋진 모자나 옷" 하나, 황금 쪽지를 주우면 "손에 드는 간식·장난감" 하나를 받는다.
--   * 받은 선물은 다음 라운드 한 판 동안만 내 캐릭터에 입혀진다 (꾸미기만, 능력치 효과 없음).
--   * 점수는 원래대로 받는다. 선물은 덤이다.
--   * 이름 문구는 Strings.lua의 번역 키 "Reward.<id>"에 있다.

export type RewardItem = {
	id: string,
	slot: string, -- "Head"(유치원 모자 대신), "Back"(가방 대신), "Body"(옷 한 벌: 원복·모자·가방 대신), "Hand"(손에 듦)
	weight: number?, -- 뽑힐 몫 (없으면 1)
}

local EventTheme = require(script.Parent.EventTheme)

local RewardConfig = {}

-- 특별 쪽지 선물: 모자는 노란 유치원 모자 대신 쓰고, 망토는 가방 대신 맨다
RewardConfig.LOOKS = {
	{ id = "Crown", slot = "Head" }, -- 황금 왕관
	{ id = "TopHat", slot = "Head" }, -- 마술사 모자
	{ id = "PirateHat", slot = "Head" }, -- 해적 모자
	{ id = "FlowerCrown", slot = "Head" }, -- 꽃 화관
	{ id = "HeroCape", slot = "Back" }, -- 빨간 영웅 망토
	{ id = "RoyalCape", slot = "Back" }, -- 보라색 임금님 망토
} :: { RewardItem }

-- 크리스마스 에디션 동안만 특별 쪽지 선물에 더해진다 (기획서 4.9절, EventTheme.christmas()).
-- 몫 2씩이라 크리스마스 동안 특별 쪽지 선물의 절반이 산타 모자·루돌프·산타 옷이다.
-- 끝나는 날(GameConfig.CHRISTMAS_UNTIL)이 지나거나 스위치를 끄면 새로 여는 서버부터 저절로 빠진다.
RewardConfig.CHRISTMAS_LOOKS = {
	{ id = "SantaHat", slot = "Head", weight = 2 }, -- 산타 모자
	{ id = "Rudolph", slot = "Head", weight = 2 }, -- 루돌프 빨간 코와 뿔
	{ id = "SantaSuit", slot = "Body", weight = 2 }, -- 산타 옷 한 벌 (모자 포함, 원복·모자·가방 대신)
} :: { RewardItem }

-- 황금 쪽지 선물: 오른손에 들고 다닌다
RewardConfig.HELD = {
	{ id = "Balloon", slot = "Hand" }, -- 헬륨 풍선 (손 위에 둥둥)
	{ id = "Lollipop", slot = "Hand" }, -- 왕사탕
	{ id = "CottonCandy", slot = "Hand" }, -- 솜사탕
	{ id = "Pinwheel", slot = "Hand" }, -- 바람개비 (뛰면 빙글빙글)
} :: { RewardItem }

-- 어떤 쪽지가 어떤 선물 목록을 주는지. 여기 없는 쪽지(일반·반짝·꽝)는 선물이 없다
RewardConfig.BY_TREASURE = {
	Special = "LOOKS",
	Golden = "HELD",
} :: { [string]: string }

local byId: { [string]: RewardItem } = {}
for _, list in { RewardConfig.LOOKS, RewardConfig.HELD, RewardConfig.CHRISTMAS_LOOKS } do
	for _, item in list do
		byId[item.id] = item
	end
end

-- 크리스마스 에디션이 켜져 있을 때 특별 쪽지 목록 (모자·망토 + 크리스마스 선물)
local function withChristmas(list: { RewardItem }): { RewardItem }
	local all = table.clone(list)
	for _, item in RewardConfig.CHRISTMAS_LOOKS do
		table.insert(all, item)
	end
	return all
end

function RewardConfig.get(id: string): RewardItem?
	return byId[id]
end

-- 이 쪽지를 주우면 받을 수 있는 선물 목록 (없으면 nil)
function RewardConfig.poolFor(treasureType: string): { RewardItem }?
	local key = RewardConfig.BY_TREASURE[treasureType]
	if not key then
		return nil
	end
	local list = (RewardConfig :: any)[key]
	if key == "LOOKS" and EventTheme.christmas() then
		return withChristmas(list)
	end
	return list
end

-- 무작위로 하나 고른다 (weight 몫만큼 잘 나온다). avoid가 있으면 되도록 그것은 빼고 고른다 (같은 선물만 계속 나오지 않게)
function RewardConfig.pick(treasureType: string, random: () -> number, avoid: string?): RewardItem?
	local pool = RewardConfig.poolFor(treasureType)
	if not pool or #pool == 0 then
		return nil
	end
	local choices = {}
	for _, item in pool do
		if item.id ~= avoid then
			table.insert(choices, item)
		end
	end
	if #choices == 0 then
		choices = pool
	end
	local total = 0
	for _, item in choices do
		total += item.weight or 1
	end
	local roll = random() * total
	for _, item in choices do
		roll -= item.weight or 1
		if roll < 0 then
			return item
		end
	end
	return choices[#choices]
end

-- 선물 묶음: 머리·등 하나(특별 쪽지) + 손 하나(황금 쪽지)까지
-- 같은 칸 선물을 또 받으면 나중에 받은 것으로 바뀐다
function RewardConfig.groupOf(slot: string): string
	return if slot == "Hand" then "held" else "look"
end

return table.freeze(RewardConfig)
