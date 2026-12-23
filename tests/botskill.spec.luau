local BotSkill = T.load("src/server/Modules/BotSkill")
local RecordSchema = T.load("src/server/Modules/RecordSchema")
local GameConfig = T.load("src/shared/GameConfig")
local BOT = GameConfig.BOT

local function countTiers(roster)
	local n = { Rival = 0, Normal = 0, Relaxed = 0 }
	for _, entry in roster do
		n[entry.tier] += 1
	end
	return n
end

T.describe("봇 실력 나누기", function()
	T.it("봇 9명이면 라이벌 2~3, 느긋한 봇 2~3, 나머지 보통", function()
		for _ = 1, 200 do
			local n = countTiers(BotSkill.roster(9, 0.5, BOT, math.random))
			T.ok(n.Rival >= 2 and n.Rival <= 3, "라이벌 " .. n.Rival)
			T.ok(n.Relaxed >= 2 and n.Relaxed <= 3, "느긋한 봇 " .. n.Relaxed)
			T.eq(n.Rival + n.Relaxed + n.Normal, 9)
		end
	end)
	T.it("봇이 몇 명이든 인원이 맞다", function()
		for count = 0, 9 do
			for _ = 1, 50 do
				local roster = BotSkill.roster(count, 1, BOT, math.random)
				T.eq(#roster, count)
				T.ok(countTiers(roster).Rival <= 3, "라이벌이 너무 많음")
			end
		end
	end)
	T.it("어떤 봇도 사람보다 빠르거나 빨리 뒤지지 않는다", function()
		for _, level in { 0, 0.5, 1 } do
			for _ = 1, 50 do
				for _, entry in BotSkill.roster(9, level, BOT, math.random) do
					T.ok(entry.skill.SPEED_RATIO <= 1, "속도")
					T.ok(entry.skill.SEARCH_SECONDS > GameConfig.SEARCH.SECONDS, "뒤지는 시간")
					T.ok(entry.skill.SIGHT_RADIUS <= GameConfig.VISIBILITY_RADIUS, "시야")
				end
			end
		end
	end)
	T.it("모든 실력에 같은 항목이 있다", function()
		for name, skill in BOT.SKILLS do
			for key in BOT.SKILLS.Normal do
				T.eq(type(skill[key]), "number", name .. "." .. key)
			end
		end
	end)
end)

T.describe("라이벌 세기", function()
	T.it("이기면 오르고 지면 내리며 0~1을 벗어나지 않는다", function()
		T.ok(BotSkill.nextLevel(0.5, 0, 100, 90, BOT) > 0.5, "1등")
		T.ok(BotSkill.nextLevel(0.5, 2, 80, 90, BOT) < 0.5, "3등")
		T.ok(
			BotSkill.nextLevel(0.5, 3, 80, 90, BOT) < BotSkill.nextLevel(0.5, 2, 80, 90, BOT),
			"4등은 더 내려간다"
		)
		T.eq(BotSkill.nextLevel(1, 0, 100, 0, BOT), 1)
		T.eq(BotSkill.nextLevel(0, 9, 10, 90, BOT), 0)
	end)
	T.it("크게 이기면 훨씬 많이 오른다", function()
		local function up(best)
			return BotSkill.nextLevel(0, 0, 100, best, BOT)
		end
		T.eq(up(90), BOT.LEVEL_STEP.FIRST, "아슬아슬한 1등")
		T.ok(up(55) > up(90) and up(30) > up(55), "점수 차가 클수록")
		T.ok(up(30) >= 0.45, "두 판이면 가장 센 단계 근처")
		T.ok(up(0) <= BOT.LEVEL_STEP.FIRST + BOT.LEVEL_STEP.LEAD + 1e-9, "상한")
		T.eq(BotSkill.nextLevel(0, 0, 0, 0, BOT), BOT.LEVEL_STEP.FIRST, "0점이어도 오류 없음")
	end)
	T.it("세기가 높으면 라이벌은 항상 3명", function()
		for _ = 1, 50 do
			T.eq(countTiers(BotSkill.roster(9, 1, BOT, math.random)).Rival, 3)
		end
	end)
	T.it("여러 명이면 평균, 아무도 없으면 0", function()
		T.eq(BotSkill.roundLevel({}), 0)
		T.eq(BotSkill.roundLevel({ 1, 0 }), 0.5)
	end)
	T.it("기록에는 가장 최근 세기만 남고, 옛 기록은 0에서 시작한다", function()
		T.eq(RecordSchema.migrate({ roundsPlayed = 5 }).rivalLevel, 0)
		T.eq(RecordSchema.migrate({ rivalLevel = 9 }).rivalLevel, 1)
		T.eq(RecordSchema.migrate({ rivalLevel = 0 / 0 }).rivalLevel, 0)
		local a, b = RecordSchema.emptyDelta(), RecordSchema.emptyDelta()
		a.rivalLevel = 0.4
		T.eq(RecordSchema.mergeDelta(a, b).rivalLevel, 0.4)
		b.rivalLevel = 0
		local merged = RecordSchema.mergeDelta(a, b)
		T.eq(merged.rivalLevel, 0)
		T.eq(RecordSchema.apply({ rivalLevel = 0.7 }, merged).rivalLevel, 0)
		T.eq(RecordSchema.apply({ rivalLevel = 0.7 }, RecordSchema.emptyDelta()).rivalLevel, 0.7)
	end)
end)
