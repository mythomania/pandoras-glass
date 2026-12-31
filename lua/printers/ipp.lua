-- ipp_printer(tools, connection) -> a printers.printer.Printer on a net.ipp connection to one printer.
--
-- A printer says by itself neither that a job is done nor what became of it, so it is asked. If it doesn't answer for GIVEN_UP_MS, or doesn't know
-- the job any more, what became of it is unclear. Some printers tell how many pages are done only afterwards, or never.
local json = require("web.json")
local outcomes = require("services.results_from_responses")
local printers = require("printers.printer")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

--: local Fields = schema.Fields
--: local Steps = results.OperationSequence

local ASK_AGAIN_MS, GIVEN_UP_MS = 1000, 120000
-- job-name is a name(MAX), which is 255 bytes (RFC 8011, 5.1.3).
local MOST_TITLE = 255
local SIDES = { ["one-sided"] = "one side", ["two-sided-long-edge"] = "both sides, turned at the long edge", ["two-sided-short-edge"] = "both sides, turned at the short edge" }
--: is(SIDES, Map(String, printers.Side))
local STATES = { pending = "waiting", ["pending-held"] = "held", processing = "printing", ["processing-stopped"] = "stopped" }
--: is(STATES, Map(String, printers.State))
-- Where paper is taken from by itself: that isn't a choice, but none.
local NO_TRAY = "auto"
-- What x-dimension and y-dimension count in, 1/100 mm.
local PER_MM = 100
--: Known = { choices = printers.Choices, papers = Map(String, String), trays = Map(String, String), sides = Map(String, String) }

local function text_list(list)
	--: is(list, List(String))
	--: returns(json.Json)
	local items = {}
	--: is(items, List(json.Json))
	for i, one in ipairs(list) do items[i] = one end
	return { discriminator = "list", items = items }
