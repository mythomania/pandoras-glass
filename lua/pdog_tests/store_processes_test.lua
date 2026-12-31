-- Several processes with the same store (object_store.store) at the same time.
local support = ...

local opened = support.load("store/opened.lua")
local open, finish, with_file = opened.open, opened.finish, opened.with_file
local eq = support.eq

local T = {}

local LUAJIT, RUN = support.root .. "/bin/luajit", support.root .. "/lua/pdog_tests/store/run.lua"

-- Three processes count one number up at the same time, this one among them.
function T.processes_with_the_same_store_see_what_the_others_did()
	with_file(function(path, directory)
		local keeper = open(path)
		local store = keeper.user_store
		local counter, all = store.get_named_object("counter"), store.find_objects({})
		eq(all.count_items(), 0)
		-- Started in the background; each leaves how it ended in a file.
		assert(support.run(10, "sh", "-c", [[for name in one other; do
			("$1" "$2" other "$3" $name 300 >"$3/$name.txt" 2>&1; echo $? >"$3/$name.part"; mv "$3/$name.part" "$3/$name.done") >/dev/null 2>&1 &
		done]], "sh", LUAJIT, RUN, directory.path))
		local mine, seen, done, is_done = 0, 0, 0, false
		while not is_done do
			for _ = 1, 20 do
				local before = counter.number("count") or 0
				local was_done = store.change({ "count" }, function()
					local now = counter.number("count") or 0
					-- Theirs is there as soon as this one's turn has come.
					if now > before then seen = seen + 1 end
					counter.set("count", now + 1)
				end, function(why)
					assert(not why, why)
					done = done + 1
				end)
				mine, done = mine + 1, done + (was_done and 1 or 0)
			end
			is_done = support.run(5, "sh", "-c", [[sleep 0.01; test -e "$1/one.done" && test -e "$1/other.done"]], "sh", directory.path)
			assert(mine < 100000, "they don't end")
		end
		for _, name in ipairs({ "one", "other" }) do eq(directory.read(name .. ".done"), "0\n", directory.read(name .. ".txt")) end
		finish(keeper)
		keeper.detect_external_changes()
		eq(done, mine) eq(keeper.get_pending_change_count(), 0)
		eq(counter.number("count"), mine + 600) assert(mine > 0 and seen > 0, "never at the same time")
		-- A list from before they began, and the numbers of their changes.
		eq(all.count_items(), 3) eq(store.get_named_object("one").text("title"), "one")
		eq(#store.log(nil, 1e6), mine + 600)
		keeper.close()
	end)
end

return T
