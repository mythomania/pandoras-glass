-- Encodes the messages between the sandboxed process that renders an SVG and the program. The process has neither fonts nor image decoders:
-- it sends the resources that it requires, and gets a resolved SVG, which is the file together with its texts as outlines and its images as
-- pixels.
local hash = require("web.hash")
local json = require("web.json")
local paths = require("svg.paths")
local percent = require("web.percent_encoding")
local svg_scene = require("svg.scene")
local text_layout = require("svg.text_layout")

local M = {}

--: local Json = json.Json
--: local Path = paths.SvgPath
-- shaping_requests: As encoded by svg.text_layout. embedded_image_files: The contents of the embedded images. Those over a limit are "".
--: RequiredResources = { shaping_requests = List(String), embedded_image_files = List(String) }
-- intrinsic_width, intrinsic_height: The size that the image file states. bgra_bytes: Four bytes per pixel, premultiplied by alpha. The
-- image can have been reduced to pixel_width x pixel_height.
--: EmbeddedImagePixels = { intrinsic_width = Number, intrinsic_height = Number, pixel_width = Number, pixel_height = Number, bgra_bytes = String }

local SIGNATURE = "SVG, texts and pictures: "
-- Limits for a single file, so that shaping its texts and reading its images doesn't take too long.
local MAX_TEXTS, MAX_TEXT_BYTES, MAX_TOTAL_TEXT_BYTES, MAX_IMAGES = 20000, 20000, 400000, 1000

local function get_json_items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	if type(value) ~= "table" or value.discriminator ~= "list" then return {} end
	return value.items
end
local function find_json_field(value, field_name)
	--: is(value, Optional(Json)); is(field_name, String)
	--: returns(Optional(Json))
	if type(value) ~= "table" or value.discriminator ~= "object" then return nil end
	return value.fields[field_name]
end
local function parse_number_in_range(value, min_value, max_value)
	--: is(value, Optional(Json)); is(min_value, Number); is(max_value, Number)
	--: returns(Optional(Number))
	if type(value) ~= "number" or not (value >= min_value and value <= max_value) then return nil end
	return value
end

-- Returns the contents of a data: URL (RFC 2397), or "" if it has none.
local function decode_data_url(data_url)
	--: is(data_url, String)
	--: returns(String)
	local comma = data_url:find(",", 1, true)
	if not comma then return "" end
	local encoded_data = data_url:sub(comma + 1)
	if data_url:sub(1, comma - 1):lower():find(";%s*base64%s*$") then return hash.bytes_from_base64(encoded_data:find("%", 1, true) and percent.decode(encoded_data) or encoded_data) end
	return percent.decode(encoded_data)
end

-- Returns nil if the scene is complete.
function M.encode_required_resources(scene)
	--: is(scene, svg_scene.SvgScene)
	--: returns(Optional(String))
	if #scene.missing_shaping_requests == 0 and #scene.missing_image_urls == 0 then return nil end
	local json_texts, json_image_sizes, embedded_image_files = {}, {}, {} --: is(json_texts, List(Json)); is(json_image_sizes, List(Json)); is(embedded_image_files, List(String))
	for i, shaping_request in ipairs(scene.missing_shaping_requests) do json_texts[i] = shaping_request end
	for i, data_url in ipairs(scene.missing_image_urls) do
		local image_file = decode_data_url(data_url)
		json_image_sizes[i], embedded_image_files[i] = #image_file, image_file
	end
	local header = json.serialize_surrogateescape({ discriminator = "object", fields = { texts = { discriminator = "list", items = json_texts }, pictures = { discriminator = "list", items = json_image_sizes } } })
	return #header .. "\n" .. header .. table.concat(embedded_image_files)
end

