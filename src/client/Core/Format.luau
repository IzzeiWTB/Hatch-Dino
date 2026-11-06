--!strict
-- Formatacao de numeros e tempos para a interface. Funcoes puras, sem API do Roblox.

local Format = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa" }

local function withCommas(value: number): string
	local result = string.format("%d", value)
	repeat
		local replaced
		result, replaced = string.gsub(result, "^(%d+)(%d%d%d)", "%1,%2")
	until replaced == 0
	return result
end

-- 999 -> "999", 9999 -> "9,999", 12345 -> "12.3K", 1500000 -> "1.5M". Trunca, nunca arredonda para cima.
function Format.number(value: number): string
	if value ~= value then
		return "0"
	end
	if value < 0 then
		return "-" .. Format.number(-value)
	end
	if value == math.huge then
		return "MAX"
	end
	local whole = math.floor(value)
	if whole < 10000 then
		return withCommas(whole)
	end

	local scaled = value
	local index = 0
	while scaled >= 1000 and index < #SUFFIXES do
		scaled /= 1000
		index += 1
	end
	local tenths = math.floor(scaled * 10 + 1e-9)
	local text
	if tenths % 10 == 0 then
		text = withCommas(tenths // 10)
	else
		text = string.format("%d.%d", tenths // 10, tenths % 10)
	end
	return text .. SUFFIXES[index]
end

local function wholeSeconds(seconds: number): number
	if seconds ~= seconds or seconds <= 0 then
		return 0
	end
	return math.ceil(seconds - 1e-6)
end

-- Tempo restante legivel: "45s", "5m 03s", "2h 05m", "1d 03h". Arredonda para cima.
function Format.duration(seconds: number): string
	local total = wholeSeconds(seconds)
	if total < 60 then
		return `{total}s`
	elseif total < 3600 then
		return string.format("%dm %02ds", total // 60, total % 60)
	elseif total < 86400 then
		return string.format("%dh %02dm", total // 3600, (total % 3600) // 60)
	end
	return string.format("%dd %02dh", total // 86400, (total % 86400) // 3600)
end

-- Relogio de contagem regressiva: "00:45", "05:03", "1:02:03".
function Format.clock(seconds: number): string
	local total = wholeSeconds(seconds)
	if total >= 3600 then
		return string.format("%d:%02d:%02d", total // 3600, (total % 3600) // 60, total % 60)
	end
	return string.format("%02d:%02d", total // 60, total % 60)
end

-- Segundos que faltam ate um timestamp do servidor. Nunca negativo.
function Format.remaining(target: number, now: number): number
	return math.max(0, target - now)
end

return Format
