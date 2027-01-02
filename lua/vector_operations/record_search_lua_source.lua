-- The Lua source of a generated search function. Both compilers generate it here, so that they accept the same calls and raise
-- the same errors. The source is only made of text from these files and of numbers that vector_operation_analysis.lua has checked.

--: local vector_operation_analysis = require("vector_operations.vector_operation_analysis")

local record_search_lua_source = {}

-- A chunk that returns function(handed_over_names...) -> the search function. body_lines: what follows the checks, where
-- records_address, record_count and argument_1 and so on are valid.
function record_search_lua_source.build(analyzed_search, handed_over_names, body_lines)
	--: is(analyzed_search, vector_operation_analysis.AnalyzedRecordSearch); is(handed_over_names, String); is(body_lines, List(String))
	--: returns(String)
	local parameters = { "records", "record_count" }
	for position = 1, #analyzed_search.checked_arguments do parameters[#parameters + 1] = "argument_" .. position end
	local lines = {
		"return function(find_byte_memory_address" .. (handed_over_names == "" and "" or ", " .. handed_over_names) .. ")",
		"local type, error = type, error",
		"return function(" .. table.concat(parameters, ", ") .. ")",
		"local records_address, records_byte_count = find_byte_memory_address(records)",
		"if not records_address then error('records has to be memory of bytes', 2) end",
		"if type(record_count) ~= 'number' or not (record_count >= 0 and record_count % 1 == 0 and record_count * " .. ("%d"):format(analyzed_search.bytes_per_record) .. " <= records_byte_count) then",
		"error('record_count has to be a whole number of records that are in the memory', 2) end",
	}
	for position, argument in ipairs(analyzed_search.checked_arguments) do
		local name = "argument_" .. position
		local least, greatest = ("%d"):format(argument.argument_least_value), ("%d"):format(argument.argument_greatest_value)
		lines[#lines + 1] = "if type(" .. name .. ") ~= 'number' or not (" .. name .. " >= " .. least .. " and " .. name .. " <= " .. greatest .. " and " .. name .. " % 1 == 0) then"
		lines[#lines + 1] = "error('argument " .. position .. " has to be a whole number from " .. least .. " to " .. greatest .. "', 2) end"
	end
	for _, line in ipairs(body_lines) do lines[#lines + 1] = line end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

return record_search_lua_source
