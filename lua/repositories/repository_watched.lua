-- From lua/repositories/repository.lua. Made by tools/watched/write.lua: don't change it here.
local repository = require("repositories.repository")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Version_originals = weak_map() --: is(Version_originals, Map(repository.Version, repository.Version))
local Repository_originals = weak_map() --: is(Repository_originals, Map(repository.Repository, repository.Repository))

function kinds.Version(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, repository.Version)
		return "Version { description = " .. watching.text(watcher, "Version.description").describe(value.description) .. ", author_name = " .. watching.text(watcher, "Version.author_name").describe(value.author_name) .. ", saved_at_unix_seconds = " .. watching.number.describe(value.saved_at_unix_seconds) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Version)
		return Version_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Version)
		local function on() return describe(value) end
		local wrapped = {
			description = value.description,
			author_name = value.author_name,
			saved_at_unix_seconds = value.saved_at_unix_seconds,
			bring_back = watching.called_with(watcher, on, "bring_back", value.bring_back, watching.text(watcher, "Version.bring_back"), kinds.Version(watcher)),
		} --: is(wrapped, repository.Version)
		Version_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Version, { Watcher }, { watching.Kind(repository.Version) })

function kinds.Repository(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Repository"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, repository.Repository)
		return Repository_originals[value] or value
	end, wrap = function(value)
		--: is(value, repository.Repository)
		local function on() return describe() end
		local wrapped = {
			list_versions = watching.called(watcher, on, "list_versions", value.list_versions, watching.part(watcher, on, "list_versions's list_more", kinds.Version(watcher))),
			save_version = watching.called_with(watcher, on, "save_version", value.save_version, watching.text(watcher, "Repository.save_version"), kinds.Version(watcher)),
		} --: is(wrapped, repository.Repository)
		Repository_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Repository, { Watcher }, { watching.Kind(repository.Repository) })

function M.Repository(value, watcher)
	--: is(value, repository.Repository)
	--: is(watcher, Watcher)
	return kinds.Repository(watcher).wrap(value)
end
--: is_function(M.Repository, { repository.Repository, Watcher }, { repository.Repository })

return M
