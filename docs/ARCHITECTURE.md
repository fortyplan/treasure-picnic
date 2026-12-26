# 코드 구조 (기획서 15, 16절)

## Rojo 연결

`default.project.json`이 저장소 폴더를 Studio 위치에 연결한다.

| 저장소 | Studio 위치 | 내용 |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | 서버·클라이언트 공용 모듈 |
| `src/server` | `ServerScriptService.Server` | 서버 전용 코드 |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | 클라이언트 코드 |
| (설정) | `Players.CharacterAutoLoads = false` | 캐릭터 생성은 서버가 직접 |

`Workspace`와 `ServerStorage`는 Rojo가 관리하지 않는다. Studio에서 꾸민 맵이나 소품 배치가 Rojo 때문에 지워지지 않게 하기 위해서다.
파일 이름 규칙: `*.server.lua` = Script, `*.client.lua` = LocalScript, 나머지 `*.lua` = ModuleScript.

## 파일 목록

```
src/shared/
  GameConfig.lua         튜닝값 전부 (17절 초기값 + 배치·봇·저장·이동·개발용 값)
  TreasureConfig.lua     보물 종류별 점수·색·크기, 이름은 번역 키
  Types.lua              공용 타입
  RemoteNames.lua        RemoteEvent 이름 (20절 + RecordUpdated, DevCommand)
  Remotes.lua            서버: Remote 생성 / 클라이언트: 가져오기
  Strings.lua            화면 문구 번역 표 (ko, en)
  Localization.lua       플레이어 언어로 문구 가져오기, {자리표시자}
  Ranking.lua            순위·공동 순위·우승 인정 (순수 로직)
  AudioConfig.lua        효과음 ID
  AmbienceConfig.lua     장소별 배경 소리 목록

src/server/
  ServerMain.server.lua  서버 시작점
  Services/
    MapService.lua       맵 준비, 소품 배치 순환, 시간대, 출발 위치·안전 지점·대기실 스폰
    PlayerService.lua    캐릭터 생성, 이동값, 카메라, 충돌 그룹, 순간이동, 추락 감시
    ScoreService.lua     참가자(사람+봇), 점수, 순위표, 결과 데이터
    TreasureService.lua  보물 선정·상태·획득 판정(tryClaim), 줍기 요청 처리
    SearchService.lua    바위·덤불·상자 뒤지기 요청 처리 (4.10절, 숨은 쪽지는 여기서만 찾는다)
    VisibilityService.lua 60스터드 반경 노출 (0.25초마다)
    SpawnService.lua     출발선 배치, 카운트다운 이동 제한, 대기실 복귀
    WaterService.lua     물을 건너는 동안 사람·봇 속도 줄이기 (7.2절, 0.1초마다)
    BotService.lua       봇 생성·제거, 시야 기반 탐색, 경로 이동
    DataService.lua      누적 기록 저장 (UpdateAsync + 변화량)
    RoundService.lua     상태 진행 (Waiting → … → Intermission)
    DevService.lua       Studio 전용 명령
    NpcService.lua       꾸밈 NPC 세우기, 라운드마다 힌트 NPC 3명 선정, 말 걸기 처리
  Modules/
    MapRegistry.lua      맵 목록 (라운드마다 여기서 무작위로 고름)
    MapLayout.lua        소풍 공원 좌표·구역·후보 지점·NPC 자리 (순수 데이터)
    BeachLayout.lua      햇살 해변 좌표·구역·후보 지점·NPC 자리 (순수 데이터)
    JungleLayout.lua     밀림 유적지 좌표·산길 높이·실내 3곳·후보 지점·NPC 자리 (순수 데이터)
    NpcHints.lua         힌트 NPC 선정·힌트 쪽지 고르기·장소 말 만들기 (순수 로직)
    BotSkill.lua         라이벌·보통·느긋한 봇 나누기, 라이벌 세기 조절 (순수 로직)
    CharacterRig.lua     봇과 NPC가 함께 쓰는 사람 모델
    AvatarLooks.lua      봇·NPC 외모 목록 (Man 몸, 머리카락, 옷 색, 키)
    NpcAnimator.lua      서버 모델에 걷기·뛰기·점프·대기 동작 재생
    PicnicGear.lua       봇·플레이어의 노란 유치원 모자와 작은 가방 (파트로 만들어 붙임)
    MapBuilder.lua       공원 파트 생성 (다리, 동상, 정자, 숲 등), 맵 공용 도우미
    LobbyBuilder.lua     대기실 유치원 놀이터 (트램펄린, 미끄럼틀, 시소, 흔들말, 그네, 뺑뺑이)
    BeachBuilder.lua     해변 파트 생성 (부두, 망루, 오두막, 매점, 야자수 등)
    JungleBuilder.lua    밀림 유적지 파트 생성 (대신전, 보물 창고, 폭포와 동굴, 수로, 석상, 등불 등)
    DetailKit.lua        맵 꾸밈 공용 도구 (잔디 포기, 들꽃, 쓰레기통, 파라솔, 표지판, 깃발 줄), 쪽지 자리 피하기
    NatureKit.lua        나무·덤불·바위·야자수 3D 모델 (4.12절, 맵별 스위치 GameConfig.NATURE_MODELS, 텍스처는 NatureLooks.model.json)
    ParkDetails.lua      공원 꾸밈 (분수 물줄기, 시소·흔들말, 도시락, 해바라기, 돔 텐트, 연, 잔디·들꽃 등) → Geometry/Details
    BeachDetails.lua     해변 꾸밈 (파라솔·타월, 배구장, 조개, 갈매기, 등대 섬, 매점 간판 등) → Geometry/Details
    TerrainShape.lua     언덕·길·평평한 자리 계산 도우미 (순수 로직)
    TerrainBuilder.lua   맵 정의의 높이·재질로 Roblox Terrain(언덕, 물, 모래, 길) 생성
    SpawnPlan.lua        보물 후보 지점·소품 배치 계산 (순수 로직)
    LayoutBuilder.lua    맵마다 후보 지점·소품 배치를 ServerStorage/MapData에 생성
    TreasurePlacement.lua 33개(기본 30 + 꽝 3) 선정, 구역 상한, 최소 거리, 반짝 쪽지 위치 (순수 로직)
    RoundRules.lua       시작·중단·획득 가능 판단 (순수 로직)
    RoundState.lua       현재 상태 공유
    RecordSchema.lua     저장 기록 형태·마이그레이션·합치기 (순수 로직)
    RateLimiter.lua      초당 요청 제한 (순수 로직)
    AntiExploit.lua      부정 요청·비정상 이동 기록
    LightingPresets.lua  낮·노을·밤 조명값

src/client/
  ClientMain.client.lua  클라이언트 시작점
  ClientState.lua        라운드 상태·순위표 공유
  UI/UIKit.lua           UI 도우미 (TextScaled, 공통 색)
  Controllers/
    LocalizationController.lua  TextKey 월드 텍스트 번역
    CoreGuiController.lua       리셋 버튼 끄기
    TeleportController.lua      서버가 옮긴 자리로 내 캐릭터를 확실히 옮김 (기기가 옛 위치로 덮어쓰는 것 방지)
    LobbyController.lua         대기실 놀이기구 (트램펄린 튕김, 앉으면 움직이는 놀이기구)
    SlideController.lua         미끄럼틀 (모든 맵, 앉아서 미끄러짐. 길 계산은 ../SlidePath.lua)
    UIController.lua            대기실 안내, HUD, 순위표, 중앙 알림, 카운트다운
    TreasureRenderController.lua 받은 보물만 로컬로 그림, 획득 연출
    TreasureFeedbackController.lua 근접 반응 (가장자리 빛, 종소리)
    PickupController.lua        줍기 버튼 + E 키
    AudioController.lua         효과음
    AmbienceController.lua      장소별 배경 소리
    FootstepController.lua      둔탁한 발소리
    ResultController.lua        결과 화면
    CollectionController.lua    기록·도감
    DevPanelController.lua      Studio 전용 패널
    NpcController.lua           NPC 말 걸기 문구 번역, "?" 표시, 화면 아래 대화 상자

tests/
  run.luau               순수 로직 단위 테스트 (lune run tests/run.luau)
  *.spec.luau            테스트 파일
  sim/harness.luau       가짜 Roblox 환경
  sim/run.luau           서버 통합 시뮬레이션 (라운드 3번)
  sim/client.luau        클라이언트 UI 실행 점검
```

