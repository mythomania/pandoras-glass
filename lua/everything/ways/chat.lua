-- Shows a SillyTavern chat (chat_logs.sillytavern) as a document, a piece at a time: the messages of a piece become Markdown, which the Way for documents displays.
-- The file is never read whole. It's walked once, PART bytes at a time, only to learn where each piece begins; a piece is then read from there.
--
--   chat({ document, view_of }) -> { asked, first }: two Ways. document: everything.ways.document's Way. view_of("sillytavern_chat"): "chat" if such files open as one
--     asked: opens when the user asks to see a file as a chat, in a window of its own
--     first: goes before the Way for data, and takes a chat if view_of says so
local changes = require("things.changes")
local chats = require("chat_logs.sillytavern")
local recognized = require("everything.recognized")
local results = require("results")
local thing = require("everything.thing")
local things = require("ui.things")
local way = require("everything.way")

--: Options = { document = way.Way, view_of = Function({ String }, { Optional(String) }) }
--: Ways = { asked = way.Way, first = way.Way }

-- Bytes that are read at once to find the lines; a piece ends with the line that fills it to PIECE_BYTES or PIECE_MESSAGES; a piece of more than MOST_PIECE (one
-- message, then) isn't read.
local PART, PIECE_BYTES, PIECE_MESSAGES, MOST_PIECE = 2 ^ 20, 256 * 1024, 100, 16 * 2 ^ 20
-- Of the first line, which says who talks, so much is kept to be parsed.
local MOST_HEADER = 4 * 2 ^ 20
local ENDINGS = { jsonl = true, ndjson = true } --: is(ENDINGS, Set(String))

local function grouped(count)
	--: is(count, Number)
	local digits = ("%d"):format(count)
	while true do
		local now, found = digits:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if found == 0 then return digits end
		digits = now
	end
end
--: is_function(grouped, { Number }, { String })

