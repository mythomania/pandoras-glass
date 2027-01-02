-- Renders an image composition (media.images) to pixels, one step after the other. docs/making.md defines what each operation means.
--
-- A StepRenderer carries out single steps. In a step, input images are already rendered, everything optional is filled in, and lengths are
-- in rendered pixels. All images of a step have its bounds, except in ResizeStep and TransformStep.
local formulas = require("media.formulas")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local images = require("media.images")
local results = require("results")
local animated_values = require("media.animated_values")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: local RgbaImage = pixel_buffer.RgbaImage
--: local ImageBounds = pixel_buffer.ImageBounds
--: local ImageComposition = images.ImageComposition
--: local MixingSpace = images.MixingSpace
-- The pixels of one seed can differ if the bounds do.
--: NoiseStep = { discriminator = "noise", bounds = ImageBounds, seed = Number, mean = Number, standard_deviation = Number }
-- left_px, baseline_px: on the plane that the bounds are part of.
--: TextStep = { discriminator = "text", bounds = ImageBounds, text = results.Content(String), font = images.FontContent, size_px = Number, color = pixel_buffer.RgbaColor, left_px = Number, baseline_px = Number }
-- Stretches the whole file to the bounds.
--: SvgStep = { discriminator = "SVG", bounds = ImageBounds, content = results.Content(String) }
-- Beyond the image, the color at its edge continues.
--: BlurStep = { discriminator = "blurred", bounds = ImageBounds, image = RgbaImage, standard_deviation_px = Number, mixing_space = MixingSpace }
--: SmoothResizingKernel = OneOf("lanczos3", "triangle")
-- Resizes the whole image to the bounds.
--: ResizeStep = { discriminator = "resized", bounds = ImageBounds, image = RgbaImage, kernel = SmoothResizingKernel, mixing_space = MixingSpace }
-- Rotates the image around the center, then translates it. It is transparent beyond its edges. Each new pixel is interpolated bilinearly at
-- its center between the centers of the four closest pixels.
--: TransformStep = { discriminator = "transformed", bounds = ImageBounds, image = RgbaImage, degrees_clockwise = Number, center_x_px = Number, center_y_px = Number, x_offset_px = Number, y_offset_px = Number, mixing_space = MixingSpace }
-- x_px and y_px in the formulas are the center of the pixel, divided by the scale.
--: CalculationStep = { discriminator = "calculated", bounds = ImageBounds, images = List(RgbaImage), scale = Number, red = formulas.Formula, green = formulas.Formula, blue = formulas.Formula, opacity = formulas.Formula, mixing_space = MixingSpace }
-- share: from 0 to 1. mask: multiplies the share by its opacity and its luma (0.2126 red + 0.7152 green + 0.0722 blue, sRGB encoded).
--: ImageMixStep = { discriminator = "mixed", bounds = ImageBounds, from = RgbaImage, to = RgbaImage, share = Number, mask = Optional(RgbaImage), mixing_space = MixingSpace }
--: OverlayStep = { discriminator = "overlaid", bounds = ImageBounds, below = RgbaImage, above = RgbaImage, blend_mode = images.ImageBlendMode, mixing_space = MixingSpace }
--: RenderingStep = OneOf(NoiseStep, TextStep, SvgStep, BlurStep, ResizeStep, TransformStep, CalculationStep, ImageMixStep, OverlayStep)
-- name: for display.
-- max_error: the largest deviation from the definition, from 0 to 1, as images' measure_difference() returns it. Doesn't apply to noise and
-- to the edges of glyphs.
-- find_unsupported_reason(step): returns why the renderer can't carry out the step, or nil if it can.
local StepRenderer = {} --: is_interface(StepRenderer)
StepRenderer.name = {} --: is_interface_field(StepRenderer.name, String)
StepRenderer.max_error = {} --: is_interface_field(StepRenderer.max_error, Number)
function StepRenderer.find_unsupported_reason(image_rendering_step)
	--: is(image_rendering_step, RenderingStep)
	--: returns(Optional(String))
