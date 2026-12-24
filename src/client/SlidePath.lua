--!strict
-- SlidePath: 미끄럼틀 파트 하나에서 타는 길과 앉은 자세 구하기 (순수 로직, 기획서 3.5절)
--   * 판(Block): LookVector가 아래쪽을 본다. 윗면을 탄다
--   * 쐐기(WedgePart): 뒤(+Z)가 높고 앞(-Z)이 낮다. 비스듬한 면을 탄다

local SlidePath = {}

SlidePath.START_SPEED = 10 -- 출발 빠르기 (스터드/초)
SlidePath.ACCELERATION = 22
SlidePath.MAX_SPEED = 28
SlidePath.MIN_LENGTH = 5 -- 남은 길이가 이보다 짧으면 앉지 않는다 (아래에서 걸어 들어온 사람)
SlidePath.STEP_OFF = 1.5 -- 다 내려와서 일어서는 자리: 미끄럼틀 끝에서 앞으로

export type Path = {
	top: Vector3,
	down: Vector3, -- 내려가는 방향 (단위 벡터)
	normal: Vector3, -- 타는 면에서 위쪽
	length: number,
}

function SlidePath.of(cframe: CFrame, size: Vector3, isWedge: boolean): Path
	local half = size / 2
	local top = cframe * Vector3.new(0, half.Y, half.Z)
	local bottom = cframe * Vector3.new(0, if isWedge then -half.Y else half.Y, -half.Z)
	local down = (bottom - top).Unit
	return {
		top = top,
		down = down,
		normal = cframe.RightVector:Cross(down).Unit,
		length = (bottom - top).Magnitude,
	}
end

-- 이 위치가 미끄럼틀 꼭대기에서 얼마나 내려온 곳인지 (스터드)
function SlidePath.distanceAt(path: Path, position: Vector3): number
	return math.clamp((position - path.top):Dot(path.down), 0, path.length)
end

function SlidePath.nextSpeed(speed: number, dt: number): number
	return math.min(speed + SlidePath.ACCELERATION * dt, SlidePath.MAX_SPEED)
end

-- 앉아서 타는 동안 몸통(HumanoidRootPart)의 자리: 아래쪽을 보고 엉덩이가 면에 닿는다
function SlidePath.seated(path: Path, distance: number, rootHeight: number): CFrame
	-- 앉으면 다리가 앞으로 뻗고, 몸통 중심은 바닥에서 몸통 높이의 0.75배 위에 있다
	local at = path.top + path.down * distance + path.normal * (rootHeight * 0.75)
	return CFrame.lookAt(at, at + path.down, path.normal)
end

local function flat(path: Path): Vector3
	return Vector3.new(path.down.X, 0, path.down.Z).Unit
end

-- 다 내려와서 똑바로 일어선 자리. standHeight = 바닥에서 몸통 중심까지
function SlidePath.standing(path: Path, standHeight: number): CFrame
	local forward = flat(path)
	local at = path.top + path.down * path.length + forward * SlidePath.STEP_OFF + Vector3.new(0, standHeight, 0)
	return CFrame.lookAt(at, at + forward)
end

return SlidePath
