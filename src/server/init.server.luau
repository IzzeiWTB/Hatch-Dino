--!strict
local Bootstrap = require(script.Bootstrap)

local services = Bootstrap.Collect(script:FindFirstChild("Services"))
Bootstrap.Run(services)

-- Linha de diagnostico: se ela nao aparecer no Output, algum servico falhou ao iniciar.
print(`Hatch Dino: server ready ({#services} services)`)
