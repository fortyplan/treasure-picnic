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
GameConfig.PODIUM_SECONDS = 7 -- 결과 단계 처음 7초는 시상대 장면, 그다음 결과표 (10.5절)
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
GameConfig.COLLECT_SERVER_HEIGHT_TOLERANCE = 1.5 -- 점프 중에 누르면 서버가 보는 높이가 조금 다르다

-- 보물 배치 (4.4절)
GameConfig.TREASURE_ZONE_CAP = 7 -- 구역 하나에 최대 7개 (꽝 포함 33개 / 7구역 = 4.7 + 여유)
GameConfig.TREASURE_MIN_DISTANCES = { 24, 18, 14, 10, 8, 4, 0 } -- 보물 사이 최소 거리, 못 채우면 다음 값으로
GameConfig.EVENT_MIN_DISTANCE_FROM_PARTICIPANTS = 40 -- 반짝 쪽지는 참가자들과 이만큼 떨어진 곳 우선
GameConfig.EVENT_MIN_DISTANCE_BETWEEN = 20

-- 뒤져서 찾기 (기획서 v1.15, 4.10절)
-- 바위·덤불·상자 같은 소품은 가까이 가면 돋보기가 뜨고, 찾아봐야 쪽지가 있는지 알 수 있다
GameConfig.SEARCH = {
	HIDDEN_COUNT = 22, -- 33개 중 뒤져야 나오는 쪽지 수. 나머지 11개는 예전처럼 눈에 보인다
	ICON_DISTANCE = 20, -- 돋보기가 보이는 거리
	DISTANCE = 7, -- 찾아보기 버튼이 뜨는 거리 (소품 가운데 기준, 큰 바위도 닿게)
	SECONDS = 0.5, -- 사람이 한 곳을 뒤지는 시간. 그동안 제자리에 멈춘다
}

-- 근접 반응 (5.3절)
GameConfig.CHIME_COOLDOWN = 2.5 -- 같은 보물 종소리 반복 제한 (초)
GameConfig.OCCLUDED_FEEDBACK_SCALE = 0.4 -- 벽 너머면 빛 세기를 이만큼으로

-- 보안 (21절)
GameConfig.PICKUP_REQUESTS_PER_SECOND = 5
GameConfig.MAX_REASONABLE_SPEED = 45 -- 이 속도(스터드/초)를 넘는 이동은 로그로 남김 (걷기 16)
GameConfig.MOVEMENT_SAMPLE_INTERVAL = 1

-- 우승 인정 (10.3절)
GameConfig.MIN_HUMANS_FOR_WIN = 2

