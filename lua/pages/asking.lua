-- A web engine in a process of its own that is asked in JSON, as Chromium's DevTools protocol and WebKit's inspector do it: it reads its descriptor 3 and
-- writes to 4, and each message ends with a zero byte.
--
--   asking.start(options, arguments, hearing) -> an Asked, or nil and why. options: Options: program: as linux.commands opens it. place: a folder for what the
--     engine keeps, which it may write to. Each engine needs one of its own, and it's never a person's profile. environment: more than the program gets
--     anyway. hearing: heard(message): what it says by itself. ended(why): it's gone, also after stop()
--   ask(method, params, more, told): told(answer), or told(nil, why). Never told once the engine is gone. more: fields that stand beside `params`
--   stop()
--   asking.object(fields), asking.list(items) -> a json.Json. asking.at(value, ...) -> what is there below these names, or nil. asking.text(value, ...),
--     asking.number(value, ...), asking.items(value, ...): the same, nil if it's something else
local commands = require("commands.running")
local json = require("web.json")
local places = require("commands.places")
local words = require("commands.words")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)
--: Told = Function({ Optional(Json), Optional(String) }, {})
--: Options = { program = commands.Program, place = places.Place, environment = List(String) }
--: Hearing = { heard = Function({ Json }, {}), ended = Function({ String }, {}) }
--: Asked = { ask = Function({ String, Fields, Fields, Told }, {}), stop = Function({}, {}) }

-- The tree of what a page says to a screen reader is as deep as the page.
local DEEPEST = 600
-- How much of what an engine says to people is kept, for why it ended (bytes).
local MOST_SAID = 2000

function M.object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(M.object, { Fields }, { Json })
function M.list(items)
	--: is(items, List(Json))
	return { is = "list", items = items }
end
--: is_function(M.list, { List(Json) }, { Json })

function M.at(value, ...)
	--: is(value, Optional(Json))
	local now = value
	for _, name in ipairs({ ... }) do
		if type(now) ~= "table" or now.is ~= "object" then return nil end
		now = now.fields[name]
	end
	return now
end
--: is_function(M.at, { Optional(Json), Rest(String) }, { Optional(Json) })
function M.text(value, ...)
	local found = M.at(value, ...)
	return type(found) == "string" and found or nil
end
--: is_function(M.text, { Optional(Json), Rest(String) }, { Optional(String) })
function M.number(value, ...)
	local found = M.at(value, ...)
	return type(found) == "number" and found or nil
end
--: is_function(M.number, { Optional(Json), Rest(String) }, { Optional(Number) })
function M.items(value, ...)
	local found = M.at(value, ...)
	if type(found) == "table" and found.is == "list" then return found.items end
	return {}
end
--: is_function(M.items, { Optional(Json), Rest(String) }, { List(Json) })

function M.start(options, arguments, hearing)
	--: is(options, Options)
	--: is(arguments, List(String))
	--: is(hearing, Hearing)
	local waiting, count, said, parts = {}, 0, "", {}
	--: is(waiting, Map(Number, Told)); is(parts, List(String))
	local list = {} --: is(list, List(words.Argument))
	for _, one in ipairs(arguments) do list[#list + 1] = words.raw(one) end

	local function hear(text)
		--: is(text, String)
		local message = json.read(text, DEEPEST)
		if not message then return end
		local id = M.number(message, "id")
		local told = id and waiting[id]
		if not id or not told then return hearing.heard(message) end
		waiting[id] = nil
		local why = M.text(message, "error", "message")
		if why then told(nil, why) else told(M.at(message, "result") or M.object({})) end
	end
	local run, why = options.program:run(words.call(options.program.name, {}, list), { directory = options.place, environment = options.environment, input = true, on_pipes_of_its_own = true, network = nil, notes_files = nil }, {
		output = function(bytes)
			local from = 1
			while true do
				local stop = bytes:find("\0", from, true)
				if not stop then break end
				parts[#parts + 1] = bytes:sub(from, stop - 1)
				local whole = table.concat(parts)
				parts, from = {}, stop + 1
				hear(whole)
			end
			parts[#parts + 1] = bytes:sub(from)
		end,
		said = function(bytes) said = (said .. bytes):sub(-MOST_SAID) end,
		ended = function(ending)
			waiting = {}
			local last = said:match("([^\n]+)%s*$")
			hearing.ended((ending.signal and "ended by signal " .. ending.signal or "ended with " .. (ending.code or 0)) .. (last and ": " .. last or ""))
		end })
	if not run then return nil, why end
	local own = run
	local function ask(method, params, more, told)
		--: is(method, String); is(params, Fields); is(more, Fields); is(told, Told)
		count = count + 1
		waiting[count] = told
		local message = { id = count, method = method, params = M.object(params) } --: is(message, Fields)
		for name, value in pairs(more) do message[name] = value end
		own:write(json.write(M.object(message)) .. "\0")
	end
	return { ask = ask, stop = function() own:stop() end }
end
--: is_function(M.start, { Options, List(String), Hearing }, { Optional(Asked), Optional(String) })

return M
