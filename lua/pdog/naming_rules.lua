-- Rules that replace vague names with the terms of docs/vocabulary.md, based on the type and role of a symbol. Applied by lua/annotated_lua/rename.lua.
--
--   vague_names: names that don't describe what they stand for. Every local, parameter, loop variable and function with such a name has to be renamed, by a rule or by hand
--   rules: the first rule that returns a name is used. NamingRule: rule_id, name_for(facts) -> new name, or nil if the rule doesn't apply. facts: see lua/annotated_lua/symbol_facts.lua

--: SymbolUses = {
--:   list_index = Optional(Boolean),
--:   string_position = Optional(Boolean),
--:   buffer_offset = Optional(Boolean),
--:   concatenated = Optional(Boolean),
--:   is_called_as_statement = Optional(Boolean),
--:   called_for_result = Optional(Boolean),
--: }
--: SymbolFacts = {
--:   symbol_name = String,
--:   symbol_role = String,
--:   symbol_type_text = Optional(String),
--:   value_kind = Optional(String),
--:   declared_type_name = Optional(String),
--:   is_declared_union = Boolean,
--:   item_kind = Optional(String),
--:   item_type_name = Optional(String),
--:   can_be_nil = Boolean,
--:   function_result_types = Optional(List(String)),
--:   initial_name = Optional(String),
--:   is_copy = Boolean,
--:   result_position = Optional(Number),
--:   is_loop_value = Boolean,
--:   names_in_file = Map(String, Boolean),
--:   symbol_uses = SymbolUses,
--: }
--: NamingRule = {
--:   rule_id = String,
--:   name_for = Function({ SymbolFacts }, { Optional(String) }),
--: }

local function set_of(words)
	--: is(words, String)
	--: returns(Map(String, Boolean))
	local set = {} --: is(set, Map(String, Boolean))
	for word in words:gmatch("%S+") do set[word] = true end
	return set
end

local VAGUE_NAMES = set_of([[
	told tell hear heard hearing why why_not trouble one one_ own given around said go_on at out left found is there begins ends most least here wanted known got
	seen kept made asked shown listed held taken chosen ended which what how where who by on of whole inside beside outside over under other others more rest each
	about look big small high wide long thing things did does gone let_go give_up next_one again
]])

-- Words that a rule may use as the name of a value if its type or its list has that name. Other type names are ignored, because many are adjectives, verbs or phrases.
-- Add nouns after renaming types, so that the rules apply to more values.
local NOUNS = set_of([=[
	action address affine animation answer application archive argument arguments attachment attribute axis battery binding block bookmark box branch builder button byte call caller candidate
	caption card case category cell change character chat child choice chunk claim code collection color column command comment commit completion component condition conflict connection contact
	content control copy count currency database declaration decoration definition delta descriptor device diagnostic dialog difference digit directory disk document download draft edge edit editor
	effect element emphasis encoding entry event extension face failure family feature field file filter fold folder font format fragment frame function game glyph gradient graph group handle header
	heading height history icon image index input interface item key label lane language layer layout length level library limit line link list listener location login lookup loss mail map mark mask
	match member memory menu message method metric modifier module mount name network node note notebook notice notification number object operand operation operator option order origin outline output
	pack package packet page paint pair palette panel paragraph parameter parent part passage password patch path pattern phase picture pixel plane plugin point port position preference printer
	problem process product profile program project property query question range reader recipient record rect recording region reminder reply report repository request response result review route
	row rule sample schedule schema scope screen screenshot section segment selection selector sensor sentence separator sequence server service session setting settings shape sheet shortcut side signal
	signature size slot snapshot socket sound source span statement status step stream stroke style subfolder subtitle suggestion summary surface symbol tab table tag target task template tensor terminal
	text texture thread thumbnail tile timer token tool toolbar track transition translation tree unit update user value variable vector version vertex view visitor voice volume waveform weekday
	widget width window word writer zone
]=])

local IRREGULAR_PLURALS = { child = "children", index = "indices", entry = "entries" } --: is(IRREGULAR_PLURALS, Map(String, String))
local IRREGULAR_SINGULARS = { children = "child", indices = "index", vertices = "vertex", matrices = "matrix", axes = "axis" } --: is(IRREGULAR_SINGULARS, Map(String, String))
-- Words that end in "s" and aren't plurals.
local SINGULARS_WITH_S = set_of("address process class status access progress canvas alias bus bias basis axis radius focus this always news series species lens css js os gas plus minus less pass press loss cross across towards")

