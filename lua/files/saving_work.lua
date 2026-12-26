-- Carries out what files.saving asks for. Used in its companion process, and in the program itself if there is no such process.
--
--   work(files, memory) -> perform; perform(words) -> "" or what went wrong. It blocks. Each can be repeated without harm:
--     "replace", path, bytes: files.on_disk's replace_file
--     "begin", path: an empty file. "write", path, offset, text: into a file that was begun. "end", path: no more is written to it
--     "go on", path, content: more is to be written to a file that another process has begun. content: what is in it already
--     "remove", path
local on_disk = require("files.on_disk")
local memories = require("bind.memory")

return function(files, memory)
	--: is(files, on_disk.Files); is(memory, memories.Memory)
	local open = {} --: is(open, Map(String, on_disk.File))
	local function finish(path)
		--: is(path, String)
		local file = open[path]
		open[path] = nil
		if file then file:close() end
	end
	local function begin(path)
		--: is(path, String)
		finish(path)
		if files.status(path) then
			local ok, why = files.remove(path)
			if not ok then return why or "it can't be replaced" end
		end
		local file, why = files.create(path)
		if not file then return why or "it can't be created" end
		open[path] = file
		return ""
	end
	--: is_function(begin, { String }, { String })
	local function write(path, offset, text)
		--: is(path, String); is(offset, Number); is(text, String)
		local file = open[path]
		if not file then return "it isn't open" end
		local ok, trouble = file:seek(offset)
		if ok then ok, trouble = file:write(memory.view(text)) end
		return ok and "" or trouble or "it can't be written"
	end
	--: is_function(write, { String, Number, String }, { String })
	-- In a new file, as files.on_disk doesn't open existing ones for writing.
	local function go_on(path, content)
		--: is(path, String); is(content, String)
		local new = path .. ".new"
		local why = begin(new)
		if why == "" then why = write(new, 0, content) end
		local file = open[new]
		open[new] = nil
		if not file then return why end
		if why == "" then
			local ok, trouble = files.rename(new, path)
			if not ok then why = trouble or "it can't be replaced" end
		end
		if why ~= "" then
			file:close()
			files.remove(new)
			return why
		end
		finish(path)
		open[path] = file
		return ""
	end
	--: is_function(go_on, { String, String }, { String })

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
			local ok, why = files.remove(path)
			return ok and "" or why or "it can't be removed"
		elseif what == "replace" then
			local ok, why = files.replace_file(path, words[3] or "")
			return ok and "" or why or "it can't be written"
		end
		return "unknown order"
	end
end
