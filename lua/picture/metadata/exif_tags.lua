-- The tags of EXIF (CIPA DC-008, "Exif 3.0") and TIFF 6.0, with names and values as people write them.
--
--   label(list, number) -> its name, or "Tag 37510" if it isn't known
--   value(tiff, list, tag) -> a text for people, or nil if it's data that nobody can read, such as a maker note
--   is_text(list, tag) -> whether it's a text by its kind, or by what the tag is for
--   clock(text) -> the same as a Clock (times.days), or nil if it isn't a date. Hours can be missing, as in some XMP
--   date(text) -> "2024:07:04 18:30:05" as "Jul 4, 2024 18:30:05". Anything else stays as it is
local days = require("times.days")
local bytes = require("picture.metadata.bytes")
local tiffs = require("picture.metadata.tiff")

local M = {}

--: Format = Function({ List(Number) }, { String })
--: About = { label = String, format = Optional(Format), is = Optional(String) }

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
-- So many values of a tag are shown, and so many bytes of a text.
local MOST_VALUES, MOST_TEXT = 32, 2 ^ 20

local function round(value, digits)
	--: is(value, Number); is(digits, Number)
	local text = ("%.6f"):format(math.floor(value * 10 ^ digits + 0.5) / 10 ^ digits)
	return (text:gsub("0+$", ""):gsub("%.$", ""))
end
--: is_function(round, { Number, Number }, { String })

local function choice(names)
	--: is(names, Map(Number, String))
	return function(v)
		--: is(v, List(Number))
		local first = v[1] or -1
		return names[first] or "Unknown (" .. first .. ")"
	end
end
--: is_function(choice, { Map(Number, String) }, { Format })

local function with(unit, digits)
	--: is(unit, String); is(digits, Number)
	return function(v)
		--: is(v, List(Number))
		return round(v[1] or 0, digits) .. unit
	end
end
--: is_function(with, { String, Number }, { Format })

local function seconds(value)
	--: is(value, Number)
	if value > 0 and value < 0.3 then return "1/" .. round(1 / value, 0) .. " s" end
	return round(value, 1) .. " s"
end
--: is_function(seconds, { Number }, { String })

local function signed(unit)
	--: is(unit, String)
	return function(v)
		--: is(v, List(Number))
		local value = v[1] or 0
		return (value > 0 and "+" or value < 0 and "−" or "") .. round(math.abs(value), 2) .. unit
	end
end
--: is_function(signed, { String }, { Format })

local function degrees(v)
	--: is(v, List(Number))
	return round((v[1] or 0) + (v[2] or 0) / 60 + (v[3] or 0) / 3600, 6) .. "°"
end
--: is(degrees, Format)

local function flash(v)
	--: is(v, List(Number))
	local bits = v[1] or 0
	if math.floor(bits / 32) % 2 == 1 then return "No flash" end
	local out, mode = bits % 2 == 1 and "Fired" or "Didn't fire", math.floor(bits / 8) % 4
	if mode == 1 then out = out .. ", always on" elseif mode == 2 then out = out .. ", turned off" elseif mode == 3 then out = out .. ", automatic" end
	if math.floor(bits / 2) % 4 == 2 then out = out .. ", return light not detected" end
	if math.floor(bits / 64) % 2 == 1 then out = out .. ", red-eye reduction" end
	return out
end
--: is(flash, Format)

local ORIENTATIONS = choice({ "Normal", "Mirrored horizontally", "Rotated by 180°", "Mirrored vertically", "Mirrored horizontally and rotated by 90° counterclockwise", "Rotated by 90° clockwise", "Mirrored horizontally and rotated by 90° clockwise", "Rotated by 90° counterclockwise" })
local LEVELS = choice({ [0] = "Normal", "Low", "High" })
local LIGHTS = choice({ [0] = "Unknown", "Daylight", "Fluorescent", "Tungsten", "Flash", [9] = "Fine weather", [10] = "Cloudy", [11] = "Shade", [17] = "Standard light A", [18] = "Standard light B", [19] = "Standard light C", [20] = "D55", [21] = "D65", [22] = "D75", [23] = "D50", [255] = "Other" })

