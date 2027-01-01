-- Carries out what files.save_queue asks for. Used in its companion process, and in the program itself if there is no such process.
--
--   work(files, memory) -> perform; perform(words) -> "" or what went wrong. It blocks. Each can be repeated without harm:
--     "replace", path, bytes: files.file_system's replace_file
--     "begin", path: an empty file. "write", path, offset, text: into a file that was begun. "end", path: no more is written to it
--     "go on", path, content: more is to be written to a file that another process has begun. content: what is in it already
--     "remove", path
local on_disk = require("files.file_system")
local memories = require("bind.memory")

return function(files, memory)
	--: is(files, on_disk.FileSystem); is(memory, memories.Memory)
	local open = {} --: is(open, Map(String, on_disk.OpenFile))
	local function finish(path)
		--: is(path, String)
		--: returns()
		local file = open[path]
		open[path] = nil
		if file then file:close() end
	end
	local function begin(path)
		--: is(path, String)
		--: returns(String)
		finish(path)
		if files.status(path) then
			local ok, why = files.remove_file_or_link(path)
			if not ok then return why or "it can't be replaced" end
		end
		local file, why = files.create_private_file(path)
		if not file then return why or "it can't be created" end
		open[path] = file
		return ""
	end
	local function write(path, offset, text)
		--: is(path, String); is(offset, Number); is(text, String)
		--: returns(String)
		local file = open[path]
		if not file then return "it isn't open" end
		local ok, trouble = file:seek(offset)
		if ok then ok, trouble = file:write(memory.view(text)) end
		return ok and "" or trouble or "it can't be written"
	end
	-- In a new file, as files.file_system doesn't open existing ones for writing.
	local function go_on(path, content)
		--: is(path, String); is(content, String)
		--: returns(String)
		local new = path .. ".new"
		local why = begin(new)
		if why == "" then why = write(new, 0, content) end
		local file = open[new]
		open[new] = nil
		if not file then return why end
		if why == "" then
			local ok, trouble = files.rename_and_replace(new, path)
			if not ok then why = trouble or "it can't be replaced" end
		end
		if why ~= "" then
			file:close()
			files.remove_file_or_link(new)
			return why
		end
		finish(path)
		open[path] = file
		return ""
	end

	return function(words)
		--: is(words, List(String))
		local what, path = words[1], words[2] or ""
		if what == "begin" then return begin(path)
		elseif what == "write" then return write(path, tonumber(words[3]) or 0, words[4] or "")
		elseif what == "go on" then return go_on(path, words[3] or "")
		elseif what == "end" then finish(path) return ""
		elseif what == "remove" then
			finish(path)
			if not files.status(path) then return "" end
			local ok, why = files.remove_file_or_link(path)
			return ok and "" or why or "it can't be removed"
		elseif what == "replace" then
			local ok, why = files.replace_file(path, words[3] or "")
			return ok and "" or why or "it can't be written"
		end
		return "unknown order"
	end
end
