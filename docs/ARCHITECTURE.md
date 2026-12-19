# 코드 구조 (기획서 15, 16절)

## Rojo 연결

`default.project.json`이 저장소 폴더를 Studio 위치에 연결한다.

| 저장소 | Studio 위치 | 내용 |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | 서버·클라이언트 공용 모듈 |
| `src/server` | `ServerScriptService.Server` | 서버 전용 코드 |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | 클라이언트 코드 |
| (설정) | `Players.CharacterAutoLoads = false` | 캐릭터 생성은 서버가 직접 |

`Workspace`는 Rojo가 관리하지 않는다. Studio에서 꾸민 맵이 Rojo 때문에 지워지지 않게 하기 위해서다.

파일 이름 규칙: `*.server.lua` = Script, `*.client.lua` = LocalScript, 나머지 `*.lua` = ModuleScript.

## 파일 목록

```
src/shared/
  GameConfig.lua         튜닝값 전부 (17절 초기값 + 이동·카메라·개발용 값)
  TreasureConfig.lua     보물 종류별 이름·점수·색·크기
  Types.lua              공용 타입 (RoundState, Treasure, ParticipantRoundData 등)
  RemoteNames.lua        RemoteEvent 이름 목록 (20절)
  Remotes.lua            서버: Remote 생성 / 클라이언트: Remote 가져오기
  Strings.lua            화면 문구 번역 표 (ko, en)
  Localization.lua       플레이어 언어로 문구 가져오기, {자리표시자} 채우기

src/server/
  ServerMain.server.lua  서버 시작점. Remotes → Map → Player → Dev 순서로 초기화
  Services/
    MapService.lua       맵 준비, 시간대 적용, 출발 위치·안전 지점·대기실 스폰 조회
    PlayerService.lua    캐릭터 생성, 이동값, 카메라 줌, 충돌 그룹, 순간이동
    DevService.lua       Studio 전용 명령 (시간대, 순간이동)
  Modules/
    MapBuilder.lua       공원·대기실 골격을 파트로 생성 (이미 있으면 건너뜀)
    LightingPresets.lua  낮·노을·밤 조명값

src/client/
  ClientMain.client.lua  클라이언트 시작점
  Controllers/
    LocalizationController.lua  TextKey 속성이 달린 월드 텍스트 번역
    CoreGuiController.lua   리셋 버튼 끄기
    LobbyController.lua     트램펄린 튕기기
    DevPanelController.lua  Studio 전용 개발 패널
```

## 실행 순서

서버
1. `Remotes.init()`: `ReplicatedStorage.Remotes` 폴더와 RemoteEvent 생성
2. `MapService.init()`: 템플릿 Baseplate·SpawnLocation 정리 → `MapBuilder.build()` → 무작위 시간대
3. `PlayerService.init()`: 충돌 그룹 등록, 접속한 플레이어의 캐릭터를 대기실에서 생성
4. `DevService.init()`: Studio일 때만 DevCommand 처리

클라이언트
1. `LocalizationController`: 표지판 등 월드 텍스트를 플레이어 언어로
2. `CoreGuiController`: 리셋 버튼 끄기 (실패 시 재시도)
3. `LobbyController`: "Trampoline" 태그 파트에 튕기기 연결
4. `DevPanelController`: Studio일 때만 패널 생성

## 맵 좌표

- 공원: 중심 (0, 0, 0), 300 x 300 스터드, 바닥 윗면 y = 0
- 구역(6): Pond(-75, -65), Playground(75, -65), Hill(0, -115), Picnic(-75, 60), Flowers(75, 60), Camp(-125, -10)
- 출발선: z = 120, 출발 위치 10개는 z = 124에 5스터드 간격, 공원 쪽(-Z)을 바라봄
- 안전 지점: (0, 0.6, 135)
- 대기실: 중심 (0, 0, 450), 140 x 140. 공원 경계에서 약 240스터드 떨어져 있어 보물 표시 반경(60)에 걸리지 않음

```
Workspace
  Lobby/            Floor, LobbySpawn, Sign, Trampolines/, ObstacleCourse/, Slide/, Boundary/
  Maps/PicnicPark/
    Geometry/       Ground, PathNorthSouth, PathEastWest, Pond/, Playground/, Hill/,
                    Picnic/, Flowers/, Camp/, Lamps/, OuterTrees/, OuterGround
    Boundary/       보이지 않는 벽(높이 80) + 낮은 울타리
    StartLine/      Stripe, Arch, Banner, StartPositions/Start01..10, SafeSpawn
    FixedSpawnPoints/  (Task 2)
```

## 태그와 속성

| 이름 | 종류 | 쓰는 곳 |
|---|---|---|
| `NightLight` | 태그 (Light) | MapService가 밤에만 켬 |
| `Trampoline` | 태그 (BasePart) | LobbyController가 튕김 |
| `BouncePower` | 속성 (number) | 트램펄린 튕기는 속도 |
| `StartIndex` | 속성 (number) | 출발 위치 순서 |
| `TextKey` | 속성 (TextLabel) | 번역 키. LocalizationController가 Text를 바꿈 |
| `TimeOfDay` | 속성 (Lighting) | 현재 시간대. 클라이언트 UI가 읽음 |

## 서버·클라이언트 역할 원칙 (16절)

- 라운드, 보물 위치, 획득 판정, 점수, 저장은 서버만 한다.
- 클라이언트는 화면 표시, 효과, 입력만 한다.
- 클라이언트가 보낸 값(점수, 위치, 성공 여부)은 믿지 않는다. 보물 줍기 요청은 보물 ID만 받는다.
- 활성 보물은 Workspace에 두지 않는다. 서버가 60스터드 안의 보물만 각 플레이어에게 알려준다 (Task 2).

## 앞으로 추가될 서비스 (계획)

| 서비스/컨트롤러 | Task |
|---|---|
| TreasureService, VisibilityService, 소품 배치(Layout) | 2 |
| PickupController, TreasureFeedbackController, TreasureRenderController, AudioController, AntiExploit | 3 |
| RoundService, SpawnService, UIController(LobbyGui, GameGui) | 4 |
| BotService | 5 |
| (TreasureService 확장) 반짝 쪽지 | 6 |
| ScoreService, DataService, ResultGui, CollectionGui | 7 |

## 다국어 (기획서 34절)

- 화면 문구는 코드에 직접 쓰지 않고 `Strings.lua`에 키로 등록한다. 영어(en)는 필수.
- 클라이언트: `Localization.get(key)`, `Localization.format(key, { seconds = 10 })`
- 서버 → 클라이언트 메시지는 문구가 아니라 키와 값을 보낸다.
- Studio에서 영어 화면 확인: 클라이언트 코드에서 `Localization.setLanguage("en")` 또는 Studio 설정의 언어 변경.