-- 봇 (8절)
GameConfig.BOT = {
	-- 봇 9명 기준 인원 {최소, 최대}. 나머지는 보통 봇. 봇이 적으면 같은 비율로 줄인다
	RIVALS = { 2, 3 },
	RELAXED = { 2, 3 },
	FULL_RIVALS_LEVEL = 0.7, -- 세기가 이 이상이면 라이벌을 항상 최대 인원으로
	CONDITION = 0.15, -- 라이벌의 그날 컨디션. 세기가 이만큼까지 오르내린다
	-- 판이 끝날 때마다 그 사람의 라이벌 세기(0~1)를 바꾸는 폭
	LEVEL_STEP = {
		FIRST = 0.15, -- 봇을 모두 이김
		LEAD = 0.35, -- 가장 잘한 봇과 점수 차가 크면 여기까지 더 오른다
		LEAD_FROM = 0.3, -- 점수 차가 내 점수의 이 비율을 넘으면 더 오르기 시작해서
		LEAD_FULL = 0.6, -- 이 비율이면 LEAD를 전부 더한다
		TOP3 = -0.2, -- 앞선 봇이 1~2명
		BELOW = -0.35, -- 앞선 봇이 3명 이상
	},
	-- SIGHT_RADIUS 시야, SPEED_RATIO 사람 대비 속도 (1을 넘기지 않는다),
	-- EXPLORE 이미 지나온 곳을 기억하고 안 가 본 곳부터 갈 확률,
	-- SEARCH_CHANCE 눈에 들어온 소품을 뒤져 볼 확률 (소품마다 한 번 정한다),
	-- SEARCH_SECONDS 한 곳을 뒤지는 시간 (사람의 SEARCH.SECONDS보다 길게 둔다)
	SKILLS = {
		Relaxed = {
			SIGHT_RADIUS = 20,
			REACTION_DELAY_MIN = 0.8,
			REACTION_DELAY_MAX = 2,
			SPEED_RATIO = 0.8,
			WANDER_RANDOMNESS = 0.7,
			EXPLORE = 0,
			SEARCH_CHANCE = 0.45,
			SEARCH_SECONDS = 2.5,
		},
		Normal = {
			SIGHT_RADIUS = 25,
			REACTION_DELAY_MIN = 0.5,
			REACTION_DELAY_MAX = 1.5,
			SPEED_RATIO = 0.9,
			WANDER_RANDOMNESS = 0.5,
			EXPLORE = 0,
			SEARCH_CHANCE = 0.6,
			SEARCH_SECONDS = 2,
		},
		-- 라이벌: 세기 0이면 RivalMin, 1이면 RivalMax
		RivalMin = {
			SIGHT_RADIUS = 27,
			REACTION_DELAY_MIN = 0.5,
			REACTION_DELAY_MAX = 1.3,
			SPEED_RATIO = 0.92,
			WANDER_RANDOMNESS = 0.45,
			EXPLORE = 0,
			SEARCH_CHANCE = 0.65,
			SEARCH_SECONDS = 1.8,
		},
		RivalMax = {
			SIGHT_RADIUS = 60,
			REACTION_DELAY_MIN = 0.15,
			REACTION_DELAY_MAX = 0.35,
			SPEED_RATIO = 1,
			WANDER_RANDOMNESS = 0.2,
			EXPLORE = 1,
			SEARCH_CHANCE = 1,
			SEARCH_SECONDS = 0.6,
		},
	},
	VISITED_RADIUS = 25, -- 지나온 자리에서 이 거리 안은 이미 본 곳으로 친다
	THINK_INTERVAL = 0.3, -- 봇이 주변을 살피는 주기 (초)
	STUCK_SECONDS = 3, -- 이 시간 동안 거의 안 움직이면 경로 다시 찾기
	GIVE_UP_SECONDS = 12, -- 한 목표에 이보다 오래 걸리면 포기
	HOP_CHANCE = 0.02, -- 생각할 때마다 괜히 한 번 점프할 확률 (사람처럼 보이게)
	NAMES = {
		"Mochi",
		"Pip",
		"Biscuit",
		"Clover",
		"Toffee",
		"Maple",
		"Peanut",
		"Sunny",
		"Bean",
		"Kiwi",
		"Nori",
		"Taffy",
	},
}

-- 힌트 NPC (기획서 v1.6, 4.7절)
GameConfig.NPC = {
	HINT_GIVERS = 3, -- 라운드마다 이번 맵 NPC 중 힌트를 주는 수 (머리 위 "?")
	TALK_DISTANCE = 10, -- 말 걸기 버튼이 보이는 거리
	TALK_TOLERANCE = 4, -- 서버 거리 확인 여유
	TALK_COOLDOWN = 1, -- 같은 사람의 말 걸기 간격 (초)
	BUBBLE_SECONDS = 6, -- NPC 대화 상자가 떠 있는 시간
	HINT_LINES = { "Npc.Hint1", "Npc.Hint2", "Npc.Hint3" },
	CHAT_LINES = { "Npc.Chat1", "Npc.Chat2", "Npc.Chat3", "Npc.Chat4" },
	SANTA_LINES = { "Npc.Santa1", "Npc.Santa2" }, -- 크리스마스 에디션 산타 잡담
	-- 역할마다 따로 하는 잡담 (과자 나라)
	ROLE_LINES = {
		Hansel = { "Npc.Hansel1", "Npc.Hansel2" },
		Gretel = { "Npc.Gretel1" },
		Witch = { "Npc.Witch1", "Npc.Witch2" },
		Baker = { "Npc.Baker1" },
		-- 밀림 유적지
		Explorer = { "Npc.Explorer1", "Npc.Explorer2" },
		Archaeologist = { "Npc.Archaeologist1", "Npc.Archaeologist2" },
	},
}

