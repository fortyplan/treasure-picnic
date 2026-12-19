-- 정보 출력용 (실패하지 않음): 배치별 후보 수, 구역별 분포
local SpawnPlan = T.load("src/server/Modules/SpawnPlan")
T.describe("info", function()
	T.it("후보 수", function()
		local fixed = #SpawnPlan.fixedPoints()
		local parts = {}
		for i = 1, SpawnPlan.LAYOUT_COUNT do
			local l = SpawnPlan.layout(i)
			table.insert(parts, ("배치%d: 소품 %d, 지점 %d"):format(i, #l.props, fixed + #l.points))
		end
		print("    고정 " .. fixed .. " / " .. table.concat(parts, ", "))
	end)
end)
