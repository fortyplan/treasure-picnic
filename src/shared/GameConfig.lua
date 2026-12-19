--!strict
-- GameConfig: 게임 전체 튜닝값 (기획서 v1.2, 17절)
-- 값을 바꿀 때는 여기만 고친다. 다른 코드에 숫자를 직접 쓰지 않는다.

local GameConfig = {}

-- 인원과 시간 (3절)
GameConfig.PARTICIPANTS_PER_ROUND = 10
GameConfig.MAX_HUMANS = 10
GameConfig.MIN_HUMANS_TO_START = 1
GameConfig.WAITING_SECONDS = 20
GameConfig.COUNTDOWN_SECONDS = 10
GameConfig.ROUND_SECONDS = 180
GameConfig.ENDING_SECONDS = 4
GameConfig.RESULT_SECONDS = 15
GameConfig.INTERMISSION_SECONDS = 5

-- 이벤트 (9절)
GameConfig.FINAL_EVENT_SECONDS = 30
GameConfig.FINAL_EVENT_TREASURE_COUNT = 3
GameConfig.FINAL_EVENT_TREASURE_SCORE = 20

-- 거리 (4.5, 5.2, 6.3절)
GameConfig.VISIBILITY_RADIUS = 60
GameConfig.VISIBILITY_UPDATE_INTERVAL = 0.25
GameConfig.NEARBY_DISTANCE = 18
GameConfig.CLOSE_DISTANCE = 9
GameConfig.COLLECT_DISTANCE = 5
GameConfig.COLLECT_SERVER_TOLERANCE = 3
GameConfig.COLLECT_MAX_HEIGHT_DIFF = 6

-- 보안 (21절)
GameConfig.PICKUP_REQUESTS_PER_SECOND = 5

-- 우승 인정 (10.3절)
GameConfig.MIN_HUMANS_FOR_WIN = 2

-- 봇 (8절)
GameConfig.BOT = {
	SIGHT_RADIUS = 25,
	REACTION_DELAY_MIN = 0.5,
	REACTION_DELAY_MAX = 1.5,
	SPEED_RATIO = 0.9,
	WANDER_RANDOMNESS = 0.5,
}

-- 맵 (4.3절)
GameConfig.TIME_OF_DAY = { "Day", "Sunset", "Night" }

GameConfig.TREASURE_TYPES = {
	Normal = { Count = 24, Score = 10 },
	Golden = { Count = 5, Score = 30 },
	Special = { Count = 1, Score = 50 },
}

-- 이동과 카메라 (7절). 모든 참가자 동일, 강화 없음.
GameConfig.WALK_SPEED = 16
GameConfig.JUMP_HEIGHT = 7.2
GameConfig.CAMERA_MIN_ZOOM = 4 -- 1인칭으로 들어가지 않게 (3인칭 고정)
GameConfig.CAMERA_MAX_ZOOM = 32

-- 충돌 그룹 (7.3절): 캐릭터끼리(사람, 봇) 충돌 끔
GameConfig.CHARACTER_COLLISION_GROUP = "Characters"

-- 개발 테스트용 설정 (3.3절)
-- Studio에서만 동작한다. 실서버에서는 RunService:IsStudio()가 false라서 자동으로 꺼진다.
GameConfig.DEV = {
	ENABLE_DEV_PANEL = true, -- Studio 테스트용 패널 (시간대 전환, 순간이동)
	WAITING_SECONDS = 5, -- Task 4부터 사용: Studio에서 대기 시간 단축
}

return GameConfig
