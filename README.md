# Treasure Picnic

친구들과 소풍 공원이나 햇살 해변에서 동시에 출발해 3분 동안 숨겨진 쪽지를 찾아 점수를 겨루는 Roblox 실시간 멀티플레이 보물찾기 게임.

- 기획서: [docs/GAME_SPEC.md](docs/GAME_SPEC.md) (v1.2, 확정본. 핵심 규칙은 승인 없이 바꾸지 않는다)
- 작업 순서와 진행 상황: [docs/TASKS.md](docs/TASKS.md)
- 코드 구조: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 출시 준비: [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md)
- 자동 게시 (main에 합치면 Roblox에 게시): [docs/AUTO_PUBLISH.md](docs/AUTO_PUBLISH.md)

현재 상태: Task 1~8 코드 완료. Studio 밖 자동 검증(단위 테스트, 서버 시뮬레이션, UI 실행 점검)은 통과했고,
Studio에서 직접 확인할 항목은 [docs/TASKS.md](docs/TASKS.md)에 정리했다.

코드는 이 저장소(`src/`)가 기준이고, [Rojo](https://rojo.space)가 Roblox Studio에 실시간으로 연결해 준다.
place 파일(`.rbxl`)은 저장소에 올리지 않는다.

---

## 처음 한 번: Windows PC 준비하기

### 1. Roblox Studio 설치

1. https://create.roblox.com 에 접속해 로그인한다.
2. "Studio 다운로드"(Download Studio)를 눌러 설치하고 로그인한다.

### 2. 저장소를 PC로 받기 (GitHub Desktop)

1. https://desktop.github.com 에서 GitHub Desktop을 설치하고 GitHub 계정으로 로그인한다.
2. `File > Clone repository`에서 `fortyplan/treasure-picnic`을 고른다.
   저장 위치는 예를 들어 `C:\Users\<내 이름>\Documents\GitHub\treasure-picnic`.
3. 위쪽 `Current branch`가 `main`인지 확인한다. 새 코드를 받을 때는 `Fetch origin` → `Pull origin`을 누른다.
   (아직 합치지 않은 PR을 미리 보고 싶을 때만 `Current branch`에서 그 PR의 브랜치를 고른다)

### 3. Rojo 설치 (Rokit 사용)

Rokit은 이 프로젝트가 쓰는 Rojo 버전(`rokit.toml`)을 그대로 설치해 주는 도구다.

1. 시작 메뉴에서 **PowerShell**을 연다.
2. 아래 한 줄을 붙여 넣고 Enter. (Rokit 설치)
   ```powershell
   Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
   ```
3. PowerShell 창을 **닫고 새로 연다.** (새로 설치한 명령을 인식하게)
4. 저장소 폴더로 이동한다. (경로는 2단계에서 정한 위치)
   ```powershell
   cd $HOME\Documents\GitHub\treasure-picnic
   ```
5. Rojo를 설치한다. 처음에 신뢰 여부를 물으면 `y`.
   ```powershell
   rokit install
   ```
6. Studio용 Rojo 플러그인을 설치한다. (Studio가 열려 있으면 닫았다가 다시 연다)
   ```powershell
   rojo plugin install
   ```

### 4. Studio에서 쓸 place 파일 만들기

1. Studio를 열고 **Baseplate** 템플릿으로 새 장소를 만든다.
2. 오른쪽 Explorer의 `Workspace` 안에서 `Baseplate`와 `SpawnLocation`을 지운다.
   (안 지워도 실행할 때 코드가 알아서 치우지만, 지워 두면 깔끔하다)
3. `File > Save to File As...`로 저장소 **밖**의 폴더에 저장한다. 예: `Documents\TreasurePicnic.rbxl`
4. 나중에 저장 기능(Task 7)을 테스트할 때는 `File > Publish to Roblox`로 게시하고,
   `Game Settings > Security`에서 **Enable Studio Access to API Services**를 켠다. 지금은 필요 없다.
5. `Game Settings > Places`(또는 게시 후 Creator Hub)에서 최대 인원을 **10명**으로 맞춘다. (기획서 3.3절)

---

## 매번: 코드 연결하고 테스트하기

1. PowerShell에서 저장소 폴더로 가서 Rojo 서버를 켠다. 이 창은 테스트하는 동안 열어 둔다.
   ```powershell
   cd $HOME\Documents\GitHub\treasure-picnic
   rojo serve
   ```
   `Rojo server listening` 문구가 나오면 준비된 것이다.
2. Studio에서 `TreasurePicnic.rbxl`을 열고, 위쪽 **Plugins** 탭 → **Rojo** → **Connect**.
   연결되면 Explorer에 아래가 생긴다.
   - `ReplicatedStorage > Shared`
   - `ServerScriptService > Server`
   - `StarterPlayer > StarterPlayerScripts > Client`
3. 혼자 테스트: 위쪽 **Test** 탭(또는 Home) → **Play** (F5).
4. 여러 명 테스트: **Test** 탭 → Clients and Servers 영역에서 인원을 2로 두고 **Start**.
   서버 창 1개와 플레이어 창 2개가 뜬다. 끝낼 때는 **Cleanup**.
5. 끝나면 Studio에서 `Ctrl+S`로 place 파일을 저장한다. 코드는 저장소에 있으니 place 파일에는 맵 꾸미기만 남는다.

GitHub Desktop에서 새 코드를 Pull하면, `rojo serve`가 켜져 있는 동안 Studio에 바로 반영된다.

### 한 판의 흐름

Play를 누르면 대기실에서 시작한다. Studio에서는 8초(실서버 20초) 뒤 봇 9명과 함께 출발선으로 옮겨지고,
10초 카운트다운 뒤 3분 동안 보물을 찾는다. 가까이 가면 화면 가장자리가 빛나고, 5스터드 안이면 **줍기** 버튼(또는 E 키)이 나온다.
쪽지 중 3개는 꽝(0점)이라 주워 봐야 안다. 마지막 30초에는 반짝 쪽지 3개가 나타난다. 끝나면 결과 화면을 보여주고 대기실로 돌아간다.

### Studio 개발 패널

Studio에서 실행하면 화면 왼쪽에 **개발 패널**이 뜬다. 게시된 실제 게임에는 나오지 않는다.

- 시간대: 낮 / 노을 / 밤 전환
- 이동: 대기실 / 출발선 / 안전 지점으로 순간이동
- 단계 건너뛰기: 대기 시간, 카운트다운, 3분 라운드를 바로 끝냄 (결과 화면 빨리 보기)

### 맵을 직접 꾸미고 싶을 때

맵은 2개(소풍 공원 `PicnicPark`, 햇살 해변 `SunnyBeach`)이고 라운드마다 무작위로 하나가 고정된다.
대기실과 두 맵은 실행할 때 코드(`MapRegistry`)가 만든다. 직접 꾸미려면 편집 모드에서 한 번 실제 파트로 만들어 둔다.

> 주의: 자동 게시를 켜 두면 Studio에서만 꾸민 것은 다음 게시 때 사라진다. 꾸민 것을 게임에 넣으려면 코드로 옮겨야 한다 ([docs/AUTO_PUBLISH.md](docs/AUTO_PUBLISH.md)).

1. Rojo가 연결된 상태에서 Studio 위쪽 **View** 탭 → **Command Bar**를 켠다.
2. 아래 줄을 붙여 넣고 Enter.
   ```lua
   require(game.ServerScriptService.Server.Modules.MapRegistry).buildAll()
   ```
3. `Workspace`에 `Lobby`, `Maps > PicnicPark`, `Maps > SunnyBeach`가 생기고, 언덕·물·모래·길은 `Workspace > Terrain`(지형)에 그려진다. 해변은 공원 동쪽 1200스터드 떨어진 곳에 있다. 도구상자 에셋을 올려 꾸미고 `Ctrl+S`로 저장한다.
   이미 있으면 코드는 새로 만들지 않고 그대로 쓴다. 단, 코드가 만든 예전 버전 맵(평평한 300×300 맵)은 실행할 때 자동으로 지우고 새 지형으로 다시 만든다.
   지형은 Studio의 **Terrain Editor**(Home 탭 → Editor)로 직접 다듬을 수 있다. 쪽지는 실제 지형 표면에 맞춰 놓이지만, 숨는 자리 위치 자체는 코드(`MapLayout.lua`, `BeachLayout.lua`)가 정하므로 언덕이나 연못을 크게 옮기면 쪽지가 물속이나 비탈에 놓일 수 있다.

맵 안의 나무·바위·파라솔 같은 **소품**은 맵마다 "소품 배치(Layout) 1~4"로 따로 관리하고 라운드마다 바뀐다.
소품 배치와 보물 후보 지점도 같은 방법으로 파트로 만들 수 있다.

```lua
require(game.ServerScriptService.Server.Modules.LayoutBuilder).buildAll()
```

`ServerStorage > MapData > (맵 이름) > Layouts > Layout1~4 > Props`가 소품, `SpawnPoints`가 그 배치에서만 쓰는 보물 후보 지점이다.
소품을 옮기면 근처 후보 지점(작은 투명 파트)도 같이 옮겨 주세요. 고정 후보 지점은 `ServerStorage > MapData > (맵 이름) > Fixed`.

예전 버전에서 만들어 저장한 `ServerStorage > Layouts`, `ServerStorage > TreasureSpawns`는 더 이상 쓰지 않으니 지워도 된다.

맵을 하나 더 넣으려면 `BeachLayout.lua`(좌표·후보 지점)와 `BeachBuilder.lua`(지형)를 본떠 두 파일을 만들고 `MapRegistry.lua` 목록에 한 줄 추가한다.
개발 패널의 "다음 판: (맵 이름)" 버튼으로 다음 라운드 맵을 정해서 확인할 수 있다.

### 자주 바꾸게 될 값

- 시간, 거리, 봇 실력: `src/shared/GameConfig.lua`
- 보물 색·크기: `src/shared/TreasureConfig.lua`
- 화면 문구(한국어·영어): `src/shared/Strings.lua`
- 효과음: `src/shared/AudioConfig.lua` (지금은 Roblox 내장 소리를 임시로 씀)

---

## 자동 테스트 (Studio 없이)

`rokit install`을 하면 Lune과 StyLua도 같이 설치된다. 저장소 폴더에서:

```powershell
mkdir build   # 처음 한 번
rojo build -o build/sim.rbxlx
lune run tests/run.luau
lune run tests/sim/run.luau build/sim.rbxlx
lune run tests/sim/client.luau build/sim.rbxlx
```

- `tests/run.luau`: 보물 배치, 순위, 저장 기록, 번역 표 등 순수 로직 단위 테스트
- `tests/sim/run.luau`: 가짜 Roblox 환경에서 서버를 실제로 돌려 라운드 3번을 진행해 보는 통합 테스트
- `tests/sim/client.luau`: 클라이언트 화면 코드를 실행해서 오류가 없는지 점검

GitHub에 올릴 때마다 같은 검사가 자동으로 돈다. 물리, 화면 모양, 소리는 Studio에서 직접 봐야 한다.

---

## 문제가 생겼을 때

| 증상 | 해결 |
|---|---|
| `rokit`/`rojo`를 찾을 수 없다고 나옴 | PowerShell 창을 닫고 새로 열기. 그래도 안 되면 PC 재시작 |
| Studio에 Rojo 탭이 없음 | Studio를 닫은 뒤 `rojo plugin install`을 다시 실행하고 Studio 재시작 |
| Connect가 실패함 | `rojo serve` 창이 열려 있는지, 저장소 폴더에서 실행했는지 확인 |
| 실행하면 공중에서 떨어짐 / 캐릭터가 안 나옴 | Output 창(View > Output)의 빨간 글씨를 복사해서 알려주기 |
| 버전이 안 맞는다는 경고 | `rokit install`과 `rojo plugin install`을 다시 실행 |

## 폴더 구조 요약

```
default.project.json   Rojo 설정 (src 폴더 → Studio 위치 연결)
rokit.toml             Rojo 버전 고정
src/shared/            → ReplicatedStorage.Shared   (설정값, 번역 표, 순위 계산, Remote 이름)
src/server/            → ServerScriptService.Server (서버 시작점, 서비스, 모듈)
src/client/            → StarterPlayerScripts.Client (클라이언트 시작점, 컨트롤러)
docs/                  기획서, 작업 목록, 구조 설명, 출시 체크리스트
tests/                 자동 테스트 (Lune)
```
