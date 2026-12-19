--!strict
-- Types: 서버·클라이언트가 함께 쓰는 데이터 형태 (기획서 18, 19절)

export type RoundState = "Waiting" | "Preparing" | "Countdown" | "Playing" | "Ending" | "Results" | "Intermission"

export type TimeOfDay = "Day" | "Sunset" | "Night"

export type TreasureType = "Normal" | "Golden" | "Special" | "Event"

export type TreasureStatus = "Available" | "Claimed" | "Removed"

-- 서버 내부 보물 데이터 (18절). 클라이언트로는 id, type, position만 보낸다.
export type Treasure = {
	id: string,
	type: TreasureType,
	spawnPointId: string,
	zone: string,
	position: Vector3,
	score: number,
	status: TreasureStatus,
	isFinalEvent: boolean,
}

-- 참가자 라운드 데이터 (19절). 사람과 봇을 같은 형태로 다룬다.
export type ParticipantRoundData = {
	participantId: string, -- "user:123456" 또는 "bot:3"
	isBot: boolean,
	userId: number?, -- 봇은 nil
	displayName: string,
	score: number,
	collectedCount: number,
	normalCount: number,
	goldenCount: number,
	specialCount: number,
	eventCount: number,
	lastCollectTime: number?,
	collectedTreasures: { string },
}

-- RoundStateChanged로 보내는 정보 (20절)
export type RoundStatePayload = {
	state: RoundState,
	endsAt: number?, -- workspace:GetServerTimeNow() 기준 종료 시각
	timeOfDay: TimeOfDay?,
}

return {}
