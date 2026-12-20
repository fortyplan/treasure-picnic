--!strict
-- Strings: 화면에 나오는 모든 문구의 번역 표 (다국어 지원, 기획서 34절)
--
-- 규칙
--   * 플레이어가 보는 문구는 코드에 직접 쓰지 않고 여기 키로 등록한다.
--   * 서버는 문구 대신 키(와 값)를 보낸다. 번역은 각 클라이언트가 자기 언어로 한다.
--   * 모든 키에 en(영어)은 반드시 있어야 한다. 다른 언어가 없으면 영어로 보인다.
--   * {name} 같은 자리표시자는 Localization.format으로 채운다.
--
-- 지원 언어 (MVP): ko(한국어), en(영어). 언어를 추가하려면 각 항목에 새 언어 키를 넣는다.

local Strings: { [string]: { [string]: string } } = {
	-- 월드 표지판
	["Sign.StartLine"] = { ko = "출발선", en = "START" },
	["Sign.Lobby"] = { ko = "Treasure Picnic 대기실", en = "Treasure Picnic Lobby" },

	-- 시간대
	["TimeOfDay.Day"] = { ko = "낮", en = "Day" },
	["TimeOfDay.Sunset"] = { ko = "노을", en = "Sunset" },
	["TimeOfDay.Night"] = { ko = "밤", en = "Night" },

	-- 맵 이름 (기획서 v1.4: 매 판 무작위)
	["Map.PicnicPark"] = { ko = "소풍 공원", en = "Picnic Park" },
	["Map.SunnyBeach"] = { ko = "햇살 해변", en = "Sunny Beach" },
	["Map.Announce"] = { ko = "이번 맵은 {map}! 곧 출발해요!", en = "{map}! Get ready!" },

	-- 보물 이름 (4.1절)
	["Treasure.Normal"] = { ko = "일반 쪽지", en = "Paper Note" },
	["Treasure.Golden"] = { ko = "황금 쪽지", en = "Golden Note" },
	["Treasure.Special"] = { ko = "특별 쪽지", en = "Special Note" },
	["Treasure.Event"] = { ko = "반짝 쪽지", en = "Sparkle Note" },
	["Treasure.Dud"] = { ko = "꽝 쪽지", en = "Dud Note" },

	-- 줍기 (6.2절)
	["Pickup.Button"] = { ko = "줍기", en = "Pick up" },

	-- 이벤트 (9.2절)
	["Event.FinalStart"] = {
		ko = "마지막 30초! 반짝 쪽지가 나타났어요!",
		en = "Last 30 seconds! Sparkle Notes appeared!",
	},

	-- 대기실 (3.5절)
	["Lobby.NextRound"] = { ko = "다음 라운드까지 {seconds}초", en = "Next round in {seconds}s" },
	["Lobby.Players"] = { ko = "참가 인원 {count}명", en = "Players: {count}" },

	-- 공용 표기 (8.1절)
	["Common.BotTag"] = { ko = "[BOT]", en = "[BOT]" },

	-- 대기실 추가
	["Lobby.WaitingForPlayers"] = { ko = "다른 플레이어를 기다리는 중", en = "Waiting for players" },
	["Lobby.RoundInProgress"] = {
		ko = "라운드 진행 중이에요. 다음 라운드에 참가해요",
		en = "A round is in progress. You'll join the next one",
	},
	["Lobby.Preparing"] = { ko = "라운드 준비 중...", en = "Getting ready..." },

	-- 라운드 진행 화면 (11.1절)
	["HUD.Score"] = { ko = "점수 {score}", en = "Score {score}" },
	["HUD.Count"] = { ko = "보물 {count}개", en = "Notes {count}" },
	["HUD.Rank"] = { ko = "{rank}위 / {total}명", en = "#{rank} of {total}" },
	["HUD.Standings"] = { ko = "순위", en = "Ranking" },
	["HUD.Points"] = { ko = "{score}점", en = "{score} pts" },
	["State.Countdown"] = { ko = "곧 출발해요!", en = "Get ready!" },
	["State.Go"] = { ko = "출발!", en = "Go!" },
	["State.Ending"] = { ko = "그만! 라운드 종료", en = "Time's up!" },

	-- 획득 (6.5절)
	["Collect.Popup"] = { ko = "+{score}", en = "+{score}" },
	["Collect.You"] = { ko = "{treasure} 획득!", en = "Got a {treasure}!" },
	["Collect.Dud"] = { ko = "꽝! 다음 기회에~", en = "Oops, a dud! Better luck next time~" },
	["Collect.SpecialAnnounce"] = {
		ko = "{name}님이 특별 쪽지를 찾았어요!",
		en = "{name} found the Special Note!",
	},

	-- 결과 화면 (10.4절)
	["Result.Title"] = { ko = "라운드 결과", en = "Round Results" },
	["Result.Rank"] = { ko = "순위", en = "Rank" },
	["Result.Name"] = { ko = "이름", en = "Name" },
	["Result.Score"] = { ko = "점수", en = "Score" },
	["Result.Count"] = { ko = "보물", en = "Notes" },
	["Result.Detail"] = {
		ko = "일반 {normal} · 황금 {golden} · 특별 {special} · 반짝 {event}",
		en = "Paper {normal} · Gold {golden} · Special {special} · Sparkle {event}",
	},
	["Result.Winner"] = { ko = "우승", en = "Winner" },
	["Result.You"] = { ko = "나", en = "You" },
	["Result.NoWinBot"] = {
		ko = "봇이 1위예요. 이번 라운드는 우승 기록이 없어요",
		en = "A bot took first place. No win recorded this round",
	},
	["Result.NoWinFewHumans"] = {
		ko = "사람이 2명 이상일 때만 우승이 기록돼요",
		en = "Wins are recorded only with 2 or more players",
	},
	["Result.Close"] = { ko = "닫기", en = "Close" },

	-- 기록과 도감 (12절)
	["Record.Button"] = { ko = "기록", en = "Records" },
	["Record.Title"] = { ko = "내 기록", en = "My Records" },
	["Record.Rounds"] = { ko = "플레이한 라운드", en = "Rounds played" },
	["Record.Wins"] = { ko = "우승", en = "Wins" },
	["Record.Best"] = { ko = "최고 점수", en = "Best score" },
	["Record.Total"] = { ko = "찾은 보물", en = "Notes found" },
	["Collection.Title"] = { ko = "보물 도감", en = "Treasure Book" },
	["Collection.Found"] = { ko = "{count}개 발견", en = "Found {count}" },
	["Collection.NotYet"] = { ko = "아직 못 찾았어요", en = "Not found yet" },
	["Common.Close"] = { ko = "닫기", en = "Close" },

	-- Studio 개발 패널 (게시된 게임에는 안 나옴)
	["Dev.SkipStage"] = { ko = "단계 건너뛰기", en = "Skip stage" },
	["Dev.Title"] = { ko = "개발 패널", en = "Dev Panel" },
	["Dev.TimeOfDay"] = { ko = "시간대: {value}", en = "Time: {value}" },
	["Dev.TeleportLobby"] = { ko = "이동: 대기실", en = "Go: Lobby" },
	["Dev.TeleportStartLine"] = { ko = "이동: 출발선", en = "Go: Start line" },
	["Dev.TeleportSafeSpawn"] = { ko = "이동: 안전 지점", en = "Go: Safe spawn" },
	["Dev.Map"] = { ko = "맵: {value}", en = "Map: {value}" },
	["Dev.NextMap"] = { ko = "다음 판: {map}", en = "Next: {map}" },
}

return Strings
