--!strict
-- BotSkill: 봇 실력 나누기와 라이벌 세기 조절 (순수 로직, 기획서 8.3절)
--
--   * 판마다 라이벌·보통·느긋한 봇을 섞는다. 누가 라이벌인지는 무작위
--   * 라이벌 세기(0~1)는 그 판에 있는 사람들의 최근 성적으로 정하고, 경기 중에는 바꾸지 않는다
--   * 실력은 시야·반응·속도·부지런함만 바꾼다. 숨은 쪽지 위치는 어떤 봇도 모른다

export type Skill = {
	SIGHT_RADIUS: number,
	REACTION_DELAY_MIN: number,
	REACTION_DELAY_MAX: number,
	SPEED_RATIO: number,
	WANDER_RANDOMNESS: number,
	EXPLORE: number,
	SEARCH_CHANCE: number,
	SEARCH_SECONDS: number,
}

export type RosterEntry = { tier: string, skill: Skill }

local BotSkill = {}

-- a와 b 사이 (t = 0이면 a, 1이면 b)
function BotSkill.blend(a: Skill, b: Skill, t: number): Skill
	local result = {}
	for key, value in a :: any do
		result[key] = value + ((b :: any)[key] - value) * t
	end
	return result :: any
end

-- 이번 판 라이벌 세기: 참가한 사람들의 평균. 처음 온 사람은 0으로 센다
function BotSkill.roundLevel(levels: { number }): number
	if #levels == 0 then
		return 0
	end
	local sum = 0
	for _, level in levels do
		sum += level
	end
	return sum / #levels
end

-- 봇 count명의 실력을 무작위 순서로 정한다. random()은 0 이상 1 미만
function BotSkill.roster(count: number, level: number, bot: any, random: () -> number): { RosterEntry }
	local function share(range: { number }): number
		local ofNine = range[1] + math.floor(random() * (range[2] - range[1] + 1))
		return math.floor(ofNine * count / 9 + 0.5)
	end
	local most = bot.RIVALS[2]
	local rivals = share(if level >= bot.FULL_RIVALS_LEVEL then { most, most } else bot.RIVALS)
	local relaxed = math.min(share(bot.RELAXED), count - rivals)
	local roster: { RosterEntry } = {}
	for i = 1, count do
		if i <= rivals then
			-- 그날 컨디션: 라이벌마다 조금 세지거나 약해진다
			local condition = (random() * 2 - 1) * bot.CONDITION
			local t = math.clamp(level + condition, 0, 1)
			table.insert(roster, {
				tier = "Rival",
				skill = BotSkill.blend(bot.SKILLS.RivalMin, bot.SKILLS.RivalMax, t),
			})
		elseif i <= rivals + relaxed then
			table.insert(roster, { tier = "Relaxed", skill = bot.SKILLS.Relaxed })
		else
			table.insert(roster, { tier = "Normal", skill = bot.SKILLS.Normal })
		end
	end
	for i = #roster, 2, -1 do
		local j = 1 + math.floor(random() * i)
		roster[i], roster[j] = roster[j], roster[i]
	end
	return roster
end

-- 판이 끝난 뒤 이 사람의 다음 라이벌 세기
--   botsAbove: 이 사람보다 순위가 높은 봇 수
--   score, bestBotScore: 이 사람과 가장 잘한 봇의 점수. 크게 이길수록 많이 오른다
function BotSkill.nextLevel(level: number, botsAbove: number, score: number, bestBotScore: number, bot: any): number
	local step = bot.LEVEL_STEP
	local gap = if score > 0 then (score - bestBotScore) / score else 0
	local lead = math.clamp((gap - step.LEAD_FROM) / (step.LEAD_FULL - step.LEAD_FROM), 0, 1)
	local change = if botsAbove == 0
		then step.FIRST + step.LEAD * lead
		elseif botsAbove <= 2 then step.TOP3
		else step.BELOW
	return math.clamp(level + change, 0, 1)
end

return BotSkill
