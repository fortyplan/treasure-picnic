--!strict
-- RoundState: 현재 라운드 상태를 여러 서비스가 함께 읽는 곳
-- RoundService만 set을 부른다. 다른 서비스는 get, isFinalEvent만 읽는다. (서비스끼리 서로 require하는 순환을 피하려고 따로 둠)

local RoundState = {}

local state = "Waiting"
local finalEvent = false
local listeners: { (string) -> () } = {}

function RoundState.get(): string
	return state
end

function RoundState.isFinalEvent(): boolean
	return finalEvent
end

function RoundState.set(newState: string)
	state = newState
	if newState ~= "Playing" then
		finalEvent = false
	end
	for _, fn in listeners do
		task.spawn(fn, newState)
	end
end

function RoundState.setFinalEvent(value: boolean)
	finalEvent = value
end

function RoundState.onChanged(fn: (string) -> ())
	table.insert(listeners, fn)
end

return RoundState