local IMAGE = {
	[254] = { label = "Subfile type" }, [256] = { label = "Width" }, [257] = { label = "Height" }, [258] = { label = "Bits per color" },
	[259] = { label = "Compression", format = choice({ "None", "CCITT 1D", "Group 3 fax", "Group 4 fax", "LZW", "JPEG (old)", "JPEG", "Deflate", [32773] = "PackBits", [32946] = "Deflate", [50000] = "Zstandard", [50001] = "WebP" }) },
	[262] = { label = "Color model", format = choice({ [0] = "White is zero", "Black is zero", "RGB", "Palette", "Transparency mask", "CMYK", "YCbCr", [8] = "CIELab" }) },
	[266] = { label = "Bit order" }, [269] = { label = "Document name" }, [270] = { label = "Description" }, [271] = { label = "Camera maker" }, [272] = { label = "Camera model" }, [273] = { label = "Strip offsets" }, [274] = { label = "Orientation", format = ORIENTATIONS },
	[277] = { label = "Colors per pixel" }, [278] = { label = "Rows per strip" }, [279] = { label = "Strip sizes" }, [282] = { label = "Horizontal resolution" }, [283] = { label = "Vertical resolution" }, [284] = { label = "Planar configuration", format = choice({ "Together", "Separate" }) },
	[285] = { label = "Page name" }, [296] = { label = "Resolution unit", format = choice({ "None", "Inch", "Centimeter" }) }, [297] = { label = "Page number" }, [305] = { label = "Software" }, [306] = { label = "Date changed", is = "date" }, [315] = { label = "Artist" }, [316] = { label = "Computer" },
	[317] = { label = "Predictor" }, [318] = { label = "White point" }, [319] = { label = "Primary colors" }, [320] = { label = "Palette" }, [322] = { label = "Tile width" }, [323] = { label = "Tile height" }, [324] = { label = "Tile offsets" }, [325] = { label = "Tile sizes" }, [330] = { label = "Other images" }, [338] = { label = "Extra channels" }, [339] = { label = "Sample format" },
	[513] = { label = "Thumbnail offset" }, [514] = { label = "Thumbnail size", format = with(" bytes", 0) }, [529] = { label = "YCbCr coefficients" }, [530] = { label = "YCbCr subsampling" }, [531] = { label = "YCbCr positioning", format = choice({ "Centered", "Co-sited" }) }, [532] = { label = "Reference black and white" },
	[700] = { label = "XMP" }, [18246] = { label = "Rating" }, [18249] = { label = "Rating (percent)" }, [33432] = { label = "Copyright" }, [33723] = { label = "IPTC" }, [34377] = { label = "Photoshop" }, [34665] = { label = "Exif" }, [34675] = { label = "Color profile" }, [34853] = { label = "GPS" },
	[40091] = { label = "Title (Windows)", is = "utf16" }, [40092] = { label = "Comment (Windows)", is = "utf16" }, [40093] = { label = "Author (Windows)", is = "utf16" }, [40094] = { label = "Keywords (Windows)", is = "utf16" }, [40095] = { label = "Subject (Windows)", is = "utf16" }, [50341] = { label = "Print Image Matching" },
} --: is(IMAGE, Map(Number, About))

