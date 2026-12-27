-- The formats that a copy of a picture can have, and how somebody chooses one with its quality (docs/converting.md).
--
--   picture_formats.need(is_png, has_alpha) -> what "Save a copy as…" needs: one of the formats, the one that the file doesn't have first; and, if "closest", "smaller", "smallest" or a size such as
--     "500 kB" is typed, the formats that can be smaller with that quality
--   picture_formats.read(value) -> a How, or nil if it isn't one. value: what was chosen, or what somebody wrote who calls the action: "png", "jpeg", or an object with format, step, most_bytes
--   How: format: "png" or "jpeg". step: "closest", "smaller" or "smallest"; most_bytes: the largest that the file may be. Both only for a format that isn't exact
local invoking = require("actions.invoking")
local json = require("web.json")
local texts = require("unicode.texts")
local values = require("web.values")

local M = {}

--: How = { format = String, step = Optional(String), most_bytes = Optional(Number) }
--: Format = { id = String, label = String, words = String, is_exact = Boolean }
--: Step = { id = String, label = String }

local FORMATS = { { id = "png", label = "PNG", words = "png", is_exact = true }, { id = "jpeg", label = "JPEG", words = "jpeg jpg", is_exact = false } } --: is(FORMATS, List(Format))
local STEPS = { { id = "closest", label = "closest to the original" }, { id = "smaller", label = "smaller" }, { id = "smallest", label = "smallest" } } --: is(STEPS, List(Step))
-- Decimal, as files' sizes are shown.
local UNITS = { b = 1, kb = 1e3, mb = 1e6, gb = 1e9 } --: is(UNITS, Map(String, Number))
local DIGITS = { ["0"] = 0, ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8, ["9"] = 9 } --: is(DIGITS, Map(String, Number))

local function size_text(bytes)
	--: is(bytes, Number)
	if bytes < 1e6 then return ("%d kB"):format(math.floor(bytes / 1e3 + 0.5)) end
	local tenths = math.floor(bytes / 1e5 + 0.5)
	return tenths % 10 == 0 and ("%d MB"):format(tenths / 10) or ("%d.%d MB"):format(math.floor(tenths / 10), tenths % 10)
end
--: is_function(size_text, { Number }, { String })

function M.need(is_png, has_alpha)
	--: is(is_png, Boolean); is(has_alpha, Boolean)
	local choices = {} --: is(choices, List(invoking.Choice))
	local function note(format)
		--: is(format, Format)
		if format.is_exact then return "Exact" end
		return has_alpha and "Smaller, not exact. Transparent areas become white" or "Smaller, not exact"
	end
	--: is_function(note, { Format }, { String })
	for _, format in ipairs(FORMATS) do
		local one = { value = format.id, label = format.label, note = note(format) } --: is(one, invoking.Choice)
		-- A copy in another format is what is asked for more often.
		if (format.id == "png") == is_png then choices[#choices + 1] = one else table.insert(choices, 1, one) end
	end
	local function typed(words)
		--: is(words, String)
		local out, rest = {}, texts.fold(words) --: is(out, List(invoking.Choice))
		local whole, part, unit = rest:match("(%d+)[.,]?(%d*)%s*([kmg]?b)")
		local most, by = 0, 1
		for digit in (whole or ""):gmatch("%d") do most = most * 10 + (DIGITS[digit] or 0) end
		for digit in (part or ""):gmatch("%d") do
			by = by / 10
			most = most + (DIGITS[digit] or 0) * by
		end
		most = most * (UNITS[unit or ""] or 0)
		local steps = {} --: is(steps, List(Step))
		for _, step in ipairs(STEPS) do
			for word in rest:gmatch("%S+") do
				if texts.size(word) >= 3 and texts.starts(step.id, word) then
					steps[#steps + 1] = step
					break
				end
			end
		end
		if most < 1 and #steps == 0 then return out end
		-- Without the name of a format, all that can have a quality.
		local named, any = {}, false --: is(named, Set(String))
		for _, format in ipairs(FORMATS) do
			for word in format.words:gmatch("%S+") do
				for one in rest:gmatch("%S+") do
					if texts.size(one) >= 2 and texts.starts(word, one) then named[format.id], any = true, true end
				end
			end
		end
		for _, format in ipairs(FORMATS) do
			if not format.is_exact and (named[format.id] or not any) then
				if most >= 1 then out[#out + 1] = { value = { is = "object", fields = { format = format.id, most_bytes = most } }, label = format.label .. ", at most " .. size_text(most), note = "The closest to the original that isn't larger" } end
				for _, step in ipairs(steps) do out[#out + 1] = { value = { is = "object", fields = { format = format.id, step = step.id } }, label = format.label .. ", " .. step.label, note = note(format) } end
			end
		end
		return out
	end
	--: is_function(typed, { String }, { List(invoking.Choice) })
	local out = { name = "format", wants = "picture format", choices = choices, typed = typed } --: is(out, invoking.Param)
	return out
end
--: is_function(M.need, { Boolean, Boolean }, { invoking.Param })

function M.read(value)
	--: is(value, Optional(json.Json))
	local f = values.fields(value)
	local id, step, most = type(value) == "string" and value or f.format, f.step, f.most_bytes
	for _, format in ipairs(FORMATS) do
		if format.id == id then
			local out = { format = format.id } --: is(out, How)
			if not format.is_exact then
				if type(most) == "number" and most >= 1 then out.most_bytes = most end
				for _, one in ipairs(STEPS) do if one.id == step then out.step = one.id end end
			end
			return out
		end
	end
	return nil
end
--: is_function(M.read, { Optional(json.Json) }, { Optional(How) })

return M
