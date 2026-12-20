-- MapRegistry: 게임에 있는 맵 목록 (기획서 v1.4, 15절)
-- 맵을 하나 더 넣으려면: <Name>Layout.lua(좌표·후보 지점)와 <Name>Builder.lua(지형)를 만들고 아래 목록에 한 줄 추가한다.
-- 매 판 MapService가 이 목록에서 무작위로 하나를 고른다.

local BeachBuilder = require(script.Parent.BeachBuilder)
local BeachLayout = require(script.Parent.BeachLayout)
local DreamBuilder = require(script.Parent.DreamBuilder)
local DreamLayout = require(script.Parent.DreamLayout)
local MapBuilder = require(script.Parent.MapBuilder)
local MapLayout = require(script.Parent.MapLayout)

local MapRegistry = {}

MapRegistry.MAPS = {
	{ def = MapLayout, build = MapBuilder.buildPark },
	{ def = BeachLayout, build = BeachBuilder.build },
	{ def = DreamLayout, build = DreamBuilder.build },
}

function MapRegistry.ids(): { string }
	local ids = {}
	for _, entry in MapRegistry.MAPS do
		table.insert(ids, entry.def.ID)
	end
	return ids
end

function MapRegistry.get(id: string)
	for _, entry in MapRegistry.MAPS do
		if entry.def.ID == id then
			return entry.def
		end
	end
	return nil
end

-- 대기실 + 모든 맵 골격. 편집 모드 Command Bar에서도 쓸 수 있다:
--   require(game.ServerScriptService.Server.Modules.MapRegistry).buildAll()
function MapRegistry.buildAll()
	MapBuilder.buildLobby()
	for _, entry in MapRegistry.MAPS do
		entry.build()
	end
end

return MapRegistry
