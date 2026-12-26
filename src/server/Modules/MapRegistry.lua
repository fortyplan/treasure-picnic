-- MapRegistry: 게임에 있는 맵 목록 (기획서 v1.4, 15절)
-- 맵을 하나 더 넣으려면: <Name>Layout.lua(좌표·후보 지점)와 <Name>Builder.lua(지형)를 만들고 아래 목록에 한 줄 추가한다.
-- 매 판 MapService가 이 목록에서 무작위로 하나를 고른다.

local ChristmasDecor = require(script.Parent.ChristmasDecor)
local BeachBuilder = require(script.Parent.BeachBuilder)
local BeachLayout = require(script.Parent.BeachLayout)
local DreamBuilder = require(script.Parent.DreamBuilder)
local DreamLayout = require(script.Parent.DreamLayout)
local JungleBuilder = require(script.Parent.JungleBuilder)
local JungleLayout = require(script.Parent.JungleLayout)
local MapBuilder = require(script.Parent.MapBuilder)
local MapLayout = require(script.Parent.MapLayout)
local NatureKit = require(script.Parent.NatureKit)
local SweetsBuilder = require(script.Parent.SweetsBuilder)
local SweetsLayout = require(script.Parent.SweetsLayout)

local MapRegistry = {}

-- 크리스마스 에디션 (4.9절): 지형을 만들 때 잔디·모래 군데군데를 눈으로
local TerrainBuilder = require(script.Parent.TerrainBuilder)
TerrainBuilder.theme = {
	surface = function(def, x: number, z: number, _h: number, name: string): string?
		return if ChristmasDecor.snowAt(def, x, z, name) then "Snow" else nil
	end,
	colors = { Snow = ChristmasDecor.SNOW_COLOR },
}

MapRegistry.MAPS = {
	{ def = MapLayout, build = MapBuilder.buildPark },
	{ def = BeachLayout, build = BeachBuilder.build },
	{ def = DreamLayout, build = DreamBuilder.build },
	{ def = SweetsLayout, build = SweetsBuilder.build },
	{ def = JungleLayout, build = JungleBuilder.build },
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
	NatureKit.load() -- 나무·바위 3D 모델 (4.12절). 못 불러오면 도형으로 만든다

	-- 크리스마스 에디션을 켜고 끈 뒤라면, 코드가 만든 맵은 눈 지형을 다시 만들도록 지우고 새로 만든다
	local christmas = ChristmasDecor.enabled()
	local maps = workspace:FindFirstChild("Maps")
	for _, entry in MapRegistry.MAPS do
		local existing = maps and maps:FindFirstChild(entry.def.ID)
		if
			existing
			and existing:GetAttribute(MapBuilder.helpers.BUILT_ATTRIBUTE) == true
			and (existing:GetAttribute(ChristmasDecor.ATTRIBUTE) == true) ~= christmas
		then
			existing:Destroy()
		end
	end

	local lobby = MapBuilder.buildLobby()
	ChristmasDecor.decorateLobby(lobby, MapBuilder.LOBBY_CENTER, MapBuilder.LOBBY_HALF_SIZE)
	for _, entry in MapRegistry.MAPS do
		local map = entry.build()
		if map then
			if map:GetAttribute(MapBuilder.helpers.BUILT_ATTRIBUTE) == true then
				map:SetAttribute(ChristmasDecor.ATTRIBUTE, christmas)
			end
			ChristmasDecor.decorateMap(entry.def, map)
		end
	end
end

return MapRegistry
