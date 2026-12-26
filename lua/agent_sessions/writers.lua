-- Which session with a coding agent wrote a line: what a repository's FileThen.list_lines can't say, as it only knows who saved it.
--
--   writers.find(sessions, path, lines, told): for each of these lines, in their order, who can have written it: the entries that put a line with this very text into this file, not
--     later than it was saved. Several can have, the last one first; none is told where nobody did, and for a line with fewer than LEAST_LETTERS letters and digits, as many
--     write the same. Losses: sessions that can't be read. Can be stopped
--       sessions: where to look, with all that they delegated. The caller knows which can have worked there: about.directory
--       path: of the file in the repository. An agent names it with the folders before it, also those of another copy of the repository
--   What a command wrote, such as a formatter, isn't found: the session only knows the command. Nor what was written before the file got this name.
local repositories = require("repositories.repository")
local results = require("results")
local session = require("agent_sessions.session")

local M = {}

local LEAST_LETTERS = 6

--: Writer = { session = session.Session, entry = session.Entry }
--: LineOfWriters = { line = repositories.Line, writers = List(Writer) }

local function is_in(path, named)
	--: is(path, String)
	--: is(named, String)
	return named == path or named:sub(-#path - 1) == "/" .. path
end
--: is_function(is_in, { String, String }, { Boolean })

function M.find(sessions, path, lines, told)
	--: is(sessions, List(session.Session))
	--: is(path, String)
	--: is(lines, List(repositories.Line))
	--: is(told, results.Told(results.WithLosses(List(LineOfWriters))))
	local steps, found, wanted, losses, left = results.steps(), {}, {}, {}, {}
	--: is(found, List(LineOfWriters)); is(wanted, Map(String, List(LineOfWriters))); is(losses, List(results.Loss)); is(left, List(session.Session))
	for i, line in ipairs(lines) do
		local one = { line = line, writers = {} } --: is(one, LineOfWriters)
		found[i] = one
		local text = line.text:gsub("\r?\n?$", "")
		if #text:gsub("[^%w\128-\255]", "") >= LEAST_LETTERS then
			local same = wanted[text] or {}
			same[#same + 1], wanted[text] = one, same
		end
	end
	for _, one in ipairs(sessions) do left[#left + 1] = one end

	local function look(own, entry, text)
		--: is(own, session.Session)
		--: is(entry, session.Entry)
		--: is(text, String)
		for written in text:gmatch("[^\r\n]+") do
			for _, one in ipairs(wanted[written] or {}) do
				local last, at = one.writers[#one.writers], entry.at_unix_seconds
				-- A repository can have whole seconds only.
				if not (last and last.entry == entry) and (not at or at < one.line.saved_at_unix_seconds + 1) then
					local writer = { session = own, entry = entry } --: is(writer, Writer)
					one.writers[#one.writers + 1] = writer
				end
			end
		end
	end
	--: is_function(look, { session.Session, session.Entry, String }, {})

	local function finish()
		for _, one in ipairs(found) do
			table.sort(one.writers, function(a, b)
				--: is(a, Writer)
				--: is(b, Writer)
				return (a.entry.at_unix_seconds or 0) > (b.entry.at_unix_seconds or 0)
			end)
		end
		told(results.with_losses(found, losses))
	end
	local function next_one()
		local own = table.remove(left)
		if not own then return finish() end
		local function hear(result)
			--: is(result, results.Result(results.Part(session.Entry)))
			if result.is == "stopped" then return told(result) end
			if result.is ~= "done" then
				losses[#losses + 1] = { what = "a session of " .. own.about.program_name, content = own.about.title, why = results.why(result) }
				return next_one()
			end
			for _, loss in ipairs(result.value.losses) do losses[#losses + 1] = loss end
			for _, entry in ipairs(result.value.items) do
				local action = entry.is == "action" and entry
				local does = action and action.does
				local delegated, changes = does and does.is == "delegates" and does.session, does and does.is == "changes" and does
				if delegated then left[#left + 1] = delegated end
				if action and changes and (action.how == "done" or action.how == "unknown") then
					for _, change in ipairs(changes.files) do
						local written, edited = change.is == "written" and change, change.is == "edited" and change
						if written and is_in(path, written.path) then look(own, entry, written.content) end
						if edited and is_in(path, edited.path) then for _, part in ipairs(edited.parts) do look(own, entry, part.new_text) end end
					end
				end
			end
			local more = result.value.list_more
			if more then steps.now(more(hear)) else next_one() end
		end
		--: is(hear, results.Told(results.Part(session.Entry)))
		steps.now(own.list_entries(hear))
	end
	--: is_function(next_one, {}, {})
	next_one()
	return steps.running
end
--: is_function(M.find, { List(session.Session), String, List(repositories.Line), results.Told(results.WithLosses(List(LineOfWriters))) }, { results.Running })

return M
