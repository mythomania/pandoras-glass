-- Describes the tags of EXIF (CIPA DC-008, "Exif 3.0") and TIFF 6.0: their names, and their values as people write them.
local days = require("times.days")
local byte_functions = require("image.metadata.bytes")
local tiff_structure = require("image.metadata.tiff")

local M = {}

--: FormatTagValue = Function({ List(Number) }, { String })
--: TagDescription = { tag_label = String, format_value = Optional(FormatTagValue), encoding = Optional(String) }

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
-- Limits of what is shown of one tag.
local MAX_SHOWN_VALUES, MAX_TEXT_BYTES = 32, 2 ^ 20

local function round(value, digits)
	--: is(value, Number); is(digits, Number)
	--: returns(String)
	local text = ("%.6f"):format(math.floor(value * 10 ^ digits + 0.5) / 10 ^ digits)
	return (text:gsub("0+$", ""):gsub("%.$", ""))
end

local function create_choice_format(names)
	--: is(names, Map(Number, String))
	--: returns(FormatTagValue)
	return function(values)
		--: is(values, List(Number))
		local first = values[1] or -1
		return names[first] or "Unknown (" .. first .. ")"
	end
end

local function create_unit_format(unit, digits)
	--: is(unit, String); is(digits, Number)
	--: returns(FormatTagValue)
	return function(values)
		--: is(values, List(Number))
		return round(values[1] or 0, digits) .. unit
	end
end

local function format_seconds(value)
	--: is(value, Number)
	--: returns(String)
	if value > 0 and value < 0.3 then return "1/" .. round(1 / value, 0) .. " s" end
	return round(value, 1) .. " s"
end

local function create_signed_format(unit)
	--: is(unit, String)
	--: returns(FormatTagValue)
	return function(values)
		--: is(values, List(Number))
		local value = values[1] or 0
		return (value > 0 and "+" or value < 0 and "−" or "") .. round(math.abs(value), 2) .. unit
	end
end

local function format_degrees(values)
	--: is(values, List(Number))
	return round((values[1] or 0) + (values[2] or 0) / 60 + (values[3] or 0) / 3600, 6) .. "°"
end
--: is(format_degrees, FormatTagValue)

local function format_flash(values)
	--: is(values, List(Number))
	local bits = values[1] or 0
	if math.floor(bits / 32) % 2 == 1 then return "No flash" end
	local text, mode = bits % 2 == 1 and "Fired" or "Didn't fire", math.floor(bits / 8) % 4
	if mode == 1 then text = text .. ", always on" elseif mode == 2 then text = text .. ", turned off" elseif mode == 3 then text = text .. ", automatic" end
	if math.floor(bits / 2) % 4 == 2 then text = text .. ", return light not detected" end
	if math.floor(bits / 64) % 2 == 1 then text = text .. ", red-eye reduction" end
	return text
end
--: is(format_flash, FormatTagValue)

local format_orientation = create_choice_format({ "Normal", "Mirrored horizontally", "Rotated by 180°", "Mirrored vertically", "Mirrored horizontally and rotated by 90° counterclockwise", "Rotated by 90° clockwise", "Mirrored horizontally and rotated by 90° clockwise", "Rotated by 90° counterclockwise" })
local format_level = create_choice_format({ [0] = "Normal", "Low", "High" })
local format_light_source = create_choice_format({ [0] = "Unknown", "Daylight", "Fluorescent", "Tungsten", "Flash", [9] = "Fine weather", [10] = "Cloudy", [11] = "Shade", [17] = "Standard light A", [18] = "Standard light B", [19] = "Standard light C", [20] = "D55", [21] = "D65", [22] = "D75", [23] = "D50", [255] = "Other" })

