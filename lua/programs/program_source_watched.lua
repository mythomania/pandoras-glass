-- From lua/programs/program_source.lua. Made by tools/watched/write.lua: don't change it here.
local program_source = require("programs.program_source")
local plans_watched = require("plans.plan_watched")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Installed_originals = weak_map() --: is(Installed_originals, Map(program_source.Installed, program_source.Installed))
local Available_originals = weak_map() --: is(Available_originals, Map(program_source.Available, program_source.Available))
local ProgramSource_originals = weak_map() --: is(ProgramSource_originals, Map(program_source.ProgramSource, program_source.ProgramSource))

function kinds.Installed(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, program_source.Installed)
		return "Installed { name = " .. watching.text(watcher, "Installed.name").describe(value.name) .. ", version = " .. watching.optional(watching.text(watcher, "Installed.version")).describe(value.version) .. ", size_bytes = " .. watching.optional(watching.number).describe(value.size_bytes) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, program_source.Installed)
		return Installed_originals[value] or value
	end, wrap = function(value)
		--: is(value, program_source.Installed)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			version = value.version,
			size_bytes = value.size_bytes,
			plan_removal = watching.called(watcher, on, "plan_removal", value.plan_removal, plans_watched.kinds.Plan(watcher)),
			plan_update = value.plan_update and watching.called(watcher, on, "plan_update", value.plan_update, plans_watched.kinds.Plan(watcher)) or nil,
		} --: is(wrapped, program_source.Installed)
		Installed_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Installed, { Watcher }, { watching.Kind(program_source.Installed) })

function kinds.Available(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, program_source.Available)
		return "Available { name = " .. watching.text(watcher, "Available.name").describe(value.name) .. ", version = " .. watching.optional(watching.text(watcher, "Available.version")).describe(value.version) .. ", about = " .. watching.optional(watching.text(watcher, "Available.about")).describe(value.about) .. ", is_installed = " .. watching.optional(watching.boolean).describe(value.is_installed) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, program_source.Available)
		return Available_originals[value] or value
	end, wrap = function(value)
		--: is(value, program_source.Available)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			version = value.version,
			about = value.about,
			is_installed = value.is_installed,
			plan_installation = watching.called(watcher, on, "plan_installation", value.plan_installation, plans_watched.kinds.Plan(watcher)),
		} --: is(wrapped, program_source.Available)
		Available_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Available, { Watcher }, { watching.Kind(program_source.Available) })

function kinds.ProgramSource(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "ProgramSource"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, program_source.ProgramSource)
		return ProgramSource_originals[value] or value
	end, wrap = function(value)
		--: is(value, program_source.ProgramSource)
		local function on() return describe() end
		local wrapped = {
			list_installed = watching.called(watcher, on, "list_installed", value.list_installed, watching.list(kinds.Installed(watcher))),
			search = watching.called_with(watcher, on, "search", value.search, watching.text(watcher, "ProgramSource.search"), watching.part(watcher, on, "search's list_more", kinds.Available(watcher))),
			plan_updates = watching.called(watcher, on, "plan_updates", value.plan_updates, plans_watched.kinds.Plan(watcher)),
			list_earlier = value.list_earlier and watching.called(watcher, on, "list_earlier", value.list_earlier, watching.list(plans_watched.kinds.Earlier(watcher))) or nil,
		} --: is(wrapped, program_source.ProgramSource)
		ProgramSource_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.ProgramSource, { Watcher }, { watching.Kind(program_source.ProgramSource) })

function M.ProgramSource(value, watcher)
	--: is(value, program_source.ProgramSource)
	--: is(watcher, Watcher)
	return kinds.ProgramSource(watcher).wrap(value)
end
--: is_function(M.ProgramSource, { program_source.ProgramSource, Watcher }, { program_source.ProgramSource })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
