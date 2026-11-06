--!strict
local Bootstrap = require(script.Bootstrap)

Bootstrap.Run(Bootstrap.Collect(script:FindFirstChild("Services")))