local IMAGE_TAGS = {
	[254] = { tag_label = "Subfile type" }, [256] = { tag_label = "Width" }, [257] = { tag_label = "Height" }, [258] = { tag_label = "Bits per color" },
	[259] = { tag_label = "Compression", format_value = create_choice_format({ "None", "CCITT 1D", "Group 3 fax", "Group 4 fax", "LZW", "JPEG (old)", "JPEG", "Deflate", [32773] = "PackBits", [32946] = "Deflate", [50000] = "Zstandard", [50001] = "WebP" }) },
	[262] = { tag_label = "Color model", format_value = create_choice_format({ [0] = "White is zero", "Black is zero", "RGB", "Palette", "Transparency mask", "CMYK", "YCbCr", [8] = "CIELab" }) },
	[266] = { tag_label = "Bit order" }, [269] = { tag_label = "Document name" }, [270] = { tag_label = "Description" }, [271] = { tag_label = "Camera maker" }, [272] = { tag_label = "Camera model" }, [273] = { tag_label = "Strip offsets" }, [274] = { tag_label = "Orientation", format_value = format_orientation },
	[277] = { tag_label = "Colors per pixel" }, [278] = { tag_label = "Rows per strip" }, [279] = { tag_label = "Strip sizes" }, [282] = { tag_label = "Horizontal resolution" }, [283] = { tag_label = "Vertical resolution" }, [284] = { tag_label = "Planar configuration", format_value = create_choice_format({ "Together", "Separate" }) },
	[285] = { tag_label = "Page name" }, [296] = { tag_label = "Resolution unit", format_value = create_choice_format({ "None", "Inch", "Centimeter" }) }, [297] = { tag_label = "Page number" }, [305] = { tag_label = "Software" }, [306] = { tag_label = "Date changed", encoding = "date" }, [315] = { tag_label = "Artist" }, [316] = { tag_label = "Computer" },
	[317] = { tag_label = "Predictor" }, [318] = { tag_label = "White point" }, [319] = { tag_label = "Primary colors" }, [320] = { tag_label = "Palette" }, [322] = { tag_label = "Tile width" }, [323] = { tag_label = "Tile height" }, [324] = { tag_label = "Tile offsets" }, [325] = { tag_label = "Tile sizes" }, [330] = { tag_label = "Other images" }, [338] = { tag_label = "Extra channels" }, [339] = { tag_label = "Sample format" },
	[513] = { tag_label = "Thumbnail offset" }, [514] = { tag_label = "Thumbnail size", format_value = create_unit_format(" bytes", 0) }, [529] = { tag_label = "YCbCr coefficients" }, [530] = { tag_label = "YCbCr subsampling" }, [531] = { tag_label = "YCbCr positioning", format_value = create_choice_format({ "Centered", "Co-sited" }) }, [532] = { tag_label = "Reference black and white" },
	[700] = { tag_label = "XMP" }, [18246] = { tag_label = "Rating" }, [18249] = { tag_label = "Rating (percent)" }, [33432] = { tag_label = "Copyright" }, [33723] = { tag_label = "IPTC" }, [34377] = { tag_label = "Photoshop" }, [34665] = { tag_label = "Exif" }, [34675] = { tag_label = "Color profile" }, [34853] = { tag_label = "GPS" },
	[40091] = { tag_label = "Title (Windows)", encoding = "utf16" }, [40092] = { tag_label = "Comment (Windows)", encoding = "utf16" }, [40093] = { tag_label = "Author (Windows)", encoding = "utf16" }, [40094] = { tag_label = "Keywords (Windows)", encoding = "utf16" }, [40095] = { tag_label = "Subject (Windows)", encoding = "utf16" }, [50341] = { tag_label = "Print Image Matching" },
} --: is(IMAGE_TAGS, Map(Number, TagDescription))

