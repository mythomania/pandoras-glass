-- SVG files for picture.picture, as its Drawings: what the program does for the process that draws them (svg.work).
--
--   drawings({ fonts, wake, now_ms }) -> a Drawings. fonts: of the system, as text.fonts has them; wake, now_ms: as linux.system has them
local fonts = require("text.fonts")
local letters = require("svg.letters")
local pictures = require("picture.picture")
local prepared = require("svg.prepared")
local processes = require("locked.process")
local recognizing = require("media.recognizing")
local texts = require("svg.texts")

--: Options = { fonts = letters.All, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }

-- What the process may have: addresses, shared memory, and the time for one question (ms). Nothing that is meant to be seen needs as much.
local LIMITS, STEP_MS = { memory = 2 ^ 31, file = 2 ^ 27, compiles = true }, 20000 --: is(LIMITS, processes.Limits)
-- For how long texts are shaped until the program can do something else (ms).
local SLICE = 4
-- Pictures in one are read no larger than this, and all of them have so many bytes at most.
local SIDE, MOST = 2048, 2 ^ 26

return function(o)
	--: is(o, Options)
	local shape = nil --: is(shape, Optional(Function({ String }, { Optional(texts.Shaped) })))

	local function prepare(svg, bytes, read, done)
		--: is(svg, String); is(bytes, String); is(read, Optional(pictures.ReadInside)); is(done, Function({ String }, {}))
		local wants = prepared.wanted(bytes) or { texts = {}, pictures = {} } --: is(wants, prepared.Wants)
		local shaped, there, taken, own = {}, {}, 0, shape or letters(o.fonts) --: is(shaped, Map(Number, texts.Shaped)); is(there, Map(Number, prepared.Picture))
		shape = own
		local function look(i)
			--: is(i, Number)
			local one = wants.pictures[i]
			if not one or not read then return done(prepared.write(svg, #wants.texts, shaped, there, #wants.pictures)) end
			if one == "" or taken >= MOST then return look(i + 1) end
			read(one, { width = SIDE, height = SIDE }, function(image)
				if image then
					taken = taken + 4 * image.w * image.h
					there[i] = { w = image.width, h = image.height, across = image.w, down = image.h, px = image.px:bytes():text(0, 4 * image.w * image.h) }
				end
				look(i + 1)
			end)
		end
		--: is_function(look, { Number }, {})
		local at = 1
		local function some()
			local until_ = o.now_ms() + SLICE
			while at <= #wants.texts do
				if o.now_ms() >= until_ then return o.wake(some, 0) end
				local key = wants.texts[at] or ""
				if key ~= "" then shaped[at] = own(key) end
				at = at + 1
			end
			look(1)
		end
		-- Never before picture.picture is done with what it does now.
		o.wake(some, 0)
	end
	--: is_function(prepare, { String, String, Optional(pictures.ReadInside), Function({ String }, {}) }, {})

	local own = { module = "svg/work", limits = LIMITS, step_ms = STEP_MS, begins = function(bytes) return recognizing.picture(bytes) == "SVG" end, prepare = prepare } --: is(own, pictures.Drawings)
	return own
end
