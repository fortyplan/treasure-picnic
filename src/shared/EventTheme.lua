--!strict
-- EventTheme: 기간 한정 테마(크리스마스 에디션 등)가 지금 켜져 있는지 (기획서 v1.11, 4.8절)
--
-- 테마는 GameConfig의 스위치와 끝나는 시각 두 가지로 정한다.
--   * 스위치를 false로 바꾸면 바로 꺼진다 (다음 서버부터)
--   * 끝나는 시각이 지나면 스위치를 안 바꿔도 새로 여는 서버부터 저절로 평소 맵으로 돌아온다
-- 테마 코드는 따로 모아 두었다 (ChristmasDecor, SantaLook, ChristmasController). 완전히 걷어낼 때는
-- docs/GAME_SPEC.md 4.8절의 "걷어내는 방법"을 따른다.

local GameConfig = require(script.Parent.GameConfig)

local EventTheme = {}

-- 테스트에서 시각을 바꿔 볼 때
EventTheme.now = function(): number
	return os.time()
end

function EventTheme.christmas(): boolean
	if GameConfig.CHRISTMAS_EDITION ~= true then
		return false
	end
	local untilTime = GameConfig.CHRISTMAS_UNTIL
	return untilTime == nil or EventTheme.now() < untilTime
end

return EventTheme
