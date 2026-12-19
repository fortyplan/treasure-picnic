# 출시 준비 체크리스트 (기획서 Task 8)

## 1. Studio 게임 설정

- [ ] `File > Publish to Roblox`로 게시
- [ ] Game Settings > Places: 최대 인원 **10명** (3.3절)
- [ ] Game Settings > Security: **Enable Studio Access to API Services** 켜기 (Studio에서 저장 테스트할 때)
- [ ] Game Settings > Avatar: 아바타 종류 R15 권장 (봇도 R15)
- [ ] Game Settings > Basic Info: 장르, 기기(컴퓨터·휴대폰·태블릿) 선택

## 2. 현지화 (34절)

- [ ] Creator Hub > 게임 > Localization: 기본 언어 영어, 한국어 추가
- [ ] 게임 이름·설명을 영어·한국어로 각각 등록
- [ ] **자동 번역(Automatic Translation)은 끄거나 검토** — 화면 문구는 `Strings.lua`가 직접 번역한다
- [ ] 영어 설정 계정으로 접속해서 모든 화면을 한 번씩 확인 (글자 넘침, 빠진 번역)

## 3. 소리와 그림

- [ ] `src/shared/AudioConfig.lua`의 임시 소리를 도구상자 소리로 교체 (종소리, 획득 4종, 이벤트, 카운트다운)
- [ ] 아이콘(512x512), 썸네일(1920x1080) 준비
- [ ] 공원 꾸미기: Studio 명령 바에서 `MapBuilder.build()`, `LayoutBuilder.build()`로 파트를 만들어 둔 뒤 꾸미기 (README 참고)

## 4. 실제 플레이 테스트 (25절)

- [ ] 혼자 접속: 20초 뒤 봇 9명과 시작
- [ ] 2명, 5명, 10명 (친구 도움 또는 Team Test)
- [ ] 모바일 실기기: 줍기 버튼과 점프 버튼이 겹치지 않는지, 순위표가 화면을 가리지 않는지
- [ ] 저성능 기기에서 프레임 (봇 9명 + 보물 반짝임)
- [ ] 재접속 후 기록·도감 복원
- [ ] 봇만 상대로 1위 → 우승 기록 안 됨
- [ ] 서버 Output에 `[AntiExploit]` 기록이 정상 플레이에서 나오지 않는지 (나오면 값 조정)

## 5. 운영

- [ ] Roblox 경험 설문(연령 등급) 작성
- [ ] 개인정보·커뮤니티 규칙 확인
- [ ] 첫 주 지표 확인: 첫 라운드 완료율, 두 번째 라운드 참여율, 평균 플레이 시간, 다음 날 재방문율 (PART 12)
- [ ] 봇 실력 조정: 사람이 자주 1위를 하는지 (`GameConfig.BOT`)