local PREPOSITIONS = set_of("of by in to from for with at on as per")

local function plural(noun)
	--: is(noun, String)
	--: returns(String)
	local last = noun:match("[^_]+$") or noun
	local irregular = IRREGULAR_PLURALS[last]
	if irregular then return noun:sub(1, -#last - 1) .. irregular end
	if noun:find("[^aeiou]y$") then return noun:sub(1, -2) .. "ies" end
	if noun:find("s$") or noun:find("x$") or noun:find("[cs]h$") then return noun .. "es" end
	return noun .. "s"
end
local function singular(noun)
	--: is(noun, String)
	--: returns(Optional(String))
	local last = noun:match("[^_]+$")
	if not last or NOUNS[noun] or SINGULARS_WITH_S[last] then return nil end
	-- The plural in `sounds_of_keys` is the first word, and in `spans_by_path` neither.
	for word in noun:gmatch("[^_]+") do
		if PREPOSITIONS[word] then return nil end
	end
	local irregular = IRREGULAR_SINGULARS[last]
	if irregular then return noun:sub(1, -#last - 1) .. irregular end
	if last:find("ies$") and #last > 4 then return noun:sub(1, -4) .. "y" end
	if last:find("sses$") or last:find("xes$") or last:find("[cs]hes$") then return noun:sub(1, -3) end
	if last:find("[^su]s$") and #last > 3 then return noun:sub(1, -2) end
	return nil
end

-- "KeySoundPack" -> "key_sound_pack", "HTTPRequest" -> "http_request"
local function snake_case(type_name)
	--: is(type_name, String)
	--: returns(String)
	return (type_name:gsub("(%u+)(%u%l)", "%1_%2"):gsub("([%l%d])(%u)", "%1_%2"):lower())
end
local function is_noun(name)
	--: is(name, String)
	--: returns(Boolean)
	if not NOUNS[name:match("[^_]+$") or ""] then return false end
	for word in name:gmatch("[^_]+") do
		if VAGUE_NAMES[word] or PREPOSITIONS[word] or word:find("%d") then return false end
	end
	return true
end
local function type_noun(type_name)
	--: is(type_name, Optional(String))
	--: returns(Optional(String))
	local noun = type_name and snake_case(type_name)
	return noun and is_noun(noun) and noun or nil
end

local CALLBACK_NAMES = set_of("told tell hear heard ended")
local ERROR_NAMES = set_of("why trouble")
-- Names without any meaning of their own, which the noun of the type can replace
local PLACEHOLDERS = set_of("one own given found got said there it here made shown listed held taken out wanted known asked seen kept")

local RULES = {
	{ rule_id = "a function parameter that receives the result of an asynchronous operation is `callback`", name_for = function(facts)
		if facts.symbol_role == "parameter" and CALLBACK_NAMES[facts.symbol_name] and facts.declared_type_name == "Told" then return "callback" end
		return nil
	end },
	{ rule_id = "a function parameter that returns nothing and is only called to report is `callback`", name_for = function(facts)
		if facts.symbol_role == "parameter" and CALLBACK_NAMES[facts.symbol_name] and facts.function_result_types and #facts.function_result_types == 0 then return "callback" end
		return nil
	end },
	{ rule_id = "a function parameter without a known type that is only called as a statement is `callback`", name_for = function(facts)
		if facts.symbol_role == "parameter" and CALLBACK_NAMES[facts.symbol_name] and not facts.value_kind and facts.symbol_uses.is_called_as_statement and not facts.symbol_uses.called_for_result then return "callback" end
		return nil
	end },
	{ rule_id = "the message of an error that pcall caught is `error_message`", name_for = function(facts)
		if ERROR_NAMES[facts.symbol_name] and facts.declared_type_name == "LuaErrorMessage" then return "error_message" end
		return nil
	end },
	{ rule_id = "a list of strings that is passed to table.concat is `parts`", name_for = function(facts)
		if (facts.symbol_name == "out" or facts.symbol_name == "said") and facts.symbol_role == "local" and facts.value_kind == "list" and facts.item_kind == "string" and facts.symbol_uses.concatenated then return "parts" end
		return nil
	end },
	{ rule_id = "a value of any JSON type is `json_value`", name_for = function(facts)
		if PLACEHOLDERS[facts.symbol_name] and facts.symbol_role ~= "function" and facts.symbol_type_text == "OneOf(String, Number, Boolean, Null, Items, Object)" then return "json_value" end
		return nil
	end },
	{ rule_id = "an optional string returned as the second or a later result is `error_message`", name_for = function(facts)
		if ERROR_NAMES[facts.symbol_name] and facts.symbol_role == "local" and facts.value_kind == "string" and facts.can_be_nil and facts.result_position and facts.result_position > 1 then return "error_message" end
		return nil
	end },
	{ rule_id = "a string parameter with the name of an error is `error_message`", name_for = function(facts)
		if ERROR_NAMES[facts.symbol_name] and facts.symbol_role == "parameter" and facts.value_kind == "string" then return "error_message" end
		return nil
	end },
	{ rule_id = "a result other than \"done\" is `error_result`", name_for = function(facts)
		local text = facts.symbol_type_text or ""
		if ERROR_NAMES[facts.symbol_name] and (facts.declared_type_name == "Trouble" and facts.is_declared_union or text:find("OneOf(Failed, NotNow, Unclear, Stopped)", 1, true)) then return "error_result" end
		return nil
	end },
	{ rule_id = "a parameter with the type Result is `result`", name_for = function(facts)
		local is_result = facts.declared_type_name == "Result" or (facts.symbol_type_text or ""):find("^OneOf%(Done%(") ~= nil and (facts.symbol_type_text or ""):find("Failed, NotNow, Unclear, Stopped", 1, true) ~= nil
		if facts.symbol_role == "parameter" and is_result then return "result" end
		return nil
	end },
	{ rule_id = "`seen` is correct for a set of visited keys", name_for = function(facts)
		if facts.symbol_name == "seen" and facts.value_kind == "set" then return "seen" end
		return nil
	end },
	{ rule_id = "the numbers `wide` and `high` are `width` and `height`", name_for = function(facts)
		if facts.value_kind ~= "number" then return nil end
		-- `low` and `high` together are bounds.
		return facts.symbol_name == "wide" and "width" or facts.symbol_name == "high" and not facts.names_in_file.low and "height" or nil
	end },
	{ rule_id = "the second value of a declared type in a comparison is `other_` and the name of the type", name_for = function(facts)
		if facts.symbol_name ~= "other" or facts.symbol_role == "function" or facts.value_kind ~= "named" then return nil end
		local noun = type_noun(facts.declared_type_name)
		return noun and "other_" .. noun or nil
	end },
	{ rule_id = "the value variable of a loop has the singular of the list's name", name_for = function(facts)
		if facts.is_loop_value and facts.is_copy and VAGUE_NAMES[facts.symbol_name] and facts.initial_name then
			local noun = singular(facts.initial_name)
			return noun and is_noun(noun) and noun or nil
		end
		return nil
	end },
	{ rule_id = "a value of a declared type has the name of the type", name_for = function(facts)
		if PLACEHOLDERS[facts.symbol_name] and facts.symbol_role ~= "function" and facts.value_kind == "named" then return type_noun(facts.declared_type_name) end
		return nil
	end },
	{ rule_id = "a list of a declared type has the plural of the type's name", name_for = function(facts)
		if (PLACEHOLDERS[facts.symbol_name] or facts.symbol_name == "all") and facts.symbol_role ~= "function" and facts.value_kind == "list" then
			local noun = type_noun(facts.item_type_name)
			return noun and plural(noun) or nil
		end
		return nil
	end },
	{ rule_id = "a number passed to a string method as a position is `position`", name_for = function(facts)
		if facts.symbol_name == "at" and facts.value_kind == "number" and facts.symbol_uses.string_position and not facts.symbol_uses.list_index then return "position" end
		return nil
	end },
	{ rule_id = "a number that a list is indexed with is `index`", name_for = function(facts)
		if facts.symbol_name == "at" and facts.value_kind == "number" and facts.symbol_uses.list_index and not facts.symbol_uses.string_position and not facts.symbol_uses.buffer_offset then return "index" end
		return nil
	end },
	{ rule_id = "a number passed to a buffer as an index is `offset`", name_for = function(facts)
		if facts.symbol_name == "at" and facts.value_kind == "number" and facts.symbol_uses.buffer_offset and not facts.symbol_uses.string_position and not facts.symbol_uses.list_index then return "offset" end
		return nil
	end },
} --: is(RULES, List(NamingRule))

return { vague_names = VAGUE_NAMES, rules = RULES }
