-- The programs on this computer that have extensions (docs/extensions.md), and what is done with those. This is the place that knows which programs there are; another kind of program is another
-- module beside extensions.vscode_relatives, and a line in `found`.
--
--   extensions(options) -> { extensions_here, extension_actions, change_kept }
--     options: on_computer: a Computer. open_archive: everything.opener's. folder_on_disk(path): a folder.Folder. new_archives: files.packing's. person_home: the home folder. shows_at(at, name). address_on_disk(path)
--       asks_person(asked): everything.confirm's window. tells_person(text)
--     extensions_here: for everything.ways.extension. AT: the address of the list
--     extension_actions(things, done) -> "uninstall_extension" and "update_extension" for rows of the list. done: as everything.doing's
--     change_kept(data) -> a change of an extension that a window kept, or nil
--
-- A program is found by its command in the search path (PATH). Several names that lead to the same file are one program, under the first name of extensions.vscode_relatives' KNOWN.
local abilities = require("computer.abilities")
local changing = require("everything.changing_extensions")
local confirms = require("everything.confirm")
local disk = require("everything.disk")
local doing = require("everything.doing")
local extensible = require("extensions.extensible")
local extension_ways = require("everything.ways.extension")
local files = require("files.file")
local folders = require("folders.folder")
local installs = require("commands.installed")
local invoking = require("actions.invoking")
local json = require("web.json")
local listed = require("extensions.listed_extensions")
local openers = require("everything.opener")
local packings = require("files.packing")
local relatives = require("extensions.vscode_relatives")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

local M = {}

--: local Thing = thing.Thing
--: StartingExtensions = {
--:   on_computer = abilities.Computer,
--:   open_archive = Function({ openers.Inside, results.Told(folders.Folder) }, { results.Running }),
--:   folder_on_disk = Function({ String }, { folders.Folder }),
--:   new_archives = packings.Packing,
--:   person_home = String,
--:   shows_at = Function({ String, String }, {}),
--:   address_on_disk = Function({ String }, { String }),
--:   asks_person = Function({ confirms.Asked }, {}),
--:   tells_person = Function({ String }, {}),
--: }
--: StartedExtensions = {
--:   extensions_here = extension_ways.ExtensionsHere,
--:   extension_actions = Function({ List(Thing), doing.Done }, { List(invoking.Action) }),
--:   change_kept = Function({ json.Json }, { Optional(way.Change) }),
--: }

M.AT = "extensions"
M.TITLE = "Extensions"

-- What the commands get of this program's environment: where a person's folders are, the variables by which these programs find their extensions, and how the network is reached.
local HANDED = { "HOME", "PATH", "USER", "LOGNAME", "SHELL", "LANG", "LC_ALL", "TMPDIR", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "VSCODE_EXTENSIONS", "VSCODE_PORTABLE", "VSCODE_APPDATA",
	"VSCODE_AGENT_FOLDER", "CODE_SERVER_CONFIG", "http_proxy", "https_proxy", "no_proxy", "HTTP_PROXY", "HTTPS_PROXY", "NO_PROXY", "SSL_CERT_FILE", "NODE_EXTRA_CA_CERTS", "NIX_SSL_CERT_FILE" }

local function folder_and_name(path) return path:match("^(.*)/([^/]+)/*$") end
--: is_function(folder_and_name, { String }, { Optional(String), Optional(String) })