## 라운드 흐름

```
Waiting      사람 1명 이상 → 20초(Studio 8초), 10명이면 즉시
Preparing    참가자 등록, 시간대·소품 배치 선택, 보물 33개(꽝 3 포함) 선정, 봇 생성, 출발선 배치, 이동 제한
Countdown    10초. 보물 정보 안 보냄
Playing      180초. 이동 허용, 반경 노출 시작. 150초에 반짝 쪽지 3개 (FinalEvent)
Ending       4초. 획득 차단, 이동 제한
Results      15초. 순위·우승 판정, 결과 화면, 기록 저장
Intermission 5초. 봇·보물 정리, 대기실 복귀
```
라운드 중 사람이 0명이 되면 즉시 정리하고 Waiting.

## 보물 획득 흐름

1. 서버 VisibilityService가 참가자 주변 60스터드 안의 보물만 `TreasureVisible`로 보냄
2. 클라이언트가 로컬로 그리고 근접 반응, 5스터드 안이면 줍기 버튼
3. 줍기 → `RequestPickup(보물 ID)`
4. 서버: 인자 검사 → 초당 5회 제한 → 참가자 확인 → `TreasureService.tryClaim`
   (Playing 상태, 보물 Available, 수평 거리 ≤ 8, 높이 차 ≤ 6) → yield 없이 Claimed + 점수
