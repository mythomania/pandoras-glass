-- Settings that are declared once, in functions that read them (everything.declared_settings): the checker knows the type of each from there, and so does everything else that needs to know what there is.
--
--   A table of settings is a function read(at) -> a record with a Setting for each line, made with these:
--     setting(at, name, kind, usual, about, more) -> Setting. optional(at, name, kind, about, more) -> the same, whose value is nil if it isn't set
--     entries(at, name, kind, known, about, more) -> Entries: a table whose names aren't settings. known: the names that people are offered
--     section(at, name, about) -> the `at` for a table inside: colors = Colors.read(section(at, "colors", "Colors.")). whole_section(...): the same for one that doesn't mix with the same table of a lower layer
--       whole_table(at) -> Table, inside such a declaration: is_there: whether a layer has it. to_empty, drop: Changes, as an empty one counts, too
--     cascade(...): as section, for one whose lines are all of one kind. A line that isn't there is as the line `default` of the same table, if that is there
--     named(at, name, read, known, about) -> Named: a table with any number of tables, by the names that people give them
--     has_mistake(at, so) -> whether the table isn't one or has names that aren't declared; for a declaration that has to be careful then, after its last line. so: what follows from that, for the person
--   Setting: own: what is set; nil: nothing is. value: that, or what is usual. to(value) -> a Change that sets it; nil: it isn't set any more
--   Entries: value: what is set, by name. to(name, value) -> a Change
--   Named: names: those there are. at(name) -> the record, also if it isn't there. add(name), drop(name) -> a Change
--   more: follows: other lines of the same table that a line is taken from if it isn't there, the first one that is; they come before `default`. adjusted(value, name): what it is when it comes from that line
--     gone_with: a line of the same table; one that is set in a higher layer hides this line of the lower ones. unset: what people are told that counts if it isn't set
--   Kinds of values: SWITCH, TEXT, COLOR (0xaarrggbb), number(least, most), whole(least, most), choice(choices), text(type, fits, must), list(kind, least, most), without the parts that aren't valid
--
--   declared.read(read, layers, names, wrong, said) -> the record. layers: tables of the file; what is in a later one counts more. names: where they are in the file
--     wrong(why): told of what isn't valid, which doesn't count, and of names that aren't known; or nil. said: gets each value as people see it, by declared.path(names); or nil
--   declared.type(read, known) -> the net.types Type with what can be there. known: lists of names that a declaration takes from at.known
--   declared.rules(read), declared.over(under, over, rules) -> one table that reads like both as layers
--   declared.applied(fields, changes) -> new fields. declared.at(fields, names) -> what is there, or nil. declared.fields_at(fields, names) -> the same for a table; {} if there is none
--   declared.differences(before, after) -> the Changes from one to the other, each for one line
local json = require("web.json")
local looks = require("ui.looks")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)
--: Change = { names = List(String), value = Optional(Json) }
--: Table = { is_there = Boolean, to_empty = Change, drop = Change }
--: Known = { name = String, about = Optional(String) }
-- is_one: it doesn't mix with the same table of a lower layer. gone_with: by line, the lines that hide it if a higher layer has them
--: Rule = { is_one = Boolean, gone_with = Map(String, List(String)) }
--: Rules = Map(String, Rule)
-- is_wrong: it should be a table in some layer, and isn't. inner: the sections in it
--: At = { names = List(String), layers = List(Fields), is_wrong = Boolean, falls_back = Boolean, known = Map(String, List(Known)), declared = Set(String), inner = List(At), fields = Optional(List(types.Field)), wrong = Optional(Function({ String }, {})), said = Optional(Map(String, String)), rules = Optional(Rules) }
--: function Setting(T) return { own = Optional(T), value = T, to = Function({ Optional(T) }, { Change }) } end
--: function Entries(T) return { value = Map(String, T), to = Function({ String, Optional(T) }, { Change }) } end
--: function Named(T) return { names = List(String), at = Function({ String }, { T }), add = Function({ String }, { Change }), drop = Function({ String }, { Change }) } end
-- read: nil if it isn't valid; the function is told why.
--: function Kind(T) return { type = types.Type, read = Function({ Json, Function({ String }, {}) }, { Optional(T) }), write = Function({ T }, { Json }) } end
--: function More(T) return { follows = Optional(List(String)), adjusted = Optional(Function({ T, String }, { T })), gone_with = Optional(String), unset = Optional(String) } end

