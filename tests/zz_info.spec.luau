-- 정보 출력용 (실패하지 않음): 맵·배치별 후보 수
local SpawnPlan = T.load("src/server/Modules/SpawnPlan")
local maps = {
	T.load("src/server/Modules/MapLayout"),
	T.load("src/server/Modules/BeachLayout"),
	T.load("src/server/Modules/DreamLayout"),
	T.load("src/server/Modules/SweetsLayout"),
	T.load("src/server/Modules/JungleLayout"),
}
T.describe("info", function()
	T.it("후보 수", function()
		for _, def in maps do
			local fixed = #SpawnPlan.fixedPoints(def)
			local parts = {}
			for i = 1, def.LAYOUT_COUNT do
				local l = SpawnPlan.layout(def, i)
				table.insert(parts, ("배치%d: 소품 %d, 지점 %d"):format(i, #l.props, fixed + #l.points))
			end
			print(("    %s 고정 %d / %s"):format(def.ID, fixed, table.concat(parts, ", ")))
		end
	end)
end)
