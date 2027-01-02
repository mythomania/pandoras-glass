-- Reads and writes subtitles in the SubRip format: a number, "00:00:01,500 --> 00:00:03,000", the text, and an empty line.
local videos = require("media.videos")

local M = {}

-- How long the last line is shown if it has no duration.
local LAST_LINE_SECONDS = 5

local function seconds_from_time(hours, minutes, seconds, milliseconds)
	--: is(hours, String); is(minutes, String); is(seconds, String); is(milliseconds, String)
	--: returns(Number)
	return (tonumber(hours) or 0) * 3600 + (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0) + (tonumber(milliseconds) or 0) / 1000
end

-- Removes tags such as <i> and {\an8}. Ignores what isn't in the format.
function M.parse_srt(text)
	--: is(text, String)
	--: returns(List(videos.SubtitleLine))
	local lines, current_line, text_lines = {}, nil, {}
	--: is(lines, List(videos.SubtitleLine))
	--: is(current_line, Optional(videos.SubtitleLine))
	--: is(text_lines, List(String))
	local function finish_line()
		--: returns()
		local finished_line = current_line
		if not finished_line then return end
		-- If there was no empty line before the number of the next subtitle, the number stays part of this one, because it can't be told
		-- apart from text.
		finished_line.text = table.concat(text_lines, "\n"):gsub("<[/%a][^>]*>", ""):gsub("{\\[^}]*}", ""):gsub("%s+$", "")
		lines[#lines + 1], current_line, text_lines = finished_line, nil, {}
	end
	for line in (text:gsub("^\239\187\191", ""):gsub("\r\n?", "\n") .. "\n"):gmatch("([^\n]*)\n") do
		local start_hours, start_minutes, start_whole_seconds, start_milliseconds, end_hours, end_minutes, end_whole_seconds, end_milliseconds = line:match("^%s*(%d+):(%d%d):(%d%d)[,.](%d%d%d)%s*%-%->%s*(%d+):(%d%d):(%d%d)[,.](%d%d%d)")
		if start_hours and start_minutes and start_whole_seconds and start_milliseconds and end_hours and end_minutes and end_whole_seconds and end_milliseconds then
			finish_line()
			local start_seconds = seconds_from_time(start_hours, start_minutes, start_whole_seconds, start_milliseconds)
			current_line, text_lines = { start_seconds = start_seconds, duration_seconds = seconds_from_time(end_hours, end_minutes, end_whole_seconds, end_milliseconds) - start_seconds, text = "" }, {}
		elseif current_line and line ~= "" then text_lines[#text_lines + 1] = line
		elseif current_line then finish_line() end
	end
	finish_line()
	return lines
end

local function format_time(seconds)
	--: is(seconds, Number)
	--: returns(String)
	local total_milliseconds = math.floor(math.max(0, seconds) * 1000 + 0.5)
	return ("%02d:%02d:%02d,%03d"):format(math.floor(total_milliseconds / 3600000), math.floor(total_milliseconds / 60000) % 60, math.floor(total_milliseconds / 1000) % 60, total_milliseconds % 1000)
end

-- A line without a duration is shown until the next one.
function M.serialize_srt(lines)
	--: is(lines, List(videos.SubtitleLine))
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i, line in ipairs(lines) do
		local next_line = lines[i + 1]
		local duration_seconds = line.duration_seconds or next_line and next_line.start_seconds - line.start_seconds or LAST_LINE_SECONDS
		-- An empty line would end the subtitle.
		parts[#parts + 1] = ("%d\n%s --> %s\n%s\n"):format(i, format_time(line.start_seconds), format_time(line.start_seconds + duration_seconds), (line.text:gsub("\r\n?", "\n"):gsub("\n\n+", "\n")))
	end
	return table.concat(parts, "\n")
end

return M
