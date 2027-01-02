-- Reports changes of what a path leads to, also when the file, a link on the way or one of its folders doesn't exist yet, is
-- removed and made again, or is replaced by a rename.
--
--   following_files.new({ files, follow, at_of }) -> follow_file. files: as leading.watched takes them. follow: pdog.folder_watcher's. at_of(path): the address of a folder
--   follow_file(path, hear) -> stop(). hear(): the file may have changed; also called when following has begun, because changes until then aren't reported
local following = require("pdog.folder_watcher")
local leading = require("files.link_resolution")

local M = {}

--: Hear = Function({}, {})
--: Options = { files = leading.WatchPathInspector, follow = following.Follow, at_of = Function({ String }, { String }) }
--: is_data_type(Options)

function M.new(o)
	--: is(o, Options)
	--: returns(Function({ String, Hear }, { Function({}, {}) }))
	return function(path, hear)
		--: is(path, String); is(hear, Hear)
		local stops, said, is_over = {}, "", false --: is(stops, List(Function({}, {}))); is(said, String)
		local function stop_all(list)
			--: is(list, List(Function({}, {})))
			--: returns()
			for _, stop in ipairs(list) do stop() end
		end
		-- is_replaced: a folder on the way may be another one now, which its follower doesn't notice.
		local function again(is_replaced)
			--: is(is_replaced, Boolean)
			--: returns()
			if is_over then return end
			local all, names = leading.list_watch_locations(o.files, path), {} --: is(names, List(String))
			for i, one in ipairs(all) do names[i] = one.directory_path .. "\0" .. one.base_name end
			local now = table.concat(names, "\0")
			if now == said and not is_replaced then return end
			local before = stops
			stops, said = {}, now
			-- Otherwise folders in both are followed without a gap.
			if is_replaced then stop_all(before) end
			for i, one in ipairs(all) do
				local is_above = one.is_ancestor
				local function changed()
					if is_over then return end
					again(is_above)
					hear()
				end
				--: is(changed, following.Hear)
				local function began()
					if is_over then return end
					again(false)
					hear()
				end
				--: is(began, following.Hear)
				stops[i] = o.follow(o.at_of(one.directory_path), one.base_name, changed, began)
			end
			if not is_replaced then stop_all(before) end
		end
		again(false)
		return function()
			is_over = true
			stop_all(stops)
		end
	end
end

return M
