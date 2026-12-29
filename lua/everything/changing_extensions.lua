-- Installs, updates and uninstalls extensions of other programs (extensions.extensible), so that each can be undone, also after a restart.
--
--   changing.new({ listed_extensions, extensible_programs, packages_folder, package_files, copy_package }) -> ChangingExtensions
--     packages_folder: where files are kept that undo and redo need: what was installed before, packed again, and a copy of what was installed from a file. The oldest are removed beyond
--       MOST_FILES or MOST_BYTES, and a change that needs one of those can't be undone any more
--     copy_package(file, path, told): writes the content of a files.file.File to a new file
--   ChangingExtensions: done: as everything.doing's Done, called once. A change that went wrong halfway is given with the reason, so that it can be undone
--     install_from(program, file, manifest, done). uninstall_from(program, extension, done). update_in(program, extension, done)
--     change_again(data) -> the Change that `kept` gave this for, or nil if it's another kind of change
--
--   changing.said_after(change) -> what the person reads then. nil: nothing
--   changing.ask_to_uninstall(program, extensions, run) -> what everything.confirm takes, for one or more extensions of one program
--
-- What a command says isn't relied on: the program is asked before and after what is installed, and the difference is what is undone. That includes extensions that the program added or removed
-- along with the one that was meant.
local confirms = require("everything.confirm")
local doing = require("everything.doing")
local extensible = require("extensions.extensible")
local files = require("files.file")
local json = require("web.json")
local listed = require("extensions.listed_extensions")
local manifests = require("extensions.vscode_manifest")
local on_disk = require("files.on_disk")
local results = require("results")
local texts = require("unicode.texts")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: local Extensible = extensible.ExtensibleProgram
--: local Installed = extensible.InstalledExtension
--: local There = extensible.InstalledThere
-- What was there before: its package is among the kept files.
--: ReplacedExtension = { replaced_id = String, replaced_version = String, replaced_package = String }
-- from_package: of what is installed from a file. came_ids: the extensions that weren't there before. version_after: of the one that was meant; nil: it's not there
--: ExtensionChange = {
--:   change_words = String,
--:   change_does = OneOf("install", "uninstall", "update"),
--:   changed_program = String,
--:   changed_id = String,
--:   from_package = Optional(String),
--:   package_version = Optional(String),
--:   replaced_extensions = List(ReplacedExtension),
--:   came_ids = List(String),
--:   version_after = Optional(String),
--: }
--: ChangingExtensions = {
--:   install_from = Function({ Extensible, files.File, manifests.ExtensionManifest, doing.Done }, {}),
--:   uninstall_from = Function({ Extensible, Installed, doing.Done }, {}),
--:   update_in = Function({ Extensible, Installed, doing.Done }, {}),
--:   change_again = Function({ Json }, { Optional(way.Change) }),
--: }
--: ChangingParts = {
--:   listed_extensions = listed.ExtensionsOfAll,
--:   extensible_programs = List(Extensible),
--:   packages_folder = String,
--:   package_files = on_disk.Files,
--:   copy_package = Function({ files.File, String, results.Told(results.Nothing) }, { results.Running }),
--: }

local KIND = "extensions"
local MOST_FILES, MOST_BYTES = 40, 2 ^ 30
local NOT_KEPT = "the package that it needs is no longer kept"

local function find(there, id)
	--: is(there, There); is(id, String)
	for _, one in ipairs(there.extensions) do if one.extension_id:lower() == id:lower() then return one end end
	return nil
end
--: is_function(find, { There, String }, { Optional(Installed) })