local EXIF_TAGS = {
	[33434] = { tag_label = "Exposure time", format_value = function(v) return format_seconds(v[1] or 0) end }, [33437] = { tag_label = "Aperture", format_value = function(v) return "f/" .. round(v[1] or 0, 1) end },
	[34850] = { tag_label = "Exposure program", format_value = create_choice_format({ [0] = "Not defined", "Manual", "Automatic", "Aperture priority", "Shutter priority", "Creative", "Action", "Portrait", "Landscape" }) },
	[34852] = { tag_label = "Spectral sensitivity" }, [34855] = { tag_label = "ISO" }, [34864] = { tag_label = "Sensitivity type", format_value = create_choice_format({ [0] = "Unknown", "Standard output sensitivity", "Recommended exposure index", "ISO speed", "Standard output sensitivity and recommended exposure index", "Standard output sensitivity and ISO speed", "Recommended exposure index and ISO speed", "All three" }) },
	[34865] = { tag_label = "Standard output sensitivity" }, [34866] = { tag_label = "Recommended exposure index" }, [34867] = { tag_label = "ISO speed" }, [36864] = { tag_label = "Exif version", encoding = "version" }, [36867] = { tag_label = "Date taken", encoding = "date" }, [36868] = { tag_label = "Date digitized", encoding = "date" },
	[36880] = { tag_label = "Time zone of date changed" }, [36881] = { tag_label = "Time zone of date taken" }, [36882] = { tag_label = "Time zone of date digitized" }, [37121] = { tag_label = "Color components", encoding = "components" }, [37122] = { tag_label = "Compressed bits per pixel" },
	-- APEX: the exposure time is 2^-value, and the aperture the square root of 2^value.
	[37377] = { tag_label = "Shutter speed", format_value = function(v) return format_seconds(2 ^ -math.max(-30, math.min(30, v[1] or 0))) end }, [37378] = { tag_label = "Aperture (APEX)", format_value = function(v) return "f/" .. round(2 ^ (math.min(30, v[1] or 0) / 2), 1) end }, [37379] = { tag_label = "Brightness" }, [37380] = { tag_label = "Exposure compensation", format_value = create_signed_format(" EV") },
	[37381] = { tag_label = "Largest aperture", format_value = function(v) return "f/" .. round(2 ^ (math.min(30, v[1] or 0) / 2), 1) end }, [37382] = { tag_label = "Subject distance", format_value = create_unit_format(" m", 2) },
	[37383] = { tag_label = "Metering mode", format_value = create_choice_format({ [0] = "Unknown", "Average", "Center-weighted average", "Spot", "Multiple spots", "Pattern", "Partial", [255] = "Other" }) }, [37384] = { tag_label = "Light source", format_value = format_light_source }, [37385] = { tag_label = "Flash", format_value = format_flash }, [37386] = { tag_label = "Focal length", format_value = create_unit_format(" mm", 1) },
	[37396] = { tag_label = "Subject area" }, [37500] = { tag_label = "Maker note" }, [37510] = { tag_label = "Comment", encoding = "comment" }, [37520] = { tag_label = "Subseconds of date changed" }, [37521] = { tag_label = "Subseconds of date taken" }, [37522] = { tag_label = "Subseconds of date digitized" },
	[37888] = { tag_label = "Temperature", format_value = create_unit_format(" °C", 1) }, [37889] = { tag_label = "Humidity", format_value = create_unit_format(" %", 1) }, [37890] = { tag_label = "Pressure", format_value = create_unit_format(" hPa", 1) }, [40960] = { tag_label = "Flashpix version", encoding = "version" }, [40961] = { tag_label = "Color space", format_value = create_choice_format({ "sRGB", "Adobe RGB", [65535] = "Not sRGB" }) },
	[40962] = { tag_label = "Width" }, [40963] = { tag_label = "Height" }, [40964] = { tag_label = "Sound file" }, [40965] = { tag_label = "Interoperability" }, [41486] = { tag_label = "Horizontal sensor resolution" }, [41487] = { tag_label = "Vertical sensor resolution" }, [41488] = { tag_label = "Sensor resolution unit", format_value = create_choice_format({ "None", "Inch", "Centimeter" }) }, [41492] = { tag_label = "Subject location" },
	[41493] = { tag_label = "Exposure index" }, [41495] = { tag_label = "Sensor type", format_value = create_choice_format({ "Not defined", "One-chip color", "Two-chip color", "Three-chip color", "Color sequential", [7] = "Trilinear", [8] = "Color sequential linear" }) }, [41728] = { tag_label = "Source", format_value = create_choice_format({ "Film scanner", "Print scanner", "Digital camera" }) }, [41729] = { tag_label = "Scene type", format_value = create_choice_format({ "Photographed directly" }) }, [41730] = { tag_label = "Color filter pattern" },
	[41985] = { tag_label = "Processing", format_value = create_choice_format({ [0] = "Normal", "Custom" }) }, [41986] = { tag_label = "Exposure mode", format_value = create_choice_format({ [0] = "Automatic", "Manual", "Bracketing" }) }, [41987] = { tag_label = "White balance", format_value = create_choice_format({ [0] = "Automatic", "Manual" }) }, [41988] = { tag_label = "Digital zoom", format_value = function(v) return (v[1] or 0) == 0 and "Not used" or round(v[1] or 0, 2) .. "×" end },
	[41989] = { tag_label = "Focal length (35 mm equivalent)", format_value = create_unit_format(" mm", 0) }, [41990] = { tag_label = "Scene", format_value = create_choice_format({ [0] = "Standard", "Landscape", "Portrait", "Night" }) }, [41991] = { tag_label = "Gain", format_value = create_choice_format({ [0] = "None", "Low gain up", "High gain up", "Low gain down", "High gain down" }) },
	[41992] = { tag_label = "Contrast", format_value = create_choice_format({ [0] = "Normal", "Soft", "Hard" }) }, [41993] = { tag_label = "Saturation", format_value = format_level }, [41994] = { tag_label = "Sharpness", format_value = create_choice_format({ [0] = "Normal", "Soft", "Hard" }) }, [41996] = { tag_label = "Subject distance range", format_value = create_choice_format({ [0] = "Unknown", "Macro", "Close", "Distant" }) },
	[42016] = { tag_label = "Image ID" }, [42032] = { tag_label = "Camera owner" }, [42033] = { tag_label = "Camera serial number" }, [42034] = { tag_label = "Lens specification", format_value = function(values)
		local min_focal_length, max_focal_length, wide_aperture, long_aperture = values[1] or 0, values[2] or 0, values[3] or 0, values[4] or 0
		local text = round(min_focal_length, 1) .. (max_focal_length ~= min_focal_length and "–" .. round(max_focal_length, 1) or "") .. " mm"
		if wide_aperture > 0 then text = text .. " f/" .. round(wide_aperture, 1) .. (long_aperture > wide_aperture and "–" .. round(long_aperture, 1) or "") end
		return text
	end }, [42035] = { tag_label = "Lens maker" }, [42036] = { tag_label = "Lens" }, [42037] = { tag_label = "Lens serial number" }, [42038] = { tag_label = "Image title" }, [42039] = { tag_label = "Photographer" }, [42080] = { tag_label = "Composite image", format_value = create_choice_format({ [0] = "Unknown", "No", "Yes", "Yes, when taken" }) }, [42240] = { tag_label = "Gamma" },
} --: is(EXIF_TAGS, Map(Number, TagDescription))