end
local function texts(value)
	--: is(value, Optional(json.Json))
	--: returns(List(String))
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(schema.items_from_json(value) or {}) do
		local text = schema.text_from_json(one)
		if text and text ~= "none" then all[#all + 1] = text end
	end
	return all
end
-- The names of sizes say them (PWG 5101.1, 5): "iso_a4_210x297mm", "na_letter_8.5x11in".
local function paper_of(keyword)
	--: is(keyword, String)
	--: returns(Optional(printers.Paper))
	local name, width, height, unit = keyword:match("^%w+_([^_]+)_([%d.]+)x([%d.]+)(%a+)$")
	if keyword:find("^custom_") or not name or not width or not height then return nil end
	local function to_mm(text)
		--: is(text, String)
		--: returns(Number)
		return math.floor((tonumber(text) or 0) * (unit == "in" and 25.4 or 1) * PER_MM + 0.5) / PER_MM
	end
	return { name = name:gsub("%-", " "):gsub("^a(%d)", "A%1"), width_mm = to_mm(width), height_mm = to_mm(height), is_there = nil }
end
-- "media-empty-error": what it is, and how bad.
local function readable(keyword)
	--: is(keyword, String)
	--: returns(String)
	return (keyword:gsub("%-error$", ""):gsub("%-warning$", ""):gsub("%-report$", ""):gsub("%-", " "))
end

return function(tools, connection)
	--: is(tools, results.EventLoop)
	--: is(connection, services.Connection)
	-- next_(the first of what the answer has in this group)
	local function ask(steps, name, arguments, group, is_change, fail, next_)
		--: is(steps, Steps)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(group, String)
		--: is(is_change, Boolean)
		--: is(fail, Function({ services.CallOutcome }, {}))
		--: is(next_, Function({ Fields }, {}))
		--: returns()
		steps.set_current_operation(connection.call(name, arguments, { on_ended = function(outcome)
			if outcome.discriminator ~= "answer" then return fail(outcome) end
			local answer = schema.fields_from_json(outcome.value)
			local all = schema.items_from_json(answer and answer[group])
			next_(schema.fields_from_json(all and all[1]) or {})
		end }))
	end

	local function id_of(paper)
		--: is(paper, printers.Paper)
		--: returns(String)
		return ("%s %s %s"):format(paper.name, paper.width_mm, paper.height_mm)
	end
	-- What can be chosen, and how the printer calls it.
	local function find(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Known }, {}))
		--: returns()
		ask(steps, "Get-Printer-Attributes", { ["requested-attributes"] = text_list({ "copies-supported", "sides-supported", "media-supported", "media-ready", "media-source-supported", "page-ranges-supported" }) }, "printer-attributes", false,
			function(outcome) fail(outcomes.error_result_from_outcome(outcome, false)) end, function(about)
				local copies, ready, is_known = schema.fields_from_json(about["copies-supported"]), {}, false
				--: is(ready, Set(String))
				local known = { choices = { most_copies = schema.number_from_json(copies and copies.to) or 1, sides = {}, papers = {}, trays = {}, can_choose_pages = about["page-ranges-supported"] == true }, papers = {}, trays = {}, sides = {} }
				--: is(known, Known)
				local choices = known.choices
				for _, one in ipairs(texts(about["media-ready"])) do ready[one], is_known = true, true end
				for _, one in ipairs(texts(about["sides-supported"])) do
					local side = SIDES[one]
					if side then choices.sides[#choices.sides + 1], known.sides[side] = side, one end
				end
				for _, one in ipairs(texts(about["media-supported"])) do
					local paper = paper_of(one)
					if paper and not known.papers[id_of(paper)] then
						if is_known then paper.is_there = ready[one] == true end
						choices.papers[#choices.papers + 1], known.papers[id_of(paper)] = paper, one
					end
				end
				for _, one in ipairs(texts(about["media-source-supported"])) do
					local tray = { name = readable(one) } --: is(tray, printers.Tray)
					if one ~= NO_TRAY then choices.trays[#choices.trays + 1], known.trays[tray.name] = tray, one end
				end
				next_(known)
			end)
	end
	-- What a job is to ask for.
	local function wishes(document, known)
		--: is(document, printers.Pdf)
		--: is(known, Known)
		--: returns(Fields)
		local asks, paper, tray, sides, pages = {}, document.paper, document.tray, document.sides, document.pages
		--: is(asks, Fields)
		if document.copies then asks.copies = document.copies end
		if sides then asks.sides = known.sides[sides] end
		if tray then
			-- `media` and `media-col` exclude each other (PWG 5100.3, 3.13).
			local own = { ["media-source"] = known.trays[tray.name] }
			--: is(own, Fields)
			if paper then own["media-size"] = { discriminator = "object", fields = { ["x-dimension"] = math.floor(paper.width_mm * PER_MM + 0.5), ["y-dimension"] = math.floor(paper.height_mm * PER_MM + 0.5) } } end
			asks["media-col"] = { discriminator = "object", fields = own }
		elseif paper then asks.media = known.papers[id_of(paper)] end
		if pages then
			local items = {}
			--: is(items, List(json.Json))
			for i, one in ipairs(pages) do items[i] = { discriminator = "object", fields = { from = one.first, to = one.last } } end
			asks["page-ranges"] = { discriminator = "list", items = items }
		end
		return asks
	end
	local function cancel_job(id, told)
		--: is(id, Number)
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		return connection.call("Cancel-Job", { ["job-id"] = id }, { on_ended = function(outcome)
			if outcome.discriminator == "answer" then told(results.success_without_value) else told(outcomes.error_result_from_outcome(outcome, true)) end
		end })
	end

	return { find_choices = function(told)
		local steps = results.create_operation_sequence()
		find(steps, told, function(known) told(results.success(known.choices)) end)
		return steps.operation
	end, list_jobs = function(told)
		--: is(told, results.ResultCallback(List(printers.Job)))
		return connection.call("Get-Jobs", { ["which-jobs"] = "not-completed", ["requested-attributes"] = text_list({ "job-id", "job-name", "job-state", "job-originating-user-name" }) }, { on_ended = function(outcome)
			if outcome.discriminator ~= "answer" then return told(outcomes.error_result_from_outcome(outcome, false)) end
			local answer, all = schema.fields_from_json(outcome.value), {}
			--: is(all, List(printers.Job))
			for _, one in ipairs(schema.items_from_json(answer and answer["job-attributes"]) or {}) do
				local job = schema.fields_from_json(one) or {}
				--: is(job, Fields)
				local id, state = schema.number_from_json(job["job-id"]), STATES[schema.text_from_json(job["job-state"]) or ""]
				if id and state then
					all[#all + 1] = { title = schema.text_from_json(job["job-name"]) or "", owner_name = schema.text_from_json(job["job-originating-user-name"]), state = state, cancel = function(own) return cancel_job(id, own) end }
				end
			end
			told(results.success(all))
		end })
	end, print_pdf = function(document, told)
		--: is(document, printers.Pdf)
		--: is(told, results.ResultCallback(results.NoValue))
		-- What is on its way can't be taken back before the printer says what it calls the job. So stop() doesn't pass that on.
		local own_steps, is_sent, is_stopped, cancel = results.create_operation_sequence_with_progress(), false, false, nil
		--: is(cancel, Optional(Function({}, {})))
		local function watch(id)
			--: is(id, Number)
			--: returns()
			local is_over, is_canceling, last_heard, looking = false, false, tools.now_ms(), results.create_operation_sequence()
			local function tell(result)
				--: is(result, results.Result(results.NoValue))
				--: returns()
				if is_over then return end
				is_over = true
				told(result)
			end
			local function take_back()
				if is_canceling then return end
				is_canceling = true
				-- What became of the job is what `look` hears, also if it was done already.
				ask(results.create_operation_sequence(), "Cancel-Job", { ["job-id"] = id }, "job-attributes", true, function(outcome) is_canceling = outcome.discriminator == "refused" end, function() end)
			end
			local function look()
				--: returns()
				if is_over then return end
				local function again() tools.schedule(look, tools.now_ms() + ASK_AGAIN_MS) end
				ask(looking, "Get-Job-Attributes", { ["job-id"] = id, ["requested-attributes"] = text_list({ "job-state", "job-state-reasons", "job-impressions", "job-impressions-completed" }) }, "job-attributes", false, function(outcome)
					if outcome.discriminator == "refused" then return tell({ discriminator = "unclear", error_message = "the printer doesn't tell what became of it: " .. outcome.error_message }) end
					if tools.now_ms() - last_heard > GIVEN_UP_MS then return tell({ discriminator = "unclear", error_message = "the printer has it, but doesn't answer any more" }) end
					again()
				end, function(job)
					last_heard = tools.now_ms()
					local state, reasons = schema.text_from_json(job["job-state"]), {}
					--: is(reasons, List(String))
					for i, one in ipairs(texts(job["job-state-reasons"])) do reasons[i] = readable(one) end
					local pages, all_pages = schema.number_from_json(job["job-impressions-completed"]), schema.number_from_json(job["job-impressions"])
					if pages and pages > 0 and not is_over then own_steps.report_progress({ completed_count = pages, total_count = all_pages and all_pages > 0 and all_pages or nil, unit = "pages" }) end
					local why = #reasons > 0 and table.concat(reasons, ", ") or "the printer has given it up"
					if state == "completed" then
						tell(results.success_without_value)
					elseif state == "canceled" then
						if is_stopped then tell({ discriminator = "stopped" }) else tell(results.failed(why)) end
					elseif state == "aborted" then tell(results.failed(why))
					elseif state then
						if is_stopped then take_back() end
						again()
					else tell({ discriminator = "unclear", error_message = "the printer doesn't tell what became of it" }) end
				end)
			end
			cancel = take_back
			if is_stopped then take_back() end
			look()
		end
		find(own_steps, told, function(known)
			local problem = printers.problem_of_pdf(document, known.choices)
			if problem then return told(results.failed(problem)) end
			-- Fidelity: rather nothing than something else (RFC 8011, 4.2.1.1).
			local arguments = { ["job-name"] = printers.shortened(document.title, MOST_TITLE), ["document-format"] = "application/pdf", ["ipp-attribute-fidelity"] = true,
				["job-attributes"] = { discriminator = "object", fields = wishes(document, known) }, document = document.content }
			--: is(arguments, services.Arguments)
			is_sent = true
			ask(own_steps, "Print-Job", arguments, "job-attributes", true, function(outcome) told(outcomes.error_result_from_outcome(outcome, true)) end, function(job)
				local id = schema.number_from_json(job["job-id"])
				if not id then return told(outcomes.error_result_for_invalid_response(true)) end
				watch(id)
			end)
		end)
		return { subscribe_to_progress = own_steps.operation.subscribe_to_progress, stop = function()
			if is_stopped then return end
			is_stopped = true
			if not is_sent then return own_steps.operation.cancel() end
			local own = cancel
			if own then own() end
		end }
	end, list_problems = function(told)
		local steps = results.create_operation_sequence()
		ask(steps, "Get-Printer-Attributes", { ["requested-attributes"] = text_list({ "printer-state-reasons" }) }, "printer-attributes", false,
			function(outcome) told(outcomes.error_result_from_outcome(outcome, false)) end, function(about)
				local all = {}
				--: is(all, List(String))
				for i, one in ipairs(texts(about["printer-state-reasons"])) do all[i] = readable(one) end
				told(results.success(all))
			end)
		return steps.operation
	end }
end
