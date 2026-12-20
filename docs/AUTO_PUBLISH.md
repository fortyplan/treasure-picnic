# 자동 게시 (main에 합치면 Roblox에 바로 올라가기)

`main`에 PR을 합치면 GitHub Actions가 테스트(`test`)를 돌리고, 통과하면
`rojo build`로 게임 파일을 만들어 Roblox Open Cloud로 **게시(Publish)** 한다.
휴대폰 Roblox 앱에서 게임을 다시 켜면 새 버전이 나온다 (보통 합친 뒤 5~6분).

- 워크플로: `.github/workflows/publish.yml`
- 수동 실행: GitHub > Actions > publish > **Run workflow**
- Secrets 3개가 없으면 게시를 건너뛴다 (실패하지 않음).

## 한 번만 하는 설정 (PC에서, 약 5분)

### 1. 게임 ID와 장소 ID 찾기
1. https://create.roblox.com/dashboard/creations 에 들어가 게임을 연다.
2. 주소창의 `.../experiences/숫자/...` 에서 **숫자 = 게임 ID (Universe ID)**.
3. 왼쪽 메뉴 **Places** → 장소(시작 장소)를 누르면 주소창 `.../places/숫자/...` 의 **숫자 = 장소 ID (Place ID)**.
   (게임 페이지 `roblox.com/games/숫자/...` 의 숫자도 장소 ID와 같다.)

### 2. API 키 만들기
1. https://create.roblox.com/dashboard/credentials → **Create API Key**.
2. 이름: `github-publish` (아무거나).
3. **Access Permissions** → API System에서 **universe-places** 선택 → **Add API System**.
4. 아래에 생긴 칸에서 게임(Experience) **Treasure Picnic** 선택, Operation **Write** 체크.
5. **Security** → Accepted IP Addresses에 `0.0.0.0/0` 추가 (GitHub 서버 주소는 매번 바뀌어서 필요).
6. Expiration은 비워 두거나 원하는 날짜.
7. **Save & Generate Key** → 나온 키를 **Copy Key** (다시 볼 수 없음. 채팅이나 다른 곳에 붙여넣지 말 것).

### 3. GitHub Secrets 넣기
1. https://github.com/fortyplan/treasure-picnic/settings/secrets/actions
2. **New repository secret** 을 3번 누른다:
   | Name | Secret |
   |---|---|
   | `ROBLOX_API_KEY` | 2번에서 복사한 키 |
   | `ROBLOX_UNIVERSE_ID` | 게임 ID |
   | `ROBLOX_PLACE_ID` | 장소 ID |
3. 확인: Actions > publish > **Run workflow** → 초록색 체크면 성공.
   빨간색이면 로그 맨 아래 한국어 오류 문장을 보면 된다 (키/권한/ID 중 무엇이 틀렸는지 알려 줌).

## 주의: 게시할 때마다 장소 파일 전체가 바뀐다

자동 게시는 **GitHub 코드만으로 만든 장소 파일**로 기존 장소를 통째로 바꾼다.

**없어지는 것** (Studio에서만 만든 것)
- Workspace에 직접 놓은 파트·장식, Baseplate, SpawnLocation
- Studio 명령 바로 미리 구워 둔 `ServerStorage/MapData` (없으면 게임이 시작할 때 코드로 다시 만든다)
- Studio에서 바꾼 Workspace·Lighting 속성 (조명·시간대는 코드 `LightingPresets`가 매 라운드 정하므로 영향 없음)

**그대로 남는 것** (장소 파일이 아니라 게임 설정)
- 게임 이름·설명·아이콘·썸네일, 공개/비공개, 최대 인원, 아바타 설정, 장르, 기기, 현지화, DataStore 저장 기록

지금 게임의 지형·공원·해변·로비·조명은 모두 코드가 실행 중에 만들기 때문에 잃는 것은 없다.
앞으로 Studio에서 직접 꾸민 것을 게임에 넣고 싶으면, 먼저 Claude에게 말해서 코드(또는 Rojo 모델 파일)로 옮겨야 한다.
Studio의 **File > Publish to Roblox** 도 계속 쓸 수 있지만, 다음 자동 게시가 그 내용을 덮어쓴다.

## 되돌리기
Creator Hub > 게임 > Places > 장소 > **Version History** 에서 이전 버전을 골라 **Restore** 하면 된다.