function M.start(o)
	--: is(o, StartingExtensions)
	local sys = o.on_computer
	local tools = { now_ms = sys.now_ms, wake = sys.wake } --: is(tools, results.Tools)

	-- A new file at this path with what fill(writing.write, told) writes. Nothing is there unless all of it is.
	local function write_new(path, fill, told)
		--: is(path, String); is(fill, Function({ Function({ String, results.Told(results.Nothing) }, { results.Running }), results.Told(results.Nothing) }, { results.Running })); is(told, results.Told(results.Nothing))
		local steps = results.steps()
		local parent, name = folder_and_name(path)
		local add = parent and o.folder_on_disk(parent).add_file_in_pieces
		if not add or not name then return results.later(tools, told, results.failed("files can't be added there")) end
		steps.now(add({ name = name, size_bytes = nil }, function(begun)
			if begun.is ~= "done" then return told(begun) end
			local writing = begun.value
			steps.now(fill(writing.write, function(filled)
				if filled.is ~= "done" then return writing.give_up(function() told(filled) end) end
				steps.now(writing.finish(function(finished)
					if finished.is ~= "done" then return told(finished) end
					told(results.nothing)
				end))
			end))
		end))
		return steps.running
	end
	--: is_function(write_new, { String, Function({ Function({ String, results.Told(results.Nothing) }, { results.Running }), results.Told(results.Nothing) }, { results.Running }), results.Told(results.Nothing) }, { results.Running })

	-- An installed extension as the .vsix file that it could have come from: only its folder "extension" is ever installed.
	local function pack_folder(folder, path, told)
		--: is(folder, String); is(path, String); is(told, results.Told(results.Nothing))
		local real = sys.files.realpath(folder) or folder
		local parent, name = folder_and_name(real)
		local writer = o.new_archives.writer("zip")
		if not parent or not name or not writer then return results.later(tools, told, results.failed("no archive can be written")) end
		local steps = results.steps()
		steps.now(folders.find(o.folder_on_disk(parent == "" and "/" or parent), name, function(found)
			if found.is ~= "done" then
				writer.close()
				return told(found)
			end
			local entry = found.value
			steps.now(write_new(path, function(write, filled)
				return o.new_archives.write(writer, { { path = "extension", entry = entry } }, nil, write, function(written)
					if written.is ~= "done" then return filled(written) end
					local loss = written.value[1]
					if loss then return filled(results.failed(loss.what .. ": " .. loss.why)) end
					filled(results.nothing)
				end)
			end, told))
		end))
		return steps.running
	end
	--: is_function(pack_folder, { String, String, results.Told(results.Nothing) }, { results.Running })

	local function found()
		local all, taken = {}, {} --: is(all, List(extensible.ExtensibleProgram)); is(taken, Set(String))
		local installed, commands_in = sys.installed, sys.commands
		if not installed or not commands_in then return all end
		local environment = {} --: is(environment, List(String))
		for _, name in ipairs(HANDED) do
			local value = sys.getenv(name)
			if value then environment[#environment + 1] = name .. "=" .. value end
		end
		local commands = commands_in(nil)
		for _, one in ipairs(relatives.KNOWN) do
			local path = installs.find(installed, one.command_name)
			local real = path and (sys.files.realpath(path) or path)
			local program = path and real and not taken[real] and commands.open(path) or nil
			if real and program then
				taken[real] = true
				all[#all + 1] = relatives.new({ relative = one, own_command = program, runs_in = commands.place(o.person_home, "read"), handed_environment = environment, event_loop = tools, disk_files = sys.files, pack_folder = pack_folder })
			end
		end
		return all
	end
	--: is_function(found, {}, { List(extensible.ExtensibleProgram) })
	local programs = found()
	local known = listed(tools, programs)
	local changes = changing.new({ listed_extensions = known, extensible_programs = programs, packages_folder = (sys.own_path("state") or o.person_home) .. "/extension_packages", package_files = sys.files,
		copy_package = function(file, path, told)
			return write_new(path, function(write, filled)
				return files.read_in_pieces(file, files.PIECE, write, function(read)
					if read.is ~= "done" then return filled(read) end
					filled(results.nothing)
				end)
			end, told)
		end })

	local function find_file(steps, folder, names, told)
		--: is(steps, results.Steps); is(folder, folders.Folder); is(names, List(String)); is(told, results.Told(files.File))
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			steps.now(folders.find(from, names[i] or "", function(met)
				if met.is ~= "done" then return told(met) end
				local entry = met.value
				if entry.is == "folder" and names[i + 1] then return go_on(entry, i + 1) end
				if entry.is ~= "file" or names[i + 1] then return told(results.failed("it isn't a file")) end
				told(results.done(entry.file))
			end))
		end
		--: is_function(go_on, { folders.Folder, Number }, {})
		go_on(folder, 1)
	end
	--: is_function(find_file, { results.Steps, folders.Folder, List(String), results.Told(files.File) }, {})

	local here = { found_programs = programs, known_extensions = known, changes_extensions = changes, open_package = function(at, told)
		local steps = results.steps()
		local path, inside = disk.path_of(at), disk.inside_of(at)
		local within = {} --: is(within, List(String))
		local function hear_file(from)
			--: is(from, results.Result(files.File))
			if from.is ~= "done" then return told(from) end
			local where = path or inside and inside.path or ""
			steps.now(o.open_archive({ path = where, within = within }, function(opened)
				if opened.is ~= "done" then return told(opened) end
				local package = { package_file = from.value, package_inside = opened.value } --: is(package, extension_ways.OpenedPackage)
				told(results.done(package))
			end))
		end
		--: is(hear_file, results.Told(files.File))
		if path then
			local parent, name = folder_and_name(path)
			find_file(steps, o.folder_on_disk(parent == "" and "/" or parent or "/"), { name or "" }, hear_file)
		elseif inside and #inside.names > 0 then
			for i, one in ipairs(inside.within) do within[i] = one end
			steps.now(o.open_archive({ path = inside.path, within = inside.within }, function(outer)
				if outer.is ~= "done" then return told(outer) end
				within[#within + 1] = table.concat(inside.names, "/")
				find_file(steps, outer.value, inside.names, hear_file)
			end))
		else return results.later(tools, told, results.failed("it isn't on this computer")) end
		return steps.running
	end, open_installed = o.folder_on_disk, show_address = o.shows_at, address_of_path = o.address_on_disk } --: is(here, extension_ways.ExtensionsHere)

	-- One after the other, so that each is a step of its own that can be undone.
	local function in_turn(rows, act, done)
		--: is(rows, List(listed.ExtensionThere)); is(act, Function({ listed.ExtensionThere, doing.Done }, {})); is(done, doing.Done)
		local function go_on(i)
			--: is(i, Number)
			local one = rows[i]
			if not one then return end
			act(one, function(change, why)
				done(change, why)
				go_on(i + 1)
			end)
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(in_turn, { List(listed.ExtensionThere), Function({ listed.ExtensionThere, doing.Done }, {}), doing.Done }, {})

	local own = { extensions_here = here, change_kept = changes.change_again, extension_actions = function(all, done)
		local out, rows = {}, {} --: is(out, List(invoking.Action)); is(rows, List(listed.ExtensionThere))
		for _, one in ipairs(all) do
			local place, key = thing.place_of(one.at)
			local row = place == M.AT and key and known.extension_at(key) or nil
			-- All of one program, as one question names it.
			if not row or rows[1] and rows[1].in_program ~= row.in_program then return out end
			local there = known.known_in(row.in_program)
			if row.there_extension.extension_fixed or there and there.program_fixed then return out end
			rows[#rows + 1] = row
		end
		local first = rows[1]
		if not first then return out end
		local program = first.in_program
		local extensions = {} --: is(extensions, List(extensible.InstalledExtension))
		for i, one in ipairs(rows) do extensions[i] = one.there_extension end
		local name = #rows == 1 and "“" .. first.there_extension.extension_name .. "”" or #rows .. " extensions"
		if program.remove_extension then
			out[#out + 1] = { id = "uninstall_extension", needs = {}, run = function(_, context)
				context.finish()
				o.asks_person(changing.ask_to_uninstall(program, extensions, function()
					o.tells_person("Uninstalling " .. name .. " from " .. program.app_name .. "…")
					in_turn(rows, function(one, told) changes.uninstall_from(one.in_program, one.there_extension, told) end, done)
				end))
			end }
		end
		if program.update_extension then
			out[#out + 1] = { id = "update_extension", needs = {}, run = function(_, context)
				context.finish()
				o.asks_person({ question = "Update " .. name .. " in " .. program.app_name .. "?", about = program.app_name .. " gets the newest version from its own marketplace, and with it what else it needs. " .. (program.afterwards or ""), yes = "Update", run = function()
					o.tells_person("Updating " .. name .. " in " .. program.app_name .. "…")
					in_turn(rows, function(one, told) changes.update_in(one.in_program, one.there_extension, told) end, done)
				end })
			end }
		end
		return out
	end } --: is(own, StartedExtensions)
	return own
end
--: is_function(M.start, { StartingExtensions }, { StartedExtensions })

return M