local GPS_TAGS = {
	[0] = { tag_label = "GPS version", encoding = "bytes" }, [1] = { tag_label = "Latitude direction" }, [2] = { tag_label = "Latitude", format_value = format_degrees }, [3] = { tag_label = "Longitude direction" }, [4] = { tag_label = "Longitude", format_value = format_degrees }, [5] = { tag_label = "Altitude reference", format_value = create_choice_format({ [0] = "Above sea level", "Below sea level", "Above the ellipsoid", "Below the ellipsoid" }) }, [6] = { tag_label = "Altitude", format_value = create_unit_format(" m", 1) },
	[7] = { tag_label = "Time (UTC)", format_value = function(v) return ("%02d:%02d:%02d"):format(v[1] or 0, v[2] or 0, v[3] or 0) end }, [8] = { tag_label = "Satellites" }, [9] = { tag_label = "Receiver status" }, [10] = { tag_label = "Measurement mode" }, [11] = { tag_label = "Precision (DOP)" }, [12] = { tag_label = "Speed unit" }, [13] = { tag_label = "Speed" }, [14] = { tag_label = "Track reference" }, [15] = { tag_label = "Track", format_value = create_unit_format("°", 1) },
	[16] = { tag_label = "Image direction reference" }, [17] = { tag_label = "Image direction", format_value = create_unit_format("°", 1) }, [18] = { tag_label = "Map datum" }, [19] = { tag_label = "Destination latitude direction" }, [20] = { tag_label = "Destination latitude", format_value = format_degrees }, [21] = { tag_label = "Destination longitude direction" }, [22] = { tag_label = "Destination longitude", format_value = format_degrees },
	[23] = { tag_label = "Destination bearing reference" }, [24] = { tag_label = "Destination bearing", format_value = create_unit_format("°", 1) }, [25] = { tag_label = "Destination distance unit" }, [26] = { tag_label = "Destination distance" }, [27] = { tag_label = "Processing method", encoding = "comment" }, [28] = { tag_label = "Area", encoding = "comment" }, [29] = { tag_label = "Date (UTC)" }, [30] = { tag_label = "Differential correction" }, [31] = { tag_label = "Horizontal error", format_value = create_unit_format(" m", 1) },
} --: is(GPS_TAGS, Map(Number, TagDescription))
local INTEROPERABILITY_TAGS = { [1] = { tag_label = "Interoperability index" }, [2] = { tag_label = "Interoperability version", encoding = "version" } } --: is(INTEROPERABILITY_TAGS, Map(Number, TagDescription))

