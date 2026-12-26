-- What makes something to look at of a document, whether of paper or not.
--
--   Printer:
--     find_choices(told): what can be chosen for a document, as it is now
--     print_pdf(pdf, told): done once all of it is printed, not when it was only accepted. That can take as long as somebody needs to put in
--       paper. If it's anything else, some pages can be there. Stopping it takes it back, also from a printer that has it already. If something is chosen that
--       isn't among the choices, it fails and nothing is printed
--     list_problems(told): what somebody has to see to, in words for people, such as "media empty". Nothing in it: no problem is known. If it can't
--       be asked at all, that's told as with everything
--     list_jobs(told): what isn't printed yet, whoever wants it, the next first. nil where nothing ever waits
--   Pdf: title: for people, who find it by that among others. It can be shortened or changed where it doesn't fit. All others are nil for as the printer
--     usually does it. pages: which ones, in their order, the first is 1
--   Choices: a list is empty if there is no choice: then only nil is possible. most_copies: 1 if there can be only one
--   Paper: is_there: whether somebody has put it in, nil if nobody knows
--   Job: owner_name: who wants it, nil if nobody says so. state: "held": until somebody lets it go; "stopped": it can't go on, see list_problems
--
--   printer.problem_of_pdf(pdf, choices) -> why that can't be printed, or nil. For impls
--   printer.shortened(text, most)
local results = require("results")

local M = {}

--: Side = OneOf("one side", "both sides, turned at the long edge", "both sides, turned at the short edge")
--: State = OneOf("waiting", "held", "printing", "stopped")
--: Paper = { name = String, width_mm = Number, height_mm = Number, is_there = Optional(Boolean) }
--: Tray = { name = String }
--: PageRange = { first = Number, last = Number }
--: Choices = { most_copies = Number, sides = List(Side), papers = List(Paper), trays = List(Tray), can_choose_pages = Boolean }
--: Pdf = { title = String, content = results.Content(String), copies = Optional(Number), sides = Optional(Side), paper = Optional(Paper), tray = Optional(Tray), pages = Optional(List(PageRange)) }
--: Job = { title = String, owner_name = Optional(String), state = State, cancel = results.Idempotent(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: Printer = { find_choices = results.ReadOnly(Function({ results.Told(Choices) }, { results.Running })), print_pdf = Function({ Pdf, results.Told(results.Nothing) }, { results.Running }), list_problems = results.ReadOnly(Function({ results.Told(List(String)) }, { results.Running })), list_jobs = Optional(results.ReadOnly(Function({ results.Told(List(Job)) }, { results.Running }))) }

function M.problem_of_pdf(pdf, choices)
	--: is(pdf, Pdf)
	--: is(choices, Choices)
	-- Some viewers take a header that comes later, but not every printer does (ISO 32000-1, 7.5.2 and its annex H).
	if pdf.content:sub(1, 5) ~= "%PDF-" then return "this isn't a PDF" end
	local copies, sides, paper, tray, pages = pdf.copies or 1, pdf.sides, pdf.paper, pdf.tray, pdf.pages
	if copies < 1 or copies % 1 ~= 0 or copies > choices.most_copies then return ("%s copies aren't possible: at most %d are"):format(copies, choices.most_copies) end
	if sides then
		local is_there = false
		for _, one in ipairs(choices.sides) do is_there = is_there or one == sides end
		if not is_there then return "nobody can choose this here: " .. sides end
	end
	if paper then
		local is_there = false
		for _, one in ipairs(choices.papers) do is_there = is_there or one.name == paper.name and one.width_mm == paper.width_mm and one.height_mm == paper.height_mm end
		if not is_there then return "there is no such paper: " .. paper.name end
	end
	if tray then
		local is_there = false
		for _, one in ipairs(choices.trays) do is_there = is_there or one.name == tray.name end
		if not is_there then return "there is no such tray: " .. tray.name end
	end
	if pages then
		if not choices.can_choose_pages then return "it can only print all pages" end
		local last = 0
		for _, one in ipairs(pages) do
			if one.first <= last or one.last < one.first or one.first % 1 ~= 0 or one.last % 1 ~= 0 then return "the pages have to be in their order, each once" end
			last = one.last
		end
		if last == 0 then return "no page is chosen" end
	end
	return nil
end
--: is_function(M.problem_of_pdf, { Pdf, Choices }, { Optional(String) })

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
