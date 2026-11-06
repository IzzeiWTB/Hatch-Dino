-- Asserts minimos para os specs. Cada spec recebe T e Harness.

local T = { passed = 0, failed = 0, failures = {} }

local function formatValue(value): string
	if type(value) == "string" then
		return `"{value}"`
	end
	return tostring(value)
end

local function deepEqual(a, b): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function T.test(name: string, fn: () -> ())
	local ok, err = xpcall(fn, debug.traceback)
	if ok then
		T.passed += 1
	else
		T.failed += 1
		table.insert(T.failures, { name = name, err = tostring(err) })
		print(`  FAIL {name}`)
	end
end

function T.eq(actual, expected, message: string?)
	if actual ~= expected then
		error(`{message or "eq"}: expected {formatValue(expected)}, got {formatValue(actual)}`, 2)
	end
end

function T.deepEq(actual, expected, message: string?)
	if not deepEqual(actual, expected) then
		error(`{message or "deepEq"}: tables differ`, 2)
	end
end

function T.ok(value, message: string?)
	if not value then
		error(message or "expected a truthy value", 2)
	end
end

function T.no(value, message: string?)
	if value then
		error(message or `expected a falsy value, got {formatValue(value)}`, 2)
	end
end

function T.throws(fn: () -> (), pattern: string?)
	local ok, err = pcall(fn)
	if ok then
		error("expected an error, none was raised", 2)
	end
	if pattern and not string.find(tostring(err), pattern) then
		error(`error "{tostring(err)}" does not match "{pattern}"`, 2)
	end
end

return T
