-- Runs a script or a program file in a terminal and shows it there: what it writes, what it asks, and how it ended. Only the action does it, in a window of its own; a window that comes back after a restart starts nothing.
--
--   run.new({ tools, terminals, installed, path_of, read_start, version_of }) -> a Way
--     terminals: where it runs (terminals.terminal). installed: commands.installed's. path_of(at): the path of a file of the disk, or nil
--     read_start(path) -> the first bytes of the file as it is on disk now, or nil. version_of(path) -> a text that is another one once the file was changed, or nil
--
-- What is started is the file on disk: the program that its first line names (writing.shebang), with the file as its last argument, or the file itself if it can be executed and has no such line. It runs in the
-- file's folder, as the person, with all that they may do. So the person is asked before the first run of each version of a file, and the question names what starts.
-- Closing the window ends the program as closing a terminal does: it's told that its terminal is gone, and ended after GRACE_MS if it's still there.
local changes = require("things.changes")
local drawing = require("terminals.drawn")
local installs = require("commands.installed")
local invoking = require("actions.invoking")
local json = require("web.json")
local parts = require("terminals.part")
local results = require("results")
local shebang = require("writing.shebang")
local terminals = require("terminals.terminal")
local shown = require("ui.shown")
local way = require("everything.way")

local M = {}

--: Options = {
--:     tools = results.Tools,
--:     terminals = terminals.Terminals,
--:     installed = installs.Installed,
--:     path_of = Function({ String }, { Optional(String) }),
--:     read_start = Function({ String }, { Optional(String) }),
--:     version_of = Function({ String }, { Optional(String) }),
--: }

-- Logical pixels: the window, and the letters in it.
local WIDE, HIGH, LETTERS = 720, 440, 14
-- What a program starts with until the window says how much room there is.
local COLUMNS, ROWS = 80, 24
local GRACE_MS = 3000
-- How long a run waits for the file to be saved.
local SAVE_MS = 5000
-- How much of a file is read to find its first line.
M.START_BYTES = 4096

-- A terminals.part as what a page shows for a `document`.
local Seen = {}
Seen.__index = Seen
function Seen:element(key, grows)
	--: is(key, String); is(grows, Boolean)
	return self.part:element(key, grows)
end
--: extends(Seen, shown.Shown)

local function ignore() end
--: is(ignore, results.Told(results.Nothing))
local function ignore_look() end

