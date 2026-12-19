--!strict
-- RateLimiter: 1초 동안의 요청 수 제한 (순수 로직, 기획서 21절 "초당 5회")

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { limit: number, window: number, history: { [any]: { number } } },
	RateLimiter
))

function RateLimiter.new(limitPerWindow: number, windowSeconds: number?): RateLimiter
	return setmetatable({ limit = limitPerWindow, window = windowSeconds or 1, history = {} }, RateLimiter)
end

-- 허용되면 true. now는 os.clock() 같은 증가하는 시각
function RateLimiter.allow(self: RateLimiter, key: any, now: number): boolean
	local list = self.history[key]
	if not list then
		list = {}
		self.history[key] = list
	end
	while #list > 0 and now - list[1] >= self.window do
		table.remove(list, 1)
	end
	if #list >= self.limit then
		return false
	end
	table.insert(list, now)
	return true
end

function RateLimiter.forget(self: RateLimiter, key: any)
	self.history[key] = nil
end

return RateLimiter