local function find_tag_description(directory_name, tag_number)
	--: is(directory_name, String); is(tag_number, Number)
	--: returns(Optional(TagDescription))
	if directory_name == "GPS" then return GPS_TAGS[tag_number] end
	if directory_name == "Interoperability" then return INTEROPERABILITY_TAGS[tag_number] end
	-- Some programs write tags into the wrong directory.
	if directory_name == "Exif" then return EXIF_TAGS[tag_number] or IMAGE_TAGS[tag_number] end
	return IMAGE_TAGS[tag_number] or EXIF_TAGS[tag_number]
end

function M.is_known_tag(directory_name, tag_number)
	--: is(directory_name, String); is(tag_number, Number)
	--: returns(Boolean)
	return find_tag_description(directory_name, tag_number) ~= nil
end

-- get_tag_label(directory_name, tag_number): Returns the name of a tag, or "Tag 37510" if it's unknown.
function M.get_tag_label(directory_name, tag_number)
	--: is(directory_name, String); is(tag_number, Number)
	--: returns(String)
	local description = find_tag_description(directory_name, tag_number)
	return description and description.tag_label or "Tag " .. tag_number
end

-- is_text_tag(directory_name, tag): Returns whether the value is text, according to its field type or to the purpose of the tag.
function M.is_text_tag(directory_name, tag)
	--: is(directory_name, String); is(tag, tiff_structure.TiffTag)
	--: returns(Boolean)
	local description = find_tag_description(directory_name, tag.tag_number)
	return tag.field_type == 2 or description ~= nil and (description.encoding == "comment" or description.encoding == "utf16")
end

-- clock_from_exif_date(text): Returns the date and time as a Clock (times.days), or nil if the text isn't a date. The time can be missing,
-- as in some XMP.
function M.clock_from_exif_date(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local year, month, date = text:match("^(%d%d%d%d)[:%-](%d%d)[:%-](%d%d)")
	local day = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(date or "") or 0 } --: is(day, days.Day)
	if not days.is_valid_day(day) or day.year == 0 then return nil end
	local hour, minute, second = text:match("^.%d%d%d.%d%d.%d%d[ T](%d%d):(%d%d):?(%d?%d?)")
	return days.clock_from_date_and_time(day, tonumber(hour or "") or 0, tonumber(minute or "") or 0, tonumber(second or "") or 0)
end

-- format_exif_date(text): Formats "2024:07:04 18:30:05" as "Jul 4, 2024 18:30:05". Returns any other text unchanged.
function M.format_exif_date(text)
	--: is(text, String)
	--: returns(String)
	local year, month, day, time = text:match("^(%d%d%d%d)[:%-](%d%d)[:%-](%d%d)[ T]?(.*)$")
	local month_name = MONTHS[tonumber(month or "") or 0]
	if not month_name or not year or not day or not time then return text end
	return month_name .. " " .. (tonumber(day) or 0) .. ", " .. year .. (time ~= "" and " " .. time or "")