return function(o)
	--: is(o, Options)
	local function open_for(is_asked)
		--: is(is_asked, Boolean)
		return function(around, told)
			--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
			if not is_asked and o.view_of("sillytavern_chat") ~= "chat" then return told(nil) end
			around.begins(function(begins)
				if begins.is ~= "done" then return told(nil) end
				if not recognized.is(begins.value, "sillytavern_chat") then
					if is_asked then around.refuse("Can't show “" .. around.thing.name .. "” as a chat: not a SillyTavern chat.") end
					return told(nil)
				end
				local noted, is_closed = changes.new(), false
				-- starts[i]: the byte at which piece i begins; before[i]: how many messages are before it. Known up to `scanned`; is_all: that is the end of the file.
				local starts, before, scanned, is_all = {}, {}, 0, false --: is(starts, List(Number)); is(before, List(Number))
				-- Of the line that the walk is in: where it begins, and whether anything is in it. messages: how many are known.
				local line_from, has_text, messages = 0, false, 0
				local header_text, header = {}, nil --: is(header_text, List(String)); is(header, Optional(chats.Header))
				local shown, text = 1, ""
				-- The address of the file as it was when it was last looked for: all parts are read of that one, and fail once the file is another.
				local file_at = around.part.value.at
				local function read_range(from, count, hear)
					--: is(from, Number); is(count, Number); is(hear, results.Told(String))
					if type(file_at) ~= "string" then return hear(results.failed("The path no longer points to a file.")) end
					around.reach.call(file_at, "read_part", { is = "object", fields = { from_byte = from, count_bytes = count } }, function(got)
						if got.is ~= "done" then return hear(got) end
						local value = got.value.value
						if type(value) ~= "string" then return hear(results.failed("The file has no readable content.")) end
						hear(results.done(value))
					end)
				end
				--: is_function(read_range, { Number, Number, results.Told(String) }, {})
				local function end_line(to)
					--: is(to, Number)
					if not header then
						header = chats.header(table.concat(header_text)) or { user = "You", character = "", created = nil }
						header_text, starts[1], before[1] = {}, to, 0
					elseif has_text then
						messages = messages + 1
						local from = starts[#starts] or 0
						if to - from >= PIECE_BYTES or messages - (before[#before] or 0) >= PIECE_MESSAGES then starts[#starts + 1], before[#before + 1] = to, messages end
					end
					line_from, has_text = to, false
				end
				--: is_function(end_line, { Number }, {})
				-- Walks the next PART bytes. hear(nil), or hear(why).
				local function walk(hear)
					--: is(hear, Function({ Optional(String) }, {}))
					read_range(scanned, PART, function(got)
						if got.is ~= "done" then return hear(results.why(got)) end
						local part, at = got.value, 1
						while true do
							local stop = part:find("\n", at, true)
							local some = part:find("%S", at)
							if some and some < (stop or #part + 1) then has_text = true end
							if not header and #header_text < MOST_HEADER / PART then header_text[#header_text + 1] = part:sub(at, (stop or #part + 1) - 1) end
							if not stop then break end
							end_line(scanned + stop)
							at = stop + 1
						end
						scanned = scanned + #part
						if #part < PART then
							if scanned > line_from then end_line(scanned) end
							-- No piece begins at the end of the file.
							if #starts > 1 and starts[#starts] == scanned then starts[#starts], before[#before] = nil, nil end
							is_all = true
						end
						hear(nil)
					end)
				end
				--: is_function(walk, { Function({ Optional(String) }, {}) }, {})
				-- Walks until the end of piece i is known.
				local function walk_to(i, hear)
					--: is(i, Number); is(hear, Function({ Optional(String) }, {}))
					if is_all or starts[i + 1] then return hear(nil) end
					walk(function(why)
						if why then return hear(why) end
						walk_to(i, hear)
					end)
				end
				--: is_function(walk_to, { Number, Function({ Optional(String) }, {}) }, {})
				-- Reads piece i, or the last one if there are fewer, as Markdown.
				local function load(i, hear)
					--: is(i, Number); is(hear, results.Told(String))
					walk_to(i, function(why)
						if why then return hear(results.failed(why)) end
						local now = header
						if not now then return hear(results.failed("the file has no first line")) end
						local at = math.max(1, math.min(i, #starts))
						local from = starts[at] or scanned
						local to = starts[at + 1] or scanned
						shown = at
						noted:wrote("pieces")
						local front = chats.front(now) .. "\n\n"
						if to - from > MOST_PIECE then return hear(results.done(front .. "*Message " .. grouped((before[at] or 0) + 1) .. " is larger than " .. MOST_PIECE / 2 ^ 20 .. " MiB and isn't shown.*\n")) end
						if to <= from then return hear(results.done(front .. "*No messages.*\n")) end
						read_range(from, to - from, function(got)
							if got.is ~= "done" then return hear(got) end
							local all = {} --: is(all, List(chats.Message))
							for line in got.value:gmatch("[^\n]+") do
								local one = line:find("%S") and chats.message(line)
								if one then all[#all + 1] = one
								elseif line:find("%S") then all[#all + 1] = { name = "Unreadable line", is_user = false, is_system = true, sent = nil, text = "", swipes = {}, chosen = nil } end
							end
							hear(results.done(front .. chats.markdown(all) .. "\n"))
						end)
					end)
				end
				--: is_function(load, { Number, results.Told(String) }, {})
				-- The rest of the file is walked between other work, so that the number of messages and the last piece are known.
				local function walk_on()
					if is_closed or is_all then return end
					around.timers:after(0, function()
						if is_closed then return end
						walk(function(why)
							noted:wrote("pieces")
							if not why then walk_on() end
						end)
					end)
				end
				load(1, function(first)
					if first.is ~= "done" then
						if is_asked then around.refuse("Can't show “" .. around.thing.name .. "” as a chat: " .. results.why(first) .. ".") end
						return told(nil)
					end
					text = first.value
					local function part_of(one)
						--: is(one, thing.Thing)
						return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".md", value = {}, can = {} }
					end
					--: is_function(part_of, { thing.Thing }, { thing.Thing })
					local function read_again(hear)
						--: is(hear, results.Told(String))
						-- The file can be another one by now.
						starts, before, scanned, is_all, line_from, has_text, messages, header_text, header = {}, {}, 0, false, 0, false, 0, {}, nil
						around.reach.find(around.at(), function(found)
							if found.is ~= "done" then return hear(found) end
							local one = thing.read(around.types, found.value.type, found.value.value)
							local now = one and thing.part(around.types, one, "files.file.File")
							file_at = now and now.value.at
							load(shown, function(got)
								if got.is == "done" then text = got.value else end
								walk_on()
								hear(got)
							end)
						end)
					end
					--: is_function(read_again, { results.Told(String) }, {})
					local derived = { is_draft = false, is_derived = true, format = "chat_markdown", timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = around.saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
						log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = read_again,
						replace = function(_, hear) hear(results.failed("A chat shown as a document can't be edited.")) end, note = around.note, label = around.label, key = around.key, at = around.at, follow = around.follow, follow_link = around.follow_link, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
						did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
					o.document.open(derived, function(view)
						if not view then return told(nil) end
						local is_turning = false
						local function turn(to)
							--: is(to, Number)
							if is_turning then return end
							is_turning = true
							load(to, function(got)
								is_turning = false
								if got.is ~= "done" then return around.say("Can't read the chat: " .. results.why(got) .. ".") end
								text = got.value
								-- Another piece is read from its beginning.
								local place = around.kept:place("document")
								place:set({ key = nil, index = 1, offset = 0, x = nil })
								place.changes:wrote("")
								local reload = view.reload
								if reload then reload(function(why) if why then around.say(why) end end) end
							end)
						end
						--: is_function(turn, { Number }, {})
						local page, close = view.page, view.close
						view.page = function()
							noted:read("pieces")
							local own = page()
							local top = {} --: is(top, List(things.Thing))
							for i, one in ipairs(own.top) do top[i] = one end
							local from, to = (before[shown] or 0) + 1, before[shown + 1] or messages
							local said = to < from and "No messages" or "Messages " .. grouped(from) .. "–" .. grouped(to) .. (is_all and " of " .. grouped(messages) or "")
							local last = is_all and #starts or nil
							top[#top + 1] = { kind = "group", key = "chat pieces", look = own.look.both, children = {
								{ kind = "text", key = "where", look = own.look.path, text = said },
								{ kind = "button", key = "first", look = own.look.choice, text = "First", off = shown <= 1, press = function() turn(1) end },
								{ kind = "button", key = "earlier", look = own.look.choice, text = "Earlier", off = shown <= 1, press = function() turn(shown - 1) end },
								{ kind = "button", key = "later", look = own.look.choice, text = "Later", off = is_all and shown >= #starts, press = function() turn(shown + 1) end },
								{ kind = "button", key = "last", look = own.look.choice, text = "Last", off = not last or shown >= last, press = function() if last then turn(last) end end },
							} }
							return { title = own.title, look = own.look, top = top, main = own.main }
						end
						view.close = function(tell)
							is_closed = true
							return close(tell)
						end
						walk_on()
						told(view)
					end)
				end)
			end)
		end
	end
	--: is_function(open_for, { Boolean }, { Function({ way.Around, Function({ Optional(way.View) }, {}) }, {}) })
	local asked = { id = "chat", shows = "files.file.File", open = open_for(true), asked = { action = "show_as_chat", control = nil, fits = function(name, _, _, formats)
		if formats then return formats.sillytavern_chat == true end
		return ENDINGS[(name:match("%.([^.]+)$") or ""):lower()] == true
	end, title = function(name) return "Chat in " .. name end } } --: is(asked, way.Way)
	local first = { id = "chat", shows = "files.file.File", open = open_for(false) } --: is(first, way.Way)
	local own = { asked = asked, first = first } --: is(own, Ways)
	return own
end