local EXIF = {
	[33434] = { label = "Exposure time", format = function(v) return seconds(v[1] or 0) end }, [33437] = { label = "Aperture", format = function(v) return "f/" .. round(v[1] or 0, 1) end },
	[34850] = { label = "Exposure program", format = choice({ [0] = "Not defined", "Manual", "Automatic", "Aperture priority", "Shutter priority", "Creative", "Action", "Portrait", "Landscape" }) },
	[34852] = { label = "Spectral sensitivity" }, [34855] = { label = "ISO" }, [34864] = { label = "Sensitivity type", format = choice({ [0] = "Unknown", "Standard output sensitivity", "Recommended exposure index", "ISO speed", "Standard output sensitivity and recommended exposure index", "Standard output sensitivity and ISO speed", "Recommended exposure index and ISO speed", "All three" }) },
	[34865] = { label = "Standard output sensitivity" }, [34866] = { label = "Recommended exposure index" }, [34867] = { label = "ISO speed" }, [36864] = { label = "Exif version", is = "version" }, [36867] = { label = "Date taken", is = "date" }, [36868] = { label = "Date digitized", is = "date" },
	[36880] = { label = "Time zone of date changed" }, [36881] = { label = "Time zone of date taken" }, [36882] = { label = "Time zone of date digitized" }, [37121] = { label = "Color components", is = "components" }, [37122] = { label = "Compressed bits per pixel" },
	-- APEX: the exposure time is 2^-value, and the aperture the square root of 2^value.
	[37377] = { label = "Shutter speed", format = function(v) return seconds(2 ^ -math.max(-30, math.min(30, v[1] or 0))) end }, [37378] = { label = "Aperture (APEX)", format = function(v) return "f/" .. round(2 ^ (math.min(30, v[1] or 0) / 2), 1) end }, [37379] = { label = "Brightness" }, [37380] = { label = "Exposure compensation", format = signed(" EV") },
	[37381] = { label = "Largest aperture", format = function(v) return "f/" .. round(2 ^ (math.min(30, v[1] or 0) / 2), 1) end }, [37382] = { label = "Subject distance", format = with(" m", 2) },
	[37383] = { label = "Metering mode", format = choice({ [0] = "Unknown", "Average", "Center-weighted average", "Spot", "Multiple spots", "Pattern", "Partial", [255] = "Other" }) }, [37384] = { label = "Light source", format = LIGHTS }, [37385] = { label = "Flash", format = flash }, [37386] = { label = "Focal length", format = with(" mm", 1) },
	[37396] = { label = "Subject area" }, [37500] = { label = "Maker note" }, [37510] = { label = "Comment", is = "comment" }, [37520] = { label = "Subseconds of date changed" }, [37521] = { label = "Subseconds of date taken" }, [37522] = { label = "Subseconds of date digitized" },
	[37888] = { label = "Temperature", format = with(" °C", 1) }, [37889] = { label = "Humidity", format = with(" %", 1) }, [37890] = { label = "Pressure", format = with(" hPa", 1) }, [40960] = { label = "Flashpix version", is = "version" }, [40961] = { label = "Color space", format = choice({ "sRGB", "Adobe RGB", [65535] = "Not sRGB" }) },
	[40962] = { label = "Width" }, [40963] = { label = "Height" }, [40964] = { label = "Sound file" }, [40965] = { label = "Interoperability" }, [41486] = { label = "Horizontal sensor resolution" }, [41487] = { label = "Vertical sensor resolution" }, [41488] = { label = "Sensor resolution unit", format = choice({ "None", "Inch", "Centimeter" }) }, [41492] = { label = "Subject location" },
	[41493] = { label = "Exposure index" }, [41495] = { label = "Sensor type", format = choice({ "Not defined", "One-chip color", "Two-chip color", "Three-chip color", "Color sequential", [7] = "Trilinear", [8] = "Color sequential linear" }) }, [41728] = { label = "Source", format = choice({ "Film scanner", "Print scanner", "Digital camera" }) }, [41729] = { label = "Scene type", format = choice({ "Photographed directly" }) }, [41730] = { label = "Color filter pattern" },
	[41985] = { label = "Processing", format = choice({ [0] = "Normal", "Custom" }) }, [41986] = { label = "Exposure mode", format = choice({ [0] = "Automatic", "Manual", "Bracketing" }) }, [41987] = { label = "White balance", format = choice({ [0] = "Automatic", "Manual" }) }, [41988] = { label = "Digital zoom", format = function(v) return (v[1] or 0) == 0 and "Not used" or round(v[1] or 0, 2) .. "×" end },
	[41989] = { label = "Focal length (35 mm equivalent)", format = with(" mm", 0) }, [41990] = { label = "Scene", format = choice({ [0] = "Standard", "Landscape", "Portrait", "Night" }) }, [41991] = { label = "Gain", format = choice({ [0] = "None", "Low gain up", "High gain up", "Low gain down", "High gain down" }) },
	[41992] = { label = "Contrast", format = choice({ [0] = "Normal", "Soft", "Hard" }) }, [41993] = { label = "Saturation", format = LEVELS }, [41994] = { label = "Sharpness", format = choice({ [0] = "Normal", "Soft", "Hard" }) }, [41996] = { label = "Subject distance range", format = choice({ [0] = "Unknown", "Macro", "Close", "Distant" }) },
	[42016] = { label = "Image ID" }, [42032] = { label = "Camera owner" }, [42033] = { label = "Camera serial number" }, [42034] = { label = "Lens specification", format = function(v)
		local least, most, wide, long = v[1] or 0, v[2] or 0, v[3] or 0, v[4] or 0
		local out = round(least, 1) .. (most ~= least and "–" .. round(most, 1) or "") .. " mm"
		if wide > 0 then out = out .. " f/" .. round(wide, 1) .. (long > wide and "–" .. round(long, 1) or "") end
		return out
	end }, [42035] = { label = "Lens maker" }, [42036] = { label = "Lens" }, [42037] = { label = "Lens serial number" }, [42038] = { label = "Image title" }, [42039] = { label = "Photographer" }, [42080] = { label = "Composite image", format = choice({ [0] = "Unknown", "No", "Yes", "Yes, when taken" }) }, [42240] = { label = "Gamma" },
} --: is(EXIF, Map(Number, About))

