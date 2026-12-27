-- The formats that a copy of a picture can have, and how somebody chooses one with its quality (docs/converting.md).
--
--   picture_formats.need(is_png, has_alpha, others, size) -> what "Save a copy as…" needs: one of the formats, the one that the file doesn't have first; and, if "closest", "smaller", "smallest", "exact" or
--     a size such as "500 kB" is typed, the formats that can have that quality. others: those besides PNG and JPEG that can be written here. size: that of the copy, if it isn't the file's
--   picture_formats.ending(is_png, format) -> what the name of such a file ends in, without the dot; nil: as the file that it was made from
--   picture_formats.read(value) -> a How, or nil if it isn't one. value: what was chosen, or what somebody wrote who calls the action: "png", "jpeg", or an object with format, step, most_bytes
--   How: format: "png", "jpeg", "webp", "avif" or "gif". step: "closest", "smaller", "smallest" or "exact"; most_bytes: the largest that the file may be; number: the format's own quality, up to 100, as its usual programs have it. Only for a format that has them
local invoking = require("actions.invoking")
local json = require("web.json")
local texts = require("unicode.texts")
local values = require("web.values")

local M = {}

--: How = { format = String, step = Optional(String), most_bytes = Optional(Number), number = Optional(Number) }
-- is_exact: always. can_be_exact: with the step "exact". has_steps: it has qualities. moves: it can be an animation
--: Format = { id = String, label = String, words = String, ending = String, is_exact = Boolean, can_be_exact = Boolean, has_steps = Boolean, has_alpha = Boolean, moves = Boolean, note = String, least = Number }
--: Step = { id = String, label = String, words = String }

local FORMATS = {
	{ id = "png", label = "PNG", words = "png", ending = "png", is_exact = true, can_be_exact = false, has_steps = false, has_alpha = true, moves = false, note = "Lossless", least = 0 },
	{ id = "jpeg", label = "JPEG", words = "jpeg jpg", ending = "jpg", is_exact = false, can_be_exact = false, has_steps = true, has_alpha = false, moves = false, note = "Smaller", least = 1 },
	{ id = "webp", label = "WebP", words = "webp", ending = "webp", is_exact = false, can_be_exact = true, has_steps = true, has_alpha = true, moves = true, note = "Smaller than JPEG", least = 0 },
	{ id = "avif", label = "AVIF", words = "avif av1", ending = "avif", is_exact = false, can_be_exact = false, has_steps = true, has_alpha = true, moves = false, note = "Smallest, slow to save", least = 0 },
	{ id = "gif", label = "GIF", words = "gif", ending = "gif", is_exact = false, can_be_exact = false, has_steps = false, has_alpha = true, moves = true, note = "256 colors", least = 0 },
} --: is(FORMATS, List(Format))
local STEPS = { { id = "closest", label = "closest", words = "closest best" }, { id = "smaller", label = "smaller", words = "smaller" }, { id = "smallest", label = "smallest", words = "smallest" }, { id = "exact", label = "lossless", words = "lossless exact" } } --: is(STEPS, List(Step))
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

