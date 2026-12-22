--!strict
-- RemoteNames: RemoteEvent 이름 목록 (기획서 20절)
-- 서버(Remotes 모듈)가 시작할 때 ReplicatedStorage.Remotes 안에 모두 만든다.
-- 클라이언트는 이름으로 기다려서 가져온다.

local RemoteNames = {
	-- 서버 → 클라이언트
	RoundStateChanged = "RoundStateChanged",
	TreasureVisible = "TreasureVisible",
	TreasureHidden = "TreasureHidden",
	TreasureCollected = "TreasureCollected",
	ScoreUpdated = "ScoreUpdated",
	FinalEventStarted = "FinalEventStarted",
	ResultUpdated = "ResultUpdated",
	RecordUpdated = "RecordUpdated", -- 내 누적 기록·도감 (12절)
	NpcSpoke = "NpcSpoke", -- NPC가 나에게 한 말 (4.7절, 번역 키만)
	RewardEarned = "RewardEarned", -- 내가 받은 다음 판 쪽지 선물 (4.8절)
	RewardEquipped = "RewardEquipped", -- 이번 판에 입은 쪽지 선물 (4.8절)
	PodiumShown = "PodiumShown", -- 시상식: 1·2·3등 자리와 카메라 (10.5절, 옮겨진 참가자에게만)
	SearchResult = "SearchResult", -- 내가 뒤진 결과: 있음·없음·취소 (4.10절, 뒤진 사람에게만)

	-- 클라이언트 → 서버
	RequestPickup = "RequestPickup",
	RequestSearch = "RequestSearch", -- 찾아보기 (4.10절, 자리 ID만)

	-- 개발용 (Studio에서만 서버가 처리)
	DevCommand = "DevCommand",
}

return table.freeze(RemoteNames)