end

local function decode_comment(tiff, comment_bytes)
	--: is(tiff, tiff_structure.Tiff); is(comment_bytes, String)
	--: returns(Optional(String))
	local charset, content = comment_bytes:sub(1, 8), comment_bytes:sub(9)
	if charset == "UNICODE\0" then
		-- The byte order should be that of the TIFF, but many programs write another one. In Latin text, the high bytes are zero.
		local zero_high_bytes_first, zero_high_bytes_second = 0, 0
		for i = 1, math.min(#content, 400) - 1, 2 do
			if content:byte(i) == 0 then zero_high_bytes_first = zero_high_bytes_first + 1 end
			if content:byte(i + 1) == 0 then zero_high_bytes_second = zero_high_bytes_second + 1 end
		end
		local is_little_endian = tiff.is_little_endian
		if zero_high_bytes_first ~= zero_high_bytes_second then is_little_endian = zero_high_bytes_second > zero_high_bytes_first end
		return (byte_functions.utf8_from_utf16(content, is_little_endian):gsub("%z+$", ""))
	end
	if charset == "ASCII\0\0\0" or charset == ("\0"):rep(8) then comment_bytes = content elseif charset == "JIS\0\0\0\0\0" then return nil end
	return (byte_functions.utf8_from_utf8_or_latin1((comment_bytes:gsub("[%z ]+$", ""))))
end

-- format_tag_value(tiff, directory_name, tag): Returns the value as text for people, or nil if it's data that isn't readable, such as a
-- maker note.
function M.format_tag_value(tiff, directory_name, tag)
	--: is(tiff, tiff_structure.Tiff); is(directory_name, String); is(tag, tiff_structure.TiffTag)
	--: returns(Optional(String))
	local description = find_tag_description(directory_name, tag.tag_number)
	local encoding, format_value = description and description.encoding, description and description.format_value
	if tag.byte_count > MAX_TEXT_BYTES then return nil end
	if encoding == "comment" then return decode_comment(tiff, tiff_structure.read_text(tiff, tag)) end
	if encoding == "utf16" then return (byte_functions.utf8_from_utf16(byte_functions.read_byte_range(tiff.bytes, tag.value_position, tag.byte_count), true):gsub("%z+$", "")) end
	if encoding == "version" then
		local major, minor = tiff_structure.read_text(tiff, tag):match("^0?(%d+)(%d%d)")
		return major and minor and major .. "." .. (minor:gsub("0$", "")) or nil
	end
	if tag.field_type == 2 then
		local text = byte_functions.utf8_from_utf8_or_latin1(tiff_structure.read_text(tiff, tag)):gsub("%s+$", "")
		return encoding == "date" and M.format_exif_date(text) or text
	end
	-- Field type 7 is arbitrary data. Up to 4 bytes of it are usually numbers.
	if tag.field_type == 7 and tag.byte_count > 4 and not format_value then
		local text = tiff_structure.read_text(tiff, tag):gsub("%z+$", "")
		return not text:find("[%z\1-\8\11\12\14-\31\127-\255]") and text ~= "" and text or nil
	end
	local values, parts = tiff_structure.read_numbers(tiff, tag), {} --: is(parts, List(String))
	if #values == 0 then return nil end
	if format_value then return format_value(values) end
	if encoding == "components" then
		local names = { "Y", "Cb", "Cr", "R", "G", "B" } --: is(names, List(String))
		for _, component in ipairs(values) do parts[#parts + 1] = names[component] end
		return table.concat(parts, " ")
	end
	for i = 1, math.min(#values, MAX_SHOWN_VALUES) do parts[i] = round(values[i] or 0, 6) end
	return table.concat(parts, encoding == "bytes" and "." or ", ") .. (#values > MAX_SHOWN_VALUES and ", … (" .. #values .. " values)" or "")
end

return M
