--!strict
-- Gerador pseudoaleatorio proprio (Park-Miller minstd), identico dentro e fora do Studio.
-- Nao usa Random nem math.random. Os produtos ficam abaixo de 2^53, entao a aritmetica e exata.

local MODULUS = 2147483647
local MULTIPLIER = 48271

export type Rng = {
	_state: number,
	next: (self: Rng) -> number,
	nextRange: (self: Rng, minimum: number, maximum: number) -> number,
	nextInt: (self: Rng, minimum: number, maximum: number) -> number,
	choice: <T>(self: Rng, list: { T }) -> T,
	getState: (self: Rng) -> number,
}

local Rng = {}
Rng.__index = Rng

local function normalizeSeed(seed: number): number
	if seed ~= seed or seed == math.huge or seed == -math.huge then
		return 1
	end
	return (math.floor(math.abs(seed)) % (MODULUS - 1)) + 1
end

function Rng.new(seed: number): Rng
	local self = setmetatable({ _state = normalizeSeed(seed) }, Rng)
	-- Descarta as primeiras saidas: sementes proximas geram sequencias parecidas no inicio.
	for _ = 1, 5 do
		(self :: any):next()
	end
	return self :: any
end

-- Real em [0, 1).
function Rng.next(self: Rng): number
	self._state = (self._state * MULTIPLIER) % MODULUS
	return (self._state - 1) / (MODULUS - 1)
end

-- Real em [minimum, maximum).
function Rng.nextRange(self: Rng, minimum: number, maximum: number): number
	return minimum + self:next() * (maximum - minimum)
end

-- Inteiro em [minimum, maximum], inclusive.
function Rng.nextInt(self: Rng, minimum: number, maximum: number): number
	return minimum + math.floor(self:next() * (maximum - minimum + 1))
end

function Rng.choice<T>(self: Rng, list: { T }): T
	if #list == 0 then
		error("choice on empty list", 2)
	end
	return list[self:nextInt(1, #list)]
end

function Rng.getState(self: Rng): number
	return self._state
end

return Rng