5. `TreasureCollected`를 모두에게 (보물 ID, 종류, 획득자 이름. 위치는 보내지 않음)

봇도 4의 `tryClaim`을 그대로 쓴다.

## 보안 (21절)

| 위협 | 대응 |
|---|---|
| 보물 위치 훔쳐보기 | 보물은 Workspace에 없음. 반경 60 안의 것만 그 사람에게만 전송. 후보 지점도 ServerStorage |
| 먼 보물 줍기 | 서버가 자기 기준 위치로 거리 검사. 거부하고 기록 |
| 연타·중복 점수 | 상태 확인과 변경 사이 yield 없음 (원자적). 초당 5회 제한 |
| 잘못된 인자 | 문자열·길이 검사 후 기록 |
| 순간이동·속도 핵 | 1초 간격 위치 샘플로 속도 45 초과 기록 (서버 순간이동 직후 제외) |
| 점수 조작 | 클라이언트는 보물 ID만 보냄. 점수·성공 여부는 서버가 결정 |

모든 기록은 즉시 추방하지 않고 Output에 남긴다 (1, 5, 25, 125회째).

## 다국어 (34절)

- 화면 문구는 코드에 직접 쓰지 않고 `Strings.lua`에 키로 등록한다. 영어(en)는 필수.
- 클라이언트: `Localization.get(key)`, `Localization.format(key, { seconds = 10 })`
- 서버 → 클라이언트 메시지는 문구가 아니라 키와 값을 보낸다 (예: 보물 종류 → `Treasure.Golden`).
- `tests/strings.spec.luau`가 키 누락, 자리표시자 불일치, 클라이언트 코드의 직접 쓴 한국어를 검사한다.

## 태그와 속성

| 이름 | 종류 | 쓰는 곳 |
|---|---|---|
| `NightLight` | 태그 (Light) | 밤에만 켬 |
| `Trampoline` / `BouncePower` | 태그 / 속성 | 트램펄린 |
| `StartIndex` | 속성 | 출발 위치 순서 |
| `SpawnId`, `Zone` | 속성 (ServerStorage 지점 파트) | 보물 후보 지점 |
| `TimeOfDay` | 속성 (Lighting) | 현재 시간대 |
| `TextKey` | 속성 (TextLabel) | 번역 키 |
| `InRound` | 속성 (Player) | 이번 라운드 참가자인지 |