local GPS = {
	[0] = { label = "GPS version", is = "bytes" }, [1] = { label = "Latitude direction" }, [2] = { label = "Latitude", format = degrees }, [3] = { label = "Longitude direction" }, [4] = { label = "Longitude", format = degrees }, [5] = { label = "Altitude reference", format = choice({ [0] = "Above sea level", "Below sea level", "Above the ellipsoid", "Below the ellipsoid" }) }, [6] = { label = "Altitude", format = with(" m", 1) },
	[7] = { label = "Time (UTC)", format = function(v) return ("%02d:%02d:%02d"):format(v[1] or 0, v[2] or 0, v[3] or 0) end }, [8] = { label = "Satellites" }, [9] = { label = "Receiver status" }, [10] = { label = "Measurement mode" }, [11] = { label = "Precision (DOP)" }, [12] = { label = "Speed unit" }, [13] = { label = "Speed" }, [14] = { label = "Track reference" }, [15] = { label = "Track", format = with("°", 1) },
	[16] = { label = "Image direction reference" }, [17] = { label = "Image direction", format = with("°", 1) }, [18] = { label = "Map datum" }, [19] = { label = "Destination latitude direction" }, [20] = { label = "Destination latitude", format = degrees }, [21] = { label = "Destination longitude direction" }, [22] = { label = "Destination longitude", format = degrees },
	[23] = { label = "Destination bearing reference" }, [24] = { label = "Destination bearing", format = with("°", 1) }, [25] = { label = "Destination distance unit" }, [26] = { label = "Destination distance" }, [27] = { label = "Processing method", is = "comment" }, [28] = { label = "Area", is = "comment" }, [29] = { label = "Date (UTC)" }, [30] = { label = "Differential correction" }, [31] = { label = "Horizontal error", format = with(" m", 1) },
} --: is(GPS, Map(Number, About))
local INTEROPERABILITY = { [1] = { label = "Interoperability index" }, [2] = { label = "Interoperability version", is = "version" } } --: is(INTEROPERABILITY, Map(Number, About))

local function about(list, number)
	--: is(list, String); is(number, Number)
	if list == "GPS" then return GPS[number] end
	if list == "Interoperability" then return INTEROPERABILITY[number] end
	-- Some programs write tags into the wrong list.
	if list == "Exif" then return EXIF[number] or IMAGE[number] end
	return IMAGE[number] or EXIF[number]
end
--: is_function(about, { String, Number }, { Optional(About) })

function M.label(list, number)
	--: is(list, String); is(number, Number)
	local own = about(list, number)
	return own and own.label or "Tag " .. number
end
--: is_function(M.label, { String, Number }, { String })

function M.is_text(list, tag)
	--: is(list, String); is(tag, tiffs.Tag)
	local own = about(list, tag.number)
	return tag.kind == 2 or own ~= nil and (own.is == "comment" or own.is == "utf16")
end
--: is_function(M.is_text, { String, tiffs.Tag }, { Boolean })

