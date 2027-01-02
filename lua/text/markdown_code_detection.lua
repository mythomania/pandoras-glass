-- Whether a place in prose is in code as Markdown writes it, which Typst and plain notes do too: between fences of three or more "`" or "~" at the start of a line, or after
-- an opening "`" on the same line. A code span that goes over several lines isn't recognized, and neither is an indented code block.
local M = {}

-- text_before: all of the text before the place.
function M.is_end_of_text_inside_markdown_code(text_before)
	--: is(text_before, String)
	--: returns(Boolean)
	local last_line_before_place = text_before:match("[^\n]*$") or ""
	local open_code_fence = nil --: is(open_code_fence, Optional(String))
	if text_before:find("```", 1, true) or text_before:find("~~~", 1, true) then
		for line in text_before:gmatch("[^\n]+") do
			local code_fence, text_after_fence = line:match("^ ? ? ?([`~]+)(.*)$")
			if not code_fence or not text_after_fence or #code_fence < 3 or code_fence ~= code_fence:sub(1, 1):rep(#code_fence) then continue end
			if not open_code_fence then
				-- "```a``` b" is a code span and not a fence (CommonMark 0.31, 4.5).
				if code_fence:sub(1, 1) ~= "`" or not text_after_fence:find("`", 1, true) then open_code_fence = code_fence end
			elseif code_fence:sub(1, #open_code_fence) == open_code_fence and not text_after_fence:find("%S") then open_code_fence = nil end
		end
	end
	if open_code_fence then return true end
	-- A span is closed by as many "`" as opened it.
	local open_backtick_run_length = nil --: is(open_backtick_run_length, Optional(Number))
	for backtick_run in last_line_before_place:gmatch("`+") do
		if not open_backtick_run_length then open_backtick_run_length = #backtick_run
		elseif #backtick_run == open_backtick_run_length then open_backtick_run_length = nil end
	end
	return open_backtick_run_length ~= nil
end

return M
