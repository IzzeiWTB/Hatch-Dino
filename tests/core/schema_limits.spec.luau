return function(T, Harness)
	local Schema = Harness.new().require("ReplicatedStorage/Shared/Modules/Schema")

	T.test("schema: lista enorme para na primeira chave acima do limite", function()
		local visited = 0
		local huge = {}
		for index = 1, 1000 do
			huge[index] = "a"
		end
		local validator = Schema.array(function()
			visited += 1
			return true
		end, 3)
		T.eq((Schema.check(validator, huge)), false)
		T.eq(visited, 0)
	end)
end