function M.ask_to_uninstall(program, all, run)
	--: is(program, Extensible); is(all, List(Installed)); is(run, Function({}, {}))
	local first, meant, along = all[1], {}, {} --: is(meant, Set(String)); is(along, List(String))
	for _, one in ipairs(all) do meant[one.extension_id] = true end
	for _, one in ipairs(all) do
		for _, id in ipairs(one.takes_along) do
			if not meant[id] then along[#along + 1], meant[id] = id, true end
		end
	end
	local about = {} --: is(about, List(String))
	if #along > 0 then about[1] = "These are uninstalled with it, as they belong to its extension pack: " .. table.concat(along, ", ") .. "." end
	about[#about + 1] = "Undo installs it again."
	about[#about + 1] = program.afterwards
	local asked = { question = "Uninstall " .. (first and #all == 1 and "“" .. first.extension_name .. "”" or #all .. " extensions") .. " from " .. program.app_name .. "?", about = table.concat(about, " "), yes = "Uninstall", is_destructive = true, run = run } --: is(asked, confirms.Asked)
	return asked
end
--: is_function(M.ask_to_uninstall, { Extensible, List(Installed), Function({}, {}) }, { confirms.Asked })

-- What is said once it's done: "Installed “Name” 1.0.0 in VS Code".
function M.said_after(change)
	--: is(change, Optional(way.Change))
	local text = change and change.text or ""
	return (text:gsub("^install ", "Installed "):gsub("^uninstall ", "Uninstalled "):gsub("^update ", "Updated "))
end
--: is_function(M.said_after, { Optional(way.Change) }, { String })

function M.new(o)
	--: is(o, ChangingParts)
	local disk, folder = o.package_files, o.packages_folder

	local function program_of(id)
		--: is(id, String)
		for _, one in ipairs(o.extensible_programs) do if one.program_id == id then return one end end
		return nil
	end
	--: is_function(program_of, { String }, { Optional(Extensible) })

	-- The kept files --------------------------------------------------------------------------------------

	local function drop(path)
		--: is(path, String)
		if texts.starts(path, folder .. "/") and disk.kind(path) == "file" then disk.remove(path) end
	end
	--: is_function(drop, { String }, {})
	local function make_room(needed)
		--: is(needed, Set(String))
		local all, bytes = {}, 0 --: is(all, List({ kept_at = String, kept_since = Number, kept_size = Number }))
		for _, entry in ipairs(disk.list(folder) or {}) do
			local path = folder .. "/" .. entry.name
			local stat = disk.stat(path)
			if stat and not needed[path] then all[#all + 1], bytes = { kept_at = path, kept_since = stat.mtime, kept_size = stat.size }, bytes + stat.size end
		end
		table.sort(all, function(a, b) return a.kept_since < b.kept_since end)
		local count = #all
		for _, one in ipairs(all) do
			if count <= MOST_FILES and bytes <= MOST_BYTES then return end
			drop(one.kept_at)
			count, bytes = count - 1, bytes - one.kept_size
		end
	end
	--: is_function(make_room, { Set(String) }, {})
	-- A path for a new package, or nil and why there can be none.
	local function new_path(id, version, ending)
		--: is(id, String); is(version, String); is(ending, String)
		if disk.kind(folder) ~= "dir" then
			local ok, why = disk.make_private(folder)
			if not ok then return nil, why or "the app's own folder can't be created" end
		end
		local stem, number = (id .. "-" .. version):gsub("[^%w.-]", "_"):sub(1, 150), 1
		while true do
			local path = ("%s/%s-%d.%s"):format(folder, stem, number, ending)
			if disk.is_free(path) then return path, nil end
			number = number + 1
		end
	end
	--: is_function(new_path, { String, String, String }, { Optional(String), Optional(String) })

	-- Doing and undoing -----------------------------------------------------------------------------------

	local function look(program, told)
		--: is(program, Extensible); is(told, Function({ Optional(There), String }, {}))
		o.listed_extensions.look_at(program, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			told(found.value.value, "")
		end)
	end
	--: is_function(look, { Extensible, Function({ Optional(There), String }, {}) }, {})

	-- told(why, is_different): why it isn't as it was meant to be, or nil; and whether anything is installed differently now.
	local function forward(change, told)
		--: is(change, ExtensionChange); is(told, Function({ Optional(String), Boolean }, {}))
		local program, does, id = program_of(change.changed_program), change.change_does, change.changed_id
		if not program then return told("the app wasn't found", false) end
		local package = change.from_package
		if does == "install" and (not package or disk.kind(package) ~= "file") then return told(NOT_KEPT, false) end
		look(program, function(before, why)
			if not before then return told(why, false) end
			if before.program_fixed then return told(before.program_fixed, false) end
			local meant, targets = find(before, id), {} --: is(targets, List(Installed))
			if does ~= "install" and not meant then return told("it isn't installed there", false) end
			-- Those that go with it first, so that they're also first when all are installed again.
			if meant and does == "uninstall" then
				for _, other in ipairs(meant.takes_along) do
					local one = find(before, other)
					if one then targets[#targets + 1] = one end
				end
			end
			if meant then targets[#targets + 1] = meant end
			for _, one in ipairs(targets) do if one.extension_fixed then return told((one == meant and "" or "“" .. one.extension_name .. "” would go with it, and ") .. one.extension_fixed, false) end end
			local saved = {} --: is(saved, List(ReplacedExtension))
			local function fail(reason)
				--: is(reason, String)
				for _, one in ipairs(saved) do drop(one.replaced_package) end
				told(reason, false)
			end
			--: is_function(fail, { String }, {})

			local function compare(result)
				--: is(result, results.Result(results.Nothing))
				look(program, function(after, why_not)
					local old = change.replaced_extensions
					if not after then
						change.replaced_extensions = saved
						return told((result.is == "done" and "" or results.why(result) .. ". ") .. "What is installed now isn't known: " .. why_not, true)
					end
					local replaced, came = {}, {} --: is(replaced, List(ReplacedExtension)); is(came, List(String))
					for _, one in ipairs(saved) do
						local now = find(after, one.replaced_id)
						-- The same version can have been installed from another file, with other content.
						local is_over = one.replaced_id == id and does == "install" and result.is == "done"
						if is_over or not now or now.extension_version ~= one.replaced_version then replaced[#replaced + 1] = one else drop(one.replaced_package) end
					end
					for _, one in ipairs(after.extensions) do if not find(before, one.extension_id) then came[#came + 1] = one.extension_id end end
					local now, is_different = find(after, id), #replaced > 0 or #came > 0
					if is_different then
						change.replaced_extensions, change.came_ids, change.version_after = replaced, came, now and now.extension_version
						for _, one in ipairs(old) do drop(one.replaced_package) end
					end
					if result.is ~= "done" then return told(results.why(result), is_different) end
					local wanted = change.package_version
					local is_right = does == "uninstall" and not now or does == "update" and is_different or does == "install" and now ~= nil and (wanted == nil or now.extension_version == wanted)
					if is_right then return told(nil, true) end
					told(does == "update" and "there is no newer version" or program.app_name .. " reported success, but " .. (does == "uninstall" and "it's still there" or "it isn't there"), is_different)
				end)
			end
			--: is(compare, results.Told(results.Nothing))
			local function act()
				local install, remove, update = program.install_file, program.remove_extension, program.update_extension
				if does == "install" and install and package then install(package, compare)
				elseif does == "uninstall" and remove then remove(id, compare)
				elseif does == "update" and update then update(id, compare)
				else fail(program.app_name .. " can't do that") end
			end
			--: is_function(act, {}, {})
			local function save(i)
				--: is(i, Number)
				local one, pack = targets[i], program.pack_extension
				if not one then return act() end
				if not pack then return fail("it couldn't be undone, as " .. program.app_name .. " can't give out what is installed") end
				local version = one.extension_version or ""
				local path, no_path = new_path(one.extension_id, version, program.file_ending or "package")
				if not path then return fail(no_path or "the app's own folder can't be written to") end
				pack(one, path, function(packed)
					if packed.is ~= "done" then
						drop(path)
						return fail("the installed version can't be kept for undo: " .. results.why(packed))
					end
					saved[#saved + 1] = { replaced_id = one.extension_id, replaced_version = version, replaced_package = path }
					save(i + 1)
				end)
			end
			--: is_function(save, { Number }, {})
			save(1)
		end)
	end
	--: is_function(forward, { ExtensionChange, Function({ Optional(String), Boolean }, {}) }, {})

	local function backward(change, told)
		--: is(change, ExtensionChange); is(told, Function({ Optional(String) }, {}))
		local program, id = program_of(change.changed_program), change.changed_id
		if not program then return told("the app wasn't found") end
		local install, remove = program.install_file, program.remove_extension
		if not install or not remove then return told(program.app_name .. " can't do that") end
		look(program, function(there, why)
			if not there then return told(why) end
			if there.program_fixed then return told(there.program_fixed) end
			local meant, before = find(there, id), nil --: is(before, Optional(String))
			if meant and meant.extension_fixed then return told(meant.extension_fixed) end
			for _, one in ipairs(change.replaced_extensions) do
				if one.replaced_id == id then before = one.replaced_version end
				if disk.kind(one.replaced_package) ~= "file" then return told(NOT_KEPT) end
			end
			-- `before` is there where undoing it went wrong halfway.
			local version = meant and (meant.extension_version or "") or nil
			if version ~= change.version_after and version ~= before then return told(version and "version " .. version .. " is installed there now" or "it isn't installed there any more") end

			local function finish(reason)
				--: is(reason, Optional(String))
				look(program, function(after, why_not)
					if reason then return told(reason) end
					if not after then return told("what is installed now isn't known: " .. why_not) end
					local now = find(after, id)
					if (now and now.extension_version) ~= before then return told(program.app_name .. " reported success, but it isn't as it was") end
					told(nil)
				end)
			end
			--: is_function(finish, { Optional(String) }, {})
			-- One that another one needs can only be removed after that one, and nothing says which these are.
			local function take_away(left)
				--: is(left, List(String))
				local failed, reason = {}, nil --: is(failed, List(String)); is(reason, Optional(String))
				local function next_one(i)
					--: is(i, Number)
					local one = left[i]
					if not one then
						if #failed == 0 then return finish(nil) end
						if #failed == #left then return finish(reason) end
						return take_away(failed)
					end
					remove(one, function(result)
						if result.is ~= "done" then failed[#failed + 1], reason = one, results.why(result) else end
						next_one(i + 1)
					end)
				end
				--: is_function(next_one, { Number }, {})
				next_one(1)
			end
			--: is_function(take_away, { List(String) }, {})
			local function put_back(i)
				--: is(i, Number)
				local one = change.replaced_extensions[i]
				if not one then
					local came = {} --: is(came, List(String))
					for _, other in ipairs(change.came_ids) do if find(there, other) then table.insert(came, other == id and 1 or #came + 1, other) end end
					return take_away(came)
				end
				-- What somebody has installed again by now stays.
				if one.replaced_id ~= id and find(there, one.replaced_id) then return put_back(i + 1) end
				install(one.replaced_package, function(result)
					if result.is ~= "done" then return finish(results.why(result)) end
					put_back(i + 1)
				end)
			end
			--: is_function(put_back, { Number }, {})
			put_back(1)
		end)
	end
	--: is_function(backward, { ExtensionChange, Function({ Optional(String) }, {}) }, {})

	local function sentence(why)
		--: is(why, String)
		return why:sub(1, 1):upper() .. why:sub(2) .. "."
	end
	--: is_function(sentence, { String }, { String })
	local function change_of(own)
		--: is(own, ExtensionChange)
		local function kept()
			local replaced, came = {}, {} --: is(replaced, List(Json)); is(came, List(Json))
			for i, one in ipairs(own.replaced_extensions) do replaced[i] = { is = "object", fields = { id = one.replaced_id, version = one.replaced_version, package = one.replaced_package } } end
			for i, one in ipairs(own.came_ids) do came[i] = one end
			local fields = { is = KIND, text = own.change_words, does = own.change_does, program = own.changed_program, id = own.changed_id, replaced = { is = "list", items = replaced }, came = { is = "list", items = came } }
			--: is(fields, Map(String, Json))
			fields.package, fields.version, fields.after = own.from_package, own.package_version, own.version_after
			return { is = "object", fields = fields }
		end
		--: is_function(kept, {}, { Json })
		local change = { text = own.change_words, kept = kept, back = function(told) backward(own, function(why) told(why and sentence(why)) end) end,
			forth = function(told) forward(own, function(why) told(why and sentence(why)) end) end } --: is(change, way.Change)
		return change
	end
	--: is_function(change_of, { ExtensionChange }, { way.Change })

	local function begin(program, own, called, done)
		--: is(program, Extensible); is(own, ExtensionChange); is(called, String); is(done, doing.Done)
		forward(own, function(why, is_different)
			if not is_different and own.from_package then drop(own.from_package) end
			local where = own.change_does == "uninstall" and " from " or " in "
			done(is_different and change_of(own) or nil, why and "Can't " .. own.change_does .. " “" .. called .. "”" .. where .. program.app_name .. ": " .. why .. "." or "")
		end)
	end
	--: is_function(begin, { Extensible, ExtensionChange, String, doing.Done }, {})
	local function change_there(program, extension, does, done)
		--: is(program, Extensible); is(extension, Installed); is(does, OneOf("uninstall", "update")); is(done, doing.Done)
		make_room({})
		local own = { change_words = does .. " “" .. extension.extension_name .. "”" .. (does == "uninstall" and " from " or " in ") .. program.app_name, change_does = does, changed_program = program.program_id,
			changed_id = extension.extension_id, from_package = nil, package_version = nil, replaced_extensions = {}, came_ids = {}, version_after = nil } --: is(own, ExtensionChange)
		begin(program, own, extension.extension_name, done)
	end
	--: is_function(change_there, { Extensible, Installed, OneOf("uninstall", "update"), doing.Done }, {})

	local changing = { install_from = function(program, file, manifest, done)
		make_room({})
		local called = manifest.claimed_name
		local function refuse(why)
			--: is(why, String)
			done(nil, "Can't install “" .. called .. "” in " .. program.app_name .. ": " .. why .. ".")
		end
		--: is_function(refuse, { String }, {})
		local path, why = new_path(manifest.claimed_id, manifest.claimed_version, program.file_ending or "package")
		if not path then return refuse(why or "the app's own folder can't be written to") end
		-- The copy is what is installed: it's what the person was shown, whatever happens to the file, and redo needs it.
		o.copy_package(file, path, function(copied)
			if copied.is ~= "done" then
				drop(path)
				return refuse("the file can't be copied: " .. results.why(copied))
			end
			local own = { change_words = "install “" .. called .. "” " .. manifest.claimed_version .. " in " .. program.app_name, change_does = "install", changed_program = program.program_id, changed_id = manifest.claimed_id,
				from_package = path, package_version = manifest.claimed_version, replaced_extensions = {}, came_ids = {}, version_after = nil } --: is(own, ExtensionChange)
			begin(program, own, called, done)
		end)
	end, uninstall_from = function(program, extension, done) change_there(program, extension, "uninstall", done) end, update_in = function(program, extension, done) change_there(program, extension, "update", done) end,
		change_again = function(data)
			if type(data) ~= "table" or data.is ~= "object" or data.fields.is ~= KIND then return nil end
			return (attempt(function()
				local f = data.fields
				local function text(value) return type(value) == "string" and value or nil end
				--: is_function(text, { Optional(Json) }, { Optional(String) })
				local does = f.does == "install" and "install" or f.does == "uninstall" and "uninstall" or f.does == "update" and "update" or values.wrong("a change")
				local replaced, came = {}, {} --: is(replaced, List(ReplacedExtension)); is(came, List(String))
				for i, one in ipairs(values.items(f.replaced)) do
					local s = values.fields(one)
					replaced[i] = { replaced_id = values.text(s.id), replaced_version = values.text(s.version), replaced_package = values.text(s.package) }
				end
				for i, one in ipairs(values.items(f.came)) do came[i] = values.text(one) end
				local own = { change_words = values.text(f.text), change_does = does, changed_program = values.text(f.program), changed_id = values.text(f.id), from_package = text(f.package), package_version = text(f.version),
					replaced_extensions = replaced, came_ids = came, version_after = text(f.after) } --: is(own, ExtensionChange)
				return change_of(own)
			end))
		end } --: is(changing, ChangingExtensions)
	return changing
end
--: is_function(M.new, { ChangingParts }, { ChangingExtensions })

return M
