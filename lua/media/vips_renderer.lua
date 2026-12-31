-- Renders with the library libvips (docs/making.md) in a separate process (library_process.libraries), with 32-bit floats. Doesn't use its
-- gaussblur, which samples the Gaussian at the center of each pixel and cuts off everything below a fifth of the maximum.
local formula_compositing = require("media.formula_compositing")
local formulas = require("media.formulas")
local pixel_buffer = require("media.pixel_buffer")
local kernels = require("media.kernels")
local library_loading = require("library_process.libraries")
local memories = require("bind.memory")
local edge_padding = require("media.edge_padding")
local rendering = require("media.rendering")
local images = require("media.images")
local results = require("results")
local library_protocol = require("library_process.protocol")

local max = math.max

--: local Value = library_protocol.Value
-- A call of a libvips operation. input_steps: the numbers of the steps whose results are its arguments, by argument name.
-- array_input_steps: the ones for the argument "in" if it's an array.
--: VipsOperation = { discriminator = "operation", operation_name = String, settings = Map(String, Value), input_steps = Map(String, Number), array_input_steps = Optional(List(Number)) }
--: VipsSourceImage = { discriminator = "source", image = pixel_buffer.RgbaImage }
-- A row of convolution weights.
--: VipsMask = { discriminator = "mask", weights = List(Number) }
--: VipsBilinearInterpolator = { discriminator = "bilinear" }
-- An SVG, stretched to this size.
--: VipsSvgImage = { discriminator = "drawn", content = String, width_px = Number, height_px = Number }
--: VipsStep = OneOf(VipsOperation, VipsSourceImage, VipsMask, VipsBilinearInterpolator, VipsSvgImage)
--: VipsPlan = { steps = List(VipsStep) }
--: VipsArgument = { name = String, value = Value }
--: VipsCall = { is_canceled = Boolean, call_number = Number }

-- A response of the library process is limited to 2^28 bytes, and a pixel has 8.
local MAX_PIXELS = 2 ^ 25 - 2 ^ 10
-- Linear light is calculated in 32-bit floats, which have 24 bits of precision, and the result has 16 bits, whose rounding matters most at
-- low opacity.
local MAX_ERROR = 4 / 65535

