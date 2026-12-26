-- ipp_printer(tools, connection) -> a printers.printer.Printer on a net.ipp connection to one printer.
--
-- A printer says by itself neither that a job is done nor what became of it, so it is asked. If it doesn't answer for GIVEN_UP_MS, or doesn't know
-- the job any more, what became of it is unclear.
local json = require("web.json")
local outcomes = require("services.outcomes")
local printers = require("printers.printer")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")

--: local Fields = schema.Fields
--: local Steps = results.Steps
--: Fail = Function({ results.Trouble }, {})

local ASK_AGAIN_MS, GIVEN_UP_MS = 1000, 120000
-- job-name is a name(MAX), which is 255 bytes (RFC 8011, 5.1.3).
local MOST_TITLE = 255

local function text_list(list)
	--: is(list, List(String))
	local items = {}
	--: is(items, List(json.Json))
	for i, one in ipairs(list) do items[i] = one end
	return { is = "list", items = items }
end
--: is_function(text_list, { List(String) }, { json.Json })
local function texts(value)
	--: is(value, Optional(json.Json))
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(schema.items(value) or {}) do
		local text = schema.text(one)
		if text and text ~= "none" then all[#all + 1] = text end
	end
	return all
end
--: is_function(texts, { Optional(json.Json) }, { List(String) })
-- "media-empty-error": what it is, and how bad.
local function readable(keyword)
	--: is(keyword, String)
	return (keyword:gsub("%-error$", ""):gsub("%-warning$", ""):gsub("%-report$", ""):gsub("%-", " "))
end
--: is_function(readable, { String }, { String })

return function(tools, connection)
	--: is(tools, results.Tools)
	--: is(connection, services.Connection)
	-- next_(the first of what the answer has in this group)
	local function ask(steps, name, arguments, group, is_change, fail, next_)
		--: is(steps, Steps)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(group, String)
		--: is(is_change, Boolean)
		--: is(fail, Function({ services.Outcome }, {}))
		--: is(next_, Function({ Fields }, {}))
		steps.now(connection.call(name, arguments, { ended = function(outcome)
			if outcome.is ~= "answer" then return fail(outcome) end
			local answer = schema.fields(outcome.value)
			local all = schema.items(answer and answer[group])
			next_(schema.fields(all and all[1]) or {})
		end }))
	end

	return { print_pdf = function(document, told)
		--: is(document, printers.Document)
		--: is(told, results.Told(results.Nothing))
		local problem = printers.problem_of_document(document)
		if problem then return results.later(tools, told, results.failed(problem)) end
		-- What is on its way can't be taken back before the printer says what it calls the job. So this isn't handed to `sending`.
		local sending, is_stopped, cancel = results.steps(), false, nil
		--: is(cancel, Optional(Function({}, {})))
		local function watch(id)
			--: is(id, Number)
			local is_over, is_canceling, last_heard, looking = false, false, tools.now_ms(), results.steps()
			local function tell(result)
				--: is(result, results.Result(results.Nothing))
				if is_over then return end
				is_over = true
				told(result)
			end
			local function cancel_job()
				if is_canceling then return end
				is_canceling = true
				-- What became of the job is what `look` hears, also if it was done already.
				ask(results.steps(), "Cancel-Job", { ["job-id"] = id }, "job-attributes", true, function(outcome) is_canceling = outcome.is == "refused" end, function() end)
			end
			local function look()
				if is_over then return end
				local function again() tools.wake(look, tools.now_ms() + ASK_AGAIN_MS) end
				ask(looking, "Get-Job-Attributes", { ["job-id"] = id, ["requested-attributes"] = text_list({ "job-state", "job-state-reasons" }) }, "job-attributes", false, function(outcome)
					if outcome.is == "refused" then return tell({ is = "unclear", why = "the printer doesn't tell what became of it: " .. outcome.why }) end
					if tools.now_ms() - last_heard > GIVEN_UP_MS then return tell({ is = "unclear", why = "the printer has it, but doesn't answer any more" }) end
					again()
				end, function(job)
					last_heard = tools.now_ms()
					local state, reasons = schema.text(job["job-state"]), {}
					--: is(reasons, List(String))
					for i, one in ipairs(texts(job["job-state-reasons"])) do reasons[i] = readable(one) end
					local why = #reasons > 0 and table.concat(reasons, ", ") or "the printer has given it up"
					if state == "completed" then
						tell(results.nothing)
					elseif state == "canceled" then
						if is_stopped then tell({ is = "stopped" }) else tell(results.failed(why)) end
					elseif state == "aborted" then tell(results.failed(why))
					elseif state then
						if is_stopped then cancel_job() end
						again()
					else tell({ is = "unclear", why = "the printer doesn't tell what became of it" }) end
				end)
			end
			--: is_function(look, {}, {})
			cancel = cancel_job
			if is_stopped then cancel_job() end
			look()
		end
		local arguments = { ["job-name"] = printers.shortened(document.title, MOST_TITLE), ["document-format"] = "application/pdf", document = document.pdf }
		--: is(arguments, services.Arguments)
		ask(sending, "Print-Job", arguments, "job-attributes", true, function(outcome) told(outcomes.trouble(outcome, true)) end, function(job)
			local id = schema.number(job["job-id"])
			if not id then return told(outcomes.no_answer(true)) end
			watch(id)
		end)
		return { stop = function()
			if is_stopped then return end
			is_stopped = true
			local own = cancel
			if own then own() end
		end }
	end, list_problems = function(told)
		local steps = results.steps()
		ask(steps, "Get-Printer-Attributes", { ["requested-attributes"] = text_list({ "printer-state-reasons" }) }, "printer-attributes", false,
			function(outcome) told(outcomes.trouble(outcome, false)) end, function(about)
				local all = {}
				--: is(all, List(String))
				for i, one in ipairs(texts(about["printer-state-reasons"])) do all[i] = readable(one) end
				told(results.done(all))
			end)
		return steps.running
	end }
end
