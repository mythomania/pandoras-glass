-- Makes pixels of a Picture (media.images), one step after the other, each by whichever painter is wanted for it. docs/making.md says what each means.
--
--   painting.paint({ tools, memory, painter }, wanted, told) -> a Running; told gets an Image (media.pixel_buffer). wanted: { picture, scale, at_seconds, frame }: scale: px that are
--     painted for one of the picture's. frame: only this part, in px that are painted; nil for all: then the picture has to have edges
--   painting.source(options, picture, scale, seconds) -> a PictureSource, which paints what is read, or nil if the picture has no edges. It has the frame that the picture has at 0
--   painting.first_of(tools, painters) -> a Painter: for each step the first that can do it
--
--   Painter: what carries out single steps.
--     name: for people. most_off: how far a pixel can be from what is meant, from 0 to 1, in what can be seen (images.difference). Not for "noise", nor for the edges of letters
--     why_not(step) -> why it can't do that, or nil. It does nothing
--     paint(step, told): the Image, with the step's frame
--   Step: an operation of media.images of the same name whose pictures are images already, with all that could be left out, and in px that are painted.
--     Every image has the step's frame, except in "resized" and "moved"
--     "noise": the pixels of one seed needn't be the same in another frame
--     "text": where it is on the plane that the frame is a part of
--     "SVG": the whole file, stretched over the frame
--     "blurred": beyond the image, the color at its edge goes on
--     "resized": the whole image to the whole frame
--     "moved": turned clockwise around this place, and moved then. There's nothing beyond the image. Each new pixel is, at its middle, bilinear between the
--       middles of the four pixels around it
--     "calculated": x_px and y_px of its formulas are (left_px of the frame + the pixel's number + 1/2) / px_per_unit
--     "mixed": share is from 0 to 1. mask: times opacity times 0.2126 red + 0.7152 green + 0.0722 blue, in numbers of sRGB
local formulas = require("media.formulas")
local images = require("media.pixel_buffer")
local memories = require("bind.memory")
local pictures = require("media.images")
local results = require("results")
local values = require("media.animated_values")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: local Image = images.Image
--: local Frame = images.Frame
--: local Picture = pictures.Picture
--: local Mixing = pictures.Mixing
--: NoiseStep = { discriminator = "noise", frame = Frame, seed = Number, mean = Number, standard_deviation = Number }
--: TextStep = { discriminator = "text", frame = Frame, text = results.Content(String), font = pictures.Font, size_px = Number, color = images.Color, left_px = Number, baseline_px = Number }
--: SvgStep = { discriminator = "SVG", frame = Frame, content = results.Content(String) }
--: BlurredStep = { discriminator = "blurred", frame = Frame, image = Image, standard_deviation_px = Number, mixing = Mixing }
--: Smooth = OneOf("lanczos3", "triangle")
--: ResizedStep = { discriminator = "resized", frame = Frame, image = Image, kernel = Smooth, mixing = Mixing }
--: MovedStep = { discriminator = "moved", frame = Frame, image = Image, degrees_clockwise = Number, around_x_px = Number, around_y_px = Number, right_px = Number, down_px = Number, mixing = Mixing }
--: CalculatedStep = { discriminator = "calculated", frame = Frame, images = List(Image), px_per_unit = Number, red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = formulas.Formula, mixing = Mixing }
--: MixedStep = { discriminator = "mixed", frame = Frame, from = Image, to = Image, share = Number, mask = Optional(Image), mixing = Mixing }
--: LaidStep = { discriminator = "laid", frame = Frame, below = Image, above = Image, blend = pictures.Blend, mixing = Mixing }
--: Step = OneOf(NoiseStep, TextStep, SvgStep, BlurredStep, ResizedStep, MovedStep, CalculatedStep, MixedStep, LaidStep)
--: Painter = { name = String, most_off = Number, why_not = Function({ Step }, { Optional(String) }), paint = results.ReadOnly(Function({ Step, results.ResultCallback(Image) }, { results.Operation })) }
--: local Wanted = { picture = Picture, scale = Number, at_seconds = Number, frame = Optional(Frame) }
--: local Options = { tools = results.EventLoop, memory = memories.Memory, painter = Painter }
--: local Cached = { at = Number, scale = Number, frame = Frame, image = Image }
-- what: is called for each step instead of painting it, if somebody only wants to know which there are.
--: local Job = { options = Options, steps = results.OperationSequence, fail = Function({ results.ErrorResult }, {}), painted = Map(Picture, List(Cached)) }

-- As far as a Gaussian is more than 1/255 of anything (5 standard deviations: less than 1e-6).
local FAR = 5
-- Noise is made in squares of so many px, so that a place has the same whatever part is painted.
local SQUARE = 1024
local MOST_PIXELS = 2 ^ 28

local function count_of(frame)
	--: is(frame, Frame)
	--: returns(Number)
	return frame.width_px * frame.height_px
end

local function carry_out(job, step, next_)
	--: is(job, Job)
	--: is(step, Step)
	--: is(next_, Function({ Image }, {}))
	--: returns()
	local painter, frame = job.options.painter, step.frame
	local why = painter.why_not(step)
	if why then return job.fail(results.failed(why)) end
	job.steps.set_current_operation(painter.paint(step, function(result)
		if result.discriminator ~= "done" then return job.fail(result) end
		if not images.same_frame(result.value.frame, frame) then return job.fail(results.failed(painter.name .. " painted something of another size")) end
		next_(result.value)
	end))
end

local function placed(image, left, top)
	--: is(image, Image)
	--: is(left, Number); is(top, Number)
	--: returns(Image)
	return { frame = { left_px = left, top_px = top, width_px = image.frame.width_px, height_px = image.frame.height_px }, values = image.values }
end

local function pause(job, next_)
	--: is(job, Job)
	--: is(next_, Function({}, {}))
	--: returns()
	-- Nobody hears of it before paint has returned, and no stack grows with a long list.
	local is_over = false
	local function go()
		if is_over then return end
		is_over = true
		next_()
	end
	job.steps.set_current_operation({ cancel = function()
		if is_over then return end
		is_over = true
		job.options.tools.schedule(function() job.fail({ discriminator = "stopped" }) end, job.options.tools.now_ms())
	end })
	job.options.tools.schedule(go, job.options.tools.now_ms())
end

local paint_picture = nil
--: is(paint_picture, Optional(Function({ Job, Picture, Number, Number, Frame, Function({ Image }, {}) }, {})))
-- The pixels of the picture in `window`, as it is at `at`, `scale` times as large.
local function paint(job, picture, scale, at, window, next_)
	--: is(job, Job)
	--: is(picture, Picture)
	--: is(scale, Number); is(at, Number); is(window, Frame); is(next_, Function({ Image }, {}))
	--: returns()
	local own = paint_picture
	if own then own(job, picture, scale, at, window, next_) end
end

local function paint_all(job, list, scale, at, window, next_)
	--: is(job, Job)
	--: is(list, List(Picture))
	--: is(next_, Function({ List(Image) }, {}))
	--: is(scale, Number); is(at, Number); is(window, Frame)
	--: returns()
	local all = {} --: is(all, List(Image))
	local function go_on()
		--: returns()
		local one = list[#all + 1]
		if not one then return next_(all) end
		paint(job, one, scale, at, window, function(image)
			all[#all + 1] = image
			go_on()
		end)
	end
	go_on()
end

local function noise(job, picture, window, next_)
	--: is(job, Job)
	--: is(picture, pictures.Noise)
	--: is(window, Frame)
	--: is(next_, Function({ Image }, {}))
	--: returns()
	local out, squares = images.new(job.options.memory, window), {}
	--: is(squares, List(Frame))
	for y = floor(window.top_px / SQUARE), ceil((window.top_px + window.height_px) / SQUARE) - 1 do
		for x = floor(window.left_px / SQUARE), ceil((window.left_px + window.width_px) / SQUARE) - 1 do squares[#squares + 1] = { left_px = x * SQUARE, top_px = y * SQUARE, width_px = SQUARE, height_px = SQUARE } end
	end
	local function go_on()
		--: returns()
		local square = table.remove(squares)
		if not square then return next_(out) end
		-- Another seed for each square, below 2^31, as programs want it.
		local seed = (picture.seed * 7919 + square.left_px / SQUARE * 104729 + square.top_px / SQUARE * 1299709) % 2147483629
		carry_out(job, { discriminator = "noise", frame = square, seed = seed, mean = picture.mean, standard_deviation = picture.standard_deviation }, function(image)
			local both = images.intersection(square, window)
			for y = both.top_px, both.top_px + both.height_px - 1 do
				out.values:copy(((y - window.top_px) * window.width_px + both.left_px - window.left_px) * 4, image.values, ((y - square.top_px) * SQUARE + both.left_px - square.left_px) * 4, both.width_px * 4)
			end
			go_on()
		end)
	end
	go_on()
end

local function turned(job, picture, scale, at, window, next_)
	--: is(job, Job)
	--: is(picture, pictures.Turned)
	--: is(scale, Number)
	--: is(at, Number)
	--: is(window, Frame)
	--: is(next_, Function({ Image }, {}))
	--: returns()
	local memory, degrees, inner = job.options.memory, values.evaluate_at(picture.degrees_clockwise, at) % 360, pictures.frame_at(picture.picture, at)
	if not inner then return job.fail(results.failed("what goes on for ever has no middle to be turned around: frame it first")) end
	local own = images.round_scaled_frame(inner, scale)
	local all = images.round_scaled_frame(pictures.turned_frame(own, degrees), 1)
	paint(job, picture.picture, scale, at, own, function(image)
		if degrees % 90 == 0 then
			local w, h = own.width_px - 1, own.height_px - 1
			local from = degrees == 0 and function(x, y) return x, y end or degrees == 90 and function(x, y) return y, h - x end or degrees == 180 and function(x, y) return w - x, h - y end or function(x, y) return w - y, x end
			--: is(from, Function({ Number, Number }, { Number, Number }))
			return next_(images.crop_image(memory, images.remap_image(memory, image, all, from), window))
		end
		local wanted = images.intersection(all, window)
		carry_out(job, { discriminator = "moved", frame = wanted, image = image, degrees_clockwise = degrees, around_x_px = own.left_px + own.width_px / 2, around_y_px = own.top_px + own.height_px / 2, right_px = 0, down_px = 0, mixing = picture.mixing or "light" },
			function(done) next_(images.crop_image(memory, done, window)) end)
	end)
end

local function painted(job, picture, scale, at, window, next_)
	--: is(job, Job)
	--: is(picture, Picture)
	--: is(scale, Number)
	--: is(at, Number)
	--: is(window, Frame)
	--: is(next_, Function({ Image }, {}))
	--: returns()
	local memory = job.options.memory
	local own = pictures.frame_at(picture, at)
	-- Its edges, and what of them is wanted.
	local whole = own and images.round_scaled_frame(own, scale) or window
	local wanted = images.intersection(whole, window)
	if own and (own.width_px <= 0 or own.height_px <= 0) or count_of(wanted) <= 0 then return next_(images.new(memory, window)) end
	local function cut(image)
		--: is(image, Image)
		--: returns()
		next_(images.crop_image(memory, image, window))
	end
	if picture.discriminator == "given" then
		local source = picture.source
		return job.steps.set_current_operation(source.read(at, function(result)
			if result.discriminator ~= "done" then return job.fail(result) end
			local image = result.value
			if image.frame.width_px ~= source.width_px or image.frame.height_px ~= source.height_px then return job.fail(results.failed("a picture that was given has another size than it says")) end
			if scale == 1 then return cut(placed(image, 0, 0)) end
			carry_out(job, { discriminator = "resized", frame = whole, image = image, kernel = "lanczos3", mixing = "light" }, cut)
		end))
	elseif picture.discriminator == "color" then return next_(images.filled(memory, window, picture.color))
	elseif picture.discriminator == "noise" then return noise(job, picture, window, next_)
	elseif picture.discriminator == "text" then
		return carry_out(job, { discriminator = "text", frame = window, text = picture.text, font = picture.font, size_px = picture.size_px * scale, color = picture.color, left_px = picture.left_px * scale, baseline_px = picture.baseline_px * scale }, next_)
	elseif picture.discriminator == "SVG" then return carry_out(job, { discriminator = "SVG", frame = whole, content = picture.content }, cut)
	elseif picture.discriminator == "framed" then return paint(job, picture.picture, scale, at, wanted, cut)
	elseif picture.discriminator == "in time" then return paint(job, picture.picture, scale, picture.from_seconds + at * picture.speed, window, next_)
	elseif picture.discriminator == "turned" then return turned(job, picture, scale, at, window, next_)
	elseif picture.discriminator == "moved" then
		local right, down = values.evaluate_at(picture.right_px, at) * scale, values.evaluate_at(picture.down_px, at) * scale
		local whole_right, whole_down = floor(right + 0.5), floor(down + 0.5)
		-- Less than this is only what adding up numbers is off by.
		if math.abs(right - whole_right) < 1e-6 and math.abs(down - whole_down) < 1e-6 then
			return paint(job, picture.picture, scale, at, { left_px = window.left_px - whole_right, top_px = window.top_px - whole_down, width_px = window.width_px, height_px = window.height_px }, function(image) next_(placed(image, window.left_px, window.top_px)) end)
		end
		local from = images.grown({ left_px = window.left_px - whole_right, top_px = window.top_px - whole_down, width_px = window.width_px, height_px = window.height_px }, 2)
		return paint(job, picture.picture, scale, at, from, function(image)
			carry_out(job, { discriminator = "moved", frame = window, image = image, degrees_clockwise = 0, around_x_px = 0, around_y_px = 0, right_px = right, down_px = down, mixing = picture.mixing or "light" }, next_)
		end)
	elseif picture.discriminator == "flipped" then
		if not own then return job.fail(results.failed("what goes on for ever has no middle to be flipped around: frame it first")) end
		local is_across = picture.exchanged == "left and right"
		local from = { left_px = is_across and 2 * whole.left_px + whole.width_px - wanted.left_px - wanted.width_px or wanted.left_px, top_px = is_across and wanted.top_px or 2 * whole.top_px + whole.height_px - wanted.top_px - wanted.height_px, width_px = wanted.width_px, height_px = wanted.height_px } --: is(from, Frame)
		return paint(job, picture.picture, scale, at, from, function(image)
			cut(images.remap_image(memory, image, wanted, function(x, y)
				if is_across then return wanted.width_px - 1 - x, y end
				return x, wanted.height_px - 1 - y
			end))
		end)
	elseif picture.discriminator == "resized" then
		local inner = pictures.frame_at(picture.picture, at)
		if not inner then return job.fail(results.failed("what goes on for ever has no size that could be another: frame it first")) end
		return paint(job, picture.picture, 1, at, images.round_scaled_frame(inner, 1), function(image)
			local width, height, kernel = image.frame.width_px, image.frame.height_px, picture.kernel
			if width == whole.width_px and height == whole.height_px then return cut(placed(image, whole.left_px, whole.top_px)) end
			if kernel == "nearest" then
				return cut(images.remap_image(memory, image, whole, function(x, y) return floor((x + 0.5) * width / whole.width_px), floor((y + 0.5) * height / whole.height_px) end))
			end
			carry_out(job, { discriminator = "resized", frame = whole, image = image, kernel = kernel == "triangle" and "triangle" or "lanczos3", mixing = picture.mixing or "light" }, cut)
		end)
	elseif picture.discriminator == "blurred" then
		local deviation = values.evaluate_at(picture.standard_deviation_px, at) * scale
		if deviation <= 0 then return paint(job, picture.picture, scale, at, window, next_) end
		local from = images.grown(wanted, ceil(FAR * deviation) + 1)
		if picture.edges ~= "transparent" and own then from = images.intersection(from, whole) end
		return paint(job, picture.picture, scale, at, from, function(image)
			carry_out(job, { discriminator = "blurred", frame = from, image = image, standard_deviation_px = deviation, mixing = picture.mixing or "light" }, function(done) cut(images.crop_image(memory, done, wanted)) end)
		end)
	elseif picture.discriminator == "laid" then
		return paint_all(job, { picture.below, picture.above }, scale, at, wanted, function(both)
			local below, above = both[1], both[2]
			if below and above then carry_out(job, { discriminator = "laid", frame = wanted, below = below, above = above, blend = picture.blend or "normal", mixing = picture.mixing or "light" }, cut) end
		end)
	elseif picture.discriminator == "mixed" then
		local share, list, mask = max(0, min(1, values.evaluate_at(picture.share, at))), { picture.from, picture.to }, picture.mask
		--: is(list, List(Picture))
		if share == 0 then return paint(job, picture.from, scale, at, wanted, cut) end
		if share == 1 and not mask then return paint(job, picture.to, scale, at, wanted, cut) end
		if mask then list[3] = mask end
		return paint_all(job, list, scale, at, wanted, function(all)
			local from, to = all[1], all[2]
			if from and to then carry_out(job, { discriminator = "mixed", frame = wanted, from = from, to = to, share = share, mask = all[3], mixing = picture.mixing or "light" }, cut) end
		end)
	elseif picture.discriminator == "sequence" then
		local begin = 0
		for _, part in ipairs(picture.parts) do
			local seconds = part.seconds
			if at < begin then break end
			if not seconds or at < begin + seconds then return paint(job, part.picture, scale, at - begin, wanted, cut) end
			begin = begin + seconds
		end
		return next_(images.new(memory, window))
	elseif picture.discriminator == "calculated" then
		return paint_all(job, picture.pictures, scale, at, wanted, function(all)
			local opacity = 1 --: is(opacity, formulas.Formula)
			if #all > 0 then opacity = { discriminator = "color of", picture = 1, channel = "opacity" } end
			opacity = picture.opacity or opacity
			carry_out(job, { discriminator = "calculated", frame = wanted, images = all, px_per_unit = scale, red = formulas.substitute_time(picture.red, at), green = formulas.substitute_time(picture.green, at), blue = formulas.substitute_time(picture.blue, at), opacity = formulas.substitute_time(opacity, at), mixing = picture.mixing or "light" }, cut)
		end)
	else return paint(job, pictures.simplified(picture), scale, at, window, next_) end
end

paint_picture = function(job, picture, scale, at, window, next_)
	--: is(picture, Picture)
	--: is(window, Frame)
	if count_of(window) > MOST_PIXELS then return job.fail(results.failed("that would be more pixels than can be painted at once")) end
	-- The same picture is often there twice, such as the changed one and the original.
	local known = job.painted[picture] or {} --: is(known, List(Cached))
	job.painted[picture] = known
	for _, one in ipairs(known) do
		if one.at == at and one.scale == scale and images.same_frame(images.intersection(one.frame, window), window) then return next_(images.crop_image(job.options.memory, one.image, window)) end
	end
	pause(job, function()
		painted(job, picture, scale, at, window, function(image)
			known[#known + 1] = { at = at, scale = scale, frame = window, image = image }
			next_(image)
		end)
	end)
end

function M.paint(options, wanted, told)
	--: is(options, Options)
	--: is(wanted, Wanted)
	--: is(told, results.ResultCallback(Image))
	--: returns(results.Operation)
	local picture = wanted.picture
	local steps, problem, frame = results.create_operation_sequence(), pictures.problem_of(picture), wanted.frame
	local own = not problem and pictures.frame_at(picture, wanted.at_seconds) or nil
	if not problem and not frame then
		if own then frame = images.round_scaled_frame(own, wanted.scale) else problem = "this picture goes on for ever: frame it first" end
	end
	if not (wanted.scale > 0) then problem = "it can only be painted larger than nothing" end
	if problem or not frame then return results.deliver_later(options.tools, told, results.failed(problem or "it has no frame")) end
	local painted_before = {} --: is(painted_before, Map(Picture, List(Cached)))
	local is_over = false
	local function tell(result)
		--: is(result, results.Result(Image))
		--: returns()
		if is_over then return end
		is_over = true
		told(result)
	end
	paint({ options = options, steps = steps, fail = tell, painted = painted_before }, picture, wanted.scale, wanted.at_seconds, frame, function(image) tell(results.success(image)) end)
	return steps.operation
end

-- For programs that put letters on whole px: how many times as large they should draw them, to be averaged then. Few enough for 400 MB.
function M.larger(frame)
	--: is(frame, Frame)
	--: returns(Number)
	return max(1, min(16, floor(math.sqrt(5e7 / max(1, frame.width_px * frame.height_px)))))
end

-- Any Picture as something that has pixels, for what doesn't want to know how it's made.
function M.source(options, picture, scale, seconds)
	--: is(options, Options)
	--: is(picture, Picture)
	--: is(scale, Number)
	--: is(seconds, Optional(Number))
	--: returns(Optional(pictures.PictureSource))
	local own = pictures.frame_of(picture)
	if not own then return nil end
	local frame = images.round_scaled_frame(own, scale)
	return { width_px = frame.width_px, height_px = frame.height_px, seconds = seconds, read = function(at, told)
		return M.paint(options, { picture = picture, scale = scale, at_seconds = at, frame = frame }, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local image = { frame = { left_px = 0, top_px = 0, width_px = frame.width_px, height_px = frame.height_px }, values = result.value.values } --: is(image, Image)
			told(results.success(image))
		end)
	end }
end

function M.first_of(tools, painters)
	--: is(tools, results.EventLoop)
	--: is(painters, List(Painter))
	--: returns(Painter)
	local names, most_off = {}, 0
	--: is(names, List(String))
	for i, one in ipairs(painters) do
		names[i] = one.name
		most_off = max(most_off, one.most_off)
	end
	local function why_not(step)
		--: is(step, Step)
		--: returns(Optional(String))
		local reasons = {} --: is(reasons, List(String))
		for i, one in ipairs(painters) do
			local why = one.why_not(step)
			if not why then return nil end
			reasons[i] = one.name .. ": " .. why
		end
		return #reasons > 0 and table.concat(reasons, "; ") or "there is no painter"
	end
	return { name = table.concat(names, " or "), most_off = most_off, why_not = why_not, paint = function(step, told)
		for _, one in ipairs(painters) do if not one.why_not(step) then return one.paint(step, told) end end
		return results.deliver_later(tools, told, results.failed(why_not(step) or "nobody can do it"))
	end }
end

return M
