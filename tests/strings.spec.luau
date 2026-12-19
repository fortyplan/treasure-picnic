-- 다국어 점검 (기획서 34절)
--  1. 모든 번역 키에 ko, en이 있다
--  2. 코드에서 쓰는 키(Localization.get/format, nameKey, TextKey)가 번역 표에 있다
--  3. 클라이언트 코드에 한국어 문구를 직접 쓰지 않았다 (주석 제외)
local Strings = T.load("src/shared/Strings")
local Localization_source = T.readFile("src/shared/Localization.lua")

local function stripComments(line)
	local i = string.find(line, "%-%-")
	if i then
		return string.sub(line, 1, i - 1)
	end
	return line
end

T.describe("Strings", function()
	T.it("모든 키에 한국어·영어", function()
		for key, entry in Strings do
			T.ok(type(entry.ko) == "string" and entry.ko ~= "", key .. " ko 없음")
			T.ok(type(entry.en) == "string" and entry.en ~= "", key .. " en 없음")
		end
	end)
	T.it("자리표시자가 두 언어에서 같다", function()
		for key, entry in Strings do
			local function names(text)
				local set = {}
				for n in string.gmatch(text, "{(%w+)}") do
					set[n] = true
				end
				return set
			end
			local a, b = names(entry.ko), names(entry.en)
			for n in a do
				T.ok(b[n], key .. ": en에 {" .. n .. "} 없음")
			end
			for n in b do
				T.ok(a[n], key .. ": ko에 {" .. n .. "} 없음")
			end
		end
	end)
	T.it("코드에서 쓰는 키가 모두 번역 표에 있다", function()
		local missing = {}
		local function check(path, key)
			-- "TimeOfDay." 처럼 뒤에 값을 붙이는 동적 키는 아래 테스트에서 따로 확인
			if string.sub(key, -1) ~= "." and not Strings[key] then
				table.insert(missing, path .. ": " .. key)
			end
		end
		for _, path in T.luaFiles("src") do
			if path == "src/shared/Localization.lua" then
				continue
			end
			local source = T.readFile(path)
			for key in string.gmatch(source, '[LF]%(%s*"([%w%.]+)"') do
				check(path, key)
			end
			for key in string.gmatch(source, 'Localization%.[gf][eo][tr]m?a?t?%(%s*"([%w%.]+)"') do
				check(path, key)
			end
			for key in string.gmatch(source, 'nameKey = "([%w%.]+)"') do
				check(path, key)
			end
			for key in string.gmatch(source, 'sign%([%w_]+, "([%w%.]+)"') do
				check(path, key)
			end
		end
		T.ok(#missing == 0, "번역 키 없음: " .. table.concat(missing, ", "))
	end)
	T.it("동적 키 접두어(TimeOfDay., Treasure.)가 모든 값에 있다", function()
		for _, name in { "Day", "Sunset", "Night" } do
			T.ok(Strings["TimeOfDay." .. name], "TimeOfDay." .. name)
		end
		for _, name in { "Normal", "Golden", "Special", "Event" } do
			T.ok(Strings["Treasure." .. name], "Treasure." .. name)
		end
	end)
	T.it("클라이언트 코드에 한국어 문구를 직접 쓰지 않음", function()
		local found = {}
		for _, path in T.luaFiles("src/client") do
			local n = 0
			for line in string.gmatch(T.readFile(path) .. "\n", "([^\n]*)\n") do
				n += 1
				local code = stripComments(line)
				-- 한글 음절 UTF-8 첫 바이트: 0xEA~0xED
				if
					string.find(code, '"[^"]*[\234-\237][\128-\191][\128-\191][^"]*"')
					and not string.find(code, "warn%(")
				then
					table.insert(found, path .. ":" .. n)
				end
			end
		end
		T.ok(#found == 0, "직접 쓴 한국어: " .. table.concat(found, ", "))
	end)
end)
