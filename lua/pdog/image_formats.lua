-- The formats that a copy of a picture can have, and how somebody chooses one with its quality (docs/converting.md).
--
--   picture_formats.need(is_png, has_alpha, others, size) -> what "Convert…" needs: one of the formats, the one that the file doesn't have first; and, if "closest", "smaller", "smallest", "exact" or
--     a size such as "500 kB" is typed, the formats that can have that quality. others: those besides PNG and JPEG that can be written here. size: that of the copy, if it isn't the file's
--   picture_formats.ending(is_png, format) -> what the name of such a file ends in, without the dot; nil: as the file that it was made from
--   picture_formats.read(value) -> a How, or nil if it isn't one. value: what was chosen, or what somebody wrote who calls the action: "png", "jpeg", or an object with the fields of a How, and `dimensions` as image.resizing reads it
--   How: format: "png", "jpeg", "webp", "avif" or "gif". step: "closest", "smaller", "smallest" or "exact"; most_bytes: the largest that the file may be; number: the format's own quality, up to 100, as its usual programs have it. Only for a format that has them. wanted_dimensions: how wide and high the copy gets (image.resizing), for every format; nil: as the original
--   picture_formats.label(how) -> such as "JPEG, at most 500 kB"
--   picture_formats.written(how) -> it as such an object, for `read`
--   picture_formats.is_of(how, format) -> whether a file in this format, by its name in media.format_detection, is already in that of the How
--   picture_formats.can_leave(how, format, bytes) -> whether such a file with so many bytes already is all that was chosen but for its dimensions, so that a copy would only lose quality
local invoking = require("actions.action")
local json = require("web.json")
local resizing = require("image.resizing")
local texts = require("unicode.text_operations")
local values = require("web.json_validation")

local M = {}

--: ImageFormatOptions = { format = String, quality_preset = Optional(String), most_bytes = Optional(Number), number = Optional(Number), wanted_dimensions = Optional(resizing.WantedDimensions), prefers_fast_png_compression = Optional(Boolean) }
-- recognized: its name in media.format_detection.
-- is_exact: always. can_be_exact: with the step "exact". has_steps: it has qualities. moves: it can be an animation
--: Format = { recognized = String, id = String, label = String, words = String, ending = String, is_exact = Boolean, can_be_exact = Boolean, has_steps = Boolean, has_alpha = Boolean, moves = Boolean, note = String, least = Number }
--: Step = { id = String, label = String, words = String }

local FORMATS = {
	{ recognized = "PNG", id = "png", label = "PNG", words = "png", ending = "png", is_exact = true, can_be_exact = false, has_steps = false, has_alpha = true, moves = false, note = "Lossless", least = 0 },
	{ recognized = "JPEG", id = "jpeg", label = "JPEG", words = "jpeg jpg", ending = "jpg", is_exact = false, can_be_exact = false, has_steps = true, has_alpha = false, moves = false, note = "Smaller", least = 1 },
	{ recognized = "WEBP", id = "webp", label = "WebP", words = "webp", ending = "webp", is_exact = false, can_be_exact = true, has_steps = true, has_alpha = true, moves = true, note = "Smaller than JPEG", least = 0 },
	{ recognized = "AVIF", id = "avif", label = "AVIF", words = "avif av1", ending = "avif", is_exact = false, can_be_exact = false, has_steps = true, has_alpha = true, moves = false, note = "Smallest, slow to save", least = 0 },
	{ recognized = "GIF", id = "gif", label = "GIF", words = "gif", ending = "gif", is_exact = false, can_be_exact = false, has_steps = false, has_alpha = true, moves = true, note = "256 colors", least = 0 },
} --: is(FORMATS, List(Format))
local STEPS = { { id = "closest", label = "closest", words = "closest best" }, { id = "smaller", label = "smaller", words = "smaller" }, { id = "smallest", label = "smallest", words = "smallest" }, { id = "exact", label = "lossless", words = "lossless exact" } } --: is(STEPS, List(Step))
-- Decimal, as files' sizes are shown.
local UNITS = { b = 1, kb = 1e3, mb = 1e6, gb = 1e9 } --: is(UNITS, Map(String, Number))
local DIGITS = { ["0"] = 0, ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8, ["9"] = 9 } --: is(DIGITS, Map(String, Number))

local function size_text(bytes)
	--: is(bytes, Number)
	--: returns(String)
	if bytes < 1e6 then return ("%d kB"):format(math.floor(bytes / 1e3 + 0.5)) end
	local tenths = math.floor(bytes / 1e5 + 0.5)
	return tenths % 10 == 0 and ("%d MB"):format(tenths / 10) or ("%d.%d MB"):format(math.floor(tenths / 10), tenths % 10)
end

function M.label(how)
	--: is(how, ImageFormatOptions)
	--: returns(String)
	local out = how.format
	for _, one in ipairs(FORMATS) do if one.id == how.format then out = one.label end end
	for _, one in ipairs(STEPS) do if one.id == how.quality_preset then out = out .. ", " .. one.label end end
	if how.number then out = out .. ", quality " .. how.number .. "/100" end
	if how.most_bytes then out = out .. ", at most " .. size_text(how.most_bytes) end
	if how.wanted_dimensions then out = out .. ", " .. resizing.label_from_dimensions(how.wanted_dimensions) end
	return out
end