function M.need(is_png, has_alpha, others, size)
	--: is(is_png, Boolean); is(has_alpha, Boolean); is(others, List(String)); is(size, Optional(String))
	local choices, formats, last = {}, {}, nil --: is(choices, List(invoking.Choice)); is(formats, List(Format)); is(last, Optional(invoking.Choice))
	local function lacks(format)
		--: is(format, Format)
		return has_alpha and not format.has_alpha and "Transparent areas become white" or nil
	end
	--: is_function(lacks, { Format }, { Optional(String) })
	local function note(format)
		--: is(format, Format)
		local lost = lacks(format)
		return table.concat({ format.note, size and ". " .. size or "", lost and ". " .. lost or "" })
	end
	--: is_function(note, { Format }, { String })
	for i, format in ipairs(FORMATS) do
		local is_here = i <= 2
		for _, other in ipairs(others) do is_here = is_here or other == format.id end
		if is_here then
			formats[#formats + 1] = format
			local one = { value = format.id, label = format.label, note = note(format) } --: is(one, invoking.Choice)
			-- A copy in another format is what is asked for more often, so the file's own comes last.
			if (format.id == "png") == is_png and i <= 2 then last = one else choices[#choices + 1] = one end
		end
	end
	if last then choices[#choices + 1] = last end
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
		-- A number alone is the format's own quality, as its usual programs have it (cjpeg, cwebp and avifenc all go to 100).
		local quality = -1
		if most < 1 then
			for word in rest:gmatch("%S+") do
				local digits = word:match("^%d%d?%d?$")
				local n = 0
				for digit in (digits or ""):gmatch("%d") do n = n * 10 + (DIGITS[digit] or 0) end
				if digits and n <= 100 then quality = n end
			end
		end
		local steps = {} --: is(steps, List(Step))
		for _, step in ipairs(STEPS) do
			for word in rest:gmatch("%S+") do
				local is_meant = false
				for own in step.words:gmatch("%S+") do is_meant = is_meant or texts.size(word) >= 3 and texts.starts(own, word) end
				if is_meant then
					steps[#steps + 1] = step
					break
				end
			end
		end
		if most < 1 and #steps == 0 and quality < 0 then return out end
		-- Without the name of a format, all that can have a quality.
		local named, any = {}, false --: is(named, Set(String))
		for _, format in ipairs(formats) do
			for word in format.words:gmatch("%S+") do
				for one in rest:gmatch("%S+") do
					if texts.size(one) >= 2 and texts.starts(word, one) then named[format.id], any = true, true end
				end
			end
		end
		for _, format in ipairs(formats) do
			if named[format.id] or not any then
				if most >= 1 and format.has_steps then out[#out + 1] = { value = { is = "object", fields = { format = format.id, most_bytes = most } }, label = format.label .. ", at most " .. size_text(most) } end
				if quality >= format.least and format.has_steps then
					out[#out + 1] = { value = { is = "object", fields = { format = format.id, number = quality } }, label = format.label .. ", quality " .. quality .. "/100", note = lacks(format) }
				end
				for _, step in ipairs(steps) do
					local is_exact = step.id == "exact"
					if is_exact and format.can_be_exact or not is_exact and format.has_steps then
						out[#out + 1] = { value = { is = "object", fields = { format = format.id, step = step.id } }, label = format.label .. ", " .. step.label, note = lacks(format) }
					end
				end
			end
		end
		return out
	end
	--: is_function(typed, { String }, { List(invoking.Choice) })
	local out = { name = "format", wants = "image format", choices = choices, typed = typed } --: is(out, invoking.Param)
	return out
end
--: is_function(M.need, { Boolean, Boolean, List(String), Optional(String) }, { invoking.Param })

function M.ending(is_png, format)
	--: is(is_png, Boolean); is(format, Optional(String))
	for _, one in ipairs(FORMATS) do if one.id == (is_png and "png" or format) then return one.ending end end
	return nil
end
--: is_function(M.ending, { Boolean, Optional(String) }, { Optional(String) })

-- The format that a file of this name has, of those that can be written here; nil if its ending isn't one's.
function M.by_name(name, others)
	--: is(name, String); is(others, List(String))
	local ending = texts.fold(name:match("%.([^.]+)$") or "")
	for _, one in ipairs(FORMATS) do
		local can = one.id == "png" or one.id == "jpeg"
		for _, other in ipairs(others) do can = can or other == one.id end
		if can and (" " .. one.words .. " "):find(" " .. ending .. " ", 1, true) then return { format = one.id } end
	end
	return nil
end
--: is_function(M.by_name, { String, List(String) }, { Optional(How) })

function M.read(value)
	--: is(value, Optional(json.Json))
	-- values.fields gives an error for a text, which is one of the two forms, and for nothing.
	local f = {} --: is(f, Map(String, json.Json))
	if type(value) == "table" and value.is == "object" then f = value.fields else f = {} end
	local id, step, most, quality = type(value) == "string" and value or f.format, f.step, f.most_bytes, f.number
	for _, format in ipairs(FORMATS) do
		if format.id == id then
			local out = { format = format.id } --: is(out, How)
			if type(most) == "number" and most >= 1 and format.has_steps then out.most_bytes = most end
			if type(quality) == "number" and quality >= format.least and quality <= 100 and format.has_steps then out.number = quality end
			for _, one in ipairs(STEPS) do
				local is_exact = one.id == "exact"
				if one.id == step and (is_exact and format.can_be_exact or not is_exact and format.has_steps) then out.step = one.id end
			end
			return out
		end
	end
	return nil
end
--: is_function(M.read, { Optional(json.Json) }, { Optional(How) })

return M
