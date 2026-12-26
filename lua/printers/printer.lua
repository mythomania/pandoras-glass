-- What makes something to look at of a document, whether of paper or not.
--
--   Printer:
--     print_pdf(document, told): done once all of it is printed, not when it was only accepted. That can take as long as somebody needs to put in
--       paper. If it's anything else, some pages can be there. Stopping it takes it back, also from a printer that has it already
--     list_problems(told): what somebody has to see to, in words for people, such as "media empty". Nothing in it: no problem is known. If it can't
--       be asked at all, that's told as with everything
--   Document: title: for people, who find it by that among others. It can be shortened or changed where it doesn't fit
--
--   printer.problem_of_document(document) -> why that can't be printed anywhere, or nil. For impls
local results = require("results")

local M = {}

--: Document = { title = String, pdf = String }
--: Printer = { print_pdf = Function({ Document, results.Told(results.Nothing) }, { results.Running }), list_problems = Function({ results.Told(List(String)) }, { results.Running }) }

function M.problem_of_document(document)
	--: is(document, Document)
	-- Some viewers take a header that comes later, but not every printer does (ISO 32000-1, 7.5.2 and its annex H).
	if document.pdf:sub(1, 5) ~= "%PDF-" then return "this isn't a PDF" end
	return nil
end
--: is_function(M.problem_of_document, { Document }, { Optional(String) })

-- At most that many bytes, without a part of a character at its end.
function M.shortened(title, most)
	--: is(title, String)
	--: is(most, Number)
	if #title <= most then return title end
	local last = most
	while last > 0 and (title:byte(last + 1) or 0) >= 128 and (title:byte(last + 1) or 0) < 192 do last = last - 1 end
	return title:sub(1, last)
end
--: is_function(M.shortened, { String, Number }, { String })

return M
