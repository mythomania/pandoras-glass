-- The programs on this computer that have extensions (docs/extensions.md), and what is done with those. This is the place that knows which programs there are; another kind of program is another
-- module beside extensions.vscode_relatives, and a line in `found`.
--
--   extensions.start(options, file_system, event_loop, find_app_folder_path, get_environment_variable, installed_programs, create_command_runner) -> { extensions_here, extension_actions, change_kept }
--     options: open_archive: pdog.resource_opener's. folder_on_disk(path): a folder.Folder. new_archives: files.archive_writer's. person_home: the home folder. shows_at(at, name). address_on_disk(path)
--       asks_person(asked): pdog.confirmation_dialog's window. tells_person(text)
--     extensions_here: for pdog.viewers.extension. AT: the address of the list
--     extension_actions(things, done) -> "uninstall_extension" and "update_extension" for rows of the list. done: as pdog.undoable_actions's
--     change_kept(data) -> a change of an extension that a window kept, or nil
--
-- A program is found by its command in the search path (PATH). Several names that lead to the same file are one program, under the first name of extensions.vscode_relatives' KNOWN.
local file_systems = require("files.file_system")
local app_folders = require("files.app_folders")
local process_runner = require("commands.process_runner")
local abilities = require("computer.platform_interface")
local changing = require("pdog.changing_extensions")
local confirms = require("pdog.confirmation_dialog")
local disk = require("pdog.disk")
local doing = require("pdog.undoable_actions")
local extensible = require("extensions.extensible")
local extension_ways = require("pdog.viewers.extension")
local files = require("files.file")
local folders = require("folders.folder")
local installs = require("commands.installed_programs")
local invoking = require("actions.action")
local json = require("web.json")
local listed = require("extensions.listed_extensions")
local openers = require("pdog.resource_opener")
local packings = require("files.archive_writer")
local relatives = require("extensions.vscode_relatives")
local results = require("results")
local thing = require("pdog.resource")
local way = require("pdog.viewer")
local codec = require("web.codec")
local resource_opener_codec = require("pdog.resource_opener_codec")
local disk_addresses = disk.create_disk_addresses({ folder_to_open_json_codec = resource_opener_codec.Where(codec.DATA_ONLY_ENDPOINT), archive_to_open_json_codec = resource_opener_codec.Inside(codec.DATA_ONLY_ENDPOINT), remote_place_to_open_json_codec = resource_opener_codec.Place(codec.DATA_ONLY_ENDPOINT) })

local M = {}

--: local Thing = thing.Resource
--: StartingExtensions = {
--:   open_archive = Function({ openers.Inside, results.ResultCallback(folders.Folder) }, { results.Operation }),
--:   folder_on_disk = Function({ String }, { folders.Folder }),
--:   new_archives = packings.ArchivePacker,
--:   person_home = String,
--:   shows_at = Function({ String, String }, {}),
--:   address_on_disk = Function({ String }, { String }),
--:   asks_person = Function({ confirms.Asked }, {}),
--:   tells_person = Function({ String }, {}),
--: }
--: is_data_type(StartingExtensions)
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

local function folder_and_name(path)
	--: is(path, String)
	--: returns(Optional(String), Optional(String))
	return path:match("^(.*)/([^/]+)/*$")
end

