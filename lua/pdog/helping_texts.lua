-- Helps with the texts of other devices (pdog.text_helping) on this computer.
--
--   helping_texts(get_assistant, tools) -> a TextHelping. get_assistant(name) -> a LanguageAssistant for a file with this name, or nil. It must read nothing that the text only names, as the text is the device's. tools: of results
local language_assistants = require("writing.language_assistant")
local results = require("results")
local short_markdown = require("documents.short_markdown")
local text_helping = require("pdog.text_helping")

-- Of one text (bytes), and of what is told about it.
local LONGEST, MOST, MOST_ABOUT = 2 ^ 20, 500, 1200
-- So many are answered at once; after LONGEST_MS nothing more comes, and whoever is too many asks again after AGAIN_MS.
local MOST_AT_ONCE, LONGEST_MS, AGAIN_MS = 4, 10000, 1000

return function(get_assistant, tools)
	--: is(get_assistant, Function({ String }, { Optional(language_assistants.LanguageAssistant) })); is(tools, results.EventLoop)
	local count = 0

	local function choices_of(all)
		--: is(all, List(text_helping.Choice))
		--: returns(results.Result(text_helping.Choices))
		local new = { choices = all } --: is(new, text_helping.Choices)
		return results.success(new)
	end
	local function read(about)
		--: is(about, String)
		--: returns(List(text_helping.Part))
		local out = {} --: is(out, List(text_helping.Part))
		for i, one in ipairs(short_markdown.parse_flat_blocks(about, MOST_ABOUT)) do
			local runs = {} --: is(runs, List(text_helping.Run))
			for j, run in ipairs(one.runs) do runs[j] = { text = run.text, how = run.text_style } end
			out[i] = { kind = one.block_type, depth = one.depth, sign = one.list_marker, runs = runs }
		end
		return out
	end
	local function explained(about)
		--: is(about, String)
		--: returns(results.Result(text_helping.Explanation))
		local new = { about = read(about) } --: is(new, text_helping.Explanation)
		return results.success(new)
	end

	-- Opens the text, lets `ask` tell something about it, and closes it.
	local function with(name, content, told, ask)
		--: is(name, String); is(content, String); is(told, results.ResultCallback(T)); is(ask, Function({ language_assistants.OpenText, results.ResultCallback(T) }, { results.Operation }))
		--: returns(results.Operation)
		if #content > LONGEST then return results.deliver_later(tools, told, results.failed("The file is too large.")) end
		if count >= MOST_AT_ONCE then return results.deliver_later(tools, told, { discriminator = "not now", error_message = "Too many files are being checked.", retry_after_ms = AGAIN_MS }) end
		local assistant = get_assistant(name)
		if not assistant then return results.deliver_later(tools, told, results.failed("No language support for this file type.")) end
		count = count + 1
		local is_over, running = false, nil --: is(running, Optional(results.Operation))
		local too_long
		local function finish(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over, count = true, count - 1
			tools.schedule(too_long, nil)
			if running then running.cancel() end
			assistant.close(function() end)
			told(result)
		end
		--: is(finish, results.ResultCallback(T))
		function too_long()
			--: returns()
			finish(results.failed("Timed out."))
		end
		tools.schedule(too_long, tools.now_ms() + LONGEST_MS)
		local opening = assistant.open({ relative_path = name, content = content }, function(opened)
			if is_over then return end
			if opened.discriminator ~= "done" then return finish(results.failed("Can't read the file.")) end
			running = ask(opened.value, finish)
		end)
		if not is_over and not running then running = opening end
		return { cancel = function() finish({ discriminator = "stopped" }) end }
	end

	-- Changes in other files are for who can open those.
	local function changes_in(name, all)
		--: is(name, String); is(all, List(language_assistants.FileEdit))
		--: returns(Optional(List(text_helping.Change)))
		local out = {} --: is(out, List(text_helping.Change))
		for i, one in ipairs(all) do
			if one.relative_path ~= name then return nil end
			out[i] = { from_byte = one.start_byte, to_byte = one.end_byte, text = one.new_text }
		end
		table.sort(out, function(a, b) return a.from_byte < b.from_byte end)
		return out
	end

	local function list_problems(what, told)
		--: is(what, text_helping.NewText); is(told, results.ResultCallback(text_helping.Problems))
		--: returns(results.Operation)
		return with(what.name, what.text, told, function(text, told_one) return text.list_problems(function(result)
			if result.discriminator ~= "done" then return told_one(results.failed("Can't list the problems.")) end
			local out = {} --: is(out, List(text_helping.Problem))
			for i, one in ipairs(result.value) do
				if i > MOST then break end
				out[i] = { from_byte = one.start_byte, to_byte = one.end_byte, kind = one.diagnostic_severity, message = one.message }
			end
			local new = { problems = out } --: is(new, text_helping.Problems)
			told_one(results.success(new))
		end) end)
	end

	local function list_fixes(place, told)
		--: is(place, text_helping.Place); is(told, results.ResultCallback(text_helping.Choices))
		--: returns(results.Operation)
		return with(place.name, place.text, told, function(text, told_one)
			local current, is_stopped = nil, false --: is(current, Optional(results.Operation))
			current = text.list_problems(function(result)
				if result.discriminator ~= "done" then return told_one(results.failed("Can't list the problems.")) end
				local here, out = {}, {} --: is(here, List(language_assistants.TextProblem)); is(out, List(text_helping.Choice))
				for _, one in ipairs(result.value) do
					if one.start_byte <= place.at_byte and place.at_byte <= one.end_byte then here[#here + 1] = one end
				end
				local function next_(i)
					--: is(i, Number)
					--: returns()
					local one = here[i]
					if is_stopped then return end
					if not one or #out >= MOST then return told_one(choices_of(out)) end
					current = one.list_fixes(function(fixes)
						if fixes.discriminator == "done" then
							for _, fix in ipairs(fixes.value) do
								local changes = changes_in(place.name, fix.file_edits)
								if changes then out[#out + 1] = { label = fix.title, about = {}, changes = changes } end
							end
						else end
						next_(i + 1)
					end)
				end
				next_(1)
			end)
			return { cancel = function()
				is_stopped = true
				if current then current.cancel() end
			end }
		end)
	end

	local function complete(place, told)
		--: is(place, text_helping.Place); is(told, results.ResultCallback(text_helping.Choices))
		--: returns(results.Operation)
		return with(place.name, place.text, told, function(text, told_one)
			local ask = text.complete
			if not ask then return results.deliver_later(tools, told_one, choices_of({})) end
			return ask(place.at_byte, function(result)
				if result.discriminator ~= "done" then return told_one(results.failed("No suggestions.")) end
				local out = {} --: is(out, List(text_helping.Choice))
				for _, one in ipairs(result.value) do
					if #out >= MOST then break end
					local changes = changes_in(place.name, one.file_edits)
					if changes then out[#out + 1] = { label = one.label, about = read(one.explanation or ""), changes = changes } end
				end
				told_one(choices_of(out))
			end)
		end)
	end

	local function explain(place, told)
		--: is(place, text_helping.Place); is(told, results.ResultCallback(text_helping.Explanation))
		--: returns(results.Operation)
		return with(place.name, place.text, told, function(text, told_one)
			local ask = text.explain
			if not ask then return results.deliver_later(tools, told_one, explained("")) end
			return ask(place.at_byte, function(result)
				if result.discriminator == "done" then told_one(explained(result.value)) else told_one(results.failed("No explanation.")) end
			end)
		end)
	end

	local own = { list_problems = list_problems, list_fixes = list_fixes, complete = complete, explain = explain } --: is(own, text_helping.TextHelping)
	return own
end
