-- Compresses data to the DEFLATE and gzip formats (RFC 1951 and RFC 1952) without a C library.
--
-- deflate(memory) -> { gzip, deflate_chunk, deflate_with_matches_at_one_distance }. memory: bind.memory
-- gzip(data): Returns the data in gzip format. All of it is one block with one set of codes, so this is meant for texts and not for videos.
-- deflate_chunk(data, is_last): Returns a part of a DEFLATE stream, as gzip and ZIP files contain it. The parts for consecutive chunks can
--   be concatenated, so not all of the data has to be in memory.
-- deflate_with_matches_at_one_distance(data, count, distance, pause): A whole DEFLATE stream of the first `count` bytes, several times as fast
--   as deflate_chunk: a match is only a repetition of what is `distance` bytes back, and one pair of Huffman codes is for all of it.
--   For filtered image rows, where the size of a pixel is the distance. pause: called regularly, as this can take more than a second.
local bit = require("bit")
local create_inflate = require("inflate")
local memories = require("bind.memory")

--: local Int32s = memories.Int32s

local floor, max, min = math.floor, math.max, math.min
local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift

-- How many literals and matches are found or written between two pauses.
local SYMBOLS_BETWEEN_PAUSES = 16384
-- The maximum distance of a match, and the limits of its length (RFC 1951, section 3.2.5).
local WINDOW_SIZE, MIN_MATCH_LENGTH, MAX_MATCH_LENGTH = 32768, 3, 258
-- MAX_CANDIDATES: How many earlier positions with the same hash are compared for each match.
-- GOOD_MATCH_LENGTH: A match of this length is used without searching for a longer one.
local MAX_CANDIDATES, GOOD_MATCH_LENGTH = 64, 64
-- The symbol for the end of a block, and the sizes of the alphabets of literals and lengths, distances, and code lengths.
local END_OF_BLOCK, LITERAL_SYMBOL_COUNT, DISTANCE_SYMBOL_COUNT, CODE_LENGTH_SYMBOL_COUNT = 256, 286, 30, 19
-- The maximum length of a code for literals, lengths and distances, and of one for code lengths.
local MAX_CODE_LENGTH, MAX_CODE_LENGTH_CODE_LENGTH = 15, 7
-- The order in which a block stores the lengths of the codes for code lengths.
local CODE_LENGTH_ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

--: HuffmanNode = { count = Number, symbol = Number, first_child = Optional(HuffmanNode), second_child = Optional(HuffmanNode) }

