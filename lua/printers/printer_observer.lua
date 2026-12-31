-- From lua/printers/printer.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local printer = require("printers.printer")
local results = require("results")
local call_observer = require("call_observer")

--: Pdf = { title = String, content = call_observer.ObservedContent, copies = Optional(Number), sides = Optional(printer.Side), paper = Optional(printer.Paper), tray = Optional(printer.Tray), pages = Optional(List(printer.PageRange)) }
--: Job_cancel = { does = "printer.Job.cancel", on = printer.Job, result = Optional(results.Result(results.NoValue)) }
--: Printer_find_choices = { does = "printer.Printer.find_choices", on = printer.Printer, result = Optional(results.Result(printer.Choices)) }
--: Printer_print_pdf = { does = "printer.Printer.print_pdf", on = printer.Printer, given = Pdf, result = Optional(results.Result(results.NoValue)) }
--: Printer_list_problems = { does = "printer.Printer.list_problems", on = printer.Printer, result = Optional(results.Result(List(String))) }
--: Printer_list_jobs = { does = "printer.Printer.list_jobs", on = printer.Printer, result = Optional(results.Result(List(printer.Job))) }
--: Call = OneOf(Job_cancel, Printer_find_choices, Printer_print_pdf, Printer_list_problems, Printer_list_jobs)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "Pdf.content" }, { Boolean })) }
--: Visitor = { Job = Optional(Function({ printer.Job }, {})), Printer = Optional(Function({ printer.Printer }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Job_originals = weak_map() --: is(Job_originals, Map(printer.Job, printer.Job))
local Printer_originals = weak_map() --: is(Printer_originals, Map(printer.Printer, printer.Printer))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Pdf.content")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Side(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Side, printer.Side))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Side(value)
	--: is(value, printer.Side)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.State(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(printer.State, printer.State))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.State(value)
	--: is(value, printer.State)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Paper(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Paper, printer.Paper))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Paper(value)
	--: is(value, printer.Paper)
	--: returns(String)
	return call_observer.format_record("Paper", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("width_mm", call_observer.text_from_number(value.width_mm)) .. call_observer.format_field("height_mm", call_observer.text_from_number(value.height_mm)) .. call_observer.format_field("is_there", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_there)))
end

function kinds.Tray(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Tray, printer.Tray))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Tray(value)
	--: is(value, printer.Tray)
	--: returns(String)
	return call_observer.format_record("Tray", call_observer.format_field("name", call_observer.quote_text(value.name)))
end

function kinds.PageRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(printer.PageRange, printer.PageRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PageRange(value)
	--: is(value, printer.PageRange)
	--: returns(String)
	return call_observer.format_record("PageRange", call_observer.format_field("first", call_observer.text_from_number(value.first)) .. call_observer.format_field("last", call_observer.text_from_number(value.last)))
end

function kinds.Choices(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Choices, printer.Choices))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Choices(value)
	--: is(value, printer.Choices)
	--: returns(String)
	return call_observer.format_record("Choices", call_observer.format_field("most_copies", call_observer.text_from_number(value.most_copies)) .. call_observer.format_field("sides", call_observer.create_list_formatter(texts.Side)(value.sides)) .. call_observer.format_field("papers", call_observer.create_list_formatter(texts.Paper)(value.papers)) .. call_observer.format_field("trays", call_observer.create_list_formatter(texts.Tray)(value.trays)) .. call_observer.format_field("can_choose_pages", call_observer.text_from_boolean(value.can_choose_pages)))
end

function kinds.Pdf(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Pdf, Pdf))
	local function create_observed_value(value)
		--: is(value, printer.Pdf)
		--: returns(Pdf)
		local own = { title = value.title, content = call_observer.create_content_wrapper(keeps(watcher, "Pdf.content")).create_observed_value(value.content), copies = value.copies, sides = value.sides, paper = value.paper, tray = value.tray, pages = value.pages } --: is(own, Pdf)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Pdf(value)
	--: is(value, Pdf)
	--: returns(String)
	return call_observer.format_record("Pdf", call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("copies", call_observer.create_optional_formatter(call_observer.text_from_number)(value.copies)) .. call_observer.format_field("sides", call_observer.create_optional_formatter(texts.Side)(value.sides)) .. call_observer.format_field("paper", call_observer.create_optional_formatter(texts.Paper)(value.paper)) .. call_observer.format_field("tray", call_observer.create_optional_formatter(texts.Tray)(value.tray)) .. call_observer.format_field("pages", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.PageRange))(value.pages)))
