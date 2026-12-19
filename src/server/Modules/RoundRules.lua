--!strict
-- RoundRules: 라운드 진행 규칙 판단 (순수 로직, 기획서 3절)

local RoundRules = {}

RoundRules.STATES = { "Waiting", "Preparing", "Countdown", "Playing", "Ending", "Results", "Intermission" }

-- Waiting을 끝내고 Preparing으로 갈지
--   humans: 대기 중인 사람 수, waitedSeconds: 사람이 1명 이상이 된 뒤 지난 시간
function RoundRules.shouldStart(humans: number, waitedSeconds: number, config: any, waitingSeconds: number): boolean
	if humans < config.MIN_HUMANS_TO_START then
		return false
	end
	if humans >= config.MAX_HUMANS then
		return true
	end
	return waitedSeconds >= waitingSeconds
end

-- 이번 라운드에 넣을 봇 수
function RoundRules.botsNeeded(humans: number, participantsPerRound: number): number
	return math.max(0, participantsPerRound - humans)
end

-- Playing 경과 시간으로 FinalEvent 구간인지
function RoundRules.isFinalEvent(elapsed: number, roundSeconds: number, finalSeconds: number): boolean
	return elapsed >= roundSeconds - finalSeconds
end

-- 라운드 중 사람이 모두 나갔으면 라운드를 끝내야 함
function RoundRules.shouldAbort(state: string, humansInRound: number): boolean
	if humansInRound > 0 then
		return false
	end
	return state == "Preparing" or state == "Countdown" or state == "Playing" or state == "Ending"
end

-- 참가자가 보물을 주울 수 있는 상태인지
function RoundRules.canCollect(state: string): boolean
	return state == "Playing"
end

return RoundRules
