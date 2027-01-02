-- Shows a SillyTavern chat (chat_logs.sillytavern) as a document, a piece at a time: the messages of a piece become Markdown, which the Way for documents displays.
-- The file is never read whole. It's walked once, PART bytes at a time, only to learn where each piece begins; a piece is then read from there.
--
--   chat({ document, view_of }) -> an Other of pdog.viewers.alternative_views: the chat as another view of the file, in the same window. document: pdog.viewers.document's Way.
--     view_of("sillytavern_chat"): "chat" if such files open as one
local also = require("pdog.viewers.alternative_views")
local changes = require("object_store.change_tracking")
local chats = require("chat_logs.sillytavern")
local recognized = require("pdog.content_detection")
local results = require("results")
local thing = require("pdog.resource")
local things = require("ui.page_description")
local way = require("pdog.viewer")
local json = require("web.json")

--: local json_codec_types = require("web.json_codec_types")
--: Options = { document = way.Viewer, view_of = Function({ String }, { Optional(String) }), file_byte_range_codec = json_codec_types.FileByteRangeCodec }
--: is_data_type(Options)
--: extends(Options, json_codec_types.FileByteRangeCodecNeed)

-- Bytes that are read at once to find the lines; a piece ends with the line that fills it to PIECE_BYTES or PIECE_MESSAGES; a piece of more than MOST_PIECE (one
-- message, then) isn't read.
local PART, PIECE_BYTES, PIECE_MESSAGES, MOST_PIECE = 2 ^ 20, 256 * 1024, 100, 16 * 2 ^ 20
-- Of the first line, which says who talks, so much is kept to be parsed.
local MOST_HEADER = 4 * 2 ^ 20

local function grouped(count)
	--: is(count, Number)
	--: returns(String)
	local digits = ("%d"):format(count)
	while true do
		local now, found = digits:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if found == 0 then return digits end
		digits = now
	end
end

local CHAT = { id = "sillytavern_chat", value = "chat", label = "SillyTavern chat" } --: is(CHAT, also.Kind)

