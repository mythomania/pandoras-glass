-- Waits for the answers of the checker as a LanguageAssistant (helper.lua), for a program that asks one question after another.
--
-- create_synchronous_language_assistant(language_assistant, run_next_scheduled_step, read_repository_file) -> assistant
--   run_next_scheduled_step(): runs the step that was scheduled first of those that the language assistant scheduled
--   assistant.find_definitions(path, byte), assistant.find_references(path, byte) -> the Result of lua/writing/language_assistant.lua, or that
--     of opening the file if that did not work. byte: counted from 0
local function create_synchronous_language_assistant(language_assistant, run_next_scheduled_step, read_repository_file)
	local open_texts_by_path, answer = {}, nil
	local function receive_answer(result) answer = result end
	local function wait_for_answer()
		while not answer do run_next_scheduled_step() end
		local result = answer
		answer = nil
		return result
	end
	local function ask(question_name, path, byte)
		if not open_texts_by_path[path] then
			language_assistant.open({ relative_path = path, content = read_repository_file(path) }, receive_answer)
			local opening = wait_for_answer()
			if opening.discriminator ~= "done" then return opening end
			open_texts_by_path[path] = opening.value
		end
		open_texts_by_path[path][question_name](byte, receive_answer)
		return wait_for_answer()
	end
	return {
		find_definitions = function(path, byte) return ask("find_definitions", path, byte) end,
		find_references = function(path, byte) return ask("find_references", path, byte) end,
	}
end

return create_synchronous_language_assistant
