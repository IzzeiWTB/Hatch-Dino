--!strict
-- Validacao estrita de payloads vindos do cliente. Modulo puro.

export type Validator = (value: any) -> (boolean, string?)

local Schema = {}

local ID_MAX_LENGTH = 64

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isPlainTable(value: any): boolean
	return type(value) == "table" and getmetatable(value) == nil
end

function Schema.integer(min: number, max: number): Validator
	return function(value)
		if not isFinite(value) or value % 1 ~= 0 then
			return false, "expected an integer"
		end
		if value < min or value > max then
			return false, "integer out of range"
		end
		return true
	end
end

function Schema.number(min: number, max: number): Validator
	return function(value)
		if not isFinite(value) then
			return false, "expected a finite number"
		end
		if value < min or value > max then
			return false, "number out of range"
		end
		return true
	end
end

function Schema.boolean(): Validator
	return function(value)
		if type(value) ~= "boolean" then
			return false, "expected a boolean"
		end
		return true
	end
end

function Schema.string(maxLength: number?): Validator
	return function(value)
		if type(value) ~= "string" then
			return false, "expected a string"
		end
		if maxLength ~= nil and #value > maxLength then
			return false, "string too long"
		end
		return true, nil
	end
end

function Schema.id(): Validator
	return function(value)
		if type(value) ~= "string" then
			return false, "expected an id"
		end
		if #value == 0 or #value > ID_MAX_LENGTH then
			return false, "id length out of range"
		end
		if string.find(value, "^[%w_%-]+$") == nil then
			return false, "id has invalid characters"
		end
		return true
	end
end

function Schema.enum(values: { string }): Validator
	return function(value)
		if type(value) ~= "string" or table.find(values, value) == nil then
			return false, "value not allowed"
		end
		return true
	end
end

function Schema.optional(inner: Validator): Validator
	return function(value)
		if value == nil then
			return true
		end
		return inner(value)
	end
end

function Schema.array(item: Validator, maxLength: number): Validator
	return function(value)
		if not isPlainTable(value) then
			return false, "expected a list"
		end
		local count = 0
		for key in value do
			if type(key) ~= "number" then
				return false, "list has a non-numeric key"
			end
			count += 1
			if count > maxLength then
				return false, "list too long"
			end
		end
		for index = 1, count do
			if value[index] == nil then
				return false, "list has a gap"
			end
			local ok, reason = item(value[index])
			if not ok then
				return false, reason
			end
		end
		return true
	end
end

function Schema.object(fields: { [string]: Validator }): Validator
	return function(value)
		if not isPlainTable(value) then
			return false, "expected an object"
		end
		for key in value do
			if type(key) ~= "string" or fields[key] == nil then
				return false, "unexpected field"
			end
		end
		for name, validator in fields do
			local ok, reason = validator(value[name])
			if not ok then
				return false, `{name}: {reason or "invalid"}`
			end
		end
		return true
	end
end

function Schema.check(validator: Validator, value: any): (boolean, string?)
	return validator(value)
end

return Schema