return function(o)
	--: is(o, Options)
	local function open_for()
		--: returns(Function({ way.ViewerContext, Function({ Optional(way.View) }, {}) }, {}))
		return function(around, told)
			--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
			around.begins(function(begins)
				if begins.discriminator ~= "done" then return told(nil) end
				if not recognized.is(begins.value, "sillytavern_chat") then return told(nil) end
				local noted, is_closed = changes.create_change_log(), false
				-- starts[i]: the byte at which piece i begins; before[i]: how many messages are before it. Known up to `scanned`; is_all: that is the end of the file.
				local starts, before, scanned, is_all = {}, {}, 0, false --: is(starts, List(Number)); is(before, List(Number))
				-- Of the line that the walk is in: where it begins, and whether anything is in it. messages: how many are known.
				local line_from, has_text, messages = 0, false, 0
				local header_text, header = {}, nil --: is(header_text, List(String)); is(header, Optional(chats.Header))
				local shown, text = 1, ""
				-- The address of the file as it was when it was last looked for: all parts are read of that one, and fail once the file is another.
				local file_at = around.viewed_part.value.at
				local function read_range(from, count, hear)
					--: is(from, Number); is(count, Number); is(hear, results.ResultCallback(String))
					--: returns()
					if type(file_at) ~= "string" then return hear(results.failed("The path no longer points to a file.")) end
					around.resource_client.call(file_at, "read_part", json.parse_surrogateescape(o.file_byte_range_codec.write({ from_byte = from, byte_count = count }, "")), function(got)
						if got.discriminator ~= "done" then return hear(got) end
						local value = got.value.value
						if type(value) ~= "string" then return hear(results.failed("The file has no readable content.")) end
						hear(results.success(value))
					end)
				end
				local function end_line(to)
					--: is(to, Number)
					--: returns()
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
				-- Walks the next PART bytes. hear(nil), or hear(why).
				local function walk(hear)
					--: is(hear, Function({ Optional(String) }, {}))
					--: returns()
					read_range(scanned, PART, function(got)
						if got.discriminator ~= "done" then return hear(results.error_message_from_result(got)) end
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
				-- Walks until the end of piece i is known.
				local function walk_to(i, hear)
					--: is(i, Number); is(hear, Function({ Optional(String) }, {}))
					--: returns()
					if is_all or starts[i + 1] then return hear(nil) end
					walk(function(why)
						if why then return hear(why) end
						walk_to(i, hear)
					end)
				end
				-- Reads piece i, or the last one if there are fewer, as Markdown.
				local function load(i, hear)
					--: is(i, Number); is(hear, results.ResultCallback(String))
					--: returns()
					walk_to(i, function(why)
						if why then return hear(results.failed(why)) end
						local now = header
						if not now then return hear(results.failed("the file has no first line")) end
						local at = math.max(1, math.min(i, #starts))
						local from = starts[at] or scanned
						local to = starts[at + 1] or scanned
						shown = at
						noted:record_change("pieces")
						local front = chats.front(now) .. "\n\n"
						if to - from > MOST_PIECE then return hear(results.success(front .. "*Message " .. grouped((before[at] or 0) + 1) .. " is larger than " .. MOST_PIECE / 2 ^ 20 .. " MiB and isn't shown.*\n")) end
						if to <= from then return hear(results.success(front .. "*No messages.*\n")) end
						read_range(from, to - from, function(got)
							if got.discriminator ~= "done" then return hear(got) end
							local all = {} --: is(all, List(chats.Message))
							for line in got.value:gmatch("[^\n]+") do
								local one = line:find("%S") and chats.message(line)
								if one then all[#all + 1] = one
								elseif line:find("%S") then all[#all + 1] = { name = "Unreadable line", is_user = false, is_system = true, send_date = nil, text = "", swipes = {}, selected_swipe_index = nil } end
							end
							hear(results.success(front .. chats.markdown(all) .. "\n"))
						end)
					end)
				end
				-- The rest of the file is walked between other work, so that the number of messages and the last piece are known.
				local function walk_on()
					if is_closed or is_all then return end
					around.timers:schedule_after(0, function()
						if is_closed then return end
						walk(function(why)
							noted:record_change("pieces")
							if not why then walk_on() end
						end)
					end)
				end
				load(1, function(first)
					if first.discriminator ~= "done" then return told(nil) end
					text = first.value
					local function part_of(one)
						--: is(one, thing.Resource)
						--: returns(thing.Resource)
						return { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = one.name .. ".md", value = {}, can = {} }
					end
					local function read_again(hear)
						--: is(hear, results.ResultCallback(String))
						--: returns()
						-- The file can be another one by now.
						starts, before, scanned, is_all, line_from, has_text, messages, header_text, header = {}, {}, 0, false, 0, false, 0, {}, nil
						around.resource_client.find_resource(around.get_address(), function(found)
							if found.discriminator ~= "done" then return hear(found) end
							local one = thing.read(around.types, found.value.type_name, found.value.value)
							local now = one and thing.find_part_of_type(around.types, one, "files.file.File")
							file_at = now and now.value.at
							load(shown, function(got)
								if got.discriminator == "done" then text = got.value else end
								walk_on()
								hear(got)
							end)
						end)
					end
					local derived = { is_draft = false, is_derived = true, tried_background = around.tried_background, format = "chat_markdown", timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, resource = part_of(around.resource), viewed_part = part_of(around.viewed_part), saved_state = also.saved_of(around, "chat"), resource_client = around.resource_client, types = around.types, person = around.person, kept = around.kept:get_scoped_state("chat"), now_ms = around.now_ms,
						log = around.log, show_message = around.show_message, begins = function(hear) hear(results.success(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.success(text)) end, read_again = read_again,
						replace = function(_, hear) hear(results.failed("A chat shown as a document can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, get_address = around.get_address, follow = around.follow, follow_link = around.follow_link, add = around.add, put_in_trash = around.put_in_trash, get_theme = around.get_theme, small = around.small, small_again = around.small_again,
						did = around.did, on_state_changed = around.on_state_changed, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.ViewerContext)
					o.document.open(derived, function(view)
						if not view then return told(nil) end
						local is_turning = false
						local function turn(to)
							--: is(to, Number)
							--: returns()
							if is_turning then return end
							is_turning = true
							load(to, function(got)
								is_turning = false
								if got.discriminator ~= "done" then return around.show_message("Can't read the chat: " .. results.error_message_from_result(got) .. ".") end
								text = got.value
								-- Another piece is read from its beginning.
								local place = around.kept:get_scoped_state("chat"):get_scroll_position("document")
								place:set_scroll_anchor({ item_key = nil, item_index = 1, item_offset_px = 0, horizontal_offset_px = nil })
								place.changes:record_change("")
								local reload = view.reload
								if reload then reload(function(why) if why then around.show_message(why) end end) end
							end)
						end
						local page, close = view.page, view.close
						view.page = function()
							noted:record_read("pieces")
							local own = page()
							local top = {} --: is(top, List(things.PageElement))
							for i, one in ipairs(own.header_elements) do top[i] = one end
							local from, to = (before[shown] or 0) + 1, before[shown + 1] or messages
							local said = to < from and "No messages" or "Messages " .. grouped(from) .. "–" .. grouped(to) .. (is_all and " of " .. grouped(messages) or "")
							local last = is_all and #starts or nil
							top[#top + 1] = { discriminator = "group", key = "chat pieces", style_rule = own.style_sheet.both, children = {
								{ discriminator = "text", key = "where", style_rule = own.style_sheet.path, text = said },
								{ discriminator = "button", key = "first", style_rule = own.style_sheet.choice, text = "First", is_disabled = shown <= 1, press = function() turn(1) end },
								{ discriminator = "button", key = "earlier", style_rule = own.style_sheet.choice, text = "Earlier", is_disabled = shown <= 1, press = function() turn(shown - 1) end },
								{ discriminator = "button", key = "later", style_rule = own.style_sheet.choice, text = "Later", is_disabled = is_all and shown >= #starts, press = function() turn(shown + 1) end },
								{ discriminator = "button", key = "last", style_rule = own.style_sheet.choice, text = "Last", is_disabled = not last or shown >= last, press = function() if last then turn(last) end end },
							} }
							return { title = own.title, style_sheet = own.style_sheet, header_elements = top, main_element = own.main_element }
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
	local own = { view_id = "chat", action = "as_chat", open = open_for(), offers = function(_, begins, hear) hear(recognized.is(begins, "sillytavern_chat")) end, shares = false, blocked = "",
		cant = "Can't show the file as a chat: it can't be read.", is_initial_view = function() return o.view_of("sillytavern_chat") == "chat" end, kind = function() return CHAT end } --: is(own, also.AlternativeView)
	return own
end
