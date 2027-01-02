-- Finds spelling errors with Hunspell. It checks each word by itself, so it isn't suitable for source code.
local process_runner = require("commands.process_runner")
local language_assistants = require("writing.language_assistant")
local hunspell_commands = require("commands.made.hunspell")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local command_queue = require("repositories.command_queue")

local M = {}

-- working_directory: Hunspell doesn't read anything there. dictionary_path_without_extension: The path of the ".aff" and ".dic" files.
-- additional_words: Words that are also correct.
--: SpellCheckerOptions = { event_loop = results.EventLoop, program = process_runner.Program, working_directory = path_capabilities.PathCapability, dictionary_path_without_extension = path_capabilities.PathCapability, additional_words = List(String) }

local hunspell = hunspell_commands.itself

function M.create_assistant(options)
	--: is(options, SpellCheckerOptions)
	--: returns(language_assistants.LanguageAssistant)
	local event_loop = options.event_loop
	local queue = command_queue.new({ event_loop = event_loop, program = options.program, working_directory = options.working_directory, environment = {}, is_busy_message = function() return false end })
	local accepted_words = {}
	--: is(accepted_words, Set(String))
	for _, word in ipairs(options.additional_words) do accepted_words[word] = true end
	local open_text = nil
	--: is(open_text, Optional(Function({ language_assistants.TextToOpen }, { language_assistants.OpenText })))
	open_text = function(text_to_open)
		--: is(text_to_open, language_assistants.TextToOpen)
		--: returns(language_assistants.OpenText)
		local is_outdated = false
		local function list_problems(callback)
			--: is(callback, results.ResultCallback(List(language_assistants.TextProblem)))
			--: returns(results.Operation)
			if is_outdated then return results.deliver_later(event_loop, callback, results.failed("this text was changed or closed since")) end
			return command_queue.queued(queue, function(operations, finish)
				--: is(operations, results.OperationSequence); is(finish, results.ResultCallback(List(language_assistants.TextProblem)))
				local line_starts, input_lines, position = {}, {}, 1
				--: is(line_starts, List(Number)); is(input_lines, List(String))
				while true do
					local line_end = text_to_open.content:find("\n", position, true) or #text_to_open.content + 1
					line_starts[#line_starts + 1] = position - 1
					-- In Hunspell's pipe mode, "^" makes the rest of the line text, even if it starts with a command character.
					input_lines[#input_lines + 1] = "^" .. text_to_open.content:sub(position, line_end - 1):gsub("[%z\r]", " ")
					if line_end > #text_to_open.content then break end
					position = line_end + 1
				end
				local command = hunspell.call({ hunspell.a(), hunspell.i("utf-8"), hunspell.raw("-d"), hunspell.path(options.dictionary_path_without_extension) })
				command_queue.ask(queue, operations, command, { has_side_effects = false, input = table.concat(input_lines, "\n") .. "\n", environment = { "LC_ALL=C.UTF-8" } }, finish, function(output)
					local problems, line_number = {}, 1
					--: is(problems, List(language_assistants.TextProblem))
					local result_lines = output:match("^@[^\n]*\n(.*)$")
					if not result_lines then return finish(results.failed("this isn't what Hunspell writes")) end
					for line in result_lines:gmatch("([^\n]*)\n") do
						if line == "" then line_number = line_number + 1
						else
							-- The offset is in bytes and includes the "^".
							local word, character_position, suggestions = line:match("^& (%S+) %d+ (%d+): (.*)$")
							if not word then word, character_position = line:match("^# (%S+) (%d+)$") end
							if word and character_position and not accepted_words[word] then
								local from_byte = (line_starts[line_number] or 0) + (tonumber(character_position) or 1) - 1
								local to_byte = from_byte + #word
								local fixes = {}
								--: is(fixes, List(language_assistants.ProblemFix))
								for suggestion in (suggestions or ""):gmatch("[^,]+") do
									local new_text = suggestion:match("^%s*(.-)$") or ""
									fixes[#fixes + 1] = { title = new_text, file_edits = { { relative_path = text_to_open.relative_path, start_byte = from_byte, end_byte = to_byte, new_text = new_text } } }
								end
								problems[#problems + 1] = { start_byte = from_byte, end_byte = to_byte, diagnostic_severity = "mistake", message = word .. " isn't in the dictionary", list_fixes = function(fixes_callback) return results.deliver_later(event_loop, fixes_callback, results.success(fixes)) end }
							end
						end
					end
					finish(results.success(problems))
				end)
			end, callback)
		end
		return { relative_path = text_to_open.relative_path, content = text_to_open.content, list_problems = list_problems, replace_content = function(content, callback)
			local open_again = open_text
			if is_outdated or not open_again then return results.deliver_later(event_loop, callback, results.failed("this text was changed or closed since")) end
			is_outdated = true
			return results.deliver_later(event_loop, callback, results.success(open_again({ relative_path = text_to_open.relative_path, content = content })))
		end, close = function(callback)
			is_outdated = true
			return results.deliver_later(event_loop, callback, results.success_without_value)
		end, apply_text_edits = nil, complete = nil, find_definitions = nil, find_references = nil, explain = nil, rename = nil }
	end
	return { open = function(text_to_open, callback)
		local open_new_text = open_text
		if not open_new_text then return results.deliver_later(event_loop, callback, results.failed("it's closed")) end
		return results.deliver_later(event_loop, callback, results.success(open_new_text(text_to_open)))
	end, close = function(callback)
		open_text = nil
		return results.deliver_later(event_loop, callback, results.success_without_value)
	end }
end

return M
