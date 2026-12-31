-- Spelling, by Hunspell.
--
--   hunspell.helper({ tools, program, place, dictionary, words }) -> a helper.Helper. place: where it runs; it needs nothing there
--     dictionary: the files of the language, as a place without ".aff" and ".dic". words: more that are right, for this Helper alone
--
-- It knows words, and nothing else: no grammar, and in a program's text most is wrong. What the fixes of a word are is found with the word itself.
local commands = require("commands.process_runner")
local helpers = require("writing.language_assistant")
local made = require("commands.made.hunspell")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")

local M = {}

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, dictionary = places.PathCapability, words = List(String) }

local hunspell = made.itself

function M.helper(options)
	--: is(options, Options)
	--: returns(helpers.LanguageAssistant)
	local tools = options.tools
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = {}, is_busy_message = function() return false end })
	local known = {}
	--: is(known, Set(String))
	for _, word in ipairs(options.words) do known[word] = true end
	local open_text = nil
	--: is(open_text, Optional(Function({ helpers.NewText }, { helpers.OpenText })))
	open_text = function(new)
		--: is(new, helpers.NewText)
		--: returns(helpers.OpenText)
		local is_old = false
		local function list_problems(told)
			--: is(told, results.ResultCallback(List(helpers.Problem)))
			--: returns(results.Operation)
			if is_old then return results.deliver_later(tools, told, results.failed("this text was changed or closed since")) end
			return running.queued(runner, function(steps, done)
				--: is(steps, results.OperationSequence); is(done, results.ResultCallback(List(helpers.Problem)))
				local starts, lines, at = {}, {}, 1
				--: is(starts, List(Number)); is(lines, List(String))
				while true do
					local ends = new.content:find("\n", at, true) or #new.content + 1
					starts[#starts + 1] = at - 1
					-- "^": what follows is a text, whatever it begins with.
					lines[#lines + 1] = "^" .. new.content:sub(at, ends - 1):gsub("[%z\r]", " ")
					if ends > #new.content then break end
					at = ends + 1
				end
				local call = hunspell.call({ hunspell.a(), hunspell.i("utf-8"), hunspell.raw("-d"), hunspell.path(options.dictionary) })
				running.ask(runner, steps, call, { has_side_effects = false, input = table.concat(lines, "\n") .. "\n", environment = { "LC_ALL=C.UTF-8" } }, done, function(output)
					local all, line_number = {}, 1
					--: is(all, List(helpers.Problem))
					local rest = output:match("^@[^\n]*\n(.*)$")
					if not rest then return done(results.failed("this isn't what Hunspell writes")) end
					for line in rest:gmatch("([^\n]*)\n") do
						if line == "" then line_number = line_number + 1
						else
							-- Where it is it counts in bytes, with the "^".
							local word, where, suggested = line:match("^& (%S+) %d+ (%d+): (.*)$")
							if not word then word, where = line:match("^# (%S+) (%d+)$") end
							if word and where and not known[word] then
								local from_byte = (starts[line_number] or 0) + (tonumber(where) or 1) - 1
								local to_byte = from_byte + #word
								local fixes = {}
								--: is(fixes, List(helpers.Fix))
								for one in (suggested or ""):gmatch("[^,]+") do
									local text = one:match("^%s*(.-)$") or ""
									fixes[#fixes + 1] = { title = text, changes = { { name = new.name, from_byte = from_byte, to_byte = to_byte, text = text } } }
								end
								all[#all + 1] = { from_byte = from_byte, to_byte = to_byte, diagnostic_severity = "mistake", message = word .. " isn't in the dictionary", list_fixes = function(heard) return results.deliver_later(tools, heard, results.success(fixes)) end }
							end
						end
					end
					done(results.success(all))
				end)
			end, told)
		end
		return { name = new.name, content = new.content, list_problems = list_problems, change = function(content, told)
			local again = open_text
			if is_old or not again then return results.deliver_later(tools, told, results.failed("this text was changed or closed since")) end
			is_old = true
			return results.deliver_later(tools, told, results.success(again({ name = new.name, content = content })))
		end, close = function(told)
			is_old = true
			return results.deliver_later(tools, told, results.success_without_value)
		end, edit = nil, complete = nil, find_definitions = nil, find_uses = nil, explain = nil, rename = nil }
	end
	return { open = function(new, told)
		local go = open_text
		if not go then return results.deliver_later(tools, told, results.failed("it's closed")) end
		return results.deliver_later(tools, told, results.success(go(new)))
	end, close = function(told)
		open_text = nil
		return results.deliver_later(tools, told, results.success_without_value)
	end }
end

return M