function M.clock(text)
	--: is(text, String)
	local year, month, date = text:match("^(%d%d%d%d)[:%-](%d%d)[:%-](%d%d)")
	local day = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(date or "") or 0 } --: is(day, days.Day)
	if not days.is_real(day) or day.year == 0 then return nil end
	local hour, minute, second = text:match("^.%d%d%d.%d%d.%d%d[ T](%d%d):(%d%d):?(%d?%d?)")
	return days.clock(day, tonumber(hour or "") or 0, tonumber(minute or "") or 0, tonumber(second or "") or 0)
end
--: is_function(M.clock, { String }, { Optional(Number) })

function M.date(text)
	--: is(text, String)
	local year, month, day, rest = text:match("^(%d%d%d%d)[:%-](%d%d)[:%-](%d%d)[ T]?(.*)$")
	local name = MONTHS[tonumber(month or "") or 0]
	if not name or not year or not day or not rest then return text end
	return name .. " " .. (tonumber(day) or 0) .. ", " .. year .. (rest ~= "" and " " .. rest or "")
end
--: is_function(M.date, { String }, { String })

local function comment(tiff, s)
	--: is(tiff, tiffs.Tiff); is(s, String)
	local charset, rest = s:sub(1, 8), s:sub(9)
	if charset == "UNICODE\0" then
		-- The order should be that of the TIFF, but many programs write another one. In Latin text, the high bytes are zero.
		local first, second = 0, 0
		for i = 1, math.min(#rest, 400) - 1, 2 do
			if rest:byte(i) == 0 then first = first + 1 end
			if rest:byte(i + 1) == 0 then second = second + 1 end
		end
		local is_little = tiff.is_little
		if first ~= second then is_little = second > first end
		return (bytes.utf16(rest, is_little):gsub("%z+$", ""))
	end
	if charset == "ASCII\0\0\0" or charset == ("\0"):rep(8) then s = rest elseif charset == "JIS\0\0\0\0\0" then return nil end
	return (bytes.text((s:gsub("[%z ]+$", ""))))
end
--: is_function(comment, { tiffs.Tiff, String }, { Optional(String) })

function M.value(tiff, list, tag)
	--: is(tiff, tiffs.Tiff); is(list, String); is(tag, tiffs.Tag)
	local own = about(list, tag.number)
	local is, format = own and own.is, own and own.format
	if tag.size > MOST_TEXT then return nil end
	if is == "comment" then return comment(tiff, tiffs.text(tiff, tag)) end
	if is == "utf16" then return (bytes.utf16(bytes.part(tiff.bytes, tag.at, tag.size), true):gsub("%z+$", "")) end
	if is == "version" then
		local major, minor = tiffs.text(tiff, tag):match("^0?(%d+)(%d%d)")
		return major and minor and major .. "." .. (minor:gsub("0$", "")) or nil
	end
	if tag.kind == 2 then
		local text = bytes.text(tiffs.text(tiff, tag)):gsub("%s+$", "")
		return is == "date" and M.date(text) or text
	end
	-- Kind 7 is data of any form. Up to 4 bytes it's usually numbers.
	if tag.kind == 7 and tag.size > 4 and not format then
		local text = tiffs.text(tiff, tag):gsub("%z+$", "")
		return not text:find("[%z\1-\8\11\12\14-\31\127-\255]") and text ~= "" and text or nil
	end
	local all, out = tiffs.numbers(tiff, tag), {} --: is(out, List(String))
	if #all == 0 then return nil end
	if format then return format(all) end
	if is == "components" then
		local names = { "Y", "Cb", "Cr", "R", "G", "B" } --: is(names, List(String))
		for _, one in ipairs(all) do out[#out + 1] = names[one] end
		return table.concat(out, " ")
	end
	for i = 1, math.min(#all, MOST_VALUES) do out[i] = round(all[i] or 0, 6) end
	return table.concat(out, is == "bytes" and "." or ", ") .. (#all > MOST_VALUES and ", … (" .. #all .. " values)" or "")
end
--: is_function(M.value, { tiffs.Tiff, String, tiffs.Tag }, { Optional(String) })

return M
