-- A list that isn't a folder (search.item_list) as a source of the search window (pdog.palette_sources): its rows, found by their names and by the texts of their properties, as
-- the search has one text for everything that is said of a thing. Any kind of list gets its source from this; what differs between kinds is in the options.
--
--   listing_source.new(o) -> a sources.Source. o:
--     id, label, scope: as a Source has them. said: what one row is, in the result's note ("Running program")
--     kind: the list's (pdog.list_sorting). shows: ids of its parts whose values the note has too, after `said`, each as label and value ("PID 4321"), so that rows with
--       the same name can be told apart. written(name, value): as pdog.display_text writes a value
--     list(told): the listing's `list`. row_of(one) -> one of its rows as a search.item_list Row
--     at_of(key) -> the address of the row with this key. open(at, name): shows what is at an address
--
-- Cost: nothing until a text is typed, and nothing for an empty one. Each other text lists once, which is what the listing takes to say what there is now (for processes one
-- pass over /proc, or nothing if it looked within its interval), and then O(rows) to compare names, with the texts of a row's properties for a row whose name doesn't fit (folded once
-- per row: 3,000 rows of 270 bytes took 0.8 ms), and O(fitting × log fitting) to order them. Nothing is followed, so a listing
-- that measures only while it's followed (processes.process_rows) does nothing between two texts and after the window has closed. A text that is replaced while the listing
-- still looks gets no answer; what the listing had begun, it ends by itself.
local arranging = require("pdog.list_sorting")
local listing = require("search.item_list")
local palettes = require("ui.palette")
local results = require("results")
local sources = require("pdog.palette_sources")
local texts = require("unicode.text_operations")

local M = {}

--: function Options(T) return {
--:   id = String,
--:   label = String,
--:   scope = List(String),
--:   said = String,
--:   kind = arranging.Kind,
--:   shows = List(String),
--:   written = arranging.PropertyFormatter,
--:   list = Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation }),
--:   row_of = Function({ T }, { listing.Row }),
--:   at_of = Function({ String }, { String }),
--:   open = Function({ String, String }, {}),
--: } end
--: Fitting = {
--:   row = listing.Row,
--:   fit = Number,
--: }

-- So many are offered for a text, the best fitting ones: a short text fits most rows of a long list.
local MOST = 20
-- How well a row fits whose name doesn't have the words, but whose name and properties together do: after every row that fits by its name (sources.fit gives 1 to 3).
local BY_PROPERTIES = 4

-- Whether each word is in the row's name or in the text of one of its properties. A number fits a word that is exactly it, such as a process number.
local function fits_properties(row, folded)
	--: is(row, listing.Row); is(folded, List(String))
	--: returns(Boolean)
	local said, numbers = { row.name }, {} --: is(said, List(String)); is(numbers, Set(String))
	for _, one in ipairs(row.properties) do
		if one.discriminator == "text" then said[#said + 1] = one.text elseif one.discriminator == "number" then numbers[tostring(one.number)] = true else continue end
	end
	local own = texts.lowercase_ascii(table.concat(said, "\n"))
	for _, word in ipairs(folded) do if not own:find(word, 1, true) and not numbers[word] then return false end end
	return true
end

function M.new(o)
	--: is(o, Options(T))
	--: returns(sources.Source)
	local labels = {} --: is(labels, Map(String, arranging.Part))
	for _, part in ipairs(o.kind.parts) do labels[part.id] = part end
	local function note_of(row)
		--: is(row, listing.Row)
		--: returns(String)
		local parts = { o.said } --: is(parts, List(String))
		for _, id in ipairs(o.shows) do
			local part = labels[id]
			for _, one in ipairs(part and row.properties or {}) do
				if not part or one.name ~= id then continue end
				local value = nil --: is(value, Optional(OneOf(String, Number)))
				if one.discriminator == "text" then value = one.text elseif one.discriminator == "number" then value = one.number else value = nil end
				if value ~= nil then parts[#parts + 1] = part.label .. " " .. (arranging.find_choice_label(o.kind, id, value) or o.written(part.name, value) or tostring(value)) end
			end
		end
		return table.concat(parts, " · ")
	end
	return { id = o.id, label = o.label, scope = o.scope, activation_condition = "always", open = function(_)
		return { ask = function(words, add, ended)
			--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
			local folded = {} --: is(folded, List(String))
			for word in texts.lowercase_ascii(words):gmatch("%S+") do folded[#folded + 1] = word end
			if #folded == 0 then
				ended()
				return nil
			end
			local fitting, running, is_stopped = {}, nil, false --: is(fitting, List(Fitting)); is(running, Optional(results.Operation))
			local function hear(part)
				--: is(part, results.Result(results.ListPage(T)))
				if is_stopped then return end
				if part.discriminator ~= "done" then return ended(results.error_message_from_result(part)) end
				for _, one in ipairs(part.value.items) do
					local row = o.row_of(one)
					local fit = sources.fit(row.name, folded) or fits_properties(row, folded) and BY_PROPERTIES or nil
					if fit then fitting[#fitting + 1] = { row = row, fit = fit } end
				end
				local more = part.value.list_more
				if more then
					running = more(hear)
					return
				end
				table.sort(fitting, function(a, b)
					if a.fit ~= b.fit then return a.fit < b.fit end
					if a.row.name ~= b.row.name then return a.row.name < b.row.name end
					return a.row.key < b.row.key
				end)
				local out = {} --: is(out, List(sources.Entry))
				for i = 1, math.min(MOST, #fitting) do
					local found = fitting[i]
					if not found then break end
					local row = found.row
					local at, name = o.at_of(row.key), row.name
					local item = { key = at, label = name, secondary_text = note_of(row), run = function() o.open(at, name) end } --: is(item, palettes.PaletteItem)
					out[i] = { item = item, fit = found.fit, opens = at }
				end
				add(out)
				ended()
			end
			--: is(hear, results.ResultCallback(results.ListPage(T)))
			running = o.list(hear)
			return { cancel = function()
				local now = running
				is_stopped = true
				if now then now.cancel() end
			end }
		end }, nil
	end }
end

return M
