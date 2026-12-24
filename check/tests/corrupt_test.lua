-- corrupt_test.lua: breaks the translation of the programs in wrapper_cases.lua in ways that go around the rules of a
-- wrapper. The core alone has to notice each.
local outside = ...
local core = outside.core or require("core")
local both = require("tests.both")(outside)
local cases = require("tests.wrapper_cases")

local function each_term(root, visit)
	local seen, waiting = {}, { root }
	while #waiting > 0 do
		local one = table.remove(waiting)
		if not seen[one] then
			seen[one] = true
			visit(one)
			for key, inner in pairs(one) do
				if type(inner) == "table" and key ~= "at" and key ~= "places" then
					waiting[#waiting + 1] = inner
				end
			end
		end
	end
end

-- Changes what a term inside is. change(term): returns whether it did, only once if is_once
local function change_terms(root, is_once, change)
	local is_done = false
	each_term(root, function(one)
		is_done = not (is_once and is_done) and change(one) or is_done
	end)
	return is_done
end

local function self_of(wrap)
	for _, own in pairs(wrap.special) do
		if own.type_params then
			return own.type_params[1], own
		end
	end
	return nil
end

-- change(wrap, item, program): returns whether it could. wrap: a Wrap. item: the function of its `around`
local WAYS = {
	{ "`around` returns its arguments", function(_, item)
		local params = item.value.params
		return change_terms(item.value.body, false, function(one)
			if one.kind == "Return" then
				one.values[1] = params[#params]
				return true
			end
		end)
	end },
	{ "`around` returns nothing", function(_, item)
		return change_terms(item.value.body, false, function(one)
			if one.kind == "Return" then
				one.values = {}
				return true
			end
		end)
	end },
	{ "`call` without arguments", function(_, item)
		local params = item.value.params
		return change_terms(item.value.body, false, function(one)
			if one.kind == "Call" and one.callee.atom == params[#params - 1] then
				one.args = {}
				return true
			end
		end)
	end },
	{ "`around` gives what it takes", function(wrap)
		local takes = wrap.around.type_params[1]
		wrap.around.type_params = { takes, takes }
		return true
	end },
	{ "`around` isn't generic", function(wrap)
		wrap.around.type_params = nil
		return true
	end },
	{ "a type parameter doesn't say that it is wrapped", function(wrap)
		local found = wrap.value.type
		if found and found.kind == "Parameter" then
			found.needs = nil
			return true
		end
	end },
	{ "a function stands for none", function(wrap)
		wrap.special.nonsense = { constant = 1 }
		return true
	end },
	{ "no function stands for one", function(wrap)
		local key = next(wrap.special)
		if key then
			wrap.special[key] = { constant = 1 }
			return true
		end
	end },
	{ "`self` has no type of its own", function(wrap)
		local _, own = self_of(wrap)
		if own then
			own.type_params = nil
			return true
		end
	end },
	{ "`self` is any object", function(wrap)
		local self, own = self_of(wrap)
		if own then
			own.type.params[1].params[1], own.type.params[2] = self.stands_for, self.stands_for
			return true
		end
	end },
	{ "something else is `self`", function(wrap, _, program)
		local self = self_of(wrap)
		return self and change_terms(program.body, true, function(one)
			if one.kind == "View" and one.type == self.stands_for then
				one.type = self
				return true
			end
		end)
	end },
	{ "something else is `self` in its function", function(wrap, _, program)
		local self, own = self_of(wrap)
		return self and change_terms(program.body, true, function(one)
			if one.var == own and one.value then
				one.value.body = { kind = "Let", var = { name = "other", type = self }, value = { kind = "View", value = wrap.value,
					type = self }, body = one.value.body }
				return true
			end
		end)
	end },
	{ "a function stands for one with other types", function(wrap)
		for key, own in pairs(wrap.special) do
			for other_key, other in pairs(wrap.special) do
				if own.type and other.type and key ~= other_key and not core.same(own.type, other.type) then
					wrap.special[key] = other
					return true
				end
			end
		end
	end },
	{ "a new `self` is made", function(wrap, _, program)
		local self = self_of(wrap)
		return self and change_terms(program.body, true, function(one)
			if one.kind == "New" then
				one.type = self
				return true
			end
		end)
	end },
	{ "a list isn't given away", function(wrap, _, program)
		return wrap.way == "membrane" and change_terms(program.body, false, function(term)
			local is_done = false
			for _, found in ipairs(term.kind == "Wrap" and { term.value.type } or term.type_args or {}) do
				for _, part in pairs(found.parts or {}) do
					for index, one in ipairs(part.given and part.type.results or {}) do
						if one.kind == "Map" and one.value.kind == "Named" then
							part.given.results[index], is_done = nil, true
						end
					end
				end
			end
			return is_done
		end)
	end },
	{ "a membrane is a caretaker, or the other way around", function(wrap)
		wrap.way = wrap.way == "membrane" and "caretaker" or "membrane"
		return true
	end },
	{ "a membrane has a table", function(wrap)
		if wrap.way == "membrane" then
			wrap.special.read = wrap.around
			return true
		end
	end },
	{ "`finally` has other arguments", function(_, _, program)
		return change_terms(program.body, true, function(one)
			if one.kind == "Call" and one.callee.library == "finally" then
				one.args[4] = one.args[2]
				return true
			end
		end)
	end },
	{ "`finally` has other types", function(_, _, program)
		return change_terms(program.body, true, function(one)
			local types = one.kind == "Call" and one.callee.library == "finally" and one.type_args
			if types then
				types[2] = types[3]
				return true
			end
		end)
	end },
	{ "something else is wrapped", function(wrap)
		wrap.value = { constant = 1 }
		return true
	end },
	{ "nobody knows the way", function(wrap)
		wrap.way = "deep"
		return true
	end },
}

local tried, failures = 0, 0
for _, way in ipairs(WAYS) do
	local name, change = way[1], way[2]
	local times = 0
	for _, case in ipairs(cases) do
		-- Those that are refused have nothing to break.
		if not case.expected:find("^error") then
			local made = both({ main = case.source }).program
			local program = made.files[made.main]
			local wrap, item
			each_term(program.body, function(one)
				wrap = one.kind == "Wrap" and one or wrap
			end)
			each_term(program.body, function(one)
				item = wrap and one.var == wrap.around and one.value and one or item
			end)
			if wrap and change(wrap, item, program) then
				times = times + 1
				if #core.check(program, {}) == 0 then
					failures = failures + 1
					outside.print("FAIL " .. case.name .. ": nothing notices that " .. name)
				end
			end
		end
	end
	tried = tried + times
	if times == 0 then
		failures = failures + 1
		outside.print("FAIL: no program could be used for '" .. name .. "'")
	end
end
outside.print(("%d broken translations with wrappers, %d failures"):format(tried, failures))
return failures == 0
