-- Random access to the entries of an archive that can only be read sequentially (files.libarchive). All readers share one pass, so reading the files in order needs only one. Going back,
-- or reading two at the same time, starts again from the beginning.
--
--   entries(tools, open) -> stream(index) -> a files.decompressed_random_access Stream of the content of the index-th entry. open() -> an Archive of files.libarchive at its beginning
local libarchives = require("files.libarchive")
local results = require("results")
local unpacked = require("files.decompressed_random_access")

return function(tools, open)
	--: is(tools, results.EventLoop)
	--: is(open, Function({}, { libarchives.Archive }))
	-- at: the index of the current entry. given: how many bytes of its content were read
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
			tools.schedule(first, tools.now_ms())
		end
	end
	return function(index)
		--: is(index, Number)
		-- How many bytes this stream has returned.
		local own_given, is_over = 0, false
		local stream = { close = function() is_over = true end, read = function(told)
			local steps = results.create_operation_sequence()
			local function finish(result)
				--: is(result, results.Result(String))
				next_one()
				told(result)
			end
			--: is(finish, results.ResultCallback(String))
			local function go_on()
				--: returns()
				if steps.is_canceled() or is_over then return finish({ discriminator = "stopped" }) end
				if archive and (archive.is_closed() or at > index or at == index and given > own_given) then begin() end
				local own = archive or open()
				archive = own
				if at < index then
					return steps.set_current_operation(own.next_entry(function(result)
						if result.discriminator == "done" and result.value.entry then
							at, given = at + 1, 0
							return go_on()
						end
						begin()
						if result.discriminator == "done" then finish(results.failed("it's no longer in the archive")) else finish(result) end
					end))
				end
				steps.set_current_operation(own.read(function(result)
					if result.discriminator ~= "done" then
						begin()
						return finish(result)
					end
					local before = given
					given = given + #result.value
					if result.value ~= "" and given <= own_given then return go_on() end
					local new = result.value:sub(math.max(0, own_given - before) + 1)
					own_given = math.max(own_given, given)
					finish(results.success(new))
				end))
			end
			if is_busy then queue[#queue + 1] = go_on
			else
				is_busy = true
				tools.schedule(go_on, tools.now_ms())
			end
			return steps.operation
		end } --: is(stream, unpacked.Stream)
		return stream
	end
end