local DEFAULT = "default"
local function quiet(_) end
--: is_function(quiet, { String }, {})

function M.path(names)
	--: is(names, List(String))
	return table.concat(names, "\0")
end
--: is_function(M.path, { List(String) }, { String })

local function shown(names)
	--: is(names, List(String))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(names) do out[i] = one:find("^[%w_-]+$") and one or "\"" .. one .. "\"" end
	return table.concat(out, ".")
end
--: is_function(shown, { List(String) }, { String })

local function inner_names(at, name)
	--: is(at, At); is(name, String)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(at.names) do out[i] = one end
	out[#out + 1] = name
	return out
end
--: is_function(inner_names, { At, String }, { List(String) })

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })

local function fields_of(value)
	--: is(value, Optional(Json))
	if type(value) == "table" and value.is == "object" then return value.fields end
	return nil
end
--: is_function(fields_of, { Optional(Json) }, { Optional(Fields) })

-- Kinds of values ------------------------------------------------------------------------------------------------

local function switch_of(value, wrong)
	--: is(value, Json); is(wrong, Function({ String }, {}))
	if type(value) == "boolean" then return value end
	wrong("must be true or false")
	return nil
end
--: is_function(switch_of, { Json, Function({ String }, {}) }, { Optional(Boolean) })
local function same_switch(value) return value end
--: is_function(same_switch, { Boolean }, { Json })
M.SWITCH = { type = { is = "boolean" }, read = switch_of, write = same_switch } --: is(M.SWITCH, Kind(Boolean))

function M.text(type_, fits, must)
	--: is(type_, types.Type); is(fits, Function({ String }, { Boolean })); is(must, String)
	return { type = type_, read = function(value, wrong)
		if type(value) == "string" and fits(value) then return value end
		wrong("must be " .. must)
		return nil
	end, write = function(value) return value end }
end
--: is_function(M.text, { types.Type, Function({ String }, { Boolean }), String }, { Kind(String) })
local function any_text(_) return true end
--: is_function(any_text, { String }, { Boolean })
M.TEXT = M.text({ is = "text" }, any_text, "a string")

function M.choice(choices)
	--: is(choices, List(String))
	return M.text({ is = "text", choices = choices }, function(value)
		for _, one in ipairs(choices) do if one == value then return true end end
		return false
	end, "one of: " .. table.concat(choices, ", "))
end
--: is_function(M.choice, { List(String) }, { Kind(String) })

local function amount(least, most, is_whole)
	--: is(least, Number); is(most, Number); is(is_whole, Boolean)
	return { type = { is = "number", is_whole = is_whole, least = least, most = most }, read = function(value, wrong)
		if type(value) == "number" and value >= least and value <= most and (not is_whole or value % 1 == 0) then return value end
		wrong(("must be %s from %s to %s"):format(is_whole and "an integer" or "a number", least, most))
		return nil
	end, write = function(value) return value end }
end
--: is_function(amount, { Number, Number, Boolean }, { Kind(Number) })
function M.number(least, most) return amount(least, most, false) end
--: is_function(M.number, { Number, Number }, { Kind(Number) })
function M.whole(least, most) return amount(least, most, true) end
--: is_function(M.whole, { Number, Number }, { Kind(Number) })

local function color_of(value, wrong)
	--: is(value, Json); is(wrong, Function({ String }, {}))
	local digits = type(value) == "string" and value:match("^#(%x%x%x%x%x%x)$")
	if digits then return looks.of_hex(digits) end
	wrong("must be a color such as #1d2127")
	return nil
end
--: is_function(color_of, { Json, Function({ String }, {}) }, { Optional(Number) })
local function color_text(value) return looks.hex(value % 2 ^ 24 + 0xff000000) end
--: is_function(color_text, { Number }, { Json })
-- The pattern is data.description's SIX_DIGITS.
M.COLOR = { type = { is = "text", format = "color", pattern = "^#[0-9a-fA-F]{6}$" }, read = color_of, write = color_text } --: is(M.COLOR, Kind(Number))