end
function StepRenderer.render_step(image_rendering_step, on_step_renderer_render_step_result)
	--: is(image_rendering_step, RenderingStep)
	--: is(on_step_renderer_render_step_result, results.ResultCallback(RgbaImage))
	--: returns(results.Operation)
end
-- scale: rendered pixels per pixel of the composition.
-- bounds: the part to render, in rendered pixels. nil: everything, which fails if the image is unbounded.
--: local RenderingRequest = { image = ImageComposition, scale = Number, position_seconds = Number, bounds = Optional(ImageBounds) }
--: local RenderingOptions = { event_loop = results.EventLoop, memory = memories.Memory, renderer = StepRenderer }
--: local RenderedImage = { position_seconds = Number, scale = Number, bounds = ImageBounds, image = RgbaImage }
--: local RenderingJob = { options = RenderingOptions, operation_sequence = results.OperationSequence, on_error = Function({ results.ErrorResult }, {}), rendered_images = Map(ImageComposition, List(RenderedImage)) }

-- Beyond 5 standard deviations, a Gaussian contributes less than 1e-6 in total.
local BLUR_RADIUS_DEVIATIONS = 5
-- Noise is generated in tiles of this size, so that it doesn't depend on the part that is rendered.
local NOISE_TILE_PX = 1024
local MAX_PIXELS = 2 ^ 28

local function count_pixels(bounds)
	--: is(bounds, ImageBounds)
	--: returns(Number)
	return bounds.width_px * bounds.height_px
end

local function carry_out_step(job, step, on_success)
	--: is(job, RenderingJob)
	--: is(step, RenderingStep)
	--: is(on_success, Function({ RgbaImage }, {}))
	--: returns()
	local renderer, bounds = job.options.renderer, step.bounds
	local unsupported_reason = renderer.find_unsupported_reason(step)
	if unsupported_reason then return job.on_error(results.failed(unsupported_reason)) end
	job.operation_sequence.set_current_operation(renderer.render_step(step, function(result)
		if result.discriminator ~= "done" then return job.on_error(result) end
		if not pixel_buffer.has_same_bounds(result.value.bounds, bounds) then return job.on_error(results.failed(renderer.name .. " painted something of another size")) end
		on_success(result.value)
	end))
end

local function move_image(image, left_px, top_px)
	--: is(image, RgbaImage)
	--: is(left_px, Number); is(top_px, Number)
	--: returns(RgbaImage)
	return { bounds = { left_px = left_px, top_px = top_px, width_px = image.bounds.width_px, height_px = image.bounds.height_px }, rgba_values = image.rgba_values }
end

local function continue_later(job, on_success)
	--: is(job, RenderingJob)
	--: is(on_success, Function({}, {}))
	--: returns()
	-- Calls back only after the function has returned, and without a growing call stack for long lists.
	local is_finished = false
	local function run()
		if is_finished then return end
		is_finished = true
		on_success()
	end
	job.operation_sequence.set_current_operation({ cancel = function()
		if is_finished then return end
		is_finished = true
		job.options.event_loop.schedule(function() job.on_error({ discriminator = "stopped" }) end, job.options.event_loop.now_ms())
	end })
	job.options.event_loop.schedule(run, job.options.event_loop.now_ms())
end

local render_composition = nil
--: is(render_composition, Optional(Function({ RenderingJob, ImageComposition, Number, Number, ImageBounds, Function({ RgbaImage }, {}) }, {})))
-- Renders the part of the composition in requested_bounds at this position and scale.
local function render(job, composition, scale, position_seconds, requested_bounds, on_success)
	--: is(job, RenderingJob)
	--: is(composition, ImageComposition)
	--: is(scale, Number); is(position_seconds, Number); is(requested_bounds, ImageBounds); is(on_success, Function({ RgbaImage }, {}))
	--: returns()
	local render_now = render_composition
	if render_now then render_now(job, composition, scale, position_seconds, requested_bounds, on_success) end
end

