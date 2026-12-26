-- Helps with the texts of other devices (everything.text_helping) on this computer.
--
--   helping_texts(helper_of, tools) -> a TextHelping. helper_of(name) -> a Helper for a file with this name, or nil. It must read nothing that the text only names, as the text is the device's. tools: of results
local helpers = require("writing.helper")
local results = require("results")
local short_markdown = require("documents.short_markdown")
local text_helping = require("everything.text_helping")

-- Of one text (bytes), and of what is told about it.
local LONGEST, MOST, MOST_ABOUT = 2 ^ 20, 500, 1200
-- So many are answered at once; after LONGEST_MS nothing more comes, and whoever is too many asks again after AGAIN_MS.
local MOST_AT_ONCE, LONGEST_MS, AGAIN_MS = 4, 10000, 1000

return function(helper_of, tools)
	--: is(helper_of, Function({ String }, { Optional(helpers.Helper) })); is(tools, results.Tools)
	local count = 0

	local function choices_of(all)
		--: is(all, List(text_helping.Choice))
		local new = { choices = all } --: is(new, text_helping.Choices)
		return results.done(new)
	end
	--: is_function(choices_of, { List(text_helping.Choice) }, { results.Result(text_helping.Choices) })
	local function read(about)
		--: is(about, String)
		local out = {} --: is(out, List(text_helping.Part))
		for i, one in ipairs(short_markdown.parts(about, MOST_ABOUT)) do
			local runs = {} --: is(runs, List(text_helping.Run))
			for j, run in ipairs(one.runs) do runs[j] = { text = run.text, how = run.how } end
			out[i] = { kind = one.kind, depth = one.depth, sign = one.sign, runs = runs }
		end
		return out
	end
	--: is_function(read, { String }, { List(text_helping.Part) })
	local function explained(about)
		--: is(about, String)
		local new = { about = read(about) } --: is(new, text_helping.Explanation)
		return results.done(new)
	end
	--: is_function(explained, { String }, { results.Result(text_helping.Explanation) })

	-- Opens the text, lets `ask` tell something about it, and closes it.
	local function with(name, content, told, ask)
		--: is(name, String); is(content, String); is(told, results.Told(T)); is(ask, Function({ helpers.OpenText, results.Told(T) }, { results.Running }))
		if #content > LONGEST then return results.later(tools, told, results.failed("The file is too large.")) end
		if count >= MOST_AT_ONCE then return results.later(tools, told, { is = "not now", why = "Too many files are being checked.", again_in_ms = AGAIN_MS }) end
		local helper = helper_of(name)
		if not helper then return results.later(tools, told, results.failed("Nothing is known about this kind of file.")) end
		count = count + 1
		local is_over, running = false, nil --: is(running, Optional(results.Running))
		local too_long
		local function finish(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over, count = true, count - 1
			tools.wake(too_long, nil)
			if running then running.stop() end
			helper.close(function() end)
			told(result)
		end
		--: is(finish, results.Told(T))
		function too_long() finish(results.failed("It takes too long.")) end
		--: is_function(too_long, {}, {})
		tools.wake(too_long, tools.now_ms() + LONGEST_MS)
		local opening = helper.open({ name = name, content = content }, function(opened)
			if is_over then return end
			if opened.is ~= "done" then return finish(results.failed("The file can't be read.")) end
			running = ask(opened.value, finish)
		end)
		if not is_over and not running then running = opening end
		return { stop = function() finish({ is = "stopped" }) end }
	end
	--: is_function(with, { String, String, results.Told(T), Function({ helpers.OpenText, results.Told(T) }, { results.Running }) }, { results.Running })

	-- Changes in other files are for who can open those.
	local function changes_in(name, all)
		--: is(name, String); is(all, List(helpers.TextChange))
		local out = {} --: is(out, List(text_helping.Change))
		for i, one in ipairs(all) do
			if one.name ~= name then return nil end
			out[i] = { from_byte = one.from_byte, to_byte = one.to_byte, text = one.text }
		end
		table.sort(out, function(a, b) return a.from_byte < b.from_byte end)
		return out
	end
	--: is_function(changes_in, { String, List(helpers.TextChange) }, { Optional(List(text_helping.Change)) })

	local function list_problems(what, told)
		--: is(what, text_helping.NewText); is(told, results.Told(text_helping.Problems))
		return with(what.name, what.text, told, function(text, told_one) return text.list_problems(function(result)
			if result.is ~= "done" then return told_one(results.failed("The problems can't be listed.")) end
			local out = {} --: is(out, List(text_helping.Problem))
			for i, one in ipairs(result.value) do
				if i > MOST then break end
				out[i] = { from_byte = one.from_byte, to_byte = one.to_byte, kind = one.kind, message = one.message }
			end
			local new = { problems = out } --: is(new, text_helping.Problems)
			told_one(results.done(new))
		end) end)
	end
	--: is_function(list_problems, { text_helping.NewText, results.Told(text_helping.Problems) }, { results.Running })

	local function list_fixes(place, told)
		--: is(place, text_helping.Place); is(told, results.Told(text_helping.Choices))
		return with(place.name, place.text, told, function(text, told_one)
			local current, is_stopped = nil, false --: is(current, Optional(results.Running))
			current = text.list_problems(function(result)
				if result.is ~= "done" then return told_one(results.failed("The problems can't be listed.")) end
				local here, out = {}, {} --: is(here, List(helpers.Problem)); is(out, List(text_helping.Choice))
				for _, one in ipairs(result.value) do
					if one.from_byte <= place.at_byte and place.at_byte <= one.to_byte then here[#here + 1] = one end
				end
				local function next_(i)
					--: is(i, Number)
					local one = here[i]
					if is_stopped then return end
					if not one or #out >= MOST then return told_one(choices_of(out)) end
					current = one.list_fixes(function(fixes)
						if fixes.is == "done" then
							for _, fix in ipairs(fixes.value) do
								local changes = changes_in(place.name, fix.changes)
								if changes then out[#out + 1] = { label = fix.title, about = {}, changes = changes } end
							end
						else end
						next_(i + 1)
					end)
				end
				--: is_function(next_, { Number }, {})
				next_(1)
			end)
			return { stop = function()
				is_stopped = true
				if current then current.stop() end
			end }
		end)
	end
	--: is_function(list_fixes, { text_helping.Place, results.Told(text_helping.Choices) }, { results.Running })

	local function complete(place, told)
		--: is(place, text_helping.Place); is(told, results.Told(text_helping.Choices))
		return with(place.name, place.text, told, function(text, told_one)
			local ask = text.complete
			if not ask then return results.later(tools, told_one, choices_of({})) end
			return ask(place.at_byte, function(result)
				if result.is ~= "done" then return told_one(results.failed("There are no suggestions.")) end
				local out = {} --: is(out, List(text_helping.Choice))
				for _, one in ipairs(result.value) do
					if #out >= MOST then break end
					local changes = changes_in(place.name, one.changes)
					if changes then out[#out + 1] = { label = one.label, about = read(one.explanation or ""), changes = changes } end
				end
				told_one(choices_of(out))
			end)
		end)
	end
	--: is_function(complete, { text_helping.Place, results.Told(text_helping.Choices) }, { results.Running })

	local function explain(place, told)
		--: is(place, text_helping.Place); is(told, results.Told(text_helping.Explanation))
		return with(place.name, place.text, told, function(text, told_one)
			local ask = text.explain
			if not ask then return results.later(tools, told_one, explained("")) end
			return ask(place.at_byte, function(result)
				if result.is == "done" then told_one(explained(result.value)) else told_one(results.failed("There's no explanation.")) end
			end)
		end)
	end
	--: is_function(explain, { text_helping.Place, results.Told(text_helping.Explanation) }, { results.Running })

	local own = { list_problems = list_problems, list_fixes = list_fixes, complete = complete, explain = explain } --: is(own, text_helping.TextHelping)
	return own
end
