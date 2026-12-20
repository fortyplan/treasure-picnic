--!strict
-- TreasureConfig: 보물 종류별 외형·표시 정보 (기획서 4.1, 4.2절)
-- 이름 문구는 Strings.lua에 있고 여기서는 번역 키만 가진다 (34절).
-- 수량과 점수는 GameConfig가 기준이다. 여기서는 GameConfig 값을 읽어 함께 묶어 둔다.

local GameConfig = require(script.Parent.GameConfig)

export type TreasureTypeInfo = {
	id: string,
	nameKey: string, -- Strings.lua 번역 키 (화면 표시는 Localization.get(nameKey))
	score: number,
	count: number,
	color: Color3,
	glowColor: Color3,
	size: Vector3,
	announceToAll: boolean,
	disguiseAs: string?, -- 주울 때까지 이 종류로 보인다 (꽝 쪽지 → Normal)
}

local TreasureConfig = {}

TreasureConfig.Types = {
	Normal = {
		id = "Normal",
		nameKey = "Treasure.Normal",
		score = GameConfig.TREASURE_TYPES.Normal.Score,
		count = GameConfig.TREASURE_TYPES.Normal.Count,
		color = Color3.fromRGB(255, 250, 235), -- 연한 크림색
		glowColor = Color3.fromRGB(255, 255, 220),
		size = Vector3.new(1.2, 0.1, 0.9),
		announceToAll = false,
	},
	Golden = {
		id = "Golden",
		nameKey = "Treasure.Golden",
		score = GameConfig.TREASURE_TYPES.Golden.Score,
		count = GameConfig.TREASURE_TYPES.Golden.Count,
		color = Color3.fromRGB(255, 200, 40),
		glowColor = Color3.fromRGB(255, 210, 80),
		size = Vector3.new(1.3, 0.1, 1.0),
		announceToAll = false,
	},
	Special = {
		id = "Special",
		nameKey = "Treasure.Special",
		score = GameConfig.TREASURE_TYPES.Special.Score,
		count = GameConfig.TREASURE_TYPES.Special.Count,
		color = Color3.fromRGB(235, 90, 200), -- 분홍·보라 계열
		glowColor = Color3.fromRGB(255, 150, 240),
		size = Vector3.new(1.5, 0.12, 1.1),
		announceToAll = true, -- 획득자 이름만 전체 알림 (위치는 알리지 않음)
	},
	Event = {
		id = "Event",
		nameKey = "Treasure.Event",
		score = GameConfig.FINAL_EVENT_TREASURE_SCORE,
		count = GameConfig.FINAL_EVENT_TREASURE_COUNT,
		color = Color3.fromRGB(110, 210, 255), -- 하늘색 (황금 쪽지와 확실히 다르게)
		glowColor = Color3.fromRGB(180, 240, 255),
		size = Vector3.new(1.3, 0.1, 1.0),
		announceToAll = false,
	},
	-- 꽝 쪽지 (기획서 4.6절): 일반 쪽지와 외형·빛·이름이 똑같아서 주워 봐야 안다. 0점.
	Dud = {
		id = "Dud",
		nameKey = "Treasure.Dud",
		score = GameConfig.TREASURE_TYPES.Dud.Score,
		count = GameConfig.TREASURE_TYPES.Dud.Count,
		color = Color3.fromRGB(255, 250, 235), -- 일반 쪽지와 같음
		glowColor = Color3.fromRGB(255, 255, 220), -- 일반 쪽지와 같음
		size = Vector3.new(1.2, 0.1, 0.9), -- 일반 쪽지와 같음
		announceToAll = false,
		disguiseAs = "Normal",
	},
} :: { [string]: TreasureTypeInfo }

-- 클라이언트에 보여 줄 종류. 꽝 쪽지는 주울 때까지 일반 쪽지로 보낸다.
function TreasureConfig.publicType(typeName: string): string
	local info = TreasureConfig.Types[typeName]
	return if info and info.disguiseAs then info.disguiseAs else typeName
end

-- 점수와 "찾은 보물 수"에 들어가지 않는 종류 (꽝)
function TreasureConfig.isDud(typeName: string): boolean
	return typeName == "Dud"
end

-- 결과 화면, 도감 등에서 쓰는 표시 순서 (꽝은 도감에 넣지 않는다)
TreasureConfig.Order = { "Normal", "Golden", "Special", "Event" }

return TreasureConfig