local function render_all(job, compositions, scale, position_seconds, requested_bounds, on_success)
	--: is(job, RenderingJob)
	--: is(compositions, List(ImageComposition))
	--: is(on_success, Function({ List(RgbaImage) }, {}))
	--: is(scale, Number); is(position_seconds, Number); is(requested_bounds, ImageBounds)
	--: returns()
	local rendered = {} --: is(rendered, List(RgbaImage))
	local function render_next()
		--: returns()
		local composition = compositions[#rendered + 1]
		if not composition then return on_success(rendered) end
		render(job, composition, scale, position_seconds, requested_bounds, function(image)
			rendered[#rendered + 1] = image
			render_next()
		end)
	end
	render_next()
end

local function render_noise(job, composition, requested_bounds, on_success)
	--: is(job, RenderingJob)
	--: is(composition, images.NoiseImage)
	--: is(requested_bounds, ImageBounds)
	--: is(on_success, Function({ RgbaImage }, {}))
	--: returns()
	local rgba_image, tiles = pixel_buffer.create_image(job.options.memory, requested_bounds), {}
	--: is(tiles, List(ImageBounds))
	for y = floor(requested_bounds.top_px / NOISE_TILE_PX), ceil((requested_bounds.top_px + requested_bounds.height_px) / NOISE_TILE_PX) - 1 do
		for x = floor(requested_bounds.left_px / NOISE_TILE_PX), ceil((requested_bounds.left_px + requested_bounds.width_px) / NOISE_TILE_PX) - 1 do tiles[#tiles + 1] = { left_px = x * NOISE_TILE_PX, top_px = y * NOISE_TILE_PX, width_px = NOISE_TILE_PX, height_px = NOISE_TILE_PX } end
	end
	local function render_next_tile()
		--: returns()
		local tile_bounds = table.remove(tiles)
		if not tile_bounds then return on_success(rgba_image) end
		-- Another seed for each tile, below 2^31, because external programs need that.
		local seed = (composition.seed * 7919 + tile_bounds.left_px / NOISE_TILE_PX * 104729 + tile_bounds.top_px / NOISE_TILE_PX * 1299709) % 2147483629
		carry_out_step(job, { discriminator = "noise", bounds = tile_bounds, seed = seed, mean = composition.mean, standard_deviation = composition.standard_deviation }, function(image)
			local common_bounds = pixel_buffer.intersect_bounds(tile_bounds, requested_bounds)
			for y = common_bounds.top_px, common_bounds.top_px + common_bounds.height_px - 1 do
				rgba_image.rgba_values:copy(((y - requested_bounds.top_px) * requested_bounds.width_px + common_bounds.left_px - requested_bounds.left_px) * 4, image.rgba_values, ((y - tile_bounds.top_px) * NOISE_TILE_PX + common_bounds.left_px - tile_bounds.left_px) * 4, common_bounds.width_px * 4)
			end
			render_next_tile()
		end)
	end
	render_next_tile()
end

local function render_rotated(job, composition, scale, position_seconds, requested_bounds, on_success)
	--: is(job, RenderingJob)
	--: is(composition, images.RotatedImage)
	--: is(scale, Number)
	--: is(position_seconds, Number)
	--: is(requested_bounds, ImageBounds)
	--: is(on_success, Function({ RgbaImage }, {}))
	--: returns()
	local memory, degrees, input_bounds = job.options.memory, animated_values.evaluate_at(composition.degrees_clockwise, position_seconds) % 360, images.get_bounds_at(composition.input, position_seconds)
	if not input_bounds then return job.on_error(results.failed("what goes on for ever has no middle to be turned around: frame it first")) end
	local rotation_bounds = pixel_buffer.scale_bounds(input_bounds, scale)
	local result_bounds = pixel_buffer.scale_bounds(images.rotate_bounds(rotation_bounds, degrees), 1)
	render(job, composition.input, scale, position_seconds, rotation_bounds, function(image)
		if degrees % 90 == 0 then
			local last_x, last_y = rotation_bounds.width_px - 1, rotation_bounds.height_px - 1
			local get_source_position = degrees == 0 and function(x, y) return x, y end or degrees == 90 and function(x, y) return y, last_y - x end or degrees == 180 and function(x, y) return last_x - x, last_y - y end or function(x, y) return last_x - y, x end
			--: is(get_source_position, Function({ Number, Number }, { Number, Number }))
			return on_success(pixel_buffer.crop_image(memory, pixel_buffer.remap_image(memory, image, result_bounds, get_source_position), requested_bounds))
		end
		local needed_bounds = pixel_buffer.intersect_bounds(result_bounds, requested_bounds)
		carry_out_step(job, { discriminator = "transformed", bounds = needed_bounds, image = image, degrees_clockwise = degrees, center_x_px = rotation_bounds.left_px + rotation_bounds.width_px / 2, center_y_px = rotation_bounds.top_px + rotation_bounds.height_px / 2, x_offset_px = 0, y_offset_px = 0, mixing_space = composition.mixing_space or "linear" },
			function(transformed) on_success(pixel_buffer.crop_image(memory, transformed, requested_bounds)) end)
	end)
end

local function render_operation(job, composition, scale, position_seconds, requested_bounds, on_success)
	--: is(job, RenderingJob)
	--: is(composition, ImageComposition)
	--: is(scale, Number)
	--: is(position_seconds, Number)
	--: is(requested_bounds, ImageBounds)
	--: is(on_success, Function({ RgbaImage }, {}))
	--: returns()
	local memory = job.options.memory
	local composition_bounds = images.get_bounds_at(composition, position_seconds)
	-- The bounds of the composition, and the requested part of them.
	local full_bounds = composition_bounds and pixel_buffer.scale_bounds(composition_bounds, scale) or requested_bounds
	local needed_bounds = pixel_buffer.intersect_bounds(full_bounds, requested_bounds)
	if composition_bounds and (composition_bounds.width_px <= 0 or composition_bounds.height_px <= 0) or count_pixels(needed_bounds) <= 0 then return on_success(pixel_buffer.create_image(memory, requested_bounds)) end
	local function finish(image)
		--: is(image, RgbaImage)
		--: returns()
		on_success(pixel_buffer.crop_image(memory, image, requested_bounds))
	end
	if composition.discriminator == "source" then
		local source = composition.source
		return job.operation_sequence.set_current_operation(source.read_image(position_seconds, function(result)
			if result.discriminator ~= "done" then return job.on_error(result) end
			local image = result.value
			if image.bounds.width_px ~= source.width_px or image.bounds.height_px ~= source.height_px then return job.on_error(results.failed("a picture that was given has another size than it says")) end
			if scale == 1 then return finish(move_image(image, 0, 0)) end
			carry_out_step(job, { discriminator = "resized", bounds = full_bounds, image = image, kernel = "lanczos3", mixing_space = "linear" }, finish)
		end))
	elseif composition.discriminator == "color" then return on_success(pixel_buffer.create_filled_image(memory, requested_bounds, composition.color))
	elseif composition.discriminator == "noise" then return render_noise(job, composition, requested_bounds, on_success)
	elseif composition.discriminator == "text" then
		return carry_out_step(job, { discriminator = "text", bounds = requested_bounds, text = composition.text, font = composition.font, size_px = composition.size_px * scale, color = composition.color, left_px = composition.left_px * scale, baseline_px = composition.baseline_px * scale }, on_success)
	elseif composition.discriminator == "SVG" then return carry_out_step(job, { discriminator = "SVG", bounds = full_bounds, content = composition.content }, finish)
	elseif composition.discriminator == "cropped" then return render(job, composition.input, scale, position_seconds, needed_bounds, finish)
	elseif composition.discriminator == "retimed" then return render(job, composition.input, scale, composition.start_seconds + position_seconds * composition.speed, requested_bounds, on_success)
	elseif composition.discriminator == "rotated" then return render_rotated(job, composition, scale, position_seconds, requested_bounds, on_success)
	elseif composition.discriminator == "translated" then
		local x_offset_px, y_offset_px = animated_values.evaluate_at(composition.x_offset_px, position_seconds) * scale, animated_values.evaluate_at(composition.y_offset_px, position_seconds) * scale
		local whole_x_offset_px, whole_y_offset_px = floor(x_offset_px + 0.5), floor(y_offset_px + 0.5)
		-- A smaller difference is only the rounding error of a sum.
		if math.abs(x_offset_px - whole_x_offset_px) < 1e-6 and math.abs(y_offset_px - whole_y_offset_px) < 1e-6 then
			return render(job, composition.input, scale, position_seconds, { left_px = requested_bounds.left_px - whole_x_offset_px, top_px = requested_bounds.top_px - whole_y_offset_px, width_px = requested_bounds.width_px, height_px = requested_bounds.height_px }, function(image) on_success(move_image(image, requested_bounds.left_px, requested_bounds.top_px)) end)
		end
		local input_bounds = pixel_buffer.expand_bounds({ left_px = requested_bounds.left_px - whole_x_offset_px, top_px = requested_bounds.top_px - whole_y_offset_px, width_px = requested_bounds.width_px, height_px = requested_bounds.height_px }, 2)
		return render(job, composition.input, scale, position_seconds, input_bounds, function(image)
			carry_out_step(job, { discriminator = "transformed", bounds = requested_bounds, image = image, degrees_clockwise = 0, center_x_px = 0, center_y_px = 0, x_offset_px = x_offset_px, y_offset_px = y_offset_px, mixing_space = composition.mixing_space or "linear" }, on_success)
		end)
	elseif composition.discriminator == "flipped" then
		if not composition_bounds then return job.on_error(results.failed("what goes on for ever has no middle to be flipped around: frame it first")) end
		local is_horizontal = composition.direction == "horizontal"
		local input_bounds = { left_px = is_horizontal and 2 * full_bounds.left_px + full_bounds.width_px - needed_bounds.left_px - needed_bounds.width_px or needed_bounds.left_px, top_px = is_horizontal and needed_bounds.top_px or 2 * full_bounds.top_px + full_bounds.height_px - needed_bounds.top_px - needed_bounds.height_px, width_px = needed_bounds.width_px, height_px = needed_bounds.height_px } --: is(input_bounds, ImageBounds)
		return render(job, composition.input, scale, position_seconds, input_bounds, function(image)
			finish(pixel_buffer.remap_image(memory, image, needed_bounds, function(x, y)
				if is_horizontal then return needed_bounds.width_px - 1 - x, y end
				return x, needed_bounds.height_px - 1 - y
			end))
		end)
	elseif composition.discriminator == "resized" then
		local input_bounds = images.get_bounds_at(composition.input, position_seconds)
		if not input_bounds then return job.on_error(results.failed("what goes on for ever has no size that could be another: frame it first")) end
		return render(job, composition.input, 1, position_seconds, pixel_buffer.scale_bounds(input_bounds, 1), function(image)
			local width, height, kernel = image.bounds.width_px, image.bounds.height_px, composition.kernel
			if width == full_bounds.width_px and height == full_bounds.height_px then return finish(move_image(image, full_bounds.left_px, full_bounds.top_px)) end
			if kernel == "nearest" then
				return finish(pixel_buffer.remap_image(memory, image, full_bounds, function(x, y) return floor((x + 0.5) * width / full_bounds.width_px), floor((y + 0.5) * height / full_bounds.height_px) end))
			end
			carry_out_step(job, { discriminator = "resized", bounds = full_bounds, image = image, kernel = kernel == "triangle" and "triangle" or "lanczos3", mixing_space = composition.mixing_space or "linear" }, finish)
		end)
	elseif composition.discriminator == "blurred" then
		local deviation = animated_values.evaluate_at(composition.standard_deviation_px, position_seconds) * scale
		if deviation <= 0 then return render(job, composition.input, scale, position_seconds, requested_bounds, on_success) end
		local input_bounds = pixel_buffer.expand_bounds(needed_bounds, ceil(BLUR_RADIUS_DEVIATIONS * deviation) + 1)
		if composition.edge_mode ~= "transparent" and composition_bounds then input_bounds = pixel_buffer.intersect_bounds(input_bounds, full_bounds) end
		return render(job, composition.input, scale, position_seconds, input_bounds, function(image)
			carry_out_step(job, { discriminator = "blurred", bounds = input_bounds, image = image, standard_deviation_px = deviation, mixing_space = composition.mixing_space or "linear" }, function(transformed) finish(pixel_buffer.crop_image(memory, transformed, needed_bounds)) end)
		end)
	elseif composition.discriminator == "overlaid" then
		return render_all(job, { composition.below, composition.above }, scale, position_seconds, needed_bounds, function(rendered)
			local below, above = rendered[1], rendered[2]
			if below and above then carry_out_step(job, { discriminator = "overlaid", bounds = needed_bounds, below = below, above = above, blend_mode = composition.blend_mode or "normal", mixing_space = composition.mixing_space or "linear" }, finish) end
		end)
	elseif composition.discriminator == "mixed" then
		local share, list, mask = max(0, min(1, animated_values.evaluate_at(composition.share, position_seconds))), { composition.from, composition.to }, composition.mask
		--: is(list, List(ImageComposition))
		if share == 0 then return render(job, composition.from, scale, position_seconds, needed_bounds, finish) end
		if share == 1 and not mask then return render(job, composition.to, scale, position_seconds, needed_bounds, finish) end
		if mask then list[3] = mask end
		return render_all(job, list, scale, position_seconds, needed_bounds, function(all)
			local input_bounds, to = all[1], all[2]
			if input_bounds and to then carry_out_step(job, { discriminator = "mixed", bounds = needed_bounds, from = input_bounds, to = to, share = share, mask = all[3], mixing_space = composition.mixing_space or "linear" }, finish) end
		end)
	elseif composition.discriminator == "sequence" then
		local start_seconds = 0
		for _, part in ipairs(composition.parts) do
			local seconds = part.duration_seconds
			if position_seconds < start_seconds then break end
			if not seconds or position_seconds < start_seconds + seconds then return render(job, part.input, scale, position_seconds - start_seconds, needed_bounds, finish) end
			start_seconds = start_seconds + seconds
		end
		return on_success(pixel_buffer.create_image(memory, requested_bounds))
	elseif composition.discriminator == "calculated" then
		return render_all(job, composition.inputs, scale, position_seconds, needed_bounds, function(all)
			local opacity = 1 --: is(opacity, formulas.Formula)
			if #all > 0 then opacity = { discriminator = "channel", input_number = 1, channel = "opacity" } end
			opacity = composition.opacity or opacity
			carry_out_step(job, { discriminator = "calculated", bounds = needed_bounds, images = all, scale = scale, red = formulas.substitute_time(composition.red, position_seconds), green = formulas.substitute_time(composition.green, position_seconds), blue = formulas.substitute_time(composition.blue, position_seconds), opacity = formulas.substitute_time(opacity, position_seconds), mixing_space = composition.mixing_space or "linear" }, finish)
		end)
	else return render(job, images.expand_operation(composition), scale, position_seconds, requested_bounds, on_success) end
end

render_composition = function(job, composition, scale, position_seconds, requested_bounds, on_success)
	--: is(composition, ImageComposition)
	--: is(requested_bounds, ImageBounds)
	if count_pixels(requested_bounds) > MAX_PIXELS then return job.on_error(results.failed("that would be more pixels than can be painted at once")) end
	-- The same composition often occurs twice, such as the original below a changed copy.
	local rendered_before = job.rendered_images[composition] or {} --: is(rendered_before, List(RenderedImage))
	job.rendered_images[composition] = rendered_before
	for _, rendered in ipairs(rendered_before) do
		if rendered.position_seconds == position_seconds and rendered.scale == scale and pixel_buffer.has_same_bounds(pixel_buffer.intersect_bounds(rendered.bounds, requested_bounds), requested_bounds) then return on_success(pixel_buffer.crop_image(job.options.memory, rendered.image, requested_bounds)) end
	end
	continue_later(job, function()
		render_operation(job, composition, scale, position_seconds, requested_bounds, function(image)
			rendered_before[#rendered_before + 1] = { position_seconds = position_seconds, scale = scale, bounds = requested_bounds, image = image }
			on_success(image)
		end)
	end)
end

-- Never calls back before it has returned.
function M.render_image(options, request, callback)
	--: is(options, RenderingOptions)
	--: is(request, RenderingRequest)
	--: is(callback, results.ResultCallback(RgbaImage))
	--: returns(results.Operation)
	local composition = request.image
	local operation_sequence, error_message, bounds = results.create_operation_sequence(), images.find_image_error(composition), request.bounds
	local composition_bounds = not error_message and images.get_bounds_at(composition, request.position_seconds) or nil
	if not error_message and not bounds then
		if composition_bounds then bounds = pixel_buffer.scale_bounds(composition_bounds, request.scale) else error_message = "this picture goes on for ever: frame it first" end
	end
	if not (request.scale > 0) then error_message = "it can only be painted larger than nothing" end
	if error_message or not bounds then return results.deliver_later(options.event_loop, callback, results.failed(error_message or "it has no frame")) end
	local rendered_images = {} --: is(rendered_images, Map(ImageComposition, List(RenderedImage)))
	local is_finished = false
	local function finish(result)
		--: is(result, results.Result(RgbaImage))
		--: returns()
		if is_finished then return end
		is_finished = true
		callback(result)
	end
	render({ options = options, operation_sequence = operation_sequence, on_error = finish, rendered_images = rendered_images }, composition, request.scale, request.position_seconds, bounds, function(image) finish(results.success(image)) end)
	return operation_sequence.operation
end

-- Returns how many times larger to draw glyphs and SVG before averaging, for programs that place glyphs on whole pixels. The larger image
-- needs at most 400 MB.
function M.get_supersampling_factor(bounds)
	--: is(bounds, ImageBounds)
	--: returns(Number)
	return max(1, min(16, floor(math.sqrt(5e7 / max(1, bounds.width_px * bounds.height_px)))))
end

-- Returns a source that renders the image when it is read, or nil if the image is unbounded. Its size is that of the bounds at 0 seconds.
function M.create_image_source(options, composition, scale, duration_seconds)
	--: is(options, RenderingOptions)
	--: is(composition, ImageComposition)
	--: is(scale, Number)
	--: is(duration_seconds, Optional(Number))
	--: returns(Optional(images.MediaImageSource))
	local composition_bounds = images.get_initial_bounds(composition)
	if not composition_bounds then return nil end
	local bounds = pixel_buffer.scale_bounds(composition_bounds, scale)
	return { width_px = bounds.width_px, height_px = bounds.height_px, duration_seconds = duration_seconds, read_image = function(position_seconds, callback)
		return M.render_image(options, { image = composition, scale = scale, position_seconds = position_seconds, bounds = bounds }, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local image = { bounds = { left_px = 0, top_px = 0, width_px = bounds.width_px, height_px = bounds.height_px }, rgba_values = result.value.rgba_values } --: is(image, RgbaImage)
			callback(results.success(image))
		end)
	end }
end

-- Returns a renderer that uses the first one that supports a step.
function M.create_combined_renderer(event_loop, renderers)
	--: is(event_loop, results.EventLoop)
	--: is(renderers, List(StepRenderer))
	--: returns(StepRenderer)
	local names, max_error = {}, 0
	--: is(names, List(String))
	for i, renderer in ipairs(renderers) do
		names[i] = renderer.name
		max_error = max(max_error, renderer.max_error)
	end
	local function find_unsupported_reason(step)
		--: is(step, RenderingStep)
		--: returns(Optional(String))
		local reasons = {} --: is(reasons, List(String))
		for i, renderer in ipairs(renderers) do
			local reason = renderer.find_unsupported_reason(step)
			if not reason then return nil end
			reasons[i] = renderer.name .. ": " .. reason
		end
		return #reasons > 0 and table.concat(reasons, "; ") or "there is no painter"
	end
	return { name = table.concat(names, " or "), max_error = max_error, find_unsupported_reason = find_unsupported_reason, render_step = function(step, callback)
		for _, renderer in ipairs(renderers) do if not renderer.find_unsupported_reason(step) then return renderer.render_step(step, callback) end end
		return results.deliver_later(event_loop, callback, results.failed(find_unsupported_reason(step) or "nobody can do it"))
	end }
end

M.StepRenderer = StepRenderer
M.rendering_interface_function_effects = {
	[StepRenderer.render_step] = { changes_nothing_observable = true },
}
--: is(M.rendering_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