-- Returns nil if the bytes aren't valid. They come from the sandboxed process and aren't trusted.
function M.decode_required_resources(bytes)
	--: is(bytes, String)
	--: returns(Optional(RequiredResources))
	local header_length = tonumber(bytes:match("^(%d+)\n") or "")
	if not header_length then return nil end
	local position = #tostring(header_length) + 2
	local header = json.parse_surrogateescape(bytes:sub(position, position + header_length - 1))
	if not header then return nil end
	position = position + header_length
	local required_resources, total_text_bytes = { shaping_requests = {}, embedded_image_files = {} }, 0 --: is(required_resources, RequiredResources)
	for i, json_text in ipairs(get_json_items(find_json_field(header, "texts"))) do
		if type(json_text) ~= "string" then return nil end
		total_text_bytes = total_text_bytes + #json_text
		required_resources.shaping_requests[i] = i <= MAX_TEXTS and #json_text <= MAX_TEXT_BYTES and total_text_bytes <= MAX_TOTAL_TEXT_BYTES and json_text or ""
	end
	for i, json_size in ipairs(get_json_items(find_json_field(header, "pictures"))) do
		local byte_count = parse_number_in_range(json_size, 0, #bytes)
		if not byte_count then return nil end
		required_resources.embedded_image_files[i] = i <= MAX_IMAGES and bytes:sub(position, position + byte_count - 1) or ""
		position = position + byte_count
	end
	return required_resources
end

local function serialize_path(path)
	--: is(path, Path)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i, number in ipairs(path) do parts[i] = ("%.5g"):format(number) end
	return table.concat(parts, " ")
end

-- shaped_texts, embedded_images: By the index in RequiredResources. Those that aren't available are nil, so the counts are separate.
function M.encode_resolved_svg(svg_bytes, text_count, shaped_texts, embedded_images, image_count)
	--: is(svg_bytes, String); is(text_count, Number); is(shaped_texts, Map(Number, text_layout.ShapedSvgText)); is(embedded_images, Map(Number, EmbeddedImagePixels)); is(image_count, Number)
	--: returns(String)
	local json_outlines, outline_numbers, json_texts, json_images, pixel_parts = {}, {}, {}, {}, {} --: is(json_outlines, List(Json)); is(outline_numbers, Map(Path, Number)); is(json_texts, List(Json)); is(json_images, List(Json)); is(pixel_parts, List(String))
	for i = 1, text_count do
		local shaped_text = shaped_texts[i]
		if shaped_text then
			local json_glyphs = {} --: is(json_glyphs, List(Json))
			for k, glyph in ipairs(shaped_text.glyphs) do
				local outline_number = outline_numbers[glyph.outline]
				if not outline_number then
					outline_number = #json_outlines + 1
					outline_numbers[glyph.outline], json_outlines[outline_number] = outline_number, serialize_path(glyph.outline)
				end
				json_glyphs[k] = { discriminator = "list", items = { glyph.text_position, glyph.advance, glyph.x_offset, glyph.y_offset, outline_number } }
			end
			json_texts[i] = { discriminator = "object", fields = { ascent = shaped_text.ascent, descent = shaped_text.descent, x_height = shaped_text.x_height, glyphs = { discriminator = "list", items = json_glyphs } } }
		else json_texts[i] = { discriminator = "null" } end
	end
	for i = 1, image_count do
		local embedded_image = embedded_images[i]
		if embedded_image then
			json_images[i], pixel_parts[#pixel_parts + 1] = { discriminator = "list", items = { embedded_image.intrinsic_width, embedded_image.intrinsic_height, embedded_image.pixel_width, embedded_image.pixel_height } }, embedded_image.bgra_bytes
		else json_images[i] = { discriminator = "null" } end
	end
	local header, pixel_bytes = json.serialize({ discriminator = "object", fields = { outlines = { discriminator = "list", items = json_outlines }, texts = { discriminator = "list", items = json_texts }, pictures = { discriminator = "list", items = json_images } } }), table.concat(pixel_parts)
	return ("%s%d %d\n"):format(SIGNATURE, #header, #pixel_bytes) .. header .. pixel_bytes .. svg_bytes
end

-- Returns the bytes of the SVG file, its shaped texts and its embedded images, or nil if the bytes aren't a resolved SVG, such as an SVG
-- file.
function M.decode_resolved_svg(bytes)
	--: is(bytes, String)
	--: returns(Optional(String), Optional(Map(Number, text_layout.ShapedSvgText)), Optional(Map(Number, EmbeddedImagePixels)))
	if bytes:sub(1, #SIGNATURE) ~= SIGNATURE then return nil end
	local header_length_text, pixel_byte_count_text, header_position_text = bytes:match("^(%d+) (%d+)\n()", #SIGNATURE + 1)
	local header_length, pixel_byte_count, header_position = tonumber(header_length_text), tonumber(pixel_byte_count_text), tonumber(header_position_text)
	if not header_length or not pixel_byte_count or not header_position then return nil end
	local header = json.parse(bytes:sub(header_position, header_position + header_length - 1))
	local outlines, shaped_texts, embedded_images = {}, {}, {} --: is(outlines, List(Path)); is(shaped_texts, Map(Number, text_layout.ShapedSvgText)); is(embedded_images, Map(Number, EmbeddedImagePixels))
	for i, json_outline in ipairs(get_json_items(find_json_field(header, "outlines"))) do
		local path = {} --: is(path, Path)
		for word in (type(json_outline) == "string" and json_outline or ""):gmatch("%S+") do path[#path + 1] = tonumber(word) or 0 end
		outlines[i] = path
	end
	for i, json_text in ipairs(get_json_items(find_json_field(header, "texts"))) do
		local shaped_text = { glyphs = {}, ascent = parse_number_in_range(find_json_field(json_text, "ascent"), -10, 10) or 1, descent = parse_number_in_range(find_json_field(json_text, "descent"), -10, 10) or 0, x_height = parse_number_in_range(find_json_field(json_text, "x_height"), 0, 10) or 0.5 } --: is(shaped_text, text_layout.ShapedSvgText)
		for k, json_glyph in ipairs(get_json_items(find_json_field(json_text, "glyphs"))) do
			local values = get_json_items(json_glyph)
			shaped_text.glyphs[k] = { text_position = parse_number_in_range(values[1], 1, 2 ^ 31) or 1, advance = parse_number_in_range(values[2], -1000, 1000) or 0, x_offset = parse_number_in_range(values[3], -1000, 1000) or 0, y_offset = parse_number_in_range(values[4], -1000, 1000) or 0, outline = outlines[parse_number_in_range(values[5], 1, 2 ^ 31) or 0] or {} }
		end
		if find_json_field(json_text, "glyphs") then shaped_texts[i] = shaped_text end
	end
	local pixel_position = header_position + header_length
	for i, json_image in ipairs(get_json_items(find_json_field(header, "pictures"))) do
		local values = get_json_items(json_image)
		local intrinsic_width, intrinsic_height, pixel_width, pixel_height = parse_number_in_range(values[1], 1, 2 ^ 31), parse_number_in_range(values[2], 1, 2 ^ 31), parse_number_in_range(values[3], 1, 2 ^ 15), parse_number_in_range(values[4], 1, 2 ^ 15)
		if intrinsic_width and intrinsic_height and pixel_width and pixel_height then
			embedded_images[i] = { intrinsic_width = intrinsic_width, intrinsic_height = intrinsic_height, pixel_width = pixel_width, pixel_height = pixel_height, bgra_bytes = bytes:sub(pixel_position, pixel_position + 4 * pixel_width * pixel_height - 1) }
			pixel_position = pixel_position + 4 * pixel_width * pixel_height
		end
	end
	return bytes:sub(header_position + header_length + pixel_byte_count), shaped_texts, embedded_images
end

return M
