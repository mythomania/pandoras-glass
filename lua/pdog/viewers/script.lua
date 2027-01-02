-- Runs a script or a program file in a terminal and shows it there: what it writes, what it asks, and how it ended. Only the action does it, in a window of its own; a window that comes back after a restart starts nothing.
--
--   run.new({ tools, terminals, installed, path_of, read_start, version_of }) -> a Way
--     terminals: where it runs (terminals.terminal). installed: commands.installed_programs's. path_of(at): the path of a file of the disk, or nil
--     read_start(path) -> the first bytes of the file as it is on disk now, or nil. version_of(path) -> a text that is another one once the file was changed, or nil
--
-- What is started is the file on disk: the program that its first line names (writing.shebang), with the file as its last argument, or the file itself if it can be executed and has no such line. It runs in the
-- file's folder, as the person, with all that they may do. So the person is asked before the first run of each version of a file, and the question names what starts.
-- Closing the window ends the program as closing a terminal does: it's told that its terminal is gone, and ended after GRACE_MS if it's still there.
local changes = require("object_store.change_tracking")
local drawing = require("terminals.cell_renderer")
local installs = require("commands.installed_programs")
local invoking = require("actions.action")
local json = require("web.json")
local parts = require("terminals.terminal_element")
local results = require("results")
local shebang = require("writing.shebang")
local terminals = require("terminals.terminal")
local shown = require("ui.window_renderer")
local way = require("pdog.viewer")

local M = {}

--: Options = {
--:     tools = results.EventLoop,
--:     terminals = terminals.Terminals,
--:     installed = installs.InstalledPrograms,
--:     path_of = Function({ String }, { Optional(String) }),
--:     read_start = Function({ String }, { Optional(String) }),
--:     version_of = Function({ String }, { Optional(String) }),
--: }
--: is_data_type(Options)

-- Logical pixels: the window, and the letters in it.
local WIDE, HIGH, LETTERS = 720, 440, 14
-- What a program starts with until the window says how much room there is.
local COLUMNS, ROWS = 80, 24
local GRACE_MS = 3000
-- How long a run waits for the file to be saved.
local SAVE_MS = 5000
-- How much of a file is read to find its first line.
M.START_BYTES = 4096

-- A terminals.terminal_element as what a page shows for a `document`.
local Seen = {}
Seen.__index = Seen
function Seen:create_element(key, grows)
	--: is(key, String); is(grows, Boolean)
	return self.part:create_element(key, grows)
end
--: extends(Seen, shown.DocumentView)

local function ignore() end
--: is(ignore, results.ResultCallback(results.NoValue))
local function ignore_look() end

