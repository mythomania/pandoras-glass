-- Grammars that come packed, for a system that loads libraries only from files: each is unpacked into a folder when a text first needs it, by a process of its own (writing.unpacking_companion).
--
--   unpacking({ start, files, folder, log }) -> places(files, told), for writing.tree_colors. start: from worker_process.lua; folder(): where they go, which only this user can write, or nil and why
--     told(where): by file, where a process can load it. One that can't be unpacked isn't in it
--
-- Beside the packed ones is checksums.txt, as sha256sum writes it, with the SHA-256 of each when it's unpacked. It's compared before the first use each time that the program runs, also of what was already there.
-- The names have a part of it, so that after an update the new ones are used, and what isn't in that list any more is removed.
local worker_processes = require("worker_process")
local on_disk = require("files.file_system")
local path = require("path")
local streams = require("net.streams")
local telling = require("search.index_protocol")

-- Characters of the checksum in a name.
local SHORT = 16

--: Options = { start = worker_processes.StartWorkerProcess, files = on_disk.Files, folder = Function({}, { Optional(String), Optional(String) }), log = Function({ String }, {}) }
--: Places = Function({ List(String), Function({ Map(String, String) }, {}) }, {})
--: Question = { words = List(String), told = Function({ String }, {}) }

return function(o)
	--: is(o, Options)
	local ready, waiting, asked, link = {}, {}, nil, nil
	--: is(ready, Map(String, String)); is(waiting, List(Question)); is(asked, Optional(Question)); is(link, Optional(streams.Link))
	local go_on

	local function answered(why)
		--: is(why, String)
		--: returns()
		local question = asked
		asked = nil
		if question then question.told(why) end
		go_on()
	end

	-- One after the other. The process ends when there is nothing left.
	function go_on()
		--: returns()
		if asked then return end
		local question, own = table.remove(waiting, 1), link
		if not question then
			link = nil
			if own then own:close() end
			return
		end
		asked = question
		if not own then
			local stream, why = o.start("writing/unpacking_start.lua", {})
			if not stream then return answered(why or "no process can be started") end
			local read = telling.create_decoder()
			own = streams.create_link(stream, { on_data = function(data) for _, message in ipairs(read(data)) do answered(telling.decode_texts(message)[1] or "") end end,
				on_ended = function(why_ended)
					link = nil
					answered("the process that unpacks has ended: " .. why_ended)
				end })
			link = own
		end
		own:send(telling.encode_texts({ telling.encode_texts(question.words) }))
	end

	local function ask(words, told)
		--: is(words, List(String)); is(told, Function({ String }, {}))
		--: returns()
		waiting[#waiting + 1] = { words = words, told = told }
	end

	local sums, is_clean = {}, false --: is(sums, Map(String, Map(String, String)))
	local function sums_beside(file)
		--: is(file, String)
		--: returns(Map(String, String))
		local directory = path.dirname(file)
		local known = sums[directory]
		if known then return known end
		local all = {} --: is(all, Map(String, String))
		for sum, name in (o.files.read_file(path.join(directory, "checksums.txt")) or ""):gmatch("(%x+) [ *]([^\r\n]+)") do if #sum == 64 then all[name] = sum:lower() end end
		sums[directory] = all
		return all
	end
	local function name_of(name, sum)
		--: is(name, String); is(sum, String)
		--: returns(String)
		local stem, ending = name:match("^(.*)(%.[^.]*)$")
		return (stem or name) .. "-" .. sum:sub(1, SHORT) .. (ending or "")
	end

	local function places(files, told)
		--: is(files, List(String)); is(told, Function({ Map(String, String) }, {}))
		local left, where = 1, {} --: is(where, Map(String, String))
		local function done()
			left = left - 1
			if left == 0 then told(where) end
		end
		local folder, trouble = o.folder()
		if not folder then o.log("no grammar can be unpacked: " .. (trouble or "")) end
		for _, file in ipairs(files) do
			local known, name = ready[file], file:match("([^/]+)%.gz$")
			if known then where[file] = known
			elseif not name then where[file] = file
			elseif folder then
				local all = sums_beside(file)
				if not is_clean then
					is_clean = true
					local words = { "only", folder } --: is(words, List(String))
					for one, sum in pairs(all) do words[#words + 1] = name_of(one, sum) end
					ask(words, function(why) if why ~= "" then o.log("old grammars are still there: " .. why) end end)
				end
				local sum = all[name]
				if not sum then o.log(name .. " isn't used, as its checksum is unknown")
				else
					local to = path.join(folder, name_of(name, sum))
					left = left + 1
					ask({ "unpack", file, to, sum }, function(why)
						if why == "" then ready[file], where[file] = to, to else o.log(name .. " isn't used: " .. why) end
						done()
					end)
				end
			end
		end
		done()
		go_on()
	end
	--: is(places, Places)
	return places
end