local function add_step(plan, vips_step)
	--: is(plan, VipsPlan)
	--: is(vips_step, VipsStep)
	--: returns(Number)
	plan.steps[#plan.steps + 1] = vips_step
	return #plan.steps
end
local function add_operation(plan, operation_name, input_steps, settings)
	--: is(plan, VipsPlan)
	--: is(operation_name, String)
	--: is(input_steps, Map(String, Number))
	--: is(settings, Map(String, Value))
	--: returns(Number)
	return add_step(plan, { discriminator = "operation", operation_name = operation_name, settings = settings, input_steps = input_steps, array_input_steps = nil })
end
local function create_number_list(...)
	--: is(..., Number)
	--: returns(library_protocol.Items)
	local items = {} --: is(items, List(Value))
	for argument_number, number in ipairs({ ... }) do items[argument_number] = number end
	return { discriminator = "items", items = items }
end
local function add_linear(plan, input_step, factor, summand)
	--: is(plan, VipsPlan); is(input_step, Number); is(factor, Number); is(summand, Number)
	--: returns(Number)
	return add_operation(plan, "linear", { ["in"] = input_step }, { a = create_number_list(factor), b = create_number_list(summand) })
end
local function add_channel_extraction(plan, input_step, channel_index)
	--: is(plan, VipsPlan); is(input_step, Number); is(channel_index, Number)
	--: returns(Number)
	return add_operation(plan, "extract_band", { ["in"] = input_step }, { band = channel_index })
end
local function add_band_join(plan, band_steps)
	--: is(plan, VipsPlan); is(band_steps, List(Number))
	--: returns(Number)
	return add_step(plan, { discriminator = "operation", operation_name = "bandjoin", settings = {}, input_steps = {}, array_input_steps = band_steps })
end
local function add_if_less(plan, input_step, limit, step_if_less, step_otherwise)
	--: is(plan, VipsPlan)
	--: is(input_step, Number); is(limit, Number); is(step_if_less, Number); is(step_otherwise, Number)
	--: returns(Number)
	return add_operation(plan, "ifthenelse", { cond = add_operation(plan, "relational_const", { ["in"] = input_step }, { relational = "less", c = create_number_list(limit) }), in1 = step_if_less, in2 = step_otherwise }, {})
end
local function add_power(plan, input_step, exponent)
	--: is(plan, VipsPlan); is(input_step, Number); is(exponent, Number)
	--: returns(Number)
	return add_operation(plan, "math2_const", { ["in"] = input_step }, { math2 = "pow", c = create_number_list(exponent) })
end
local function add_clamp(plan, input_step, min_value, max_value)
	--: is(plan, VipsPlan)
	--: is(input_step, Number); is(min_value, Number); is(max_value, Number)
	--: returns(Number)
	local raised = add_if_less(plan, input_step, min_value, add_linear(plan, input_step, 0, min_value), input_step)
	return add_if_less(plan, raised, max_value, raised, add_linear(plan, raised, 0, max_value))
end
local function add_linear_from_srgb(plan, input_step)
	--: is(plan, VipsPlan); is(input_step, Number)
	--: returns(Number)
	return add_if_less(plan, input_step, 0.04045, add_linear(plan, input_step, 1 / 12.92, 0), add_power(plan, add_linear(plan, input_step, 1 / 1.055, 0.055 / 1.055), 2.4))
end
local function add_srgb_from_linear(plan, input_step)
	--: is(plan, VipsPlan)
	--: is(input_step, Number)
	--: returns(Number)
	local clamped = add_clamp(plan, input_step, 0, 1)
	return add_if_less(plan, clamped, 0.0031308, add_linear(plan, clamped, 12.92, 0), add_linear(plan, add_power(plan, clamped, 1 / 2.4), 1.055, -0.055))
end

-- Splits an image into its colors and its opacity, both from 0 to 1.
local function add_image_channels(plan, image, mixing_space)
	--: is(plan, VipsPlan)
	--: is(image, pixel_buffer.RgbaImage)
	--: is(mixing_space, images.MixingSpace)
	--: returns(Number, Number)
	local all_channels = add_linear(plan, add_step(plan, { discriminator = "source", image = image }), 1 / 65535, 0)
	local colors = add_operation(plan, "extract_band", { ["in"] = all_channels }, { band = 0, n = 3 })
	return mixing_space == "linear" and add_linear_from_srgb(plan, colors) or colors, add_channel_extraction(plan, all_channels, 3)
end
-- Converts to premultiplied colors.
local function add_premultiplied_image(plan, image, mixing_space)
	--: is(plan, VipsPlan)
	--: is(image, pixel_buffer.RgbaImage)
	--: is(mixing_space, images.MixingSpace)
	--: returns(Number)
	local colors, opacity = add_image_channels(plan, image, mixing_space)
	return add_band_join(plan, { add_operation(plan, "multiply", { left = colors, right = opacity }, {}), opacity })
end
-- Converts to 16-bit integers. Casting truncates, so 0.5 is added first.
local function add_result(plan, colors, opacity, mixing_space)
	--: is(plan, VipsPlan)
	--: is(colors, Number)
	--: is(opacity, Number)
	--: is(mixing_space, images.MixingSpace)
	--: returns(Number)
	local all_channels = add_band_join(plan, { mixing_space == "linear" and add_srgb_from_linear(plan, colors) or add_clamp(plan, colors, 0, 1), add_clamp(plan, opacity, 0, 1) })
	return add_operation(plan, "cast", { ["in"] = add_linear(plan, all_channels, 65535, 0.5) }, { format = "ushort" })
end
local function add_unmultiplied_result(plan, input_step, mixing_space)
	--: is(plan, VipsPlan)
	--: is(input_step, Number)
	--: is(mixing_space, images.MixingSpace)
	--: returns(Number)
	local opacity = add_channel_extraction(plan, input_step, 3)
	local divisor = add_if_less(plan, opacity, 1e-7, add_linear(plan, opacity, 0, 1), opacity)
	return add_result(plan, add_operation(plan, "divide", { left = add_operation(plan, "extract_band", { ["in"] = input_step }, { band = 0, n = 3 }), right = divisor }, {}), opacity, mixing_space)
end
local function add_crop(plan, input_step, x, y, width, height)
	--: is(plan, VipsPlan); is(input_step, Number); is(x, Number); is(y, Number); is(width, Number); is(height, Number)
	--: returns(Number)
	return add_operation(plan, "extract_area", { input = input_step }, { left = x, top = y, width = width, height = height })
end

local function add_calculation(plan, step)
	--: is(plan, VipsPlan)
	--: is(step, rendering.CalculationStep)
	--: returns(Number)
	local input_channels, bounds = {}, step.bounds
	--: is(input_channels, List(Map(String, Number)))
	for argument_number, image in ipairs(step.images) do
		local colors, opacity = add_image_channels(plan, image, step.mixing_space)
		input_channels[argument_number] = { red = add_channel_extraction(plan, colors, 0), green = add_channel_extraction(plan, colors, 1), blue = add_channel_extraction(plan, colors, 2), opacity = opacity }
	end
	local coordinates = add_operation(plan, "xyz", {}, { width = bounds.width_px, height = bounds.height_px })
	local x_step = add_linear(plan, add_channel_extraction(plan, coordinates, 0), 1 / step.scale, (bounds.left_px + 0.5) / step.scale)
	local y_step = add_linear(plan, add_channel_extraction(plan, coordinates, 1), 1 / step.scale, (bounds.top_px + 0.5) / step.scale)
	local function add_constant(value)
		--: is(value, Number)
		--: returns(Number)
		return add_linear(plan, x_step, 0, value)
	end
	local function add_binary_operation(operation_name, left_step, right_step)
		--: is(operation_name, String); is(left_step, Number); is(right_step, Number)
		--: returns(Number)
		return add_operation(plan, operation_name, { left = left_step, right = right_step }, {})
	end
	local function add_comparison(left_step, right_step, step_if_less, step_otherwise)
		--: is(left_step, Number); is(right_step, Number); is(step_if_less, Number); is(step_otherwise, Number)
		--: returns(Number)
		return add_operation(plan, "ifthenelse", { cond = add_operation(plan, "relational", { left = left_step, right = right_step }, { relational = "less" }), in1 = step_if_less, in2 = step_otherwise }, {})
	end
	local function add_formula(formula)
		--: is(formula, formulas.Formula)
		--: returns(Number)
		if type(formula) == "number" then return add_constant(formula) end
		local function add_joined(operands, step_value_if_empty, add_pair)
			--: is(operands, List(formulas.Formula))
			--: is(step_value_if_empty, Number)
			--: is(add_pair, Function({ Number, Number }, { Number }))
			--: returns(Number)
			local joined_step = operands[1] and add_formula(operands[1]) or add_constant(step_value_if_empty)
			for argument_number = 2, #operands do joined_step = add_pair(joined_step, add_formula(operands[argument_number] or 0)) end
			return joined_step
		end
		if formula.discriminator == "channel" then
			local channels = input_channels[formula.input_number]
			return channels and channels[formula.channel] or add_constant(0)
		elseif formula.discriminator == "x px" then return x_step
		elseif formula.discriminator == "y px" then return y_step
		elseif formula.discriminator == "sum" then return add_joined(formula.operands, 0, function(a, b) return add_binary_operation("add", a, b) end)
		elseif formula.discriminator == "product" then return add_joined(formula.operands, 1, function(a, b) return add_binary_operation("multiply", a, b) end)
		elseif formula.discriminator == "minimum" then return add_joined(formula.operands, 0, function(a, b) return add_comparison(a, b, a, b) end)
		elseif formula.discriminator == "maximum" then return add_joined(formula.operands, 0, function(a, b) return add_comparison(a, b, b, a) end)
		elseif formula.discriminator == "difference" then return add_binary_operation("subtract", add_formula(formula.minuend), add_formula(formula.subtrahend))
		-- As required, libvips returns 0 for a division by 0.
		elseif formula.discriminator == "quotient" then return add_binary_operation("divide", add_formula(formula.dividend), add_formula(formula.divisor))
		elseif formula.discriminator == "power" then
			local base, zero = add_formula(formula.base), add_constant(0)
			return add_comparison(base, zero, zero, add_operation(plan, "math2", { left = add_comparison(base, zero, zero, base), right = add_formula(formula.exponent) }, { math2 = "pow" }))
		-- libvips takes degrees.
		elseif formula.discriminator == "sine" then return add_operation(plan, "math", { ["in"] = add_linear(plan, add_formula(formula.angle_radians), 180 / math.pi, 0) }, { math = "sin" })
		elseif formula.discriminator == "if less" then return add_comparison(add_formula(formula.left), add_formula(formula.right), add_formula(formula.value_if_less), add_formula(formula.value_otherwise))
		-- Formulas are resolved for the current time before this.
		else return add_constant(0) end
	end
	return add_result(plan, add_band_join(plan, { add_formula(step.red), add_formula(step.green), add_formula(step.blue) }), add_formula(step.opacity), step.mixing_space)
end

-- Transforms with bilinear interpolation, and transparent beyond the edges. matrix: a, b, c and d, which convert input to output positions.
-- The offsets are added.
local function add_affine(plan, image, bounds, matrix, x_offset_px, y_offset_px)
	--: is(plan, VipsPlan)
	--: is(image, Number)
	--: is(bounds, pixel_buffer.ImageBounds)
	--: is(matrix, library_protocol.Items)
	--: is(x_offset_px, Number)
	--: is(y_offset_px, Number)
	--: returns(Number)
	return add_operation(plan, "affine", { ["in"] = image, interpolate = add_step(plan, { discriminator = "bilinear" }) },
		{ matrix = matrix, oarea = create_number_list(0, 0, bounds.width_px, bounds.height_px), odx = x_offset_px, ody = y_offset_px, extend = "background", premultiplied = true })
end

local function is_resized_precisely(old_size, new_size)
	--: is(old_size, Number); is(new_size, Number)
	--: returns(Boolean)
	return new_size >= old_size or old_size * 32 % new_size == 0
end

local function find_unsupported_reason(step)
	--: is(step, rendering.RenderingStep)
	--: returns(Optional(String))
	if step.discriminator == "text" then return "libvips looks for fonts where the system has them, and can't be given one" end
	local channels, result_bounds = step.discriminator == "resized" and step.image.bounds or step.bounds, step.bounds
	if step.discriminator == "resized" and step.kernel == "lanczos3" and (result_bounds.width_px > channels.width_px or result_bounds.height_px > channels.height_px) then return "libvips can't enlarge with lanczos3" end
	-- VIPS_TRANSFORM_SCALE in vips/transform.h. With other sizes, the error is up to 7 / 255 where dark and bright pixels meet.
	if not (is_resized_precisely(channels.width_px, result_bounds.width_px) and is_resized_precisely(channels.height_px, result_bounds.height_px)) then return "libvips only looks at every 64th of a px when it makes something smaller, and this lies between" end
	if step.bounds.width_px * step.bounds.height_px > MAX_PIXELS then return "this is more than libvips can answer at once" end
	return nil
end

local function create_plan(memory, step)
	--: is(memory, memories.Memory)
	--: is(step, rendering.RenderingStep)
	--: returns(VipsPlan)
	local plan, bounds = { steps = {} }, step.bounds
	--: is(plan, VipsPlan)
	if step.discriminator == "calculated" then add_calculation(plan, step)
	elseif step.discriminator == "mixed" then add_calculation(plan, formula_compositing.calculation_from_mix(step))
	elseif step.discriminator == "overlaid" then add_calculation(plan, formula_compositing.calculation_from_overlay(step))
	elseif step.discriminator == "blurred" then
		local weights, radius = kernels.create_integrated_gaussian(step.standard_deviation_px)
		local weight_list = {} --: is(weight_list, List(Number))
		for argument_number = -radius, radius do weight_list[#weight_list + 1] = weights[argument_number] or 0 end
		-- libvips extends the edges with the edge color by itself.
		add_unmultiplied_result(plan, add_operation(plan, "convsep", { ["in"] = add_premultiplied_image(plan, step.image, step.mixing_space), mask = add_step(plan, { discriminator = "mask", weights = weight_list }) }, { precision = "float" }), step.mixing_space)
	elseif step.discriminator == "resized" then
		local padded, crop_x, crop_y, padded_width, padded_height = edge_padding.pad_resize_input(memory, step)
		local padded_bounds, image_step = padded.bounds, add_premultiplied_image(plan, padded, step.mixing_space)
		local horizontal_shrink, vertical_shrink = padded_bounds.width_px / padded_width, padded_bounds.height_px / padded_height
		local kernel = step.kernel == "triangle" and "linear" or "lanczos3"
		if horizontal_shrink > 1 then image_step = add_operation(plan, "reduceh", { ["in"] = image_step }, { hshrink = horizontal_shrink, kernel = kernel }) end
		if vertical_shrink > 1 then image_step = add_operation(plan, "reducev", { ["in"] = image_step }, { vshrink = vertical_shrink, kernel = kernel }) end
		local horizontal_growth, vertical_growth = horizontal_shrink < 1 and 1 / horizontal_shrink or 1, vertical_shrink < 1 and 1 / vertical_shrink or 1
		if horizontal_growth > 1 or vertical_growth > 1 then image_step = add_affine(plan, image_step, { left_px = 0, top_px = 0, width_px = padded_width, height_px = padded_height }, create_number_list(horizontal_growth, 0, 0, vertical_growth), horizontal_growth / 2 - 0.5, vertical_growth / 2 - 0.5) end
		add_unmultiplied_result(plan, add_crop(plan, image_step, crop_x, crop_y, bounds.width_px, bounds.height_px), step.mixing_space)
	elseif step.discriminator == "transformed" then
		local image_bounds, cos, sin = step.image.bounds, math.cos(math.rad(step.degrees_clockwise)), math.sin(math.rad(step.degrees_clockwise))
		-- The position of the input's first pixel center, relative to the output's.
		local x_from_center, y_from_center = image_bounds.left_px + 0.5 - step.center_x_px, image_bounds.top_px + 0.5 - step.center_y_px
		add_unmultiplied_result(plan, add_affine(plan, add_premultiplied_image(plan, step.image, step.mixing_space), bounds, create_number_list(cos, -sin, sin, cos), x_from_center * cos - y_from_center * sin + step.center_x_px + step.x_offset_px - bounds.left_px - 0.5, x_from_center * sin + y_from_center * cos + step.center_y_px + step.y_offset_px - bounds.top_px - 0.5), step.mixing_space)
	elseif step.discriminator == "noise" then
		local gray_step = add_operation(plan, "gaussnoise", {}, { width = bounds.width_px, height = bounds.height_px, mean = step.mean, sigma = step.standard_deviation, seed = step.seed % 2 ^ 31 })
		add_result(plan, add_band_join(plan, { gray_step, gray_step, gray_step }), add_linear(plan, gray_step, 0, 1), "sRGB")
	elseif step.discriminator == "SVG" then
		-- libvips keeps the aspect ratio of an SVG. So it's rendered larger, its pixels are repeated as needed, and averaged.
		local supersampling_factor = rendering.get_supersampling_factor(bounds)
		local enlarged = add_linear(plan, add_step(plan, { discriminator = "drawn", content = step.content, width_px = bounds.width_px * supersampling_factor, height_px = bounds.height_px * supersampling_factor }), 1 / 255, 0)
		local opacity = add_channel_extraction(plan, enlarged, 3)
		local colors = add_operation(plan, "multiply", { left = add_operation(plan, "extract_band", { ["in"] = enlarged }, { band = 0, n = 3 }), right = opacity }, {})
		add_unmultiplied_result(plan, add_operation(plan, "shrink", { ["in"] = add_band_join(plan, { colors, opacity }) }, { hshrink = supersampling_factor, vshrink = supersampling_factor }), "sRGB")
	else error("libvips doesn't paint this", 0) end
	return plan
end

-- library: libvips, loaded from its typelib. The caller closes it, and restarts it if it has crashed.
return function(event_loop, memory, library)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: is(library, library_loading.Library)
	--: returns(rendering.StepRenderer)

	-- Carries out one step after the other, and calls on_success with the last result.
	local function carry_out_plan(plan, vips_call, callback, on_success)
		--: is(plan, VipsPlan)
		--: is(vips_call, VipsCall)
		--: is(callback, Function({ String }, {}))
		--: is(on_success, Function({ Value }, {}))
		--: returns()
		local step_results = {} --: is(step_results, List(Value))
		local function call_library(function_name, call_arguments, on_result)
			--: is(function_name, String)
			--: is(call_arguments, List(Value))
			--: is(on_result, Function({ Value }, {}))
			--: returns()
			vips_call.call_number = library:call(function_name, call_arguments, function(returned_values, call_error)
				if vips_call.is_canceled then return callback("stopped") end
				if call_error then return callback("libvips: " .. call_error.text) end
				on_result(returned_values and returned_values[1] or library_protocol.NONE)
			end)
		end
		local function run_operation(operation_name, vips_arguments, on_result)
			--: is(operation_name, String)
			--: is(vips_arguments, List(VipsArgument))
			--: is(on_result, Function({ Value }, {}))
			--: returns()
			call_library("Vips.Operation.new", { operation_name }, function(operation)
				local function set_argument(argument_number)
					--: is(argument_number, Number)
					--: returns()
					local vips_argument = vips_arguments[argument_number]
					if vips_argument then return call_library("(set)", { operation, vips_argument.name, vips_argument.value }, function() set_argument(argument_number + 1) end) end
					call_library("Vips.cache_operation_build", { operation }, function(built_operation) call_library("(get)", { built_operation, "out" }, on_result) end)
				end
				set_argument(1)
			end)
		end
		local function carry_out_next_step()
			--: returns()
			local vips_step = plan.steps[#step_results + 1]
			local function finish_step(step_result)
				--: is(step_result, Value)
				--: returns()
				step_results[#step_results + 1] = step_result
				carry_out_next_step()
			end
			if not vips_step then return on_success(step_results[#step_results] or library_protocol.NONE) end
			if vips_step.discriminator == "source" then call_library("Vips.Image.new_from_memory", { pixel_buffer.rgba16_bytes_from_image(vips_step.image), vips_step.image.bounds.width_px, vips_step.image.bounds.height_px, 4, "ushort" }, finish_step)
			elseif vips_step.discriminator == "mask" then
				local count = #vips_step.weights
				local bytes = memory.Doubles(count)
				for argument_number, weight in ipairs(vips_step.weights) do bytes:set(argument_number - 1, weight) end
				call_library("Vips.Image.new_from_memory", { bytes:bytes():text(0, count * 8), count, 1, 1, "double" }, finish_step)
			elseif vips_step.discriminator == "bilinear" then call_library("Vips.Interpolate.new", { "bilinear" }, finish_step)
			elseif vips_step.discriminator == "drawn" then
				local function draw_svg(scale, on_result)
					--: is(scale, Number); is(on_result, Function({ Value }, {}))
					--: returns()
					run_operation("svgload_buffer", { { name = "buffer", value = vips_step.content }, { name = "scale", value = scale } }, on_result)
				end
				local function measure_image(image, on_result)
					--: is(image, Value)
					--: is(on_result, Function({ Number, Number }, {}))
					--: returns()
					call_library("Vips.Image.get_width", { image }, function(width)
						call_library("Vips.Image.get_height", { image }, function(height)
							if type(width) ~= "number" or type(height) ~= "number" then return callback("libvips doesn't say how large this SVG is") end
							on_result(width, height)
						end)
					end)
				end
				draw_svg(1, function(small_image)
					measure_image(small_image, function(width, height)
						draw_svg(max(vips_step.width_px / width, vips_step.height_px / height), function(large_image)
							measure_image(large_image, function(large_width, large_height)
								run_operation("resize", { { name = "in", value = large_image }, { name = "scale", value = vips_step.width_px / large_width }, { name = "vscale", value = vips_step.height_px / large_height }, { name = "kernel", value = "nearest" } }, finish_step)
							end)
						end)
					end)
				end)
			else
				local vips_arguments = {} --: is(vips_arguments, List(VipsArgument))
				for name, value in pairs(vips_step.settings) do vips_arguments[#vips_arguments + 1] = { name = name, value = value } end
				for name, input_step in pairs(vips_step.input_steps) do vips_arguments[#vips_arguments + 1] = { name = name, value = step_results[input_step] or library_protocol.NONE } end
				local array_input_steps = vips_step.array_input_steps
				if array_input_steps then
					local items = {} --: is(items, List(Value))
					for argument_number, index in ipairs(array_input_steps) do items[argument_number] = step_results[index] or library_protocol.NONE end
					local array_input = { discriminator = "items", items = items } --: is(array_input, library_protocol.Items)
					vips_arguments[#vips_arguments + 1] = { name = "in", value = array_input }
				end
				run_operation(vips_step.operation_name, vips_arguments, finish_step)
			end
		end
		carry_out_next_step()
	end

	return { name = "libvips", max_error = MAX_ERROR, find_unsupported_reason = find_unsupported_reason, render_step = function(step, callback)
		local unsupported_reason = find_unsupported_reason(step)
		if unsupported_reason then return results.deliver_later(event_loop, callback, results.failed(unsupported_reason)) end
		local vips_call = { is_canceled = false, call_number = 0 } --: is(vips_call, VipsCall)
		local function fail(error_message)
			--: is(error_message, String)
			--: returns()
			if vips_call.is_canceled then callback({ discriminator = "stopped" }) else callback(results.failed(error_message)) end
		end
		carry_out_plan(create_plan(memory, step), vips_call, fail, function(last_result)
			vips_call.call_number = library:call("Vips.Image.write_to_memory", { last_result }, function(returned_values, call_error)
				if vips_call.is_canceled then return callback({ discriminator = "stopped" }) end
				if call_error then return fail("libvips: " .. call_error.text) end
				local rgba_bytes = returned_values and returned_values[1]
				local image = type(rgba_bytes) == "string" and pixel_buffer.image_from_rgba16_bytes(memory, step.bounds, rgba_bytes) or nil
				callback(image and results.success(image) or results.failed("libvips made something of another size"))
			end)
		end)
		return { cancel = function()
			if vips_call.is_canceled then return end
			vips_call.is_canceled = true
			library:cancel_call(vips_call.call_number)
		end }
	end }
end