-- What a run of the file at this path starts, or nil and why nothing can be.
local function command_of(o, path)
	--: is(o, Options); is(path, String)
	--: returns(Optional(List(String)), Optional(String))
	local start = o.read_start(path)
	if not start then return nil, "the file can't be read" end
	local line = shebang.parse_shebang(start)
	if not line then
		if o.installed.get_program_state(path) == "runs" then return { path }, nil end
		return nil, "no #! line, and the file isn't executable"
	end
	local program, before = shebang.find_started_program(line, o.installed)
	if not program or not before then return nil, "“" .. (line.name or line.interpreter).text .. "” not found" end
	local words = { program } --: is(words, List(String))
	for _, word in ipairs(before) do words[#words + 1] = word end
	words[#words + 1] = path
	return words, nil
end

-- Whether a file could be run at all, for menus: its first bytes, if somebody has them, or else only whether it can be executed.
function M.fits(installed, path, start)
	--: is(installed, installs.InstalledPrograms); is(path, String); is(start, Optional(String))
	--: returns(Boolean)
	return start ~= nil and shebang.parse_shebang(start) ~= nil or installed.get_program_state(path) == "runs"
end

local function said_of(ending)
	--: is(ending, terminals.ExitStatus)
	--: returns(String)
	if ending.discriminator == "returned" then return ("Exit status %d"):format(ending.exit_code) end
	if ending.discriminator == "was ended" then return ("Ended by signal %d"):format(ending.signal) end
	return "Ended: " .. ending.error_message
end

function M.new(o)
	--: is(o, Options)
	--: returns(way.Viewer)
	-- The version of each file that the person has agreed to run, by path. Until the program ends: after a restart they are asked again.
	local agreed = {} --: is(agreed, Map(String, String))

	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local path = not around.is_draft and o.path_of(around.get_address()) or nil
		if not path then return told(nil) end
		local file, name = path, around.resource.name
		local folder = file:match("^(.+)/[^/]*$") or "/"
		local noted = changes.create_change_log()
		local saved = around.saved_state
		-- has_run: this window has started it before, also before a restart. trouble: why nothing runs.
		local has_run = type(saved) == "table" and saved.discriminator == "object" and saved.fields.ran == true
		local terminal, part, ending, trouble = nil, nil, nil, nil --: is(terminal, Optional(terminals.Terminal)); is(part, Optional(parts.Part)); is(ending, Optional(terminals.ExitStatus)); is(trouble, Optional(String))
		local is_starting, is_closed, is_told_to_end = false, false, false

		local function changed()
			noted:record_change("state")
			around.on_state_changed()
		end
		local function remove(one)
			--: is(one, terminals.Terminal)
			--: returns()
			one.kill_process(function() one.remove(ignore) end)
		end
		local function start(words)
			--: is(words, List(String))
			--: returns()
			local before, shown = terminal, part
			if shown then shown:close() end
			if before then remove(before) end
			terminal, part, ending, trouble, is_starting, is_told_to_end, has_run = nil, nil, nil, nil, true, false, true
			changed()
			o.terminals.start({ name = name, program_and_arguments = words, directory = folder, environment = {}, size = { columns = COLUMNS, rows = ROWS }, unclear_codes = {} }, function(result)
				is_starting = false
				if result.discriminator ~= "done" then
					trouble = "Can't run “" .. name .. "”: " .. results.error_message_from_result(result) .. "."
					return changed()
				end
				local own = result.value
				if is_closed then return remove(own) end
				local person = around.person
				terminal = own
				part = parts.new(own, { style = function(weight)
					local lettered = person.find_text_style_in_font
					return lettered and lettered(LETTERS, "fixed") or person.get_text_style(LETTERS, weight)
				end, colors = drawing.colors(person.prefers_dark_colors == true), ui_state = around.kept, picture = nil, on_event = function(what)
					if what.discriminator == "ended" and terminal == own then
						ending = what.exit_result
						changed()
					elseif what.discriminator == "wants to open" then
						local follow = around.follow_link
						if follow then follow(what.address) end
					elseif what.discriminator == "would run lines" then around.show_message("Not pasted: several lines, which the program would run one by one.")
					elseif what.discriminator == "did not arrive" then around.show_message("Not sent: " .. what.error_message .. ".")
					else
						-- A bell, a notification, a wish to copy: a program can ask for these as often as it likes, so none is acted on.
					end
				end })
				local new = part
				if new then new:ask() end
				changed()
			end)
		end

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
			confirm({ is_destructive = true, question = "Run “" .. name .. "”?", description = table.concat(words, " ") .. "\nWorking folder: " .. folder .. "\nRuns with your full access." .. (is_unsaved and "\nYour unsaved changes are saved first." or ""),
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
						if unsaved then return around.show_message("Not run: " .. unsaved) end
						-- A file in a window is written after this was told.
						local until_ms = o.tools.now_ms() + SAVE_MS
						local function look()
							if is_closed then return end
							if texts.unsaved(file) == 0 then return go() end
							if o.tools.now_ms() >= until_ms then return around.show_message("Not run: “" .. name .. "” wasn't saved.") end
							o.tools.schedule(look, o.tools.now_ms() + 50)
						end
						look()
					end)
				end })
		end

		local function stop()
			local own = terminal
			if not own or ending then return end
			-- The second time it isn't asked.
			if is_told_to_end then return own.kill_process(ignore) end
			is_told_to_end = true
			own.ask_to_end(ignore)
		end
		local STOP = { id = "stop_program", required_parameters = {}, run = stop } --: is(STOP, invoking.Action)
		local AGAIN = { id = "run_again", required_parameters = {}, run = begin } --: is(AGAIN, invoking.Action)

		local view = { page = function()
			noted:record_read("state")
			local sheet = around.get_theme("unknown", around.resource).unknown
			if part then return { title = name, style_sheet = sheet, header_elements = {}, main_element = { discriminator = "document", key = "terminal", document_name = "terminal", accessible_name = name } } end
			return { title = name, style_sheet = sheet, header_elements = {}, main_element = { discriminator = "text", key = "state", text = trouble or is_starting and "Starting…" or has_run and "Not running." or "Not started." } }
		end, documents = function()
			local now = part
			if not now then error("nothing runs", 0) end
			return setmetatable({ part = now, scroll_bar_state = now.scroll_bar_state, searchable_content = now.searchable_content, has_fixed_size = nil }, Seen)
		end, notes = function()
			noted:record_read("state")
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
				o.tools.schedule(function() remove(own) end, o.tools.now_ms() + GRACE_MS)
			end
			done()
		end, serialize_state = function()
			if not has_run then return nil end
			local out = { discriminator = "object", fields = { ran = true } } --: is(out, json.Json)
			return out
		end, check_for_changes = ignore_look, closing_would_stop_playback_or_program = function() return terminal ~= nil and not ending end, actions = function()
			noted:record_read("state")
			if is_starting then return {} end
			return { terminal and not ending and STOP or AGAIN }
		end } --: is(view, way.View)
		told(view)
		-- A window that is opened again has run it already: only the action runs it again.
		if not has_run then begin() end
	end

	local own = { id = "run", supported_type_name = "files.file.File", open = open, on_demand_options = { action = "run_script", fits = function(_, shown_by, at)
		local path = o.path_of(at)
		if not path then return false end
		-- Only the file of the window itself is read for a menu; in a folder, what can be executed is offered.
		return M.fits(o.installed, path, shown_by ~= nil and o.read_start(path) or nil)
	end, title = function(name) return "Run of " .. name end } } --: is(own, way.Viewer)
	return own
end

return M
