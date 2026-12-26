-- The contents of an archive that can only be gone through from the beginning (files.libarchive), as if any of them could be read. All readers share one way through it,
-- so reading one file after the other goes through it once. Who jumps back, or reads two at the same time, begins anew.
--
--   entries(tools, open) -> stream(index) -> a files.unpacked Stream of the content of the index-th entry. open() -> an Archive of files.libarchive at its beginning
local libarchives = require("files.libarchive")
local results = require("results")
local unpacked = require("files.unpacked")

return function(tools, open)
	--: is(tools, results.Tools)
	--: is(open, Function({}, { libarchives.Archive }))
	-- at: the entry that it's in. given: how much of its content came
	local archive, at, given = nil, 0, 0
	--: is(archive, Optional(libarchives.Archive))
	local queue, is_busy = {}, false
	--: is(queue, List(Function({}, {})))
	local function begin()
		if archive then archive.close() end
		archive, at, given = nil, 0, 0
	end
	local function next_one()
		is_busy = false
		local first = table.remove(queue, 1)
		if first then
			is_busy = true
			tools.wake(first, tools.now_ms())
		end
	end
	return function(index)
		--: is(index, Number)
		-- How much of it this one has told.
		local own_given, is_over = 0, false
		local stream = { close = function() is_over = true end, read = function(told)
			local steps = results.steps()
			local function finish(result)
				--: is(result, results.Result(String))
				next_one()
				told(result)
			end
			--: is(finish, results.Told(String))
			local function go_on()
				if steps.is_stopped() or is_over then return finish({ is = "stopped" }) end
				if archive and (archive.is_closed() or at > index or at == index and given > own_given) then begin() end
				local own = archive or open()
				archive = own
				if at < index then
					return steps.now(own.next_entry(function(result)
						if result.is == "done" and result.value.entry then
							at, given = at + 1, 0
							return go_on()
						end
						begin()
						if result.is == "done" then finish(results.failed("it isn't in the archive any more")) else finish(result) end
					end))
				end
				steps.now(own.read(function(result)
					if result.is ~= "done" then
						begin()
						return finish(result)
					end
					local before = given
					given = given + #result.value
					if result.value ~= "" and given <= own_given then return go_on() end
					local new = result.value:sub(math.max(0, own_given - before) + 1)
					own_given = math.max(own_given, given)
					finish(results.done(new))
				end))
			end
			--: is_function(go_on, {}, {})
			if is_busy then queue[#queue + 1] = go_on
			else
				is_busy = true
				tools.wake(go_on, tools.now_ms())
			end
			return steps.running
		end } --: is(stream, unpacked.Stream)
		return stream
	end
end
