-- 줍기·찾아보기 대상 고르기 (기획서 6.2·6.3절)
local Reach = T.load("src/client/Reach")
local GameConfig = T.load("src/shared/GameConfig")

local D, H = GameConfig.COLLECT_DISTANCE, GameConfig.COLLECT_MAX_HEIGHT_DIFF
local note = { id = "A", position = Vector3.new(0, 0, 0) }

T.describe("집 안 가구 (Reach.inRoom)", function()
	T.it("방 안에서만, 벽 바깥과 다른 층에서는 아님", function()
		local min, max = Vector3.new(-20, -0.6, -15), Vector3.new(20, 14.4, 15)
		T.ok(Reach.inRoom(Vector3.new(19, 3.4, 14), min, max), "방 안")
		T.ok(Reach.inRoom(Vector3.new(0, 10.6, 0), min, max), "방 안에서 점프")
		T.ok(not Reach.inRoom(Vector3.new(22.4, 3, 0), min, max), "벽 바깥")
		T.ok(not Reach.inRoom(Vector3.new(0, 18.4, 0), min, max), "위층")
	end)
end)

T.describe("줍기 대상", function()
	T.it("거리 안에서 가장 가까운 것을 고른다", function()
		local other = { id = "B", position = Vector3.new(3, 0, 0) }
		T.ok(Reach.pick({ note, other }, Vector3.new(2, 3, 0), D, H, nil, 0).id == "B")
		T.ok(Reach.pick({ note }, Vector3.new(D + 0.1, 3, 0), D, H, nil, 0) == nil)
	end)
	T.it(
		"잡은 대상은 경계에서 깜빡이지 않고, 서버 여유보다 멀어지기 전에 놓는다",
		function()
			T.ok(Reach.EDGE < GameConfig.COLLECT_SERVER_TOLERANCE)
			local held = Reach.pick({ note }, Vector3.new(4, 3, 0), D, H, nil, 0)
			held = Reach.pick({ note }, Vector3.new(D + 0.5, 3, 0), D, H, held, 1)
			T.ok(held ~= nil and held.reachable)
			T.ok(Reach.pick({ note }, Vector3.new(D + 1.5, 3, 0), D, H, held, 1.1) == nil)
		end
	)
	T.it("제자리 점프 동안 버튼이 남고, 끝까지 끊기지 않는다", function()
		local speed, held = math.sqrt(2 * 196.2 * 7.2), nil
		local t, unreachable = 0, 0
		while t <= 2 * speed / 196.2 do
			local y = 3 + speed * t - 196.2 * t * t / 2
			held = Reach.pick({ note }, Vector3.new(1, y, 0), D, H, held, t)
			T.ok(held ~= nil, ("%.2f초"):format(t))
			unreachable += if held.reachable then 0 else 1
			t += 0.05
		end
		T.ok(unreachable > 0, "점프하면 높이를 벗어나는 구간이 있다")
	end)
	T.it("높은 곳에 처음부터 있으면 버튼이 없고, 계속 있으면 사라진다", function()
		T.ok(Reach.pick({ note }, Vector3.new(0, 8, 0), D, H, nil, 0) == nil)
		local held = Reach.pick({ note }, Vector3.new(0, 3, 0), D, H, nil, 0)
		held = Reach.pick({ note }, Vector3.new(0, 8, 0), D, H, held, 0.3)
		T.ok(held ~= nil and not held.reachable)
		T.ok(Reach.pick({ note }, Vector3.new(0, 8, 0), D, H, held, 0.6) == nil)
	end)
	T.it("쪽지가 없어지면 바로 놓는다", function()
		T.ok(Reach.pick({}, Vector3.new(0, 3, 0), D, H, { id = "A", reachable = true, reachedAt = 0 }, 0.1) == nil)
	end)
end)
