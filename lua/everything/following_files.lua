-- Reports changes of what a path leads to, also when the file, a link on the way or one of its folders doesn't exist yet, is
-- removed and made again, or is replaced by a rename.
--
--   following_files.new({ files, follow, at_of }) -> follow_file. files: as leading.watched takes them. follow: everything.following's. at_of(path): the address of a folder
--   follow_file(path, hear) -> stop(). hear(): the file may have changed; also called when following has begun, because changes until then aren't reported
local following = require("everything.following")
local leading = require("files.leading")

local M = {}

--: Hear = Function({}, {})
--: Options = { files = leading.WatchedFiles, follow = following.Follow, at_of = Function({ String }, { String }) }

function M.new(o)
	--: is(o, Options)
	return function(path, hear)
		--: is(path, String); is(hear, Hear)
		local stops, said, is_over = {}, "", false --: is(stops, List(Function({}, {}))); is(said, String)
		local function stop_all(list)
			--: is(list, List(Function({}, {})))
			for _, stop in ipairs(list) do stop() end
		end
		--: is_function(stop_all, { List(Function({}, {})) }, {})
		-- is_replaced: a folder on the way may be another one now, which its follower doesn't notice.
		local function again(is_replaced)
			--: is(is_replaced, Boolean)
			if is_over then return end
			local all, names = leading.watched(o.files, path), {} --: is(names, List(String))
			for i, one in ipairs(all) do names[i] = one.directory .. "\0" .. one.name end
			local now = table.concat(names, "\0")
			if now == said and not is_replaced then return end
			local before = stops
			stops, said = {}, now
			-- Otherwise folders in both are followed without a gap.
			if is_replaced then stop_all(before) end
			for i, one in ipairs(all) do
				local is_above = one.is_above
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
				stops[i] = o.follow(o.at_of(one.directory), one.name, changed, began)
			end
			if not is_replaced then stop_all(before) end
		end
		--: is_function(again, { Boolean }, {})
		again(false)
		return function()
			is_over = true
			stop_all(stops)
		end
	end
end
--: is_function(M.new, { Options }, { Function({ String, Hear }, { Function({}, {}) }) })

return M
