--!strict
-- Leituras derivadas do estado publico. Funcoes puras: a interface nunca calcula regra de jogo,
-- so escolhe o que mostrar a partir de dados que o servidor ja enviou.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

type PublicState = Types.PublicState

local Selectors = {}

function Selectors.wallet(state: PublicState?, currency: Types.Currency): number?
	if state == nil then
		return nil
	end
	return state.wallet[currency]
end

-- Ovos incubando cujo `hatchAt` (relogio do servidor) ja passou. Usado apenas para o selo do botao Hatch;
-- quem decide se o ovo pode abrir e o servidor em HatchEgg.
function Selectors.readyEggCount(state: PublicState?, now: number): number
	if state == nil then
		return 0
	end
	local count = 0
	for _, egg in state.eggs do
		local hatchAt = egg.hatchAt
		if egg.state == "incubating" and hatchAt ~= nil and hatchAt <= now then
			count += 1
		end
	end
	return count
end

return Selectors
