-- The sources of the search window (docs/launcher.md): what a source is, how well a typed text fits a name, which sources a text is addressed to, and what was chosen before.
--
--   Source: id: never changes; settings and what was chosen are kept by it. label: what people call it, such as "Games"
--     scope: words that address a text to it: "game portal", or "in:game portal" anywhere in the text. Several sources can have the same word
--     asked: "always"; "when named": only for a text that is addressed to it
--     is_at_once: it answers within the call, from what is in memory, so it's asked at each key. Others are asked after a pause in typing
--     open(tools) -> an Asked, or nil and why it can't be had on this computer. Called once, when it's first asked: until then a source costs nothing
--       tools: copy(text): to the clipboard
--   Asked: ask(words, add, ended, again) -> a Running, or nil if it's done at once
--     add(entries): any number of times, now or later. ended(why): nothing more comes; why: nil, or why it couldn't look, which the window says. again(): asks all sources once more, for an entry that changes what is searched
--     A source decides what fits. For an empty text it gives what it wants to be shown before anything is typed, or nothing
--   Entry: item: as in ui.palette. Its rank is set by the search window, unless it has is_first or is_offer. fit: how well the text fits, if the name alone doesn't say it:
--     4: only with what it's in, such as its folder. 5: only by something else, such as its content. nil: by its label
--     opens: the address of what picking it opens. copies: the text that picking it copies. For a search window that is elsewhere, such as in a page, where `run` can't be called; an entry with neither isn't shown there
--
--   sources.of_reading(id, label, scope, load) -> a Source of what a query_answers.query_answer reads the text as. load() -> the Reading, when it's first asked. An answer comes before everything else, and picking it copies it
--   sources.fit(name, folded) -> 1: the name is the text. 2: it has all words and begins with the first. 3: it has all words. nil: it doesn't. folded: the words, as unicode.text_operations' fold gives them
--   sources.addressed(all, text) -> the sources that this text is for, and the text without the words that say so. is_named: whether it named any
--   sources.rank(fit, use, place, places) -> the rank for ui.palette: the fit first, then use from 0 to 1, then the place of the source among all. Always below the next fit
--   sources.chosen(state, changed) -> Chosen: what people chose for which text. state: plain data that is kept, sources.no_choices() at first
--     choose(text, id). score(text, id) -> from 0 to 1: how much it was chosen for this text, and a little for any text. Recent choices outweigh old ones
--     At most TEXTS typed texts are kept, and at most THINGS things for any text; the least recently chosen go first.
local finding = require("search.searchable")
local property = require("search.property")
local palettes = require("ui.palette")
local readings = require("query_answers.query_answer")
local results = require("results")
local texts = require("unicode.text_operations")

local M = {}

--: Entry = { item = palettes.PaletteItem, fit = Optional(Number), opens = Optional(String), copies = Optional(String) }
--: SearchFunction = Function({ String, Function({ List(Entry) }, {}), Function({ Optional(String) }, {}), Function({}, {}) }, { Optional(results.Operation) })
local Asked = {} --: is_interface(Asked)
function Asked.ask(search_text, add_search_entries, on_search_ended, ask_all_sources_again)
	--: is(search_text, String); is(add_search_entries, Function({ List(Entry) }, {})); is(on_search_ended, Function({ Optional(String) }, {})); is(ask_all_sources_again, Function({}, {}))
	--: returns(Optional(results.Operation))
end
--: SearchSourceDependencies = { copy = Function({ String }, {}) }
--: is_data_type(SearchSourceDependencies)
local Source = {} --: is_interface(Source)
Source.is_at_once = {} --: is_interface_field(Source.is_at_once, Optional(Boolean))
Source.id = {} --: is_interface_field(Source.id, String)
Source.label = {} --: is_interface_field(Source.label, String)
Source.scope = {} --: is_interface_field(Source.scope, List(String))
Source.activation_condition = {} --: is_interface_field(Source.activation_condition, OneOf("always", "when named"))
function Source.open(search_source_dependencies)
	--: is(search_source_dependencies, SearchSourceDependencies)
	--: returns(Optional(Asked), Optional(String))
end
--: Use = { weight = Number, at = Number }
--: Uses = { clock = Number, uses = Map(String, Use) }
--: State = { typed = Map(String, Uses), order = List(String), all = Uses }
--: Chosen = { choose = Function({ String, String }, {}), score = Function({ String, String }, { Number }) }

-- After so many choices an old one weighs half; with so much weight a thing is halfway to the top.
local HALF_LIFE, HALFWAY = 30, 2
local TEXTS, THINGS = 200, 1000
M.TEXTS = TEXTS

