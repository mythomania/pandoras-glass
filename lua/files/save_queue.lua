-- Saves the program's own small files without making the thread that draws wait for the disk: fsync, and even a plain write, can take a second while other programs write a lot. A companion process does
-- it (files.save_worker). Everything is carried out in the order in which it was asked for, except that of several replacements of one file that wait for each other only the last is written.
--
--   saving({ start, files, memory, wait, log, told_failing }) -> Saving; told_failing(path, is_failing) (optional): what was to be in this file isn't on the disk, as it couldn't be written, or no longer so; start: worker_process.lua's. files: files.file_system's Files. wait: linux.sockets', to wait for whatever comes next
--     replace(path, bytes, done): all or nothing, also after a power cut. done(ok, why), once it's on the disk or failed. It can be called before replace returns
--     begin(path, failed) -> Writer: creates an empty file that this user alone can read. failed(why): something couldn't be written, and nothing after it will be. Called once
--       Writer: add(text): appends. settled(done): done(ok) when all that was added so far is written, or failed. close()
--     remove(path)
--     read(path) -> bytes, or nil; part(path, from, count) -> bytes, or nil if there is no such file. Both see what isn't on the disk yet
--     waiting() -> how many bytes aren't saved yet. They're in memory
--     finish(): waits until everything is saved, and ends the process. For the end of the program, when no window is open any more
-- If the process can't be started or keeps ending, the program does the work itself.
local worker_processes = require("worker_process")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local streams = require("net.streams")
local telling = require("search.index_protocol")
local works = require("files.save_worker_tasks")

--: SaveCallback = Function({ Boolean, Optional(String) }, {})
--: Writer = { append = Function({ String }, {}), call_when_written = Function({ Function({ Boolean }, {}) }, {}), close = Function({}, {}) }
--: Options = { start = worker_processes.StartWorkerProcess, files = on_disk.FileSystem, memory = memories.Memory, wait = Function({ Number }, { Boolean }), log = Function({ String }, {}), on_write_failure_changed = Optional(Function({ String, Boolean }, {})) }
--: Saving = { replace = Function({ String, String, SaveCallback }, {}), create_file_writer = Function({ String, Function({ String }, {}) }, { Writer }), remove = Function({ String }, {}), read = Function({ String }, { Optional(String) }),
--:   read_range = Function({ String, Number, Number }, { Optional(String) }), get_unsaved_byte_count = Function({}, { Number }), finish = Function({}, {}) }
--: Order = { words = List(String), bytes = Number, done = Function({ String }, {}), after = List(Function({}, {})) }
-- following: what is to be there next. done: whoever waits for it.
--: Replacing = { bytes = String, following = Optional({ bytes = String, done = List(SaveCallback) }) }
--: Piece = { at = Number, text = String }
-- A file that is written in parts. size: with everything in `pieces`, which isn't confirmed yet. saved: how much of it is.
--: Growing = { size = Number, saved = Number, pieces = List(Piece), first = Number, why = Optional(String), is_closed = Boolean, is_removed = Boolean }

-- So many processes may end in a row without having done anything.
local MOST_LOST = 2

