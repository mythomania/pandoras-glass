-- The computer's side of the line, web.shared_object_server with the songs of shared.lua, for a test that has its own clock.
--
-- make, say -> obey(command). make: what lua/annotated_lua/page.lua made. say(...): what the line does: "send C MESSAGE", "close C CODE",
--   "log TEXT" and "dump x JSON"
--   "connect C", "msg C MESSAGE", "gone C": of the connection with that name
--   "time MS"; "own ID TITLE": somebody else renames a song, or deletes it if there is no title
--   "restart keep" or "restart lose": the program ends and is started again, with or without what the line had saved
--   "dump": says what there is, and all that was ever done
local make, say = ...
local json = require("web.json")
local lines = require("web.shared_object_server")
local new_program = require("pdog_tests.page.shared")
local noted = require("pdog_tests.noted")

local time, wires, saved = 0, {}, nil
local function now_ms() return time end
local program = new_program(now_ms)

local line, kept
local function start()
	kept = noted.new(saved)
	line = lines.new({ create_shared_objects = function() return make({ songs = program.songs }) end, page_build_id = "s1", now_ms = now_ms, schedule_processing = function() end, page_state_store = kept.records,
		log = function(message) say("log", message) end })
end
start()

local function connect(c)
	local came = {}
	wires[c] = { came = came, connection = line:connect("device", { read_message = function() return (table.remove(came, 1)) end, get_unsent_byte_count = function() return 0 end,
		send = function(message) say("send", c, message) end, close = function(code)
			say("close", c, tostring(code))
			wires[c] = nil
		end }) }
end

return function(command)
	local what, c, rest = command:match("^(%S+) ?(%S*) ?(.*)$")
	local wire = wires[c]
	if what == "connect" then connect(c)
	elseif what == "msg" and wire then
		wire.came[#wire.came + 1] = rest
		wire.connection:on_data_received()
	elseif what == "gone" and wire then
		wire.connection:on_connection_closed()
		wires[c] = nil
	elseif what == "time" then time = tonumber(c)
	elseif what == "own" then
		program.own(c, rest ~= "" and rest or nil)
	elseif what == "restart" then
		saved = c == "keep" and kept.out() or nil
		line:stop()
		wires = {}
		start()
	elseif what == "dump" then
		local titles, texts = {}, {}
		for id, song in pairs(program.titles) do titles[#titles + 1] = json.serialize_text(id) .. ":" .. json.serialize_text(song.title) end
		for i, one in ipairs(program.done) do texts[i] = json.serialize_text(one) end
		say("dump", "x", '{"songs":{' .. table.concat(titles, ",") .. '},"done":[' .. table.concat(texts, ",") .. '],"moved":' .. program.count() .. "}")
	end
	program.turn()
	repeat until line:process_pending_work() ~= 0
end
