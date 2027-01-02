-- The sandboxed process of writing.tree_sitter_highlighter, started by sandboxed_process.process. A text or a grammar could take it over,
-- so the other process validates its answers.
--
-- The input for each request is written to its file before the request. The first request has to be "names". Before it, the file contains
-- the languages: a line with their count and the size of the lines that follow, then seven lines for each language, and then all queries.
-- The seven lines are the path of the library, its function, 1 if it comes with the app, 1 if the first pattern wins, the names that texts
-- use for the language with spaces around each, and the sizes of the highlight query and the injection query (0: there is none). The first
-- language is that of the text.
--
-- The requests, their numbers and those of the answer:
--   "names": language -> size, number, error, error in the injection query. Writes the highlight names, each followed by a zero byte.
--     size is negative if the language can't be used. number identifies the language in the ranges. An error is the position (from 1) of a
--     syntax error in the query, which isn't used then, or 0.
--   "text": size -> nothing. The file contains the text.
--   "find": edit count, size, start byte, end byte -> count, length. The file contains the edits in the format of colors_edit (colors.h).
--     Writes the ranges in the format of colors_find, followed by length bytes in the format of colors_missing: the names of languages in
--     the text that the process doesn't have.
local c_colors = require("c.colors")
local child = require("sandboxed_process.child")
local memories = require("bind.memory")

--: System = child.ModulePlatform({ colors = c_colors.Library })
--: RequestedLanguage = { library_path = String, function_name = String, is_shipped = Boolean, first_pattern_wins = Number, alias_text = String, highlight_query_byte_count = Number, injection_query_byte_count = Number }

-- The maximum number of ranges in an answer.
local MAX_RANGE_COUNT = 60000
local MAX_MISSING_NAMES_BYTES = 1024 -- COLORS_MISSING