function M.json_from_options(how)
	--: is(how, ImageFormatOptions)
	--: returns(json.Json)
	local fields = { format = how.format } --: is(fields, Map(String, json.Json))
	if how.quality_preset then fields.step = how.quality_preset end
	if how.most_bytes then fields.most_bytes = how.most_bytes end
	if how.number then fields.number = how.number end
	if how.wanted_dimensions then fields.dimensions = resizing.json_from_dimensions(how.wanted_dimensions) end
	return { discriminator = "object", fields = fields }
end

function M.is_of(how, format)
	--: is(how, ImageFormatOptions); is(format, String)
	--: returns(Boolean)
	for _, one in ipairs(FORMATS) do if one.id == how.format then return one.recognized == format end end
	return false
end

function M.can_leave(how, format, bytes)
	--: is(how, ImageFormatOptions); is(format, String); is(bytes, Number)
	--: returns(Boolean)
	return M.is_of(how, format) and not how.quality_preset and not how.number and bytes <= (how.most_bytes or bytes)
end

function M.need(is_png, has_alpha, others, size)
	--: is(is_png, Boolean); is(has_alpha, Boolean); is(others, List(String)); is(size, Optional(String))
	--: returns(invoking.ActionParameter)
	local choices, formats, last = {}, {}, nil --: is(choices, List(invoking.ParameterChoice)); is(formats, List(Format)); is(last, Optional(invoking.ParameterChoice))
	local function lacks(format)
		--: is(format, Format)
		--: returns(Optional(String))
		return has_alpha and not format.has_alpha and "Transparent areas become white" or nil
	end
	local function note(format)
		--: is(format, Format)
		--: returns(String)
		local lost = lacks(format)
		return table.concat({ format.note, size and ". " .. size or "", lost and ". " .. lost or "" })
	end
	for i, format in ipairs(FORMATS) do
		local is_here = i <= 2
		for _, other in ipairs(others) do is_here = is_here or other == format.id end
		if is_here then
			formats[#formats + 1] = format
			local one = { value = format.id, label = format.label, secondary_text = note(format) } --: is(one, invoking.ParameterChoice)
			-- A copy in another format is what is asked for more often, so the file's own comes last.
			if (format.id == "png") == is_png and i <= 2 then last = one else choices[#choices + 1] = one end
		end
	end
	if last then choices[#choices + 1] = last end
	local function typed(words)
		--: is(words, String)
		--: returns(List(invoking.ParameterChoice))
		local out, rest = {}, texts.lowercase_ascii(words) --: is(out, List(invoking.ParameterChoice))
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
				for own in step.words:gmatch("%S+") do is_meant = is_meant or texts.utf8_byte_count(word) >= 3 and texts.starts_with(own, word) end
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
					if texts.utf8_byte_count(one) >= 2 and texts.starts_with(word, one) then named[format.id], any = true, true end
				end
			end
		end
		for _, format in ipairs(formats) do
			if named[format.id] or not any then
				local function add(field, value, label)
					--: is(field, String); is(value, OneOf(String, Number)); is(label, String)
					--: returns()
					local fields = { format = format.id, [field] = value } --: is(fields, Map(String, json.Json))
					out[#out + 1] = { value = { discriminator = "object", fields = fields }, label = format.label .. label, secondary_text = lacks(format) }
				end
				if most >= 1 and format.has_steps then add("most_bytes", most, ", at most " .. size_text(most)) end
				if quality >= format.least and format.has_steps then add("number", quality, ", quality " .. quality .. "/100") end
				for _, step in ipairs(steps) do
					local is_exact = step.id == "exact"
					if is_exact and format.can_be_exact or not is_exact and format.has_steps then add("step", step.id, ", " .. step.label) end
				end
			end
		end
		return out
	end
	local out = { name = "format", value_type = "image format", choices = choices, list_choices_for_input = typed } --: is(out, invoking.ActionParameter)
	return out
end

function M.find_file_extension(is_png, format)
	--: is(is_png, Boolean); is(format, Optional(String))
	--: returns(Optional(String))
	for _, one in ipairs(FORMATS) do if one.id == (is_png and "png" or format) then return one.ending end end
	return nil
end

-- The format that a file of this name has, of those that can be written here; nil if its ending isn't one's.
function M.by_name(name, others)
	--: is(name, String); is(others, List(String))
	--: returns(Optional(ImageFormatOptions))
	local ending = texts.lowercase_ascii(name:match("%.([^.]+)$") or "")
	for _, one in ipairs(FORMATS) do
		local can = one.id == "png" or one.id == "jpeg"
		for _, other in ipairs(others) do can = can or other == one.id end
		if can and (" " .. one.words .. " "):find(" " .. ending .. " ", 1, true) then return { format = one.id } end
	end
	return nil
end

function M.read(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(ImageFormatOptions))
	-- values.fields gives an error for a text, which is one of the two forms, and for nothing.
	local f = {} --: is(f, Map(String, json.Json))
	if type(value) == "table" and value.discriminator == "object" then f = value.fields else f = {} end
	local id, step, most, quality = type(value) == "string" and value or f.format, f.step, f.most_bytes, f.number
	for _, format in ipairs(FORMATS) do
		if format.id == id then
			local out = { format = format.id, wanted_dimensions = resizing.dimensions_from_json(f.dimensions) } --: is(out, ImageFormatOptions)
			if type(most) == "number" and most >= 1 and format.has_steps then out.most_bytes = most end
			if type(quality) == "number" and quality >= format.least and quality <= 100 and format.has_steps then out.number = quality end
			for _, one in ipairs(STEPS) do
				local is_exact = one.id == "exact"
				if one.id == step and (is_exact and format.can_be_exact or not is_exact and format.has_steps) then out.quality_preset = one.id end
			end
			return out
		end
	end
	return nil
end

return M
