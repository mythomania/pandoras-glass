-- Lets image.image_reader open SVG files: describes the sandboxed process that renders them (svg.sandboxed_svg_renderer), and shapes the
-- texts and reads the embedded images that it requires.
local fonts = require("text.fonts")
local text_outlines = require("svg.text_outlines")
local image_reader = require("image.image_reader")
local resolved_svg = require("svg.resolved_svg")
local processes = require("sandboxed_process.process")
local recognizing = require("media.format_detection")
local text_layout = require("svg.text_layout")

local M = {}

-- fonts: Those of the system. schedule(callback, time_ms): As results.EventLoop's.
--: SvgImageRendererOptions = { fonts = text_outlines.FontProvider, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }
--: is_data_type(SvgImageRendererOptions)

-- Far more than ordinary files need.
local PROCESS_LIMITS, MAX_REQUEST_CPU_MS = { max_memory_bytes = 2 ^ 31, max_shared_memory_bytes = 2 ^ 27, allows_jit = true }, 20000 --: is(PROCESS_LIMITS, processes.SandboxLimits)
-- How long texts are shaped before the program can do other work.
local MAX_SLICE_MS = 4
-- MAX_EMBEDDED_IMAGE_SIDE: Larger images are reduced to this many pixels.
-- MAX_EMBEDDED_IMAGE_BYTES: Once the images of a file have this many bytes of pixels, the remaining ones are left out.
local MAX_EMBEDDED_IMAGE_SIDE, MAX_EMBEDDED_IMAGE_BYTES = 2048, 2 ^ 26

function M.create_svg_image_renderer(options)
	--: is(options, SvgImageRendererOptions)
	--: returns(image_reader.VectorImageRenderer)
	local shape_text = nil --: is(shape_text, Optional(Function({ String }, { Optional(text_layout.ShapedSvgText) })))

	local function prepare_file(svg_bytes, needed_files, read_embedded_image, callback)
		--: is(svg_bytes, String); is(needed_files, String); is(read_embedded_image, Optional(image_reader.ReadEmbeddedImage)); is(callback, Function({ String }, {}))
		--: returns()
		local required_resources = resolved_svg.decode_required_resources(needed_files) or { shaping_requests = {}, embedded_image_files = {} } --: is(required_resources, resolved_svg.RequiredResources)
		local shaped_texts, embedded_images, image_byte_count, shape_required_text = {}, {}, 0, shape_text or text_outlines.create_text_shaper(options.fonts) --: is(shaped_texts, Map(Number, text_layout.ShapedSvgText)); is(embedded_images, Map(Number, resolved_svg.EmbeddedImagePixels))
		shape_text = shape_required_text
		local function read_next_image(image_index)
			--: is(image_index, Number)
			--: returns()
			local image_file = required_resources.embedded_image_files[image_index]
			if not image_file or not read_embedded_image then return callback(resolved_svg.encode_resolved_svg(svg_bytes, #required_resources.shaping_requests, shaped_texts, embedded_images, #required_resources.embedded_image_files)) end
			if image_file == "" or image_byte_count >= MAX_EMBEDDED_IMAGE_BYTES then return read_next_image(image_index + 1) end
			read_embedded_image(image_file, { width = MAX_EMBEDDED_IMAGE_SIDE, height = MAX_EMBEDDED_IMAGE_SIDE }, function(image)
				if image then
					image_byte_count = image_byte_count + 4 * image.width * image.height
					embedded_images[image_index] = { intrinsic_width = image.full_width, intrinsic_height = image.full_height, pixel_width = image.width, pixel_height = image.height, bgra_bytes = image.pixels:bytes():text(0, 4 * image.width * image.height) }
				end
				read_next_image(image_index + 1)
			end)
		end
		local text_index = 1
		local function shape_next_texts()
			local deadline_ms = options.now_ms() + MAX_SLICE_MS
			while text_index <= #required_resources.shaping_requests do
				if options.now_ms() >= deadline_ms then return options.schedule(shape_next_texts, 0) end
				local shaping_request = required_resources.shaping_requests[text_index] or ""
				if shaping_request ~= "" then shaped_texts[text_index] = shape_required_text(shaping_request) end
				text_index = text_index + 1
			end
			read_next_image(1)
		end
		-- Starts after prepare_file has returned, so that image.image_reader can finish what it is doing.
		options.schedule(shape_next_texts, 0)
	end

	local renderer = { module_name = "svg/sandboxed_svg_renderer", process_limits = PROCESS_LIMITS, max_request_cpu_ms = MAX_REQUEST_CPU_MS, matches_first_bytes = function(bytes) return recognizing.detect_image_format(bytes) == "SVG" end, prepare_file = prepare_file } --: is(renderer, image_reader.VectorImageRenderer)
	return renderer
end

return M