local function create_prepare_function(sys)
	--: is(sys, System)
	--: returns(child.PrepareRequestHandler)
	local colors, memory = sys.libraries.colors, sys.memory

	local function read_input(file, offset, byte_count)
		--: is(file, child.InputFile); is(offset, Number); is(byte_count, Number)
		--: returns(memories.Bytes)
		local buffer, read_byte_count = memory.Bytes(byte_count), 0
		while read_byte_count < byte_count do
			local count = file.read(offset + read_byte_count, buffer:subarray(read_byte_count, byte_count - read_byte_count))
			if not count or count == 0 then error("something is missing", 0) end
			read_byte_count = read_byte_count + count
		end
		return buffer
	end

	return function()
		local input_file = assert(sys.input_file, "there are no languages")
		local highlighter = colors.colors_new()
		if not highlighter then error("there isn't enough memory", 0) end
		local header, lines_byte_count = "", 0
		repeat
			header = header .. read_input(input_file, #header, 1):text(0, 1)
		until header:sub(-1) == "\n"
		local language_count = tonumber((header:match("^(%d+)")) or "") or 0
		lines_byte_count = tonumber((header:match(" (%d+)")) or "") or 0
		local lines = {} --: is(lines, List(String))
		for line in read_input(input_file, #header, lines_byte_count):text(0, lines_byte_count):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
		local query_offset = #header + lines_byte_count
		local requested_languages, library_path_lines = {}, {}
		--: is(requested_languages, List(RequestedLanguage)); is(library_path_lines, List(String))
		for i = 1, language_count do
			local function get_line(line_index) return lines[(i - 1) * 7 + line_index] or "" end
			requested_languages[i] = { library_path = get_line(1), function_name = get_line(2), is_shipped = get_line(3) == "1", first_pattern_wins = tonumber(get_line(4)) or 0, alias_text = get_line(5), highlight_query_byte_count = tonumber(get_line(6)) or 0, injection_query_byte_count = tonumber(get_line(7)) or 0 }
			library_path_lines[i] = get_line(1) .. "\n"
		end
		-- Loading a library already runs its code, so a library that doesn't come with the app is only loaded if the process could restrict
		-- itself first.
		local is_restricted = colors.colors_shut(table.concat(library_path_lines)) ~= nil
		local language_numbers = {} --: is(language_numbers, Map(Number, Number))
		for i, language in ipairs(requested_languages) do
			if is_restricted or language.is_shipped then language_numbers[i] = colors.colors_language(highlighter, language.library_path, language.function_name, language.alias_text) end
		end
		local are_queries_read, highlight_query_errors, injection_query_errors = false, {}, {}
		--: is(highlight_query_errors, Map(Number, Number)); is(injection_query_errors, Map(Number, Number))
		-- Not done at the start, so that the other process doesn't have to wait for it.
		local function read_queries()
			are_queries_read = true
			for i, language in ipairs(requested_languages) do
				local language_number = language_numbers[i]
				if language_number and language.highlight_query_byte_count > 0 then
					local unsupported_count, error_code = colors.colors_query(highlighter, language_number, 0, language.first_pattern_wins, read_input(input_file, query_offset, language.highlight_query_byte_count))
					highlight_query_errors[i] = not unsupported_count and -(error_code or 0) or 0
				end
				if language_number and language.injection_query_byte_count > 0 then
					local unsupported_count, error_code = colors.colors_query(highlighter, language_number, 1, 0, read_input(input_file, query_offset + language.highlight_query_byte_count, language.injection_query_byte_count))
					injection_query_errors[i] = not unsupported_count and -(error_code or 0) or 0
				end
				query_offset = query_offset + language.highlight_query_byte_count + language.injection_query_byte_count
			end
		end
		local function write_output(bytes, offset)
			--: is(bytes, memories.Bytes); is(offset, Number)
			--: returns()
			if not sys.shared_memory.write(offset, bytes) then error("cannot write", 0) end
		end
		local ranges, missing_names = memory.Bytes(MAX_RANGE_COUNT * 12), memory.Bytes(MAX_MISSING_NAMES_BYTES)

		return function(request_numbers, request_name)
			--: is(request_numbers, List(Number)); is(request_name, String)
			local first_number, second_number, start_byte, end_byte = request_numbers[1] or 0, request_numbers[2] or 0, request_numbers[3] or 0, request_numbers[4] or 0
			if not are_queries_read then read_queries() end
			if request_name == "names" then
				local language_number = language_numbers[first_number]
				if not language_number then return { -1 }, "" end
				local byte_count = colors.colors_names(highlighter, language_number, memory.Bytes(1))
				local buffer = memory.Bytes(math.max(1, byte_count))
				colors.colors_names(highlighter, language_number, buffer)
				write_output(buffer, 0)
				return { byte_count, language_number, highlight_query_errors[first_number] or 0, injection_query_errors[first_number] or 0 }, ""
			elseif request_name == "text" then
				local language_number = language_numbers[1]
				if not language_number then error("its grammar can't be used", 0) end
				if not colors.colors_text(highlighter, language_number, read_input(input_file, 0, first_number)) then error("there isn't enough memory", 0) end
				return {}, ""
			elseif request_name == "find" then
				if first_number > 0 and not colors.colors_edit(highlighter, first_number, read_input(input_file, 0, second_number)) then error("these edits are of another text", 0) end
				if not colors.colors_read(highlighter) then error("it can't be read", 0) end
				local range_count = colors.colors_find(highlighter, start_byte, end_byte, ranges)
				if not range_count then error("there isn't enough memory", 0) end
				if range_count > 0 then write_output(ranges:subarray(0, range_count * 12), 0) end
				local missing_byte_count = colors.colors_missing(highlighter, missing_names) or 0
				if missing_byte_count > 0 then write_output(missing_names:subarray(0, missing_byte_count), range_count * 12) end
				return { range_count, missing_byte_count }, ""
			end
			error("nobody asks that", 0)
		end
	end
end

return create_prepare_function
