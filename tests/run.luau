--[[
	테스트 실행기 (Lune)
	저장소 폴더에서:  lune run tests/run.luau
	Lune 설치: rokit install (rokit.toml에 lune 포함)

	src 안의 "순수 로직" 모듈(Roblox 서비스를 쓰지 않는 모듈)을 Studio 없이 검사한다.
	모듈 안의 require(script.Parent.X)는 아래 shim이 파일 경로로 바꿔 준다.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ROOT = process.cwd
if string.sub(ROOT, -1) ~= "/" then
	ROOT ..= "/"
end

-- 가짜 script 객체: 경로를 들고 다니며 .Parent / .Name 접근을 경로로 바꾼다
local cache = {}
local makeScript

local function moduleEnv(scriptObj)
	local env = {}
	for k, v in roblox do
		env[k] = v
	end
	env.script = scriptObj
	env.require = function(target)
		local path = rawget(target, "__path")
		assert(path, "알 수 없는 require 대상")
		if cache[path] == nil then
			local file = path .. ".lua"
			local source = fs.readFile(ROOT .. file)
			local chunk = luau.load(source, { debugName = file, environment = moduleEnv(makeScript(path)) })
			cache[path] = chunk()
		end
		return cache[path]
	end
	env.game = setmetatable({}, {
		__index = function(_, key)
			error("테스트 대상 모듈이 game." .. tostring(key) .. "에 접근함 (순수 모듈이 아님)")
		end,
	})
	env.warn = function(...)
		-- 테스트 출력이 지저분해지지 않게 경고는 모아 둔다
	end
	return env
end

function makeScript(path: string)
	return setmetatable({ __path = path }, {
		__index = function(self, key)
			if key == "Parent" then
				local parent = string.match(path, "^(.*)/[^/]+$")
				return makeScript(parent)
			end
			return makeScript(path .. "/" .. key)
		end,
	})
end

local function load(path: string)
	return moduleEnv(makeScript("x")).require(makeScript(path))
end

-- 아주 작은 테스트 도구
local passed, failed = 0, 0
local currentSuite = ""
local T = {}
function T.describe(name, fn)
	currentSuite = name
	fn()
end
function T.it(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print(("  실패: %s > %s\n    %s"):format(currentSuite, name, tostring(err)))
	end
end
function T.eq(actual, expected, msg)
	if actual ~= expected then
		error(("%s: 기대 %s, 실제 %s"):format(msg or "값", tostring(expected), tostring(actual)), 2)
	end
end
function T.ok(cond, msg)
	if not cond then
		error(msg or "조건 실패", 2)
	end
end
T.load = load
T.readFile = function(path)
	return fs.readFile(ROOT .. path)
end
-- 폴더 안의 .lua 파일 경로 전부 (하위 폴더 포함)
T.luaFiles = function(dir)
	local out = {}
	local function walk(d)
		for _, name in fs.readDir(ROOT .. d) do
			local path = d .. "/" .. name
			if fs.isDir(ROOT .. path) then
				walk(path)
			elseif string.match(name, "%.lua$") then
				table.insert(out, path)
			end
		end
	end
	walk(dir)
	table.sort(out)
	return out
end

local specs = {}
for _, name in fs.readDir(ROOT .. "tests") do
	-- SPEC=이름 일부 를 주면 그 파일만 (예: SPEC=npc lune run tests/run.luau)
	local only = process.env.SPEC
	if string.match(name, "%.spec%.luau$") and (not only or string.find(name, only, 1, true)) then
		table.insert(specs, name)
	end
end
table.sort(specs)
for _, name in specs do
	print("▶ " .. name)
	local source = fs.readFile(ROOT .. "tests/" .. name)
	local env = {}
	for k, v in roblox do
		env[k] = v
	end
	env.T = T
	luau.load(source, { debugName = name, environment = env })()
end

print(("\n통과 %d, 실패 %d"):format(passed, failed))
if failed > 0 then
	process.exit(1)
end