return function(o)
	--: is(o, Options)
	local perform = works(o.files, o.memory)
	-- The orders from `first` on aren't confirmed.
	local orders, first, last, waiting = {}, 1, 0, 0 --: is(orders, Map(Number, Order))
	local link, lost, is_alone = nil, 0, false --: is(link, Optional(streams.Link))
	local replacing, growing = {}, {} --: is(replacing, Map(String, Replacing)); is(growing, Map(String, Growing))
	local begin_process

	local function answered(why)
		--: is(why, String)
		--: returns()
		local order = orders[first]
		if not order then return end
		orders[first], first, waiting = nil, first + 1, waiting - order.bytes
		order.done(why)
		for _, f in ipairs(order.after) do f() end
	end
	-- In a loop, as an order that is done can lead to more.
	local is_performing = false
	local function perform_all()
		if is_performing then return end
		is_performing = true
		while true do
			local order = orders[first]
			if not order then break end
			answered(perform(order.words))
		end
		is_performing = false
	end
	local function send(order)
		--: is(order, Order)
		--: returns()
		local own = link
		if own then own:send(telling.encode_texts({ telling.encode_texts(order.words) })) end
	end
	-- Whoever does the work next hasn't opened the files that were begun.
	local function go_on_with_files()
		for path, own in pairs(growing) do
			if own.saved >= 0 and not own.why and not own.is_removed then
				local file = o.files.open_file_for_reading(path)
				local bytes = file and file:read_at(0, own.saved)
				if file then file:close() end
				if bytes then
					first = first - 1
					orders[first] = { words = { "go on", path, bytes:text(0, bytes:size()) }, bytes = 0, done = function() end, after = {} }
				end
			end
		end
	end
	function begin_process()
		--: returns()
		local stream, why = o.start("files/save_worker_start.lua", {})
		if not stream then
			is_alone = true
			o.log("Files are saved without a helper process: " .. (why or ""))
			return
		end
		local read, mine = telling.create_decoder(), nil --: is(mine, Optional(streams.Link))
		mine = streams.create_link(stream, { on_data = function(data)
			for _, message in ipairs(read(data)) do
				lost = 0
				answered(telling.decode_texts(message)[1] or "")
			end
		end, on_ended = function(why_ended)
			if link ~= mine then return end
			link, lost = nil, lost + 1
			o.log("The process that saves files has ended: " .. why_ended)
			if lost >= MOST_LOST then is_alone = true end
			go_on_with_files()
			if not is_alone and first <= last then
				begin_process()
				-- It isn't known which of them were carried out, and none minds being repeated.
				local own = link
				for i = first, last do
					local order = orders[i]
					-- It can end while something is sent. Then this was called again.
					if order and own == link then send(order) end
				end
			end
			if is_alone then perform_all() end
		end })
		link = mine
	end
	local function ask(words, done)
		--: is(words, List(String)); is(done, Function({ String }, {}))
		--: returns()
		if not link and not is_alone then begin_process() end
		local order = { words = words, bytes = #(words[#words] or ""), done = done, after = {} } --: is(order, Order)
		last, waiting = last + 1, waiting + order.bytes
		orders[last] = order
		if is_alone then perform_all() else send(order) end
	end

	local failing = {} --: is(failing, Set(String))
	local function note(path, is_failing)
		--: is(path, String); is(is_failing, Boolean)
		--: returns()
		if (failing[path] or false) == is_failing then return end
		failing[path] = is_failing or nil
		local told = o.on_write_failure_changed
		if told then told(path, is_failing) end
	end
	local function replace_now(path, bytes, done)
		--: is(path, String); is(bytes, String); is(done, List(SaveCallback))
		--: returns()
		local own = { bytes = bytes, following = nil } --: is(own, Replacing)
		replacing[path] = own
		ask({ "replace", path, bytes }, function(why)
			local next_ = own.following
			replacing[path] = nil
			note(path, why ~= "")
			if next_ then replace_now(path, next_.bytes, next_.done) end
			for _, f in ipairs(done) do f(why == "", why ~= "" and why or nil) end
		end)
	end

	local function let_go(path, own)
		--: is(path, String); is(own, Growing)
		--: returns()
		if growing[path] == own and own.saved == own.size and (own.is_closed or own.is_removed) then growing[path] = nil end
	end
	local function part(path, from, count)
		--: is(path, String); is(from, Number); is(count, Number)
		--: returns(Optional(String))
		local own = growing[path]
		if own and own.is_removed then return nil end
		local out, to = {}, from + count --: is(out, List(String))
		local in_file = own and math.min(to, own.saved) - from or count
		if not own or in_file > 0 then
			local file = o.files.open_file_for_reading(path)
			if not file then return nil end
			local bytes = file:read_at(from, in_file)
			file:close()
			if not bytes then return nil end
			out[1] = bytes:text(0, bytes:size())
		end
		if own then
			for i = own.first, #own.pieces do
				local piece = own.pieces[i]
				if piece and piece.at < to and piece.at + #piece.text > from then out[#out + 1] = piece.text:sub(math.max(from - piece.at, 0) + 1, to - piece.at) end
			end
		end
		return table.concat(out)
	end

	local out = { replace = function(path, bytes, done)
		local own = replacing[path]
		if not own then return replace_now(path, bytes, { done }) end
		local all = own.following and own.following.done or {} --: is(all, List(SaveCallback))
		all[#all + 1] = done
		own.following = { bytes = bytes, done = all }
	end, read = function(path)
		local own = replacing[path]
		if own then return own.following and own.following.bytes or own.bytes end
		return (o.files.read_file(path))
	end, read_range = part, get_unsaved_byte_count = function() return waiting end, remove = function(path)
		local own = { size = 0, saved = -1, pieces = {}, first = 1, why = nil, is_closed = true, is_removed = true } --: is(own, Growing)
		growing[path] = own
		ask({ "remove", path }, function()
			note(path, false)
			own.saved = 0
			let_go(path, own)
		end)
	end, create_file_writer = function(path, failed)
		-- saved: -1 until the file is there.
		local own = { size = 0, saved = -1, pieces = {}, first = 1, why = nil, is_closed = false, is_removed = false } --: is(own, Growing)
		growing[path] = own
		local function done(size)
			--: is(size, Number)
			--: returns(Function({ String }, {}))
			return function(why)
				--: is(why, String)
				if own.why then return end
				if why ~= "" then
					own.why = why
					note(path, true)
					return failed(why)
				end
				own.saved = size
				-- The empty file has no piece.
				if size > 0 then
					own.pieces[own.first] = { at = 0, text = "" }
					own.first = own.first + 1
					if own.first > #own.pieces then own.pieces, own.first = {}, 1 end
				end
				let_go(path, own)
			end
		end
		ask({ "begin", path }, done(0))
		return { append = function(text)
			if text == "" or own.why then return end
			local at = own.size
			own.pieces[#own.pieces + 1], own.size = { at = at, text = text }, at + #text
			ask({ "write", path, ("%.0f"):format(at), text }, done(own.size))
		end, call_when_written = function(f)
			local order = orders[last]
			if first > last or not order then return f(own.why == nil) end
			order.after[#order.after + 1] = function() f(own.why == nil) end
		end, close = function()
			own.is_closed = true
			ask({ "end", path }, function() let_go(path, own) end)
		end }
	end, finish = function()
		while first <= last do o.wait(-1) end
		local own = link
		link = nil
		if own then own:close() end
	end } --: is(out, Saving)
	return out
end
