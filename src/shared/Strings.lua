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

	-- 보물 이름 (4.1절)
	["Treasure.Normal"] = { ko = "일반 쪽지", en = "Paper Note" },
	["Treasure.Golden"] = { ko = "황금 쪽지", en = "Golden Note" },
	["Treasure.Special"] = { ko = "특별 쪽지", en = "Special Note" },
	["Treasure.Event"] = { ko = "반짝 쪽지", en = "Sparkle Note" },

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

	-- Studio 개발 패널 (게시된 게임에는 안 나옴)
	["Dev.Title"] = { ko = "개발 패널", en = "Dev Panel" },
	["Dev.TimeOfDay"] = { ko = "시간대: {value}", en = "Time: {value}" },
	["Dev.TeleportLobby"] = { ko = "이동: 대기실", en = "Go: Lobby" },
	["Dev.TeleportStartLine"] = { ko = "이동: 출발선", en = "Go: Start line" },
	["Dev.TeleportSafeSpawn"] = { ko = "이동: 안전 지점", en = "Go: Safe spawn" },
}

return Strings
