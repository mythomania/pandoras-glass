-- extensions/ and pdog.changing_extensions: what a manifest says, and undoing what was changed in another program, against a made-up one.
local changing = require("pdog.changing_extensions")
local listed = require("extensions.listed_extensions")
local manifests = require("extensions.vscode_manifest")
local results = require("results")
local support = ...
local eq = support.eq

local T = {}

function T.a_manifest_with_translations()
	local own = assert(manifests.read([[{"name":"harbor","displayName":"%title%","publisher":"made-up","version":"1.2.0","engines":{"vscode":"^1.60.0"},"main":"a.js",
		"contributes":{"commands":[{"command":"harbor.open","title":"Open"}]},"extensionPack":["made-up.other"]}]], [[{"title":"Harbor tools"}]]))
	eq(own.claimed_id, "made-up.harbor")
	eq(own.claimed_name, "Harbor tools")
	eq(own.has_code, true)
	eq(own.contributions[1].point_count, 1)
	eq(own.brought_ids[1], "made-up.other")
end

function T.a_manifest_that_is_none()
	local own, why = manifests.read("{ this is not json", nil)
	eq(own, nil)
	eq(type(why), "string")
	eq(manifests.read([[{"name":"harbor"}]], nil), nil)
end

-- A program whose extensions are a table, and whose packages are files with "id version" in them.
local function made_up(files, fixed)
	local own, there = { said = nil }, {}
	local tools = { now_ms = function() return 0 end, schedule = function() end }
	local running = { cancel = function() end }
	local function finish(told)
		told(own.said and results.failed(own.said) or results.success_without_value)
		return running
	end
	own.there = there
	own.program = { program_id = "made-up", app_name = "Made-up", file_ending = "pkg", activation_notice = nil, file_notice = nil, list_extensions = function(told)
		local all = {}
		for id, version in pairs(there) do all[#all + 1] = { extension_id = id, extension_name = id, extension_version = version, extension_about = nil, extension_folder = nil, also_removed_extension_ids = {}, extension_fixed = fixed } end
		told(results.success_with_data_losses({ extensions = all, program_fixed = nil }, {}))
		return running
	end, install_file = function(path, told)
		local id, version = files.read_file(path):match("^(%S+) (%S+)$")
		if not own.said then there[id] = version end
		return finish(told)
	end, remove_extension = function(id, told)
		if not own.said then there[id] = nil end
		return finish(told)
	end, update_extension = nil, pack_extension = function(extension, path, told)
		assert(files.replace_file_without_sync(path, extension.extension_id .. " " .. extension.extension_version))
		told(results.success_without_value)
		return running
	end }
	own.listed = listed(tools, { own.program })
	return own
end

local function trial(fixed, run)
	local directory, files = support.directory(), support.files.get_file_system()
	local own = made_up(files, fixed)
	local function changes()
		return changing.new({ listed_extensions = own.listed, extensible_programs = { own.program }, packages_folder = directory.path .. "/kept", package_files = files, copy_package = function(file, path, told)
			assert(files.replace_file_without_sync(path, file))
			told(results.success_without_value)
		end })
	end
	local function install(version)
		local change, why
		changes().install_from(own.program, "a.b " .. version, { claimed_id = "a.b", claimed_name = "B", claimed_version = version }, function(...) change, why = ... end)
		return change, why
	end
	-- Undoes or redoes it as after a restart: from what was kept.
	local function again(change, how)
		local why = "it wasn't called"
		assert(changes().change_again(change.kept()))[how](function(said) why = said end)
		return why
	end
	local ok, trouble = xpcall(function() run(own, install, again, changes) end, support.traceback)
	directory.remove()
	if not ok then error(trouble, 0) end
end

function T.a_newer_version_is_undone()
	trial(nil, function(own, install, again)
		assert(install("1"))
		local change = assert(install("2"))
		eq(own.there["a.b"], "2")
		eq(again(change, "back"), nil)
		eq(own.there["a.b"], "1")
	end)
end

function T.uninstalling_is_undone_and_redone()
	trial(nil, function(own, install, _, changes)
		install("1")
		local change
		changes().uninstall_from(own.program, { extension_id = "a.b", extension_name = "B", also_removed_extension_ids = {} }, function(done) change = done end)
		eq(own.there["a.b"], nil)
		local why
		change.back(function(said) why = said end)
		eq(why, nil)
		eq(own.there["a.b"], "1")
		change.forth(function(said) why = said end)
		eq(why, nil)
		eq(own.there["a.b"], nil)
	end)
end

function T.what_somebody_changed_since_stays()
	trial(nil, function(own, install, again)
		local change = assert(install("1"))
		own.there["a.b"] = "3"
		eq(again(change, "back"), "Version 3 is installed there now.")
		eq(own.there["a.b"], "3")
	end)
end

function T.a_program_that_refuses()
	trial(nil, function(own, install)
		own.said = "no"
		local change, why = install("1")
		eq(change, nil)
		eq(why, "Can't install “B” in Made-up: no.")
	end)
end

function T.one_that_is_managed_elsewhere()
	trial("it's managed by Nix", function(own, install)
		own.there["a.b"] = "1"
		local change, why = install("2")
		eq(change, nil)
		eq(why, "Can't install “B” in Made-up: it's managed by Nix.")
		eq(own.there["a.b"], "1")
	end)
end

return T