end

function kinds.Job(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Job, printer.Job))
	local function unwrap(value)
		--: is(value, printer.Job)
		--: returns(printer.Job)
		return Job_originals[value] or value
	end
	local function wrap(value)
		--: is(value, printer.Job)
		--: returns(printer.Job)
		local own_cancel = value.cancel
		local kept = {} --: is(kept, List(printer.Job))
		local function on() return kept[1] or value end
		local wrapped = {
			title = value.title,
			owner_name = value.owner_name,
			state = value.state,
			cancel = call_observer.wrap_async_function(own_cancel, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "printer.Job.cancel", on = on(), result = result } --: is(call, Job_cancel)
				return call
			end),
		} --: is(wrapped, printer.Job)
		kept[1] = wrapped
		Job_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Job(value)
	--: is(value, printer.Job)
	--: returns(String)
	return call_observer.format_record("Job", call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("owner_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.owner_name)) .. call_observer.format_field("state", texts.State(value.state)))
end
function walks.Job(value, visitor)
	--: is(value, printer.Job)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Job
	if take then take(value) end
end

function kinds.Printer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(printer.Printer, printer.Printer))
	local function unwrap(value)
		--: is(value, printer.Printer)
		--: returns(printer.Printer)
		return Printer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, printer.Printer)
		--: returns(printer.Printer)
		local own_find_choices = value.find_choices
		local own_print_pdf = value.print_pdf
		local own_list_problems = value.list_problems
		local own_list_jobs = value.list_jobs
		local kept = {} --: is(kept, List(printer.Printer))
		local function on() return kept[1] or value end
		local wrapped = {
			find_choices = call_observer.wrap_async_function(own_find_choices, kinds.Choices(watcher), watcher.began, function(result)
				local call = { does = "printer.Printer.find_choices", on = on(), result = result } --: is(call, Printer_find_choices)
				return call
			end),
			print_pdf = function(given, told)
			local given_noted = kinds.Pdf(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_print_pdf(kinds.Pdf(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "printer.Printer.print_pdf", on = on(), given = given_noted, result = result } --: is(call, Printer_print_pdf)
				return call
			end)(told)
		end,
			list_problems = call_observer.wrap_async_function(own_list_problems, call_observer.create_list_wrapper(call_observer.text_wrapper), watcher.began, function(result)
				local call = { does = "printer.Printer.list_problems", on = on(), result = result } --: is(call, Printer_list_problems)
				return call
			end),
			list_jobs = own_list_jobs and call_observer.wrap_async_function(own_list_jobs, call_observer.create_list_wrapper(kinds.Job(watcher)), watcher.began, function(result)
				local call = { does = "printer.Printer.list_jobs", on = on(), result = result } --: is(call, Printer_list_jobs)
				return call
			end) or nil,
		} --: is(wrapped, printer.Printer)
		kept[1] = wrapped
		Printer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Printer(_)
	--: is(_, printer.Printer)
	--: returns(String)
	return "Printer"
end
function walks.Printer(value, visitor)
	--: is(value, printer.Printer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Printer
	if take then take(value) end
end

function M.Job(value, watcher)
	--: is(value, printer.Job)
	--: is(watcher, Watcher)
	--: returns(printer.Job)
	return kinds.Job(watcher).wrap(value)
end

function M.Printer(value, watcher)
	--: is(value, printer.Printer)
	--: is(watcher, Watcher)
	--: returns(printer.Printer)
	return kinds.Printer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "printer.Job.cancel" then
		walks.Job(call.on, visitor)
	elseif call.does == "printer.Printer.find_choices" then
		walks.Printer(call.on, visitor)
	elseif call.does == "printer.Printer.print_pdf" then
		walks.Printer(call.on, visitor)
	elseif call.does == "printer.Printer.list_problems" then
		walks.Printer(call.on, visitor)
	else
		walks.Printer(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Job))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "printer.Job.cancel" then
		return texts.Job(call.on) .. ": cancel()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "printer.Printer.find_choices" then
		return texts.Printer(call.on) .. ": find_choices()" .. call_observer.create_result_formatter(texts.Choices)(call.result)
	elseif call.does == "printer.Printer.print_pdf" then
		return texts.Printer(call.on) .. ": print_pdf(" .. texts.Pdf(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "printer.Printer.list_problems" then
		return texts.Printer(call.on) .. ": list_problems()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(call_observer.quote_text))(call.result)
	else
		return texts.Printer(call.on) .. ": list_jobs()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Job))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