-- 크리스마스 에디션 (기획서 v1.12, 4.9절)
-- true: 맵 군데군데 눈, 트리·눈사람 장식, 눈 내림, 선생님 NPC가 산타클로스.
-- 끝나는 시각(CHRISTMAS_UNTIL)이 지나면 새로 여는 서버부터 저절로 꺼진다. 일찍 끄려면 false.
-- 지금 켜져 있는지는 EventTheme.christmas()로 확인한다 (이 값을 직접 읽지 않는다).
GameConfig.CHRISTMAS_EDITION = true
GameConfig.CHRISTMAS_UNTIL = 1799247600 -- 2027-01-07 00:00 한국 시간 (Unix 초)

-- 나무·덤불·바위 3D 모델 (기획서 v1.27, 4.12절). 느린 맵이 있으면 그 줄만 false로 바꾼다: 예전 도형 모양으로 돌아간다
GameConfig.NATURE_MODELS = {
	PicnicPark = true,
	SunnyBeach = true,
	DreamLand = true,
	JungleRuins = true,
}

-- 맵 (4.3절)
GameConfig.TIME_OF_DAY = { "Day", "Sunset", "Night" }

GameConfig.TREASURE_TYPES = {
	Normal = { Count = 24, Score = 10 },
	Golden = { Count = 5, Score = 30 },
	Special = { Count = 1, Score = 50 },
	-- 꽝 쪽지 (기획서 v1.5, 4.6절): 일반 쪽지와 똑같이 생겼지만 0점. 기본 30개에 포함하지 않는다.
	Dud = { Count = 3, Score = 0 },
}

-- 추락 (3.6절): 이 높이 아래로 떨어지면 캐릭터가 사라지고 안전 지점에서 다시 생성
GameConfig.FALL_HEIGHT = -60
GameConfig.RESPAWN_DELAY = 2

-- 저장 (12.3절)
GameConfig.DATASTORE_NAME = "TreasurePicnicRecords_v1"
GameConfig.SAVE_RETRIES = 3
GameConfig.SAVE_RETRY_DELAY = 2
GameConfig.AUTOSAVE_MIN_INTERVAL = 7 -- 같은 플레이어 저장 사이 최소 간격 (초)

-- 이동과 카메라 (7절). 모든 참가자 동일, 강화 없음.
GameConfig.WALK_SPEED = 16
GameConfig.JUMP_HEIGHT = 7.2
-- 다리로 가지 않고 물을 건너는 동안 느려진다 (7.2절). 사람과 봇 모두 같다
GameConfig.WATER = {
	SPEED_RATIO = 0.5, -- 물속 걷는 속도 비율
	MIN_DEPTH = 0.3, -- 바닥이 수면보다 이만큼은 낮아야 물에 들어간 것 (물가를 스치는 정도는 제외)
	CHECK_INTERVAL = 0.1,
}
GameConfig.CAMERA_MIN_ZOOM = 4 -- 1인칭으로 들어가지 않게 (3인칭 고정)
GameConfig.CAMERA_MAX_ZOOM = 32
GameConfig.CAMERA_FOV = 70 -- 위아래 시야각 (Roblox 기본값)
GameConfig.CAMERA_ZOOM = 12.5 -- 처음 카메라 거리 (Roblox 기본값)
-- 휴대폰 세로 화면: 좌우가 좁아지므로 시야각을 넓히고 카메라를 뒤로 뺀다 (11.2절)
GameConfig.PORTRAIT = {
	SIDE_FOV = 50, -- 좌우로 적어도 이만큼 보이게
	MAX_FOV = 90, -- 위아래 시야각은 이보다 크게 하지 않는다 (가장자리가 늘어나 보임)
	ZOOM = 18, -- 세로로 돌리면 이 거리까지 물러난다. 그 뒤 두 손가락으로 바꿀 수 있다
}

-- 충돌 그룹 (7.3절): 캐릭터끼리(사람, 봇) 충돌 끔
GameConfig.CHARACTER_COLLISION_GROUP = "Characters"

-- 개발 테스트용 설정 (3.3절)
-- Studio에서만 동작한다. 실서버에서는 RunService:IsStudio()가 false라서 자동으로 꺼진다.
GameConfig.DEV = {
	ENABLE_DEV_PANEL = true, -- Studio 테스트용 패널 (시간대 전환, 순간이동)
	WAITING_SECONDS = 8, -- Studio에서 대기 시간 단축 (실서버는 20초)
	LOG_EXPLOIT = true,
}

return GameConfig
