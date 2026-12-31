-- Renders an SVG file in a sandboxed process without C libraries. Handles the requests of image.sandboxed_image_decoder, so that
-- image.image_reader can use it in the same way. The differences are:
--
--   "read_info" -> INFO_BYTES, 0, 0, REQUIRED_RESOURCES_BYTES, FINEST_MIPMAP_LEVEL
--     Writes the texts of image.sandboxed_image_decoder, then the required resources (svg.resolved_svg). If there are any, the image reader
--     starts a new process with the resolved SVG. The arguments are ignored.
--   "enlarge" WIDTH, HEIGHT
--     From now on, the rectangle of "select_part" is in pixels of the whole image at this size, instead of the size from "read_info".
--   "select_part"
--     The frame number is ignored. Of the flags, only 4 (16 bits per channel) has an effect.
local child = require("sandboxed_process.child")
local markup = require("svg.markup")
local memories = require("bind.memory")
local scene_painters = require("svg.scene_painter")
local resolved_svg = require("svg.resolved_svg")
local svg_scene = require("svg.scene")
local text_layout = require("svg.text_layout")

--: SvgRendererPlatform = child.ModulePlatform({})

local floor, max, min = math.floor, math.max, math.min

-- MAX_SVG_BYTES: The limit without the shaped texts and image pixels of a resolved SVG.
-- MAX_BAND_PIXELS: How many pixels are rendered at once, which limits the memory that is needed.
local MAX_SVG_BYTES, MAX_BAND_PIXELS = 2 ^ 26, 2 ^ 19
-- 512 times the size that the file states.
local FINEST_MIPMAP_LEVEL = -9
-- Converts 8 bits to 16 bits: 255 * 257 = 65535.
local UINT16_PER_UINT8 = 257