-- What a run of the file at this path starts, or nil and why nothing can be.
local function command_of(o, path)
	--: is(o, Options); is(path, String)
	local start = o.read_start(path)
	if not start then return nil, "the file can't be read" end
	local line = shebang.read(start)
	if not line then
		if o.installed.find_state(path) == "runs" then return { path }, nil end
		return nil, "no #! line, and the file isn't executable"
	end
	local program, before = shebang.find(line, o.installed)
	if not program or not before then return nil, "“" .. (line.name or line.interpreter).text .. "” not found" end
	local words = { program } --: is(words, List(String))
	for _, word in ipairs(before) do words[#words + 1] = word end
	words[#words + 1] = path
	return words, nil
end
--: is_function(command_of, { Options, String }, { Optional(List(String)), Optional(String) })

-- Whether a file could be run at all, for menus: its first bytes, if somebody has them, or else only whether it can be executed.
function M.fits(installed, path, start)
	--: is(installed, installs.Installed); is(path, String); is(start, Optional(String))
	return start ~= nil and shebang.read(start) ~= nil or installed.find_state(path) == "runs"
end
--: is_function(M.fits, { installs.Installed, String, Optional(String) }, { Boolean })

local function said_of(ending)
	--: is(ending, terminals.Ending)
	if ending.is == "returned" then return ("Exit status %d"):format(ending.exit_code) end
	if ending.is == "was ended" then return ("Ended by signal %d"):format(ending.signal) end
	return "Ended: " .. ending.why
end
--: is_function(said_of, { terminals.Ending }, { String })

function M.new(o)
	--: is(o, Options)
	-- The version of each file that the person has agreed to run, by path. Until the program ends: after a restart they are asked again.
	local agreed = {} --: is(agreed, Map(String, String))

	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local path = not around.is_draft and o.path_of(around.at()) or nil
		if not path then return told(nil) end
		local file, name = path, around.thing.name
		local folder = file:match("^(.+)/[^/]*$") or "/"
		local noted = changes.new()
		local saved = around.saved
		-- has_run: this window has started it before, also before a restart. trouble: why nothing runs.
		local has_run = type(saved) == "table" and saved.is == "object" and saved.fields.ran == true
		local terminal, part, ending, trouble = nil, nil, nil, nil --: is(terminal, Optional(terminals.Terminal)); is(part, Optional(parts.Part)); is(ending, Optional(terminals.Ending)); is(trouble, Optional(String))
		local is_starting, is_closed, is_told_to_end = false, false, false

		local function changed()
			noted:wrote("state")
			around.keep()
		end
		local function remove(one)
			--: is(one, terminals.Terminal)
			one.end_now(function() one.remove(ignore) end)
		end
		--: is_function(remove, { terminals.Terminal }, {})
		local function start(words)
			--: is(words, List(String))
			local before, shown = terminal, part
			if shown then shown:close() end
			if before then remove(before) end
			terminal, part, ending, trouble, is_starting, is_told_to_end, has_run = nil, nil, nil, nil, true, false, true
			changed()
			o.terminals.start({ name = name, words = words, directory = folder, environment = {}, size = { columns = COLUMNS, rows = ROWS }, unclear_codes = {} }, function(result)
				is_starting = false
				if result.is ~= "done" then
					trouble = "Can't run “" .. name .. "”: " .. results.why(result) .. "."
					return changed()
				end
				local own = result.value
				if is_closed then return remove(own) end
				local person = around.person
				terminal = own
				part = parts.new(own, { style = function(weight)
					local lettered = person.lettered
					return lettered and lettered(LETTERS, "fixed") or person.style(LETTERS, weight)
				end, colors = drawing.colors(person.dark == true), kept = around.kept, picture = nil, said = function(what)
					if what.is == "ended" and terminal == own then
						ending = what.ending
						changed()
					elseif what.is == "wants to open" then
						local follow = around.follow_link
						if follow then follow(what.address) end
					elseif what.is == "would run lines" then around.say("Not pasted: several lines, which the program would run one by one.")
					elseif what.is == "did not arrive" then around.say("Not sent: " .. what.why .. ".")
					else
						-- A bell, a notification, a wish to copy: a program can ask for these as often as it likes, so none is acted on.
					end
				end })
				local new = part
				if new then new:ask() end
				changed()
			end)
		end
		--: is_function(start, { List(String) }, {})

		-- Asks unless the person has agreed to this version of the file, then starts it.
		local function begin()
			if is_starting or terminal and not ending then return end
			local words, why = command_of(o, file)
			if not words then
				trouble = "Can't run “" .. name .. "”: " .. (why or "") .. "."
				return changed()
			end
			local files = around.files
			local texts = files and files.texts
			local is_unsaved = texts ~= nil and texts.unsaved(file) > 0
			local version, confirm = o.version_of(file), around.confirm
			if not is_unsaved and (not confirm or version ~= nil and agreed[file] == version) then return start(words) end
			if not confirm then return end
			confirm({ is_destructive = true, question = "Run “" .. name .. "”?", about = table.concat(words, " ") .. "\nWorking folder: " .. folder .. "\nRuns with your full access." .. (is_unsaved and "\nYour unsaved changes are saved first." or ""),
				yes = is_unsaved and "Save and run" or "Run", run = function()
					local function go()
						-- Saving can have changed the first line.
						local now, trouble_now = command_of(o, file)
						if not now then
							trouble = "Can't run “" .. name .. "”: " .. (trouble_now or "") .. "."
							return changed()
						end
						agreed[file] = o.version_of(file)
						start(now)
					end
					if not is_unsaved or not texts then return go() end
					texts.save(file, function(_, unsaved)
						if unsaved then return around.say("Not run: " .. unsaved) end
						-- A file in a window is written after this was told.
						local until_ms = o.tools.now_ms() + SAVE_MS
						local function look()
							if is_closed then return end
							if texts.unsaved(file) == 0 then return go() end
							if o.tools.now_ms() >= until_ms then return around.say("Not run: “" .. name .. "” wasn't saved.") end
							o.tools.wake(look, o.tools.now_ms() + 50)
						end
						look()
					end)
				end })
		end

		local function stop()
			local own = terminal
			if not own or ending then return end
			-- The second time it isn't asked.
			if is_told_to_end then return own.end_now(ignore) end
			is_told_to_end = true
			own.ask_to_end(ignore)
		end
		local STOP = { id = "stop_program", needs = {}, run = stop } --: is(STOP, invoking.Action)
		local AGAIN = { id = "run_again", needs = {}, run = begin } --: is(AGAIN, invoking.Action)

		local view = { page = function()
			noted:read("state")
			local sheet = around.seen("unknown", around.thing).unknown
			if part then return { title = name, look = sheet, top = {}, main = { kind = "document", key = "terminal", document = "terminal", label = name } } end
			return { title = name, look = sheet, top = {}, main = { kind = "text", key = "state", text = trouble or is_starting and "Starting…" or has_run and "Not running." or "Not started." } }
		end, documents = function()
			local now = part
			if not now then error("nothing runs", 0) end
			return setmetatable({ part = now, bar = now.bar, searched = now.searched, is_still = nil }, Seen)
		end, notes = function()
			noted:read("state")
			local ended = ending
			if ended then return said_of(ended), true end
			if terminal then return is_told_to_end and "Stopping…" or "Running", true end
			return nil, false
		end, size = function() return WIDE, HIGH end, close = function(done)
			is_closed = true
			local own, shown = terminal, part
			if shown then shown:close() end
			if own and ending then remove(own)
			elseif own then
				own.ask_to_end(ignore)
				o.tools.wake(function() remove(own) end, o.tools.now_ms() + GRACE_MS)
			end
			done()
		end, out = function()
			if not has_run then return nil end
			local out = { is = "object", fields = { ran = true } } --: is(out, json.Json)
			return out
		end, looked = ignore_look, actions = function()
			noted:read("state")
			if is_starting then return {} end
			return { terminal and not ending and STOP or AGAIN }
		end } --: is(view, way.View)
		told(view)
		-- A window that is opened again has run it already: only the action runs it again.
		if not has_run then begin() end
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})

	local own = { id = "run", shows = "files.file.File", open = open, asked = { action = "run_script", fits = function(_, shown_by, at)
		local path = o.path_of(at)
		if not path then return false end
		-- Only the file of the window itself is read for a menu; in a folder, what can be executed is offered.
		return M.fits(o.installed, path, shown_by ~= nil and o.read_start(path) or nil)
	end, title = function(name) return "Run of " .. name end } } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { Options }, { way.Way })

return M