function M.start(o, file_system, event_loop, find_app_folder_path, get_environment_variable, installed_programs, create_command_runner)
	--: is(o, StartingExtensions)
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(find_app_folder_path, Function({ app_folders.AppFolderKind }, { Optional(String), Optional(String) })); is(get_environment_variable, Function({ String }, { Optional(String) })); is(installed_programs, Optional(installs.InstalledPrograms)); is(create_command_runner, Optional(Function({ Optional(String) }, { process_runner.ProgramOpener })))
	--: returns(StartedExtensions)
	local tools = event_loop

	-- A new file at this path with what fill(writing.write, told) writes. Nothing is there unless all of it is.
	local function write_new(path, fill, told)
		--: is(path, String); is(fill, Function({ Function({ String, results.ResultCallback(results.NoValue) }, { results.Operation }), results.ResultCallback(results.NoValue) }, { results.Operation })); is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		local parent, name = folder_and_name(path)
		local add = parent and o.folder_on_disk(parent).add_file_in_chunks
		if not add or not name then return results.deliver_later(tools, told, results.failed("files can't be added there")) end
		steps.set_current_operation(add({ name = name, size_bytes = nil }, function(begun)
			if begun.discriminator ~= "done" then return told(begun) end
			local writing = begun.value
			steps.set_current_operation(fill(writing.write, function(filled)
				if filled.discriminator ~= "done" then return writing.cancel(function() told(filled) end) end
				steps.set_current_operation(writing.finish(function(finished)
					if finished.discriminator ~= "done" then return told(finished) end
					told(results.success_without_value)
				end))
			end))
		end))
		return steps.operation
	end

	-- An installed extension as the .vsix file that it could have come from: only its folder "extension" is ever installed.
	local function pack_folder(folder, path, told)
		--: is(folder, String); is(path, String); is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local real = file_system.realpath(folder) or folder
		local parent, name = folder_and_name(real)
		local writer = o.new_archives.create_archive_writer("zip")
		if not parent or not name or not writer then return results.deliver_later(tools, told, results.failed("no archive can be written")) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(folders.get_entry_by_name(o.folder_on_disk(parent == "" and "/" or parent), name, function(found)
			if found.discriminator ~= "done" then
				writer.cancel_archive()
				return told(found)
			end
			local entry = found.value
			steps.set_current_operation(write_new(path, function(write, filled)
				return o.new_archives.pack_items(writer, { { path = "extension", entry = entry } }, nil, write, function(written)
					if written.discriminator ~= "done" then return filled(written) end
					local loss = written.value[1]
					if loss then return filled(results.failed(loss.lost_item_description .. ": " .. loss.reason)) end
					filled(results.success_without_value)
				end)
			end, told))
		end))
		return steps.operation
	end

	local function found()
		--: returns(List(extensible.ExtensibleProgram))
		local all, taken = {}, {} --: is(all, List(extensible.ExtensibleProgram)); is(taken, Set(String))
		local installed, commands_in = installed_programs, create_command_runner
		if not installed or not commands_in then return all end
		local environment = {} --: is(environment, List(String))
		for _, name in ipairs(HANDED) do
			local value = get_environment_variable(name)
			if value then environment[#environment + 1] = name .. "=" .. value end
		end
		local commands = commands_in(nil)
		for _, one in ipairs(relatives.KNOWN) do
			local path = installs.find_program_path(installed, one.command_name)
			local real = path and (file_system.realpath(path) or path)
			local program = path and real and not taken[real] and commands.open(path) or nil
			if real and program then
				taken[real] = true
				all[#all + 1] = relatives.new({ relative = one, own_command = program, command_working_directory = commands.create_path_capability(o.person_home, "read"), handed_environment = environment, command_event_loop = tools, disk_files = file_system, pack_folder = pack_folder })
			end
		end
		return all
	end
	local programs = found()
	local known = listed(tools, programs)
	local changes = changing.new({ listed_extensions = known, extensible_programs = programs, packages_folder = (find_app_folder_path("state") or o.person_home) .. "/extension_packages", package_files = file_system,
		copy_package = function(file, path, told)
			return write_new(path, function(write, filled)
				return files.read_in_chunks(file, files.COPY_CHUNK_BYTES, write, function(read)
					if read.discriminator ~= "done" then return filled(read) end
					filled(results.success_without_value)
				end)
			end, told)
		end })

	local function find_file(steps, folder, names, told)
		--: is(steps, results.OperationSequence); is(folder, folders.Folder); is(names, List(String)); is(told, results.ResultCallback(files.File))
		--: returns()
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			--: returns()
			steps.set_current_operation(folders.get_entry_by_name(from, names[i] or "", function(met)
				if met.discriminator ~= "done" then return told(met) end
				local entry = met.value
				if entry.discriminator == "folder" and names[i + 1] then return go_on(entry, i + 1) end
				if entry.discriminator ~= "file" or names[i + 1] then return told(results.failed("it isn't a file")) end
				told(results.success(entry.file))
			end))
		end
		go_on(folder, 1)
	end

	local here = { found_programs = programs, known_extensions = known, changes_extensions = changes, open_package = function(at, told)
		local steps = results.create_operation_sequence()
		local path, inside = disk_addresses.path_from_address(at), disk_addresses.inside_of(at)
		local within = {} --: is(within, List(String))
		local function hear_file(from)
			--: is(from, results.Result(files.File))
			if from.discriminator ~= "done" then return told(from) end
			local where = path or inside and inside.path or ""
			steps.set_current_operation(o.open_archive({ path = where, within = within }, function(opened)
				if opened.discriminator ~= "done" then return told(opened) end
				local package = { package_file = from.value, package_inside = opened.value } --: is(package, extension_ways.OpenedPackage)
				told(results.success(package))
			end))
		end
		--: is(hear_file, results.ResultCallback(files.File))
		if path then
			local parent, name = folder_and_name(path)
			find_file(steps, o.folder_on_disk(parent == "" and "/" or parent or "/"), { name or "" }, hear_file)
		elseif inside and #inside.names > 0 then
			for i, one in ipairs(inside.within) do within[i] = one end
			steps.set_current_operation(o.open_archive({ path = inside.path, within = inside.within }, function(outer)
				if outer.discriminator ~= "done" then return told(outer) end
				within[#within + 1] = table.concat(inside.names, "/")
				find_file(steps, outer.value, inside.names, hear_file)
			end))
		else return results.deliver_later(tools, told, results.failed("it isn't on this computer")) end
		return steps.operation
	end, open_installed = o.folder_on_disk, show_address = o.shows_at, address_of_path = o.address_on_disk } --: is(here, extension_ways.ExtensionsHere)

	-- One after the other, so that each is a step of its own that can be undone.
	local function in_turn(rows, act, done)
		--: is(rows, List(listed.ProgramExtension)); is(act, Function({ listed.ProgramExtension, doing.Done }, {})); is(done, doing.Done)
		--: returns()
		local function go_on(i)
			--: is(i, Number)
			--: returns()
			local one = rows[i]
			if not one then return end
			act(one, function(change, why)
				done(change, why)
				go_on(i + 1)
			end)
		end
		go_on(1)
	end

	local own = { extensions_here = here, change_kept = changes.change_again, extension_actions = function(all, done)
		local out, rows = {}, {} --: is(out, List(invoking.Action)); is(rows, List(listed.ProgramExtension))
		for _, one in ipairs(all) do
			local place, key = thing.split_entry_address(one.address)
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
			out[#out + 1] = { id = "uninstall_extension", required_parameters = {}, run = function(_, context)
				context.finish()
				o.asks_person(changing.ask_to_uninstall(program, extensions, function()
					o.tells_person("Uninstalling " .. name .. " from " .. program.app_name .. "…")
					in_turn(rows, function(one, told) changes.uninstall_from(one.in_program, one.there_extension, told) end, done)
				end))
			end }
		end
		if program.update_extension then
			out[#out + 1] = { id = "update_extension", required_parameters = {}, run = function(_, context)
				context.finish()
				o.asks_person({ question = "Update " .. name .. " in " .. program.app_name .. "?", description = program.app_name .. " gets the newest version from its own marketplace, and with it what else it needs. " .. (program.activation_notice or ""), yes = "Update", run = function()
					o.tells_person("Updating " .. name .. " in " .. program.app_name .. "…")
					in_turn(rows, function(one, told) changes.update_in(one.in_program, one.there_extension, told) end, done)
				end })
			end }
		end
		return out
	end } --: is(own, StartedExtensions)
	return own
end

return M
