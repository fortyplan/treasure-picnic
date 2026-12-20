-- NpcAnimator: 서버에서 움직이는 사람 모델(봇·NPC)에 걷기·뛰기·점프·대기 동작을 붙인다
--
--   * Roblox 기본 Animate 스크립트는 "플레이어 캐릭터"에만 붙어서, 봇은 동작 없이 미끄러져 다녔다
--   * 서버에서 Animator로 재생하면 모든 사람 화면에 똑같이 보인다 (자동 복제)
--   * Roblox 기본 R15 동작 → 안 불러와지면 Rthro 동작 → R6 몸이면 R6 동작
--   * chooseMove는 순수 함수 (Lune 단위 테스트 대상)

local NpcAnimator = {}

-- 동작 묶음 (모두 Roblox가 만든 무료 동작)
NpcAnimator.SETS = {
	R15 = {
		idle = 507766666,
		walk = 507777826,
		run = 507767714,
		jump = 507765000,
		fall = 507767968,
		climb = 507765644,
		swim = 507784897,
		swimidle = 507785072,
	},
	R15_RTHRO = {
		idle = 2510197257,
		walk = 2510202577,
		run = 2510198475,
		jump = 2510197830,
		fall = 2510195892,
		climb = 2510192778,
		swim = 2510199791,
		swimidle = 2510201162,
	},
	R6 = {
		idle = 180435571,
		walk = 180426354,
		run = 180426354,
		jump = 125750702,
		fall = 180436148,
		climb = 180436334,
		swim = 180426354,
		swimidle = 180435571,
	},
}

NpcAnimator.MOVE_THRESHOLD = 0.75 -- 이보다 느리면 서 있는 동작
NpcAnimator.RUN_SPEED = 11 -- 이 속도 이상이면 뛰기, 아래면 걷기
NpcAnimator.WALK_BASE = 8 -- 걷기 동작이 자연스러운 속도
NpcAnimator.RUN_BASE = 16 -- 뛰기 동작이 자연스러운 속도
NpcAnimator.LOAD_CHECK_SECONDS = 4 -- 이 시간 안에 동작이 안 불러와지면 다음 묶음으로

-- state: "ground" | "jump" | "fall" | "climb" | "swim"
-- 반환: 동작 이름, 재생 속도
function NpcAnimator.chooseMove(state: string, speed: number): (string, number)
	if state == "jump" then
		return "jump", 1
	elseif state == "fall" then
		return "fall", 1
	elseif state == "climb" then
		return "climb", math.clamp(speed / 12, 0.5, 1.5)
	elseif state == "swim" then
		if speed > NpcAnimator.MOVE_THRESHOLD then
			return "swim", math.clamp(speed / 10, 0.5, 1.5)
		end
		return "swimidle", 1
	end
	if speed <= NpcAnimator.MOVE_THRESHOLD then
		return "idle", 1
	elseif speed >= NpcAnimator.RUN_SPEED then
		return "run", math.clamp(speed / NpcAnimator.RUN_BASE, 0.6, 1.6)
	end
	return "walk", math.clamp(speed / NpcAnimator.WALK_BASE, 0.4, 1.6)
end

-- Humanoid 상태 → chooseMove의 state
function NpcAnimator.stateOf(humanoidState: EnumItem): string
	local s = Enum.HumanoidStateType
	if humanoidState == s.Jumping then
		return "jump"
	elseif humanoidState == s.Freefall or humanoidState == s.FallingDown then
		return "fall"
	elseif humanoidState == s.Climbing then
		return "climb"
	elseif humanoidState == s.Swimming then
		return "swim"
	end
	return "ground"
end

-- 모델에 동작을 붙인다. 모델이 없어지면 저절로 멈춘다.
-- options.stillOnly = true 이면 서 있는 동작만 (고정된 NPC)
function NpcAnimator.attach(model: Model, options: { stillOnly: boolean? }?)
	local opts = options or {}
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local setOrder = if humanoid.RigType == Enum.HumanoidRigType.R6 then { "R6" } else { "R15", "R15_RTHRO" }
	local tracks: { [string]: AnimationTrack } = {}
	local current: string? = nil
	local currentTrack: AnimationTrack? = nil

	local function loadSet(setName: string)
		for _, track in tracks do
			pcall(function()
				track:Stop(0)
				track:Destroy()
			end)
		end
		tracks = {}
		current, currentTrack = nil, nil
		for name, id in NpcAnimator.SETS[setName] do
			local animation = Instance.new("Animation")
			animation.Name = name
			animation.AnimationId = "rbxassetid://" .. id
			local ok, track = pcall(function()
				return (animator :: Animator):LoadAnimation(animation)
			end)
			if ok and track then
				track.Priority = if name == "idle" or name == "swimidle"
					then Enum.AnimationPriority.Idle
					else Enum.AnimationPriority.Movement
				track.Looped = name ~= "jump"
				tracks[name] = track
			end
		end
	end

	local function play(name: string, speed: number)
		local track = tracks[name]
		if not track then
			return
		end
		if current ~= name then
			if currentTrack then
				currentTrack:Stop(0.2)
			end
			track:Play(0.2)
			current, currentTrack = name, track
		end
		track:AdjustSpeed(speed)
	end

	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local state = "ground"

	local function update()
		local speed = 0
		if root and not opts.stillOnly then
			local ok, v = pcall(function()
				return (root :: BasePart).AssemblyLinearVelocity
			end)
			if ok and v then
				speed = if state == "climb" then math.abs(v.Y) else Vector3.new(v.X, 0, v.Z).Magnitude
			end
		end
		local name, playback = NpcAnimator.chooseMove(state, speed)
		play(name, playback)
	end

	local function alive(): boolean
		local ok, inside = pcall(function()
			return model:IsDescendantOf(workspace) and humanoid.Parent ~= nil
		end)
		return ok and inside
	end

	task.spawn(function()
		-- 동작은 모델이 Workspace에 들어간 뒤에야 불러올 수 있다
		local waited = 0
		while not alive() do
			if waited > 30 then
				return
			end
			waited += task.wait(0.1)
		end
		local setIndex = 1
		loadSet(setOrder[setIndex])
		local started = os.clock()
		if not opts.stillOnly then
			pcall(function()
				humanoid.StateChanged:Connect(function(_, new)
					state = NpcAnimator.stateOf(new)
					pcall(update)
				end)
			end)
		end
		while alive() do
			pcall(update)
			-- 동작이 안 불러와지면 (길이 0) 다음 묶음으로 바꿔 본다
			if setIndex < #setOrder and os.clock() - started > NpcAnimator.LOAD_CHECK_SECONDS then
				local idle = tracks.idle
				if idle and idle.Length == 0 then
					setIndex += 1
					warn(
						"[NpcAnimator] 기본 동작을 못 불러와서 다른 동작 묶음을 씀: "
							.. setOrder[setIndex]
					)
					loadSet(setOrder[setIndex])
				end
				started = math.huge -- 한 번만 확인
			end
			task.wait(if opts.stillOnly then 1 else 0.15)
		end
	end)
end

return NpcAnimator
