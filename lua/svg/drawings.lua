-- SVG files for image.image_reader, as its Drawings: what the program does for the process that draws them (svg.sandboxed_svg_renderer).
--
--   drawings({ fonts, wake, now_ms }) -> a Drawings. fonts: of the system, as text.fonts has them; wake, now_ms: as linux.system has them
local fonts = require("text.fonts")
local letters = require("svg.text_outlines")
local pictures = require("image.image_reader")
local prepared = require("svg.resolved_svg")
local processes = require("sandboxed_process.process")
local recognizing = require("media.format_detection")
local texts = require("svg.text_layout")

--: Options = { fonts = letters.FontProvider, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }

-- What the process may have: addresses, shared memory, and the time for one question (ms). Nothing that is meant to be seen needs as much.
local LIMITS, STEP_MS = { max_memory_bytes = 2 ^ 31, max_shared_memory_bytes = 2 ^ 27, allows_jit = true }, 20000 --: is(LIMITS, processes.SandboxLimits)
-- For how long texts are shaped until the program can do something else (ms).
local SLICE = 4
-- Pictures in one are read no larger than this, and all of them have so many bytes at most.
local SIDE, MOST = 2048, 2 ^ 26

return function(o)
	--: is(o, Options)
	local shape = nil --: is(shape, Optional(Function({ String }, { Optional(texts.Shaped) })))

	local function prepare(svg, bytes, read, done)
		--: is(svg, String); is(bytes, String); is(read, Optional(pictures.ReadEmbeddedImage)); is(done, Function({ String }, {}))
		--: returns()
		local wants = prepared.decode_required_resources(bytes) or { texts = {}, pictures = {} } --: is(wants, prepared.Wants)
		local shaped, there, taken, own = {}, {}, 0, shape or letters(o.fonts) --: is(shaped, Map(Number, texts.Shaped)); is(there, Map(Number, prepared.Picture))
		shape = own
		local function look(i)
			--: is(i, Number)
			--: returns()
			local one = wants.pictures[i]
			if not one or not read then return done(prepared.write(svg, #wants.texts, shaped, there, #wants.pictures)) end
			if one == "" or taken >= MOST then return look(i + 1) end
			read(one, { width = SIDE, height = SIDE }, function(image)
				if image then
					taken = taken + 4 * image.width * image.height
					there[i] = { w = image.full_width, h = image.full_height, across = image.width, down = image.height, px = image.pixels:bytes():text(0, 4 * image.width * image.height) }
				end
				look(i + 1)
			end)
		end
		local at = 1
		local function some()
			local until_ = o.now_ms() + SLICE
			while at <= #wants.texts do
				if o.now_ms() >= until_ then return o.schedule(some, 0) end
				local key = wants.texts[at] or ""
				if key ~= "" then shaped[at] = own(key) end
				at = at + 1
			end
			look(1)
		end
		-- Never before image.image_reader is done with what it does now.
		o.schedule(some, 0)
	end

	local own = { module_name = "svg/sandboxed_svg_renderer", process_limits = LIMITS, max_request_cpu_ms = STEP_MS, matches_first_bytes = function(bytes) return recognizing.detect_image_format(bytes) == "SVG" end, prepare_file = prepare } --: is(own, pictures.VectorImageRenderer)
	return own
end
