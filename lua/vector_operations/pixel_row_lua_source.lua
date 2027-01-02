-- The Lua source of a generated function on rows of pixels. Both compilers generate it here, so that they accept the same calls
-- and raise the same errors. The source is only made of text from these files and of numbers that pixel_expression_analysis.lua
-- has checked.

local pixel_row_lua_source = {}

local function append_check_of_index(source_lines, index_name, length_name)
	--: is(source_lines, List(String)); is(index_name, String); is(length_name, String)
	--: returns()
	source_lines[#source_lines + 1] = "if type(" .. index_name .. ") ~= 'number' or not (" .. index_name .. " >= 0 and " .. index_name .. " % 1 == 0 and " .. index_name .. " + pixel_count <= " .. length_name .. ") then"
	source_lines[#source_lines + 1] = "error('" .. index_name .. " and pixel_count have to be whole numbers of pixels that are in the memory', 2) end"
end

-- A chunk that returns function(handed_over_names...) -> the operation. The first handed over name has to be
-- find_uint32_memory_address. body_lines: what follows the checks, where destination_start_address, source_start_address and
-- pixel_count are valid and pixel_count isn't 0.
function pixel_row_lua_source.build(handed_over_names, body_lines)
	--: is(handed_over_names, List(String)); is(body_lines, List(String))
	--: returns(String)
	local source_lines = {
		"return function(" .. table.concat(handed_over_names, ", ") .. ")",
		"local type, error = type, error",
		"return function(destination_pixels, destination_first_index, source_pixels, source_first_index, pixel_count)",
		"local destination_address, destination_length, is_destination_writable = find_uint32_memory_address(destination_pixels)",
		"if not destination_address then error('destination_pixels has to be a UInt32s memory', 2) end",
		"if not is_destination_writable then error('destination_pixels can only be read', 2) end",
		"local source_address, source_length = find_uint32_memory_address(source_pixels)",
		"if not source_address then error('source_pixels has to be a UInt32s memory', 2) end",
		-- Machine code gets pixel_count as a signed 32-bit integer.
		"if type(pixel_count) ~= 'number' or not (pixel_count >= 0 and pixel_count <= 2147483647 and pixel_count % 1 == 0) then error('pixel_count has to be a whole number from 0 to 2147483647', 2) end",
	}
	append_check_of_index(source_lines, "destination_first_index", "destination_length")
	append_check_of_index(source_lines, "source_first_index", "source_length")
	for _, line in ipairs({
		"if pixel_count == 0 then return end",
		"local destination_start_address = destination_address + destination_first_index",
		"local source_start_address = source_address + source_first_index",
		"local distance_in_pixels = destination_start_address - source_start_address",
		"if distance_in_pixels < pixel_count and distance_in_pixels > -pixel_count then error('the pixels of the destination and of the source overlap', 2) end",
	}) do source_lines[#source_lines + 1] = line end
	for _, line in ipairs(body_lines) do source_lines[#source_lines + 1] = line end
	source_lines[#source_lines + 1] = "end"
	source_lines[#source_lines + 1] = "end"
	return table.concat(source_lines, "\n")
end

return pixel_row_lua_source