return function(memory)
	--: is(memory, memories.Memory)
	local new_integers, crc32 = memory.Int32s, create_inflate(memory).crc32

	-- length_symbols: The symbol for each match length. length_base, length_extra: By symbol, the lowest length and the number of extra bits.
	local length_symbols, length_base, length_extra = new_integers(MAX_MATCH_LENGTH + 1), new_integers(LITERAL_SYMBOL_COUNT), new_integers(LITERAL_SYMBOL_COUNT)
	-- The same for distances. Above 256, every symbol covers a multiple of 128 distances, so the table has one entry for 128 distances.
	local distance_symbols, distance_base, distance_extra = new_integers(257 + WINDOW_SIZE / 128), new_integers(DISTANCE_SYMBOL_COUNT), new_integers(DISTANCE_SYMBOL_COUNT)
	local function find_distance_symbol(distance)
		--: is(distance, Number)
		--: returns(Number)
		return distance_symbols:get(distance <= 256 and distance or 257 + floor((distance - 1) / 128))
	end
	do
		local base = MIN_MATCH_LENGTH
		for symbol = 257, 284 do
			local extra = symbol < 265 and 0 or floor((symbol - 261) / 4)
			length_base:set(symbol, base)
			length_extra:set(symbol, extra)
			for length = base, base + 2 ^ extra - 1 do length_symbols:set(length, symbol) end
			base = base + 2 ^ extra
		end
		length_base:set(285, MAX_MATCH_LENGTH)
		length_symbols:set(MAX_MATCH_LENGTH, 285)
		base = 1
		for symbol = 0, DISTANCE_SYMBOL_COUNT - 1 do
			local extra = symbol < 4 and 0 or floor(symbol / 2) - 1
			distance_base:set(symbol, base)
			distance_extra:set(symbol, extra)
			local last_distance = base + 2 ^ extra - 1
			for distance = base, min(last_distance, 256) do distance_symbols:set(distance, symbol) end
			if base > 256 then
				for distance_group = floor(base / 128), floor((last_distance - 1) / 128) do distance_symbols:set(257 + distance_group, symbol) end
			end
			base = last_distance + 1
		end
	end

	-- Returns the length of the Huffman code of each symbol, 0 for symbols that don't occur.
	local function code_lengths_from_counts(counts, symbol_count, max_length)
		--: is(counts, Int32s); is(symbol_count, Number); is(max_length, Number)
		--: returns(Int32s)
		local code_lengths, scale = new_integers(symbol_count), 1
		while true do
			local leaves, inner_nodes, next_leaf_index, next_node_index = {}, {}, 1, 1
			--: is(leaves, List(HuffmanNode)); is(inner_nodes, List(HuffmanNode))
			for symbol = 0, symbol_count - 1 do
				local count = counts:get(symbol)
				if count > 0 then leaves[#leaves + 1] = { count = math.ceil(count / scale), symbol = symbol, first_child = nil, second_child = nil } end
			end
			table.sort(leaves, function(a, b)
				if a.count ~= b.count then return a.count < b.count end
				return a.symbol < b.symbol
			end)
			local function take_least_frequent_node()
				--: returns(HuffmanNode)
				local leaf_node, inner_node = leaves[next_leaf_index], inner_nodes[next_node_index]
				if leaf_node and (not inner_node or leaf_node.count <= inner_node.count) then
					next_leaf_index = next_leaf_index + 1
					return leaf_node
				end
				next_node_index = next_node_index + 1
				return inner_node or error("nothing is left to join", 0)
			end
			for _ = 2, #leaves do
				local first_child, second_child = take_least_frequent_node(), take_least_frequent_node()
				inner_nodes[#inner_nodes + 1] = { count = first_child.count + second_child.count, symbol = 0, first_child = first_child, second_child = second_child }
			end
			local max_depth = 0
			local function assign_code_lengths(visited_node, depth)
				--: is(visited_node, HuffmanNode); is(depth, Number)
				--: returns()
				local first_child, second_child = visited_node.first_child, visited_node.second_child
				if first_child and second_child then
					assign_code_lengths(first_child, depth + 1)
					assign_code_lengths(second_child, depth + 1)
				else
					code_lengths:set(visited_node.symbol, depth)
					max_depth = max(max_depth, depth)
				end
			end
			local root_node, only_leaf = inner_nodes[#inner_nodes], leaves[1]
			if root_node then assign_code_lengths(root_node, 0) elseif only_leaf then code_lengths:set(only_leaf.symbol, 1) end
			if max_depth <= max_length then return code_lengths end
			-- Dividing the counts makes them more equal, so the longest codes get shorter. The result is slightly worse than the optimum.
			scale = scale * 2
		end
	end

	-- Returns the codes for these lengths (section 3.2.2), with reversed bits, because the first bit of a code is written first.
	local function codes_from_lengths(code_lengths, symbol_count)
		--: is(code_lengths, Int32s); is(symbol_count, Number)
		--: returns(Int32s)
		local codes, code = new_integers(symbol_count), 0
		for length = 1, MAX_CODE_LENGTH do
			code = code * 2
			for symbol = 0, symbol_count - 1 do
				if code_lengths:get(symbol) == length then
					local remaining_code, reversed_code = code, 0
					for _ = 1, length do
						reversed_code = reversed_code * 2 + remaining_code % 2
						remaining_code = floor(remaining_code / 2)
					end
					codes:set(symbol, reversed_code)
					code = code + 1
				end
			end
		end
		return codes
	end

	-- Returns the number of symbols up to the last one that has a code.
	local function count_used_symbols(code_lengths, symbol_count)
		--: is(code_lengths, Int32s); is(symbol_count, Number)
		--: returns(Number)
		for symbol = symbol_count - 1, 0, -1 do
			if code_lengths:get(symbol) > 0 then return symbol + 1 end
		end
		return 0
	end

	-- Writes the header of a block with its own codes (section 3.2.7).
	local function write_block_header(write_bits, is_last, literal_code_lengths, distance_code_lengths)
		--: is(write_bits, Function({ Number, Number }, {})); is(is_last, Boolean); is(literal_code_lengths, Int32s); is(distance_code_lengths, Int32s)
		--: returns()
		local function increment(symbol_counts, symbol)
			--: is(symbol_counts, Int32s); is(symbol, Number)
			--: returns()
			symbol_counts:set(symbol, symbol_counts:get(symbol) + 1)
		end
		-- The lengths of all codes, with symbols for repeated lengths (section 3.2.7).
		local all_code_lengths, run_symbols, run_extra_values, run_symbol_counts = {}, {}, {}, new_integers(CODE_LENGTH_SYMBOL_COUNT)
		--: is(all_code_lengths, List(Number)); is(run_symbols, List(Number)); is(run_extra_values, List(Number))
		local literal_count, distance_count = count_used_symbols(literal_code_lengths, LITERAL_SYMBOL_COUNT), count_used_symbols(distance_code_lengths, DISTANCE_SYMBOL_COUNT)
		for symbol = 0, literal_count - 1 do all_code_lengths[#all_code_lengths + 1] = literal_code_lengths:get(symbol) end
		for symbol = 0, distance_count - 1 do all_code_lengths[#all_code_lengths + 1] = distance_code_lengths:get(symbol) end
		local function add_run_symbol(symbol, extra_value)
			--: is(symbol, Number); is(extra_value, Number)
			--: returns()
			run_symbols[#run_symbols + 1], run_extra_values[#run_extra_values + 1] = symbol, extra_value
			increment(run_symbol_counts, symbol)
		end
		local index = 1
		while index <= #all_code_lengths do
			local code_length, run_length = all_code_lengths[index] or 0, 1
			while all_code_lengths[index + run_length] == code_length do run_length = run_length + 1 end
			if code_length == 0 and run_length >= 3 then
				run_length = min(run_length, 138)
				if run_length < 11 then add_run_symbol(17, run_length - 3) else add_run_symbol(18, run_length - 11) end
			elseif code_length > 0 and run_length >= 4 then
				run_length = min(run_length, 7)
				add_run_symbol(code_length, 0)
				add_run_symbol(16, run_length - 4)
			else
				run_length = 1
				add_run_symbol(code_length, 0)
			end
			index = index + run_length
		end
		local run_symbol_code_lengths = code_lengths_from_counts(run_symbol_counts, CODE_LENGTH_SYMBOL_COUNT, MAX_CODE_LENGTH_CODE_LENGTH)
		local run_symbol_codes, code_length_count = codes_from_lengths(run_symbol_code_lengths, CODE_LENGTH_SYMBOL_COUNT), 4
		for order_index, symbol in ipairs(CODE_LENGTH_ORDER) do
			if run_symbol_code_lengths:get(symbol) > 0 then code_length_count = max(code_length_count, order_index) end
		end
		write_bits(is_last and 1 or 0, 1)
		write_bits(2, 2)
		write_bits(literal_count - 257, 5)
		write_bits(distance_count - 1, 5)
		write_bits(code_length_count - 4, 4)
		for order_index, symbol in ipairs(CODE_LENGTH_ORDER) do
			if order_index <= code_length_count then write_bits(run_symbol_code_lengths:get(symbol), 3) end
		end
		for run_index, symbol in ipairs(run_symbols) do
			write_bits(run_symbol_codes:get(symbol), run_symbol_code_lengths:get(symbol))
			write_bits(run_extra_values[run_index] or 0, symbol == 16 and 2 or symbol == 17 and 3 or symbol == 18 and 7 or 0)
		end
	end

	local function deflate_chunk(data, is_last)
		--: is(data, String); is(is_last, Boolean)
		--: returns(String)
		local size = #data
		-- The tokens to write. For a match, match_lengths has its length and literals_or_distances its distance. For a literal, they are 0 and
		-- the byte.
		local token_count, match_lengths, literals_or_distances = 0, new_integers(size + 1), new_integers(size + 1)
		local literal_counts, distance_counts = new_integers(LITERAL_SYMBOL_COUNT), new_integers(DISTANCE_SYMBOL_COUNT)
		-- latest_positions: By a hash of three bytes, the last position where they occur, from 1, or 0.
		-- previous_positions: By position, the previous one with the same hash.
		local latest_positions, previous_positions = new_integers(WINDOW_SIZE), new_integers(size + 1)
		local function increment(symbol_counts, symbol)
			--: is(symbol_counts, Int32s); is(symbol, Number)
			--: returns()
			symbol_counts:set(symbol, symbol_counts:get(symbol) + 1)
		end
		local function get_byte(position)
			--: is(position, Number)
			--: returns(Number)
			return data:byte(position) or 0
		end
		local function index_position(position)
			--: is(position, Number)
			--: returns()
			if position > size - 2 then return end
			local key = (get_byte(position) * 1024 + get_byte(position + 1) * 32 + get_byte(position + 2)) % WINDOW_SIZE
			previous_positions:set(position, latest_positions:get(key))
			latest_positions:set(key, position)
		end
		local function find_longest_match(position)
			--: is(position, Number)
			--: returns(Number, Number)
			local max_length, best_length, best_distance = min(MAX_MATCH_LENGTH, size - position + 1), 0, 0
			if max_length < MIN_MATCH_LENGTH then return 0, 0 end
			local candidate_position = previous_positions:get(position)
			for _ = 1, MAX_CANDIDATES do
				if candidate_position == 0 or position - candidate_position > WINDOW_SIZE then break end
				if get_byte(candidate_position + best_length) == get_byte(position + best_length) then
					local length = 0
					while length < max_length and get_byte(candidate_position + length) == get_byte(position + length) do length = length + 1 end
					if length > best_length then
						best_length, best_distance = length, position - candidate_position
						if best_length >= min(max_length, GOOD_MATCH_LENGTH) then break end
					end
				end
				candidate_position = previous_positions:get(candidate_position)
			end
			return best_length, best_distance
		end
		local position, length, distance = 1, 0, 0
		index_position(1)
		while position <= size do
			-- If a longer match starts at the next position, write this byte as a literal.
			local next_length, next_distance = 0, 0
			index_position(position + 1)
			if length < GOOD_MATCH_LENGTH then next_length, next_distance = find_longest_match(position + 1) end
			if length >= MIN_MATCH_LENGTH and length >= next_length then
				match_lengths:set(token_count, length)
				literals_or_distances:set(token_count, distance)
				increment(literal_counts, length_symbols:get(length))
				increment(distance_counts, find_distance_symbol(distance))
				for skipped_position = position + 2, position + length do index_position(skipped_position) end
				position = position + length
				length, distance = find_longest_match(position)
			else
				literals_or_distances:set(token_count, get_byte(position))
				increment(literal_counts, get_byte(position))
				position, length, distance = position + 1, next_length, next_distance
			end
			token_count = token_count + 1
		end
		increment(literal_counts, END_OF_BLOCK)
		-- The header of a block can't contain fewer than one distance code (section 3.2.7).
		if count_used_symbols(distance_counts, DISTANCE_SYMBOL_COUNT) == 0 then increment(distance_counts, 0) end
		local literal_code_lengths, distance_code_lengths = code_lengths_from_counts(literal_counts, LITERAL_SYMBOL_COUNT, MAX_CODE_LENGTH), code_lengths_from_counts(distance_counts, DISTANCE_SYMBOL_COUNT, MAX_CODE_LENGTH)


		local output_parts, bit_buffer, bit_count = {}, 0, 0
		--: is(output_parts, List(String))
		local function write_bits(value, width)
			--: is(value, Number); is(width, Number)
			--: returns()
			bit_buffer, bit_count = bit_buffer + value * 2 ^ bit_count, bit_count + width
			while bit_count >= 8 do
				output_parts[#output_parts + 1] = string.char(bit_buffer % 256)
				bit_buffer, bit_count = floor(bit_buffer / 256), bit_count - 8
			end
		end
		write_block_header(write_bits, is_last, literal_code_lengths, distance_code_lengths)
		local literal_codes, distance_codes = codes_from_lengths(literal_code_lengths, LITERAL_SYMBOL_COUNT), codes_from_lengths(distance_code_lengths, DISTANCE_SYMBOL_COUNT)
		for token_index = 0, token_count - 1 do
			local match_length, value = match_lengths:get(token_index), literals_or_distances:get(token_index)
			if match_length == 0 then
				write_bits(literal_codes:get(value), literal_code_lengths:get(value))
			else
				local length_symbol, distance_symbol = length_symbols:get(match_length), find_distance_symbol(value)
				write_bits(literal_codes:get(length_symbol), literal_code_lengths:get(length_symbol))
				write_bits(match_length - length_base:get(length_symbol), length_extra:get(length_symbol))
				write_bits(distance_codes:get(distance_symbol), distance_code_lengths:get(distance_symbol))
				write_bits(value - distance_base:get(distance_symbol), distance_extra:get(distance_symbol))
			end
		end
		write_bits(literal_codes:get(END_OF_BLOCK), literal_code_lengths:get(END_OF_BLOCK))
		-- An empty stored block ends at a byte boundary, so the next chunk can be appended (section 3.2.4).
		if not is_last then write_bits(0, 3) end
		if bit_count > 0 then write_bits(0, 8 - bit_count) end
		return table.concat(output_parts) .. (is_last and "" or "\0\0\255\255")
	end

	local function deflate_with_matches_at_one_distance(data, count, distance, pause)
		--: is(data, memories.Bytes); is(count, Number); is(distance, Number); is(pause, Function({}, {}))
		--: returns(String)
		-- Calls on_literal with each byte that isn't part of a match, and on_match with the length of each match.
		local function scan_repetitions(on_literal, on_match)
			--: is(on_literal, Function({ Number }, {})); is(on_match, Function({ Number }, {}))
			--: returns()
			local position, symbols_until_pause = 0, SYMBOLS_BETWEEN_PAUSES
			while position < count do
				symbols_until_pause = symbols_until_pause - 1
				if symbols_until_pause == 0 then
					symbols_until_pause = SYMBOLS_BETWEEN_PAUSES
					pause()
				end
				local length = 0
				if position >= distance then
					local longest = min(MAX_MATCH_LENGTH, count - position)
					while length < longest and data:get(position + length) == data:get(position + length - distance) do length = length + 1 end
				end
				if length >= MIN_MATCH_LENGTH then
					on_match(length)
					position = position + length
				else
					on_literal(data:get(position))
					position = position + 1
				end
			end
		end
		local literal_counts, distance_counts = new_integers(LITERAL_SYMBOL_COUNT), new_integers(DISTANCE_SYMBOL_COUNT)
		local distance_symbol = find_distance_symbol(distance)
		local match_count = 0
		scan_repetitions(function(byte) literal_counts:set(byte, literal_counts:get(byte) + 1) end, function(length)
			local symbol = length_symbols:get(length)
			literal_counts:set(symbol, literal_counts:get(symbol) + 1)
			match_count = match_count + 1
		end)
		literal_counts:set(END_OF_BLOCK, 1)
		-- The header of a block can't contain fewer than one distance code (section 3.2.7).
		distance_counts:set(distance_symbol, max(1, match_count))
		local literal_code_lengths, distance_code_lengths = code_lengths_from_counts(literal_counts, LITERAL_SYMBOL_COUNT, MAX_CODE_LENGTH), code_lengths_from_counts(distance_counts, DISTANCE_SYMBOL_COUNT, MAX_CODE_LENGTH)
		-- A code has at most 15 bits, so no byte of the data takes more than 2, and the header of the block is smaller than 400.
		local output = memory.Bytes(count * 2 + 400)
		local output_size, bit_buffer, bit_count = 0, 0, 0
		local function write_bits(value, width)
			--: is(value, Number); is(width, Number)
			--: returns()
			-- At most 7 bits wait and 15 are added, so they fit into the 32 that the bit operations have.
			bit_buffer, bit_count = bor(bit_buffer, lshift(value, bit_count)), bit_count + width
			while bit_count >= 8 do
				output:set(output_size, band(bit_buffer, 255))
				output_size = output_size + 1
				bit_buffer, bit_count = rshift(bit_buffer, 8), bit_count - 8
			end
		end
		write_block_header(write_bits, true, literal_code_lengths, distance_code_lengths)
		local literal_codes, distance_codes = codes_from_lengths(literal_code_lengths, LITERAL_SYMBOL_COUNT), codes_from_lengths(distance_code_lengths, DISTANCE_SYMBOL_COUNT)
		local function write_symbol(symbol)
			--: is(symbol, Number)
			--: returns()
			write_bits(literal_codes:get(symbol), literal_code_lengths:get(symbol))
		end
		scan_repetitions(write_symbol, function(length)
			local symbol = length_symbols:get(length)
			write_symbol(symbol)
			write_bits(length - length_base:get(symbol), length_extra:get(symbol))
			write_bits(distance_codes:get(distance_symbol), distance_code_lengths:get(distance_symbol))
			write_bits(distance - distance_base:get(distance_symbol), distance_extra:get(distance_symbol))
		end)
		write_symbol(END_OF_BLOCK)
		if bit_count > 0 then write_bits(0, 8 - bit_count) end
		return output:text(0, output_size)
	end

	local function gzip(data)
		--: is(data, String)
		--: returns(String)
		local function uint32_bytes(value)
			--: is(value, Number)
			--: returns(String)
			return string.char(value % 256, floor(value / 256) % 256, floor(value / 65536) % 256, floor(value / 16777216) % 256)
		end
		return "\31\139\8\0\0\0\0\0\0\255" .. deflate_chunk(data, true) .. uint32_bytes(crc32(0, data)) .. uint32_bytes(#data)
	end

	return { gzip = gzip, deflate_chunk = deflate_chunk, deflate_with_matches_at_one_distance = deflate_with_matches_at_one_distance }
end
