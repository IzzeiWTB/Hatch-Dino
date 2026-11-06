--!strict
-- Limite de frequencia por jogador e por acao (balde de fichas). Modulo puro: o relogio e injetado.
-- Dono: gameplay.

export type Rule = { burst: number, perSecond: number }

export type Config = {
	default: Rule,
	rules: { [string]: Rule },
}

type Bucket = { tokens: number, last: number }

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: {
		_config: Config,
		_clock: () -> number,
		_buckets: { [number]: { [string]: Bucket } },
	},
	RateLimiter
))

function RateLimiter.new(config: Config, clock: () -> number): RateLimiter
	return setmetatable({ _config = config, _clock = clock, _buckets = {} }, RateLimiter)
end

-- Consome uma ficha. Devolve false quando o jogador excedeu o limite desta acao.
function RateLimiter.Allow(self: RateLimiter, subject: number, action: string): boolean
	local rule = self._config.rules[action] or self._config.default
	local now = self._clock()
	local perSubject = self._buckets[subject]
	if perSubject == nil then
		perSubject = {}
		self._buckets[subject] = perSubject
	end
	local bucket = perSubject[action]
	if bucket == nil then
		bucket = { tokens = rule.burst, last = now }
		perSubject[action] = bucket
	end

	local elapsed = math.max(0, now - bucket.last)
	bucket.tokens = math.min(rule.burst, bucket.tokens + elapsed * rule.perSecond)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.Clear(self: RateLimiter, subject: number)
	self._buckets[subject] = nil
end

return RateLimiter
