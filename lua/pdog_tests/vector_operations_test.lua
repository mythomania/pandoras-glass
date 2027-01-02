-- lua/vector_operations: the plain Lua version and the vector version of an operation write the same pixels and raise the same
-- errors, the pixels are right, nothing outside of the given pixels is read or written, and no memory is writable and
-- executable.
local support = ...
local eq = support.eq

local bit = require("bit")
local pixel_expressions = require("vector_operations.pixel_expressions")
local premultiplied_source_over_blending = require("draw.premultiplied_source_over_blending")
local bind = support.bind()
local memory = bind.memory
local plain, sse2 = support.vector_operation_compilers(bind.find_uint32_memory_address)

-- The same numbers each run.
local state = 1
local function random(least, greatest)
	state = (state * 48271) % 2147483647
	return least + state % (greatest - least + 1)
end
local function random_word() return (random(0, 65535) * 65536 + random(0, 65535)) end
local function random_words(count)
	local words = {}
	for i = 1, count do
		local kind = random(1, 6)
		words[i] = kind == 1 and 0 or kind == 2 and 4294967295 or random_word()
	end
	return words
end
local function pixels_of(words)
	local pixels = memory.UInt32s(#words)
	for i, word in ipairs(words) do pixels:set(i - 1, word) end
	return pixels
end
local function check_pixels(pixels, expected_words, where)
	for i, word in ipairs(expected_words) do eq(pixels:get(i - 1), word, where .. ", pixel " .. (i - 1)) end
end

-- What source over has to write, written by hand: each channel is the source's plus the destination's times
-- (255 - source alpha) / 255, rounded. As two channels are added in one 32-bit word, a sum above 255, which only a source that
-- isn't premultiplied gives, carries into the next channel.
local function composite_by_hand(destination, source)
	local share = 255 - bit.rshift(source, 24)
	local function scaled(channel) return math.floor((channel * share + 128 + math.floor((channel * share + 128) / 256)) / 256) end
	local d0, d1, d2, d3 = destination % 256, math.floor(destination / 256) % 256, math.floor(destination / 65536) % 256, math.floor(destination / 16777216)
	local red_and_blue = bit.band(source, 0x00ff00ff) % 4294967296 + scaled(d0) + scaled(d2) * 65536
	local alpha_and_green = bit.band(source, 0xff00ff00) % 4294967296 + scaled(d1) * 256 + scaled(d3) * 16777216
	return bit.bor(red_and_blue % 4294967296, alpha_and_green % 4294967296) % 4294967296
end

local function message_of(f, ...)
	local ok, why = pcall(f, ...)
	if ok then error("was let through", 2) end
	return (why:gsub("^.-:%d+: ", ""))
end

local function versions_of(expression)
	return { plain.compile_pixel_row_operation(expression), sse2 and sse2.compile_pixel_row_operation(expression) }
end
local function source_over_versions()
	local blend = premultiplied_source_over_blending.compile_premultiplied_source_over_blending
	return { blend(plain), sse2 and blend(sse2) }
end

local T = {}

function T.source_over_writes_what_is_computed_by_hand()
	local versions = source_over_versions()
	for trial = 1, 3000 do
		local count, destination_first, source_first = random(0, 19), random(0, 3), random(0, 3)
		local destination_words, source_words = random_words(destination_first + count + random(0, 3)), random_words(source_first + count)
		local expected = { unpack(destination_words) }
		for i = 1, count do expected[destination_first + i] = composite_by_hand(destination_words[destination_first + i], source_words[source_first + i]) end
		for version, blend in ipairs(versions) do
			local destination = pixels_of(destination_words)
			blend(destination, destination_first, pixels_of(source_words), source_first, count)
			check_pixels(destination, expected, "version " .. version .. ", trial " .. trial)
		end
	end
end

-- An expression of at most `depth` levels, which may use `shared` again.
local function random_expression(shared, depth)
	local choice = depth <= 1 and random(1, 4) or random(1, 11)
	local made
	if choice == 1 then made = pixel_expressions.destination_pixel()
	elseif choice == 2 then made = pixel_expressions.source_pixel()
	elseif choice == 3 then made = pixel_expressions.constant_pixel_word(random_word())
	elseif choice == 4 then made = shared[random(1, #shared)] or pixel_expressions.source_pixel()
	elseif choice == 5 then made = pixel_expressions.shift_bits_right(random_expression(shared, depth - 1), random(0, 31))
	else
		local left = random_expression(shared, depth - 1)
		local right = random(1, 5) == 1 and left or random_expression(shared, depth - 1)
		if choice == 6 then made = pixel_expressions.bitwise_and(left, right)
		elseif choice == 7 then made = pixel_expressions.bitwise_or(left, right)
		elseif choice == 8 then made = pixel_expressions.bitwise_exclusive_or(left, right)
		elseif choice == 9 or choice == 10 then made = pixel_expressions.add_32_bit_words(left, right)
		else
			made = pixel_expressions.multiply_16_bit_halves_by_byte(pixel_expressions.bitwise_and(left, pixel_expressions.constant_pixel_word(0x00ff00ff)),
				pixel_expressions.bitwise_and(right, pixel_expressions.constant_pixel_word(0xff)))
		end
	end
	shared[#shared + 1] = made
	return made
end

function T.random_operations_give_the_same_pixels_in_both_versions()
	if not sse2 then return end
	local compiled = 0
	for number = 1, 1500 do
		local expression = random_expression({}, random(1, 6))
		local accepted, plain_run = pcall(plain.compile_pixel_row_operation, expression)
		if accepted then
			compiled = compiled + 1
			local sse2_run = sse2.compile_pixel_row_operation(expression)
			local count = random(0, 13)
			local destination_words, source_words = random_words(count), random_words(count)
			local source = pixels_of(source_words)
			local by_plain, by_sse2 = pixels_of(destination_words), pixels_of(destination_words)
			plain_run(by_plain, 0, source, 0, count)
			sse2_run(by_sse2, 0, source, 0, count)
			for i = 0, count - 1 do eq(by_sse2:get(i), by_plain:get(i), "operation " .. number .. ", pixel " .. i) end
		else
			eq(message_of(sse2.compile_pixel_row_operation, expression), (plain_run:gsub("^.-:%d+: ", "")))
		end
	end
	assert(compiled > 1000, compiled)
end

function T.nothing_outside_of_the_pixels_is_read_or_written()
	local destinations, sources = support.create_pixels_between_guard_pages(), support.create_pixels_between_guard_pages()
	local function find(pixels)
		if pixels.belongs_to == "destination" then return destinations.find_uint32_memory_address(pixels) end
		return sources.find_uint32_memory_address(pixels)
	end
	local guarded_plain, guarded_sse2 = support.vector_operation_compilers(find)
	for _, compiler in ipairs({ guarded_plain, guarded_sse2 }) do
		local blend = premultiplied_source_over_blending.compile_premultiplied_source_over_blending(compiler)
		for count = 0, 17 do
			for _, is_at_end in ipairs({ false, true }) do
				local destination = destinations.place_pixels(random_words(count), is_at_end)
				destination.belongs_to = "destination"
				local source = sources.place_pixels(random_words(count), is_at_end)
				blend(destination, 0, source, 0, count)
				-- One pixel more than there is in either memory is refused.
				message_of(blend, destination, 0, source, 0, count + 1)
				message_of(blend, destination, 1, source, 0, count)
				message_of(blend, destination, 0, source, 1, count)
			end
		end
	end
end

function T.wrong_calls_are_refused_the_same_way_by_both_versions()
	local versions = source_over_versions()
	local destination, source = memory.UInt32s(8), memory.UInt32s(4)
	local read_only = bind.memory.Bytes(16)
	local calls = {
		{ destination, 0, source, 0, 5 }, { destination, 5, source, 0, 4 }, { destination, -1, source, 0, 1 }, { destination, 0, source, -1, 1 },
		{ destination, 0.5, source, 0, 1 }, { destination, 0, source, 0, -1 }, { destination, 0, source, 0, 1.5 }, { destination, 0, source, 0, 0 / 0 },
		{ destination, 0 / 0, source, 0, 1 }, { destination, 0, source, math.huge, 1 }, { destination, 0, source, 0, "1" }, { destination, "0", source, 0, 1 },
		{ read_only, 0, source, 0, 1 }, { destination, 0, read_only, 0, 1 }, { {}, 0, source, 0, 1 }, { destination, 0, false, 0, 1 },
		{ memory.Int32s(4), 0, source, 0, 1 }, { destination, 0, destination, 0, 1 }, { destination, 0, destination, 3, 4 }, { destination, 3, destination, 0, 4 },
		{ destination:subarray(0, 8), 2, destination, 0, 4 },
	}
	for number, call in ipairs(calls) do
		local message = message_of(versions[1], unpack(call, 1, 5))
		if versions[2] then eq(message_of(versions[2], unpack(call, 1, 5)), message, "call " .. number) end
	end
	-- Parts of one memory that don't overlap are fine.
	for _, blend in ipairs(versions) do
		blend(destination, 0, destination, 4, 4)
		blend(destination, 0, source, 0, 0)
	end
end

function T.expressions_that_could_differ_between_the_versions_are_refused()
	local destination = pixel_expressions.destination_pixel()
	local constant = pixel_expressions.constant_pixel_word
	local function refused(text, expression)
		for _, compiler in ipairs({ plain, sse2 }) do
			local message = message_of(compiler.compile_pixel_row_operation, expression)
			assert(message:find(text, 1, true), "expected: " .. text .. ", got: " .. message)
		end
	end
	refused("bits that aren't allowed", pixel_expressions.multiply_16_bit_halves_by_byte(destination, constant(1)))
	refused("bits that aren't allowed", pixel_expressions.multiply_16_bit_halves_by_byte(constant(0x00ff00ff), constant(256)))
	refused("a constant", constant(0.5))
	refused("a constant", constant(2 ^ 32))
	refused("a constant", constant(-1))
	refused("of a shift", pixel_expressions.shift_bits_right(destination, 32))
	local self_containing = pixel_expressions.bitwise_and(destination, destination)
	self_containing.left_operand_expression = self_containing
	refused("part of itself", self_containing)
	local deep = destination
	local held = {}
	for i = 1, 20 do held[i] = pixel_expressions.shift_bits_right(destination, i) end
	for i = 1, 20 do deep = pixel_expressions.bitwise_or(deep, held[i]) end
	for i = 1, 20 do deep = pixel_expressions.bitwise_exclusive_or(deep, held[i]) end
	refused("values at once", deep)
end

function T.no_memory_is_writable_and_executable()
	if not sse2 then return end
	local blend = premultiplied_source_over_blending.compile_premultiplied_source_over_blending(sse2)
	blend(memory.UInt32s(1), 0, memory.UInt32s(1), 0, 1)
	local executable = 0
	for line in support.read("/proc/self/maps"):gmatch("[^\n]+") do
		local permissions = line:match("^%S+ (%S+)")
		assert(not permissions:find("wx", 1, true), "writable and executable: " .. line)
		if permissions:find("x", 1, true) then executable = executable + 1 end
	end
	assert(executable > 0)
end

return T