-- Asks something that can be searched (finding.Findable) and adds up to `most` of what it finds, each as entry_of makes it. ended(why) as a source's. -> a Running
function M.found(findable, conditions, most, entry_of, add, ended)
	--: is(findable, finding.SearchableSource(T)); is(conditions, List(property.Condition)); is(most, Number); is(entry_of, Function({ T }, { Entry }))
	--: is(add, Function({ List(Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
	--: returns(results.Operation)
	local count, running, is_stopped = 0, nil, false --: is(running, Optional(results.Operation))
	local function hear(part)
		--: is(part, results.Result(results.ListPage(T)))
		if is_stopped then return end
		if part.discriminator ~= "done" then return ended(results.error_message_from_result(part)) end
		local out = {} --: is(out, List(Entry))
		for _, one in ipairs(part.value.items) do
			if count >= most then break end
			count = count + 1
			out[#out + 1] = entry_of(one)
		end
		if #out > 0 then add(out) end
		local more = part.value.list_more
		if more and count < most then running = more(hear) else ended(nil) end
	end
	--: is(hear, results.ResultCallback(results.ListPage(T)))
	running = findable.find_items(conditions, hear)
	return { cancel = function()
		local now = running
		is_stopped = true
		if now then now.cancel() end
	end }
end

function M.of_reading(id, label, scope, load)
	--: is(id, String); is(label, String); is(scope, List(String)); is(load, Function({}, { readings.AnswerProvider }))
	--: returns(Source)
	return { id = id, label = label, scope = scope, activation_condition = "always", is_at_once = true, open = function(tools)
		local reading = load()
		return { ask = function(words, add, ended)
			local out = {} --: is(out, List(Entry))
			for i, one in ipairs(reading.read(words)) do
				local text = one.text
				out[i] = { item = { is_first = true, key = id .. " " .. text, label = text, secondary_text = one.secondary_text .. " · Enter to copy", run = function() tools.copy(text) end }, fit = nil, copies = text }
			end
			add(out)
			ended()
			return nil
		end }, nil
	end }
end

function M.fit(name, folded)
	--: is(name, String); is(folded, List(String))
	--: returns(Optional(Number))
	local own, first = texts.lowercase_ascii(name), folded[1]
	if not first then return nil end
	if own == table.concat(folded, " ") then return 1 end
	for _, word in ipairs(folded) do if not own:find(word, 1, true) then return nil end end
	return texts.starts_with(own, first) and 2 or 3
end

function M.addressed(all, text)
	--: is(all, List(Source)); is(text, String)
	--: returns(List(Source), String, Boolean)
	local named, rest = {}, {} --: is(named, Set(String)); is(rest, List(String))
	local is_first = true
	for word in text:gmatch("%S+") do
		local folded = texts.lowercase_ascii(word)
		local scope = folded:match("^in:(.+)$")
		-- A scope word alone at the start counts once a space follows it, so that "game" still finds things with that name while it's typed.
		if not scope and is_first and text:find("^%s*%S+%s") then
			for _, source in ipairs(all) do for _, own in ipairs(source.scope) do if own == folded then scope = folded end end end
		end
		is_first = false
		if scope then named[scope] = true else rest[#rest + 1] = word end
	end
	local out = {} --: is(out, List(Source))
	if not next(named) then
		for _, source in ipairs(all) do if source.activation_condition == "always" then out[#out + 1] = source end end
		return out, text, false
	end
	for _, source in ipairs(all) do
		local is_in = named[texts.lowercase_ascii(source.id)] or false
		for _, own in ipairs(source.scope) do is_in = is_in or named[own] or false end
		if is_in then out[#out + 1] = source end
	end
	return out, table.concat(rest, " "), true
end

function M.rank(fit, use, place, places)
	--: is(fit, Number); is(use, Number); is(place, Number); is(places, Number)
	--: returns(Number)
	return fit + 0.9 * (1 - use) + 0.09 * place / math.max(places, 1)
end

function M.no_choices()
	--: returns(State)
	return { typed = {}, order = {}, all = { clock = 0, uses = {} } }
end

local function weight_in(uses, id)
	--: is(uses, Optional(Uses)); is(id, String)
	--: returns(Number)
	local use = uses and uses.uses[id]
	if not uses or not use then return 0 end
	return use.weight * 2 ^ ((use.at - uses.clock) / HALF_LIFE)
end

local function count_in(uses, id)
	--: is(uses, Uses); is(id, String)
	--: returns()
	local before = weight_in(uses, id)
	uses.clock = uses.clock + 1
	local now = { at = uses.clock, weight = before * 2 ^ (-1 / HALF_LIFE) + 1 } --: is(now, Use)
	uses.uses[id] = now
end

function M.create_choice_history(state, changed)
	--: is(state, State); is(changed, Function({}, {}))
	--: returns(Chosen)
	local things = 0
	for _ in pairs(state.all.uses) do things = things + 1 end
	return { choose = function(text, id)
		local typed = texts.lowercase_ascii(text):gsub("%s+", " ")
		if typed ~= "" and typed ~= " " then
			local uses = state.typed[typed] or { clock = 0, uses = {} }
			--: is(uses, Uses)
			for i, one in ipairs(state.order) do if one == typed then
				table.remove(state.order, i)
				break
			end end
			state.typed[typed] = uses
			state.order[#state.order + 1] = typed
			count_in(uses, id)
			while #state.order > TEXTS do state.typed[table.remove(state.order, 1) or ""] = nil end
		end
		if not state.all.uses[id] then things = things + 1 end
		count_in(state.all, id)
		if things > THINGS then
			-- The weaker half goes: those chosen longest ago, as weights fall with time.
			local ids = {} --: is(ids, List(String))
			for each in pairs(state.all.uses) do ids[#ids + 1] = each end
			table.sort(ids, function(a, b) return weight_in(state.all, a) > weight_in(state.all, b) end)
			for i = math.floor(THINGS / 2) + 1, #ids do state.all.uses[ids[i] or ""] = nil end
			things = math.floor(THINGS / 2)
		end
		changed()
	end, score = function(text, id)
		local typed = texts.lowercase_ascii(text):gsub("%s+", " ")
		local here, anywhere = weight_in(state.typed[typed], id), weight_in(state.all, id)
		local for_text = here / (here + HALFWAY)
		return for_text + (1 - for_text) * 0.5 * anywhere / (anywhere + HALFWAY)
	end }
end

M.Asked, M.Source = Asked, Source
return M
