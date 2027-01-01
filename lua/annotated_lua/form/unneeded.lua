-- What a change leaves without any use: parameters, fields of the record that a function takes, and locals that only brought them. They go with it, through all callers.
--
-- find_unneeded(starts, hooks) -> goes, kept. starts: { path, from, to, is_gone(at) }[]: where a change takes code away, and whether a byte of it is gone
--   hooks: ask(path, question, find), each_use(path, reach, found), named_in_texts(path), handing, read(path): as in carry.lua. is_used(path, id, field?): whether the change itself writes a use of it. can_go(key)
--     has_place(path, from, to): whether the change has something else to do there
--   goes: { key, what, path, from, edits = { kind, path, at, list?, index, info?, statement? }[] }[]: each goes as a whole, or not at all
--   kept: { path, from, reason }[]: what isn't needed, but can't go by itself
local in_order = require("annotated_lua.in_order")
local list_edits = require("annotated_lua.form.list_edits")

local COMMENT, STEP = "a comment beside it would be gone", "a step changes a call of it"

return function(starts, hooks)
	local handing, ask = hooks.handing, hooks.ask
	local goes, kept, waiting, is_gone, has_gone = {}, {}, {}, {}, {}
	local function mark(path, from, to, is_gone_at)
		for _, one in ipairs(ask(path, "locals " .. from .. " " .. to, function(file) return handing.locals_in(file, from, to) end) or {}) do
			if not is_gone_at or is_gone_at(one.at) then
				is_gone[path .. ":" .. one.at] = true
				waiting[#waiting + 1] = { path = path, id = one.id, field = one.field }
			end
		end
	end
	for _, one in ipairs(starts) do mark(one.path, one.from, one.to, one.is_gone) end

	local function about(path, id) return ask(path, "about " .. id, function(file) return handing.about_local(file, id) end) end
	local function function_at(path, from) return ask(path, "function " .. from, function(file) return handing.function_at(file, from) end) end
	-- Collects what goes at all calls of a function. find(call, shift) -> edit, { from, to, has_call }; or nil, { from, to, param }? if nothing has to go there; or false, reason?. Gives false and why, if it can't go everywhere.
	-- ranges get what goes, and with is_passed what hands the same thing on.
	local function at_calls(path, info, edits, ranges, find)
		if info.reason or info.reach.reason then return false end
		local is_good, why, count = true, nil, 0
		hooks.each_use(path, info.reach, function(where, use)
			if not is_good then return end
			if use.kind ~= "call" then
				is_good, why = false, use.kind == "perhaps" and use.reason or nil
				return
			end
			count = count + 1
			local edit, range = find(use.call, (info.is_method and not use.call.is_method and 1 or not info.is_method and use.call.is_method and -1 or 0))
			if edit == false then
				is_good, why = false, range
			elseif hooks.has_place(where, use.from, use.to) then is_good, why = false, STEP
			elseif edit then
				if range.has_call then is_good, why = false, "something runs where it's handed over"
				elseif hooks.has_place(where, range.from, range.to) then is_good, why = false, STEP
				elseif not list_edits.can_go(hooks.read(where), edit.list, edit.index) then is_good, why = false, COMMENT
				else
					edit.path = where
					edits[#edits + 1], ranges[#ranges + 1] = edit, { path = where, from = range.from, to = range.to, param = range.param }
				end
			elseif range then ranges[#ranges + 1] = { path = where, from = range.from, to = range.to, is_passed = true } end
		end)
		if is_good and count == 0 then return false, ("nobody is found who calls '%s'"):format(info.name) end
		if is_good and info.reach.path and hooks.named_in_texts(info.reach.path)[1] then return false, "a text names its module, so others may call it as well" end
		return is_good, why
	end
	-- Whether code still reads a local, other than in these ranges. field: only that of it
	local function is_read(path, id, ranges, field)
		if hooks.is_used(path, id, field) then return true end
		for _, use in ipairs(about(path, id).uses) do
			local is_out = is_gone[path .. ":" .. use.at] or field and use.field and use.field ~= field
			for _, one in ipairs(ranges) do is_out = is_out or one.path == path and one.from <= use.at and use.at <= one.to end
			if not is_out then return true end
		end
		return false
	end
	local function finish(key, what, path, from, is_good, why, edits, ranges)
		if is_good then
			goes[#goes + 1] = { key = key, what = what, path = path, from = from, edits = edits }
			has_gone[key] = true
			for _, one in ipairs(ranges) do
				if not one.is_passed then mark(one.path, one.from, one.to) end
			end
		elseif why then
			has_gone[key] = true
			kept[#kept + 1] = { path = path, from = from, reason = what .. " isn't needed any more, but can't go: " .. why }
		end
	end

	-- What goes with a parameter: { key, path, id, what, is_good, why, edits, ranges }, or nil if it's nothing to speak of
	local plans = {}
	local function plan_of(path, id)
		local key = path .. ":" .. id
		if plans[key] ~= nil then return plans[key] or nil end
		plans[key] = false
		local own = about(path, id)
		local info = own.func_from and function_at(path, own.func_from)
		if not info or info.reason or info.has_rest and own.index > #info.params.items or not hooks.can_go(key) then return nil end
		local edits, ranges, said = { { kind = "params", path = path, at = info.from, index = own.index, info = info, list = info.params } }, {}, 0
		for index, statement in ipairs(info.signature and info.signature.statements or {}) do
			if statement.name == own.name then said, edits[#edits + 1] = said + 1, { kind = "signature", path = path, at = info.from, index = index, info = info } end
		end
		local is_good, why = at_calls(path, info, edits, ranges, function(call, shift)
			local index, last = own.index + shift, #call.arguments
			local argument = call.arguments[index]
			-- All results of the last argument count.
			if not (argument and argument.has_call) and last > 0 and last <= index and call.arguments[last].is_multiple or call.args.needs_parentheses then return false, "how many arguments a call has isn't known" end
			if not argument then return nil end
			return { kind = "args", at = call.at, index = index, list = call.args }, argument
		end)
		if is_good and said ~= own.said then is_good, why = false, "an annotation inside names it as well" end
		if is_good and not list_edits.can_go(hooks.read(path), info.params, own.index) then is_good, why = false, COMMENT end
		plans[key] = { key = key, path = path, id = id, what = ("'%s' of '%s'"):format(own.name, info.name), is_good = is_good, why = why, edits = edits, ranges = ranges }
		return plans[key]
	end
	-- Functions that call each other can hand something around that none of them needs. Gives all of these parameters, or nil if something needs this one.
	local function handed_around(path, id)
		local first = plan_of(path, id)
		if not first or not first.is_good then return nil end
		local group, has = { first }, { [first.key] = true }
		for _, one in ipairs(group) do
			for _, range in ipairs(one.ranges) do
				local other = range.param and not has[range.path .. ":" .. range.param.id] and plan_of(range.path, range.param.id)
				if other and other.is_good then has[other.key], group[#group + 1] = true, other end
			end
		end
		local is_changed = true
		while is_changed and has[first.key] do
			is_changed = false
			local ranges = {}
			for _, one in ipairs(group) do
				for _, range in ipairs(has[one.key] and one.ranges or {}) do ranges[#ranges + 1] = range end
			end
			for _, one in ipairs(group) do
				if has[one.key] and is_read(one.path, one.id, ranges) then has[one.key], is_changed = nil, true end
			end
		end
		if not has[first.key] then return nil end
		local all = {}
		for _, one in ipairs(group) do all[#all + 1] = has[one.key] and one or nil end
		return all
	end
	local function drop_local(path, id, own, key)
		local statement = own.statement
		if statement.has_call or own.said > 0 or hooks.has_place(path, statement.values.items[statement.index].from, statement.values.items[statement.index].to) then return end
		local source = hooks.read(path)
		if not list_edits.can_go(source, statement.names, statement.index) or not list_edits.can_go(source, statement.values, statement.index) then return end
		finish(key, ("the local '%s'"):format(own.name), path, id, true, nil, { { kind = "local", path = path, at = statement.from, index = statement.index, statement = statement } },
			{ { path = path, from = statement.values.items[statement.index].from, to = statement.values.items[statement.index].to } })
	end
	local function drop_field(path, id, own, field)
		local info = function_at(path, own.func_from)
		local record = not info.reason and info.record
		if not record or record.param_from ~= id or not record.field_names[field] then return end
		local key = path .. ":" .. record.type_from .. "." .. field
		if has_gone[key] or not hooks.can_go(key) then return end
		local takers = { { id = id, info = info, index = record.index } }
		for other, one in in_order(record.others) do takers[#takers + 1] = { id = other, info = function_at(path, one.func_from), index = one.index } end
		local what, index = ("'%s' in %s"):format(field, record.type_name), nil
		for each, name in ipairs(record.names) do if name == field then index = each end end
		local edits, ranges, why = { { kind = "fields", path = path, at = record.type_from, index = index, list = record.fields } }, {}, nil
		for _, taker in ipairs(takers) do
			local is_good, reason = at_calls(path, taker.info, edits, ranges, function(call, shift)
				local argument = call.arguments[taker.index + shift]
				local literal = argument and argument.literal
				if argument and argument.param and (argument.param.id == id or record.others[argument.param.id]) then return nil, argument end
				if not literal or literal.is_shared then return false, "it isn't handed over in a table that is written for this call" end
				for each, name in ipairs(literal.names) do
					if name == field then return { kind = "literal", at = literal.at, index = each, list = literal.items }, { from = literal.items.items[each].from, to = literal.items.items[each].to, has_call = literal.has_calls[each] } end
				end
				return nil
			end)
			if not is_good then why = why or reason or "the way its functions are called is given" end
		end
		for _, taker in ipairs(takers) do
			if is_read(path, taker.id, ranges, field) then return end
		end
		for _, one in ipairs(record.extends) do
			if ask(path, "has " .. one.path .. " " .. one.name .. "." .. field, function() return { handing.has_field(one.path, one.name, field) } end)[1] then why = one.name .. " has it, which this type extends" end
		end
		if not list_edits.can_go(hooks.read(path), record.fields, index) then why = COMMENT end
		finish(key, what, path, record.type_from, why == nil, why, edits, ranges)
	end

	while waiting[1] do
		local one = table.remove(waiting, 1)
		local own, key = about(one.path, one.id), one.path .. ":" .. one.id
		if not has_gone[key] and hooks.can_go(key) then
			if own.func_from then
				local first = plan_of(one.path, one.id)
				if first and not first.is_good and not is_read(one.path, one.id, {}) then finish(key, first.what, one.path, one.id, false, first.why) end
				local all = not has_gone[key] and handed_around(one.path, one.id) or {}
				for _, each in ipairs(all) do
					if not has_gone[each.key] then finish(each.key, each.what, each.path, each.id, true, nil, each.edits, each.ranges) end
				end
			elseif own.statement and not is_read(one.path, one.id, {}) then drop_local(one.path, one.id, own, key) end
		end
		if one.field and own.func_from and not has_gone[key] then drop_field(one.path, one.id, own, one.field) end
	end
	return goes, kept
end