return function(platform)
	--: is(platform, SvgRendererPlatform)
	--: returns(child.PrepareRequestHandler)
	local memory, shared_memory, input_file = platform.memory, platform.shared_memory, platform.input_file
	local function read_input_file()
		--: returns(String)
		if not input_file then error("there is no file", 0) end
		local parts, offset, buffer = {}, 0, memory.Bytes(2 ^ 16) --: is(parts, List(String))
		while true do
			local byte_count = input_file.read(offset, buffer)
			if not byte_count then error("the file can't be read", 0) end
			if byte_count == 0 then break end
			offset, parts[#parts + 1] = offset + byte_count, buffer:text(0, byte_count)
			if offset > 8 * MAX_SVG_BYTES then error("it's too large", 0) end
		end
		return table.concat(parts)
	end

	return function()
		local scene, painter, selected_part, is_incomplete = nil, nil, nil, false --: is(scene, Optional(svg_scene.SvgScene)); is(painter, Optional(scene_painters.ScenePainter)); is(selected_part, Optional(List(Number)))
		-- The size of a pixel in the rectangle of "select_part".
		local scene_units_per_pixel_x, scene_units_per_pixel_y = 1, 1
		local function open_scene()
			--: returns(svg_scene.SvgScene)
			local input_bytes = read_input_file()
			local resolved_svg_bytes, shaped_texts, embedded_images = resolved_svg.decode_resolved_svg(input_bytes)
			local svg_bytes = resolved_svg_bytes or input_bytes
			if #svg_bytes > MAX_SVG_BYTES then error("it's larger than 64 MB", 0) end
			local svg_element, error_message, is_cut_off = markup.parse_svg(svg_bytes)
			if not svg_element then error(error_message or "", 0) end
			local new_scene = svg_scene.create_scene(svg_element, {}, {})
			if is_cut_off and not new_scene.group.ink_box and #new_scene.missing_shaping_requests == 0 and #new_scene.missing_image_urls == 0 then error("the file is incomplete", 0) end
			local image_levels = {} --: is(image_levels, Map(String, scene_painters.EmbeddedImageLevel))
			if shaped_texts and embedded_images then
				local shaped_texts_by_request, image_sizes = {}, {} --: is(shaped_texts_by_request, Map(String, text_layout.ShapedSvgText)); is(image_sizes, Map(String, text_layout.UserSpaceSize))
				for i, shaping_request in ipairs(new_scene.missing_shaping_requests) do shaped_texts_by_request[shaping_request] = shaped_texts[i] end
				for i, data_url in ipairs(new_scene.missing_image_urls) do
					local embedded_image = embedded_images[i]
					if embedded_image then
						local bgra_bytes = memory.Bytes(4 * embedded_image.pixel_width * embedded_image.pixel_height)
						bgra_bytes:write_string(0, embedded_image.bgra_bytes)
						image_sizes[data_url], image_levels[data_url] = { width = embedded_image.intrinsic_width, height = embedded_image.intrinsic_height }, { width = embedded_image.pixel_width, height = embedded_image.pixel_height, bgra_bytes = bgra_bytes }
					end
				end
				local has_missing_resources = #new_scene.missing_shaping_requests > 0 or #new_scene.missing_image_urls > 0
				if has_missing_resources then new_scene = svg_scene.create_scene(svg_element, shaped_texts_by_request, image_sizes) end
				-- Whatever is still missing isn't available, so it isn't requested again.
				new_scene.missing_shaping_requests, new_scene.missing_image_urls = {}, {}
			end
			scene, painter, is_incomplete = new_scene, scene_painters.create_scene_painter(memory, new_scene, image_levels), is_cut_off
			return new_scene
		end

		return function(arguments, request_name)
			if request_name == "read_info" then
				local opened_scene = scene or open_scene()
				local unsupported_text = #opened_scene.unsupported_features > 0 and table.concat(opened_scene.unsupported_features, ", "):gsub(", ([^,]*)$", " and %1") .. " aren't shown" or nil
				local display_warning = is_incomplete and (unsupported_text and unsupported_text .. ", and " or "") .. "the file is incomplete" or unsupported_text or ""
				local info_text = table.concat({ ("%d"):format(opened_scene.width), ("%d"):format(opened_scene.height), "1", "1", "0", "svg", display_warning, "", "8", "0", "" }, "\0") .. "\0"
				local required_resources = resolved_svg.encode_required_resources(opened_scene) or ""
				local output = memory.Bytes(#info_text + #required_resources)
				output:write_string(0, info_text .. required_resources)
				if not shared_memory.write(0, output) then error("there isn't enough room", 0) end
				return { #info_text, 0, 0, #required_resources, FINEST_MIPMAP_LEVEL }, ""
			elseif request_name == "enlarge" then
				local width, height, opened_scene = arguments[1] or 0, arguments[2] or 0, scene
				if not opened_scene or not (width >= 1 and height >= 1) then error("it can't have this size", 0) end
				scene_units_per_pixel_x, scene_units_per_pixel_y = opened_scene.width / width, opened_scene.height / height
				return {}, ""
			elseif request_name == "select_part" then
				local part = {} --: is(part, List(Number))
				for i, argument in ipairs(arguments) do part[i] = argument end
				selected_part = part
				return {}, ""
			elseif request_name ~= "read_rows" then error("there is no such question", 0) end
			local scene_painter, part, first_row, row_count = painter, selected_part, arguments[1] or 0, arguments[2] or 0
			if not scene_painter or not part then error("nothing was asked for", 0) end
			local x, y, width, height, output_width, output_height, flags = part[2] or 0, part[3] or 0, part[4] or 0, part[5] or 0, part[6] or 0, part[7] or 0, part[8] or 0
			if not (width >= 1 and height >= 1 and output_width >= 1 and output_height >= 1 and row_count >= 1 and first_row >= 0 and first_row + row_count <= output_height) then error("there are no such rows", 0) end
			x, y, width, height = x * scene_units_per_pixel_x, y * scene_units_per_pixel_y, width * scene_units_per_pixel_x, height * scene_units_per_pixel_y
			local has_16_bit_channels = flags >= 4
			local bytes_per_pixel = has_16_bit_channels and 8 or 4
			local band_rows = max(1, floor(MAX_BAND_PIXELS / output_width))
			local band_pixels, finished_rows = memory.Bytes(4 * output_width * min(band_rows, row_count)), 0
			while finished_rows < row_count do
				local rows_in_band = min(band_rows, row_count - finished_rows)
				scene_painter:draw_region(x, y + (first_row + finished_rows) * height / output_height, output_width / width, output_height / height, output_width, rows_in_band, band_pixels)
				local output = band_pixels:subarray(0, 4 * output_width * rows_in_band)
				if has_16_bit_channels then
					local rgba16_pixels = memory.UInt16s(4 * output_width * rows_in_band)
					for i = 0, 4 * (output_width * rows_in_band - 1), 4 do
						rgba16_pixels:set(i, output:get(i + 2) * UINT16_PER_UINT8) rgba16_pixels:set(i + 1, output:get(i + 1) * UINT16_PER_UINT8) rgba16_pixels:set(i + 2, output:get(i) * UINT16_PER_UINT8) rgba16_pixels:set(i + 3, output:get(i + 3) * UINT16_PER_UINT8)
					end
					output = rgba16_pixels:bytes()
				end
				if not shared_memory.write(finished_rows * output_width * bytes_per_pixel, output) then error("there isn't enough room", 0) end
				finished_rows = finished_rows + rows_in_band
			end
			return { row_count * output_width * bytes_per_pixel }, ""
		end
	end
end
