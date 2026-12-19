# Treasure Picnic

친구들과 소풍 공원에서 동시에 출발해 3분 동안 숨겨진 쪽지를 찾아 점수를 겨루는 Roblox 실시간 멀티플레이 보물찾기 게임.

- 기획서: [docs/GAME_SPEC.md](docs/GAME_SPEC.md) (v1.2, 확정본. 핵심 규칙은 승인 없이 바꾸지 않는다)
- 작업 순서와 진행 상황: [docs/TASKS.md](docs/TASKS.md)
- 코드 구조: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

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
3. 새 작업을 받을 때는 위쪽 `Current branch`에서 확인할 브랜치를 고르고 `Fetch origin` → `Pull`을 누른다.
   (리뷰 중인 작업은 PR의 브랜치, 합쳐진 작업은 `main`)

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

### Studio 개발 패널

Studio에서 실행하면 화면 왼쪽에 **개발 패널**이 뜬다. 게시된 실제 게임에는 나오지 않는다.

- 시간대: 낮 / 노을 / 밤 전환
- 이동: 대기실 / 출발선 / 안전 지점으로 순간이동

### 맵을 직접 꾸미고 싶을 때

기본 공원과 대기실은 실행할 때 코드(`MapBuilder`)가 만든다. 직접 꾸미려면 편집 모드에서 한 번 실제 파트로 만들어 둔다.

1. Rojo가 연결된 상태에서 Studio 위쪽 **View** 탭 → **Command Bar**를 켠다.
2. 아래 줄을 붙여 넣고 Enter.
   ```lua
   require(game.ServerScriptService.Server.Modules.MapBuilder).build()
   ```
3. `Workspace`에 `Lobby`와 `Maps > PicnicPark`가 생긴다. 도구상자 에셋을 올려 꾸미고 `Ctrl+S`로 저장한다.
   이미 있으면 코드는 새로 만들지 않고 그대로 쓴다.

주의: 공원 안의 나무·바위·덤불·벤치 같은 **소품**은 Task 2의 "소품 배치(Layout)"로 따로 관리한다.
지금은 고정 구조(땅, 길, 연못, 놀이터 등)와 공원 바깥 장식만 꾸미는 것을 권장한다.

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
src/shared/            → ReplicatedStorage.Shared   (설정값, 공용 타입, Remote 이름)
src/server/            → ServerScriptService.Server (서버 시작점, 서비스, 모듈)
src/client/            → StarterPlayerScripts.Client (클라이언트 시작점, 컨트롤러)
docs/                  기획서, 작업 목록, 구조 설명
```
