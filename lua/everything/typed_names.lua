-- The pieces of a typed text that a search or a filter reads (everything.typed_search, everything.arranging): words, and names with a colon and a value. One reading for
-- all of them, so that what a field shows as a condition (ui.field's tokens) is what the search compares.
--
--   typed_names.texts, typed_names.numbers: the names that the search knows by itself, by what is typed in lower case, with the property that each looks in
--   typed_names.is_known(key) -> whether the search knows this name by itself: one of those, or "codec"
--   typed_names.listed() -> all of them as typed, sorted
--   typed_names.is_typed(name) -> whether a name can be typed before a colon: letters, digits, "_", "." and "-", not beginning with a digit
--   typed_names.pieces(text) -> List(Piece), in their order. Blanks are between them
--     from, to: its place in the text, the first byte as string.sub counts it and the one after its last
--     typed: the name before the colon as it was typed; nil: a word. A name that the search doesn't know is one unless a slash follows the colon, as in an address (https://…)
--     value: what is behind the colon, without the quotation marks that keep words together; the last one can be missing while it's typed. Of a word: the word
--     value_from: where the value begins, with its quotation mark
--   typed_names.quoted(value) -> as it has to be typed behind a colon: in quotation marks if it has blanks. nil: it can't be typed, as it has a quotation mark itself
local M = {}

--: Piece = {
--:   from = Number,
--:   to = Number,
--:   typed = Optional(String),
--:   value = String,
--:   value_from = Number,
--: }

-- A name that can be typed is another line here. All of these come from picture.metadata.interpreting.
M.texts = { camera = "camera", lens = "lens", prompt = "prompt", model = "model", author = "author", keyword = "keywords", keywords = "keywords", description = "description", software = "software", taken = "taken_at",
	-- Of weights.reading.
	architecture = "architecture", quantization = "quantization", base = "base_model", format = "format",
	-- Of executables.reading.
	interpreter = "interpreter", subsystem = "subsystem", product = "product", company = "company", version = "version", signed = "signed_by" } --: is(M.texts, Map(String, String))

-- Numbers of film.facts. slack: how far from a single typed number it may be.
M.numbers = { length = { name = "length_seconds", slack = 0.5 }, width = { name = "width_px", slack = 0 }, height = { name = "height_px", slack = 0 }, fps = { name = "frames_per_second", slack = 0.5 },
	parameters = { name = "parameter_count", slack = 0 }, context = { name = "context_length_tokens", slack = 0 }, rank = { name = "network_rank", slack = 0 } } --: is(M.numbers, Map(String, { name = String, slack = Number }))

function M.is_known(key)
	--: is(key, String)
	return M.texts[key] ~= nil or M.numbers[key] ~= nil or key == "codec"
end
--: is_function(M.is_known, { String }, { Boolean })

function M.listed()
	local out = { "codec" } --: is(out, List(String))
	for key in pairs(M.texts) do out[#out + 1] = key end
	for key in pairs(M.numbers) do out[#out + 1] = key end
	table.sort(out)
	return out
end
--: is_function(M.listed, {}, { List(String) })

local NAME = "[%a_][%w_.%-]*"

function M.is_typed(name)
	--: is(name, String)
	return name:find("^" .. NAME .. "$") ~= nil
end
--: is_function(M.is_typed, { String }, { Boolean })

function M.pieces(text)
	--: is(text, String)
	local out, at = {}, 1 --: is(out, List(Piece))
	while true do
		local from = text:find("%S", at)
		if not from then return out end
		local typed, after = nil, from --: is(typed, Optional(String)); is(after, Number)
		local name, behind = text:match("^(" .. NAME .. "):()", from)
		if type(name) == "string" and type(behind) == "number" and (text:sub(behind, behind) ~= "/" or name:find("^%a+$") and M.is_known(name:lower())) then typed, after = name, behind end
		-- Quotes keep words together. The last one can be missing while it's typed.
		local value, stop = nil, nil --: is(value, Optional(String)); is(stop, Optional(Number))
		if typed then
			local quoted, ends = text:match('^"([^"]*)"?()', after)
			if type(quoted) == "string" and type(ends) == "number" then value, stop = quoted, ends end
		end
		if not value then
			local word, ends = text:match("^(%S*)()", after)
			value, stop = type(word) == "string" and word or "", type(ends) == "number" and ends or #text + 1
		end
		at = stop or #text + 1
		out[#out + 1] = { from = from, to = at, typed = typed, value = typed and value or text:sub(from, at - 1), value_from = after }
	end
end
--: is_function(M.pieces, { String }, { List(Piece) })

function M.quoted(value)
	--: is(value, String)
	if value:find('"', 1, true) then return nil end
	return (value:find("%s") or value == "") and '"' .. value .. '"' or value
end
--: is_function(M.quoted, { String }, { Optional(String) })

return M