function M.list(kind, least, most)
	--: is(kind, Kind(T)); is(least, Optional(Number)); is(most, Optional(Number))
	return { type = { is = "list", of = kind.type, least = least, most = most }, read = function(value, wrong)
		if type(value) ~= "table" or value.is ~= "list" then
			wrong("must be an array")
			return nil
		end
		local out = {} --: is(out, List(T))
		for i, one in ipairs(value.items) do
			local own = kind.read(one, function(why) wrong(("item %d %s"):format(i, why)) end)
			if own ~= nil then out[#out + 1] = own end
		end
		if least and #out < least or most and #out > most then
			wrong(least and ("must have length %d"):format(least) or most == 1 and "must have at most 1 item" or ("must have at most %d items"):format(most or 0))
			return nil
		end
		return out
	end, write = function(all)
		local items = {} --: is(items, List(Json))
		for i, one in ipairs(all) do items[i] = kind.write(one) end
		return { is = "list", items = items }
	end }
end
--: is_function(M.list, { Kind(T), Optional(Number), Optional(Number) }, { Kind(List(T)) })

-- Lines ----------------------------------------------------------------------------------------------------------

local function described(at, name, type_, about)
	--: is(at, At); is(name, String); is(type_, types.Type); is(about, String)
	at.declared[name] = true
	local fields = at.fields
	if fields then fields[#fields + 1] = { name = name, type = type_, is_required = false, about = about ~= "" and about or nil } end
end

local function line(layer, name, kind)
	--: is(layer, Fields); is(name, String); is(kind, Kind(T))
	local value = layer[name]
	if value == nil then return nil end
	return kind.read(value, quiet)
end
--: is_function(line, { Fields, String, Kind(T) }, { Optional(T) })

local function text_of(value)
	--: is(value, Json)
	if type(value) == "string" then return value elseif type(value) == "number" then return "" .. value end
	return json.write(value)
end
--: is_function(text_of, { Json }, { String })

-- The value that is set, from the highest layer that has one.
local function found(at, name, kind, more)
	--: is(at, At); is(name, String); is(kind, Kind(T)); is(more, Optional(More(T)))
	local follows = {} --: is(follows, List(String))
	for i, one in ipairs(more and more.follows or {}) do follows[i] = one end
	if at.falls_back and name ~= DEFAULT then follows[#follows + 1] = DEFAULT end
	local adjusted, gone_with = more and more.adjusted, more and more.gone_with
	local wrong, rules = at.wrong, at.rules
	if wrong then for _, layer in ipairs(at.layers) do
		local value = layer[name]
		if value ~= nil then kind.read(value, function(why) wrong(shown(inner_names(at, name)) .. " " .. why) end) end
	end end
	local rule = rules and rules[M.path(at.names)]
	if rule then rule.gone_with[name] = gone_with and { gone_with } or follows end
	for i = #at.layers, 1, -1 do
		local layer = at.layers[i]
		if not layer then break end
		local own = line(layer, name, kind)
		if own ~= nil then return own end
		for _, other in ipairs(follows) do
			local value = line(layer, other, kind)
			if value ~= nil then
				if adjusted then return adjusted(value, other) end
				return value
			end
		end
		if gone_with and layer[gone_with] ~= nil then break end
	end
	return nil
end
--: is_function(found, { At, String, Kind(T), Optional(More(T)) }, { Optional(T) })

local function say(at, name, value, unset)
	--: is(at, At); is(name, String); is(value, Optional(Json)); is(unset, Optional(String))
	local said = at.said
	if not said then return end
	local text = unset
	if value ~= nil then text = text_of(value) end
	if text then said[M.path(inner_names(at, name))] = text end
end
--: is_function(say, { At, String, Optional(Json), Optional(String) }, {})

function M.setting(at, name, kind, usual, about, more)
	--: is(at, At); is(name, String); is(kind, Kind(T)); is(usual, T); is(about, String); is(more, Optional(More(T)))
	described(at, name, kind.type, about)
	local own, value = found(at, name, kind, more), usual --: is(value, T)
	if own ~= nil then value = own end
	if at.said then say(at, name, kind.write(value), nil) end
	return { own = own, value = value, to = function(new)
		if new == nil then return { names = inner_names(at, name), value = nil } end
		return { names = inner_names(at, name), value = kind.write(new) }
	end }
end
--: is_function(M.setting, { At, String, Kind(T), T, String, Optional(More(T)) }, { Setting(T) })

function M.optional(at, name, kind, about, more)
	--: is(at, At); is(name, String); is(kind, Kind(T)); is(about, String); is(more, Optional(More(T)))
	described(at, name, kind.type, about)
	local own = found(at, name, kind, more)
	if at.said then
		local value = nil --: is(value, Optional(Json))
		if own ~= nil then value = kind.write(own) end
		say(at, name, value, more and more.unset)
	end
	return { own = own, value = own, to = function(new)
		if new == nil then return { names = inner_names(at, name), value = nil } end
		return { names = inner_names(at, name), value = kind.write(new) }
	end }
end
--: is_function(M.optional, { At, String, Kind(T), String, Optional(More(T)) }, { Setting(Optional(T)) })

-- Tables ---------------------------------------------------------------------------------------------------------

local function inside(at, name, is_one, falls_back)
	--: is(at, At); is(name, String); is(is_one, Boolean); is(falls_back, Boolean)
	local names, layers, wrong, rules = inner_names(at, name), {}, at.wrong, at.rules --: is(layers, List(Fields))
	local is_wrong = false
	for _, layer in ipairs(at.layers) do
		local value = layer[name]
		local fields = fields_of(value)
		if fields then
			if is_one then layers = {} end
			layers[#layers + 1] = fields
		elseif value ~= nil then
			is_wrong = true
			if wrong then wrong(shown(names) .. " must be a table") end
		end
	end
	if rules then rules[M.path(names)] = { is_one = is_one, gone_with = {} } end
	return { names = names, layers = layers, is_wrong = is_wrong, falls_back = falls_back, known = at.known, declared = {}, inner = {}, fields = at.fields and {} or nil, wrong = wrong, said = at.said, rules = rules }
end
--: is_function(inside, { At, String, Boolean, Boolean }, { At })

local function tell_unknown(at)
	--: is(at, At)
	local wrong = at.wrong
	if not wrong then return end
	for _, layer in ipairs(at.layers) do for name in pairs(layer) do if not at.declared[name] then wrong(shown(inner_names(at, name)) .. " is unknown") end end end
	for _, one in ipairs(at.inner) do tell_unknown(one) end
end
--: is_function(tell_unknown, { At }, {})

function M.has_mistake(at, so)
	--: is(at, At); is(so, String)
	local is_one = at.is_wrong
	for _, layer in ipairs(at.layers) do for name in pairs(layer) do is_one = is_one or not at.declared[name] end end
	local wrong = at.wrong
	if is_one and wrong then wrong(shown(at.names) .. ": " .. so) end
	return is_one
end
--: is_function(M.has_mistake, { At, String }, { Boolean })

-- These give the `at` and not what is read from it, as only that lets the compiler for pages prove what each field of a declaration is.
local function within(at, name, about, is_one, falls_back)
	--: is(at, At); is(name, String); is(about, String); is(is_one, Boolean); is(falls_back, Boolean)
	local inner = inside(at, name, is_one, falls_back)
	at.inner[#at.inner + 1] = inner
	described(at, name, { is = "record", fields = inner.fields or {} }, about)
	return inner
end
--: is_function(within, { At, String, String, Boolean, Boolean }, { At })
function M.section(at, name, about) return within(at, name, about, false, false) end
--: is_function(M.section, { At, String, String }, { At })
function M.whole_section(at, name, about) return within(at, name, about, true, false) end
--: is_function(M.whole_section, { At, String, String }, { At })
function M.cascade(at, name, about) return within(at, name, about, false, true) end
--: is_function(M.cascade, { At, String, String }, { At })
function M.whole_table(at)
	--: is(at, At)
	return { is_there = #at.layers > 0, to_empty = { names = at.names, value = object({}) }, drop = { names = at.names, value = nil } }
end
--: is_function(M.whole_table, { At }, { Table })

function M.entries(at, name, kind, known, about, more)
	--: is(at, At); is(name, String); is(kind, Kind(T)); is(known, List(Known)); is(about, String); is(more, Optional(More(T)))
	local inner = inside(at, name, false, false)
	local value, wrong, gone_with, rules = {}, at.wrong, more and more.gone_with, at.rules --: is(value, Map(String, T))
	local rule = rules and rules[M.path(at.names)]
	if rule and gone_with then rule.gone_with[name] = { gone_with } end
	for _, layer in ipairs(at.layers) do
		if gone_with and layer[gone_with] ~= nil then value = {} end
		for key, one in pairs(fields_of(layer[name]) or {}) do
			local own = kind.read(one, function(why) if wrong then wrong(shown(inner_names(inner, key)) .. " " .. why) end end)
			if own ~= nil then value[key] = own end
		end
	end
	if at.said then for key, one in pairs(value) do say(inner, key, kind.write(one), nil) end end
	local fields = {} --: is(fields, List(types.Field))
	for i, one in ipairs(known) do fields[i] = { name = one.name, type = kind.type, is_required = false, about = one.about } end
	described(at, name, { is = "record", fields = fields, others = kind.type }, about)
	return { value = value, to = function(key, new)
		if new == nil then return { names = inner_names(inner, key), value = nil } end
		return { names = inner_names(inner, key), value = kind.write(new) }
	end }
end
--: is_function(M.entries, { At, String, Kind(T), List(Known), String, Optional(More(T)) }, { Entries(T) })

function M.named(at, name, read, known, about)
	--: is(at, At); is(name, String); is(read, Function({ At }, { T })); is(known, List(Known)); is(about, String)
	local inner = inside(at, name, false, false)
	local names, is_in = {}, {} --: is(names, List(String)); is(is_in, Set(String))
	for _, layer in ipairs(inner.layers) do for key in pairs(layer) do
		if not is_in[key] then names[#names + 1] = key end
		is_in[key] = true
	end end
	table.sort(names)
	local function of(key)
		--: is(key, String)
		local one = inside(inner, key, false, false)
		local out = read(one)
		tell_unknown(one)
		return out
	end
	--: is_function(of, { String }, { T })
	if at.wrong or at.said then for _, key in ipairs(names) do of(key) end end
	if at.fields then
		local one, fields = inside(inner, "", false, false), {} --: is(fields, List(types.Field))
		read(one)
		local type_ = { is = "record", fields = one.fields or {} } --: is(type_, types.Type)
		for i, each in ipairs(known) do fields[i] = { name = each.name, type = type_, is_required = false, about = each.about } end
		described(at, name, { is = "record", fields = fields, others = type_ }, about)
	else at.declared[name] = true end
	return { names = names, at = of, add = function(key) return { names = inner_names(inner, key), value = object({}) } end, drop = function(key) return { names = inner_names(inner, key), value = nil } end }
end
--: is_function(M.named, { At, String, Function({ At }, { T }), List(Known), String }, { Named(T) })

-- Whole declarations ---------------------------------------------------------------------------------------------

function M.read(read, layers, names, wrong, said)
	--: is(read, Function({ At }, { T })); is(layers, List(Fields)); is(names, List(String)); is(wrong, Optional(Function({ String }, {}))); is(said, Optional(Map(String, String)))
	local at = { names = names, layers = layers, is_wrong = false, falls_back = false, known = {}, declared = {}, inner = {}, fields = nil, wrong = wrong, said = said, rules = nil } --: is(at, At)
	local out = read(at)
	tell_unknown(at)
	return out
end
--: is_function(M.read, { Function({ At }, { T }), List(Fields), List(String), Optional(Function({ String }, {})), Optional(Map(String, String)) }, { T })

function M.type(read, known)
	--: is(read, Function({ At }, { T })); is(known, Map(String, List(Known)))
	local fields = {} --: is(fields, List(types.Field))
	read({ names = {}, layers = {}, is_wrong = false, falls_back = false, known = known, declared = {}, inner = {}, fields = fields, wrong = nil, said = nil, rules = nil })
	return { is = "record", fields = fields }
end
--: is_function(M.type, { Function({ At }, { T }), Map(String, List(Known)) }, { types.Type })

function M.rules(read)
	--: is(read, Function({ At }, { T }))
	local rules = { [""] = { is_one = false, gone_with = {} } } --: is(rules, Rules)
	read({ names = {}, layers = {}, is_wrong = false, falls_back = false, known = {}, declared = {}, inner = {}, fields = nil, wrong = nil, said = nil, rules = rules })
	return rules
end
--: is_function(M.rules, { Function({ At }, { T }) }, { Rules })

local function over_in(under, over, rules, names)
	--: is(under, Fields); is(over, Fields); is(rules, Rules); is(names, List(String))
	local out, rule = {}, rules[M.path(names)] --: is(out, Fields)
	for name, value in pairs(under) do
		local is_hidden = false
		for _, other in ipairs(rule and over[name] == nil and rule.gone_with[name] or {}) do is_hidden = is_hidden or over[other] ~= nil end
		if not is_hidden then out[name] = value end
	end
	for name, value in pairs(over) do
		local own = { unpack(names) } --: is(own, List(String))
		own[#own + 1] = name
		local inner, below, above = rules[M.path(own)], fields_of(out[name]), fields_of(value)
		local line_rule = rule and rule.gone_with[name]
		local is_other = false
		for _, other in ipairs(line_rule or {}) do is_other = is_other or over[other] ~= nil end
		if below and above and inner and not inner.is_one and not is_other then out[name] = object(over_in(below, above, rules, own)) else out[name] = value end
	end
	return out
end
--: is_function(over_in, { Fields, Fields, Rules, List(String) }, { Fields })
function M.over(under, over, rules) return over_in(under, over, rules, {}) end
--: is_function(M.over, { Fields, Fields, Rules }, { Fields })

function M.at(fields, names)
	--: is(fields, Fields); is(names, List(String))
	local value = object(fields) --: is(value, Optional(Json))
	for _, name in ipairs(names) do
		local inner = fields_of(value)
		value = inner and inner[name]
	end
	return value
end
--: is_function(M.at, { Fields, List(String) }, { Optional(Json) })
function M.fields_at(fields, names) return fields_of(M.at(fields, names)) or {} end
--: is_function(M.fields_at, { Fields, List(String) }, { Fields })

local function between(before, after, names, out)
	--: is(before, Fields); is(after, Fields); is(names, List(String)); is(out, List(Change))
	local all = {} --: is(all, List(String))
	for name in pairs(before) do all[#all + 1] = name end
	for name in pairs(after) do if before[name] == nil then all[#all + 1] = name end end
	table.sort(all)
	for _, name in ipairs(all) do
		local own, one, other = { unpack(names) }, before[name], after[name] --: is(own, List(String))
		own[#own + 1] = name
		local from, to = fields_of(one), fields_of(other)
		if from and to and next(from) ~= nil and next(to) ~= nil then between(from, to, own, out)
		elseif one ~= other and (one == nil or other == nil or json.write_any(one) ~= json.write_any(other)) then out[#out + 1] = { names = own, value = other } end
	end
end
--: is_function(between, { Fields, Fields, List(String), List(Change) }, {})
function M.differences(before, after)
	--: is(before, Fields); is(after, Fields)
	local out = {} --: is(out, List(Change))
	between(before, after, {}, out)
	return out
end
--: is_function(M.differences, { Fields, Fields }, { List(Change) })

function M.applied(fields, changes)
	--: is(fields, Fields); is(changes, List(Change))
	local function with(from, names, i, value)
		--: is(from, Fields); is(names, List(String)); is(i, Number); is(value, Optional(Json))
		local out, name = {}, names[i] or "" --: is(out, Fields)
		for key, one in pairs(from) do out[key] = one end
		if i >= #names then out[name] = value
		elseif value ~= nil or fields_of(from[name]) then out[name] = object(with(fields_of(from[name]) or {}, names, i + 1, value)) end
		return out
	end
	--: is_function(with, { Fields, List(String), Number, Optional(Json) }, { Fields })
	for _, one in ipairs(changes) do fields = with(fields, one.names, 1, one.value) end
	return fields
end
--: is_function(M.applied, { Fields, List(Change) }, { Fields })

return M
