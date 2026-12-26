-- ALSA's library in a process of its own (apart/alsa.lua), for sounds/alsa_streams.lua and sounds/alsa_devices.lua. Each of them gets one of its own, so that looking at a card can't hold up what plays.
--
--   open(options) -> an Alsa. options:
--     start: what apart.libraries gives. path: of libasound.so.2. files: linux.files. tools
--     home: the person's, whose .asoundrc can say which card is the usual one; nil: nobody's
--     server: nil for the kernel's cards; else what its plugin needs: { socket: the server's, which is there as long as the server is; read, write: other paths, as far as they are there; plugins: the directory where it is;
--       environment; semaphores: as in apart.libraries' May; may_be_open: also where the kernel can't limit which sockets it reaches (Landlock, before the version that knows of them), so that it could speak to all programs of the person }
--   Alsa: the process is started when something is asked, and again if it has ended
--     ask(name, values, is_change, told): what apart/alsa.lua has under this name. "not now" if the device is in use or the server isn't there, "failed" if there is no card. is_change: if the process ends meanwhile, it's "unclear"
--     hearer(f), forget(hearer): as those of a Library, but it can be handed to the next process, too
--     has_cards(): whether there is any at all
--     on_gone(f): f(why) each time that the process ends, with all lines in it
--     close(): ends the process
--   number_in(fields, name), text_in, boolean_in: what is there under this name, or 0, "" or false if it is something else. fields_of(value), items_of(value): the same for a value
local on_disk = require("files.on_disk")
local libraries = require("apart.libraries")
local linux_files = require("linux.files")
local results = require("results")
local values = require("apart.values")

--: local Value = values.Value
--: local Running = results.Running
--: Entry = { name = String }
--: Files = { stat = Function({ String }, { Optional(on_disk.Status), Optional(String) }), list = Function({ String }, { Optional(List(Entry)), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }
--: Server = { socket = String, read = List(String), write = List(String), plugins = String, environment = Map(String, String), semaphores = Boolean, may_be_open = Boolean }
--: Options = { start = Function({ libraries.What }, { Optional(libraries.Library), Optional(String) }), path = String, files = Files, tools = results.Tools, home = Optional(String), server = Optional(Server) }
--: Alsa = { ask = Function({ String, List(Value), Boolean, results.Told(List(Value)) }, { Running }), hearer = Function({ Function({ List(Value) }, {}) }, { values.Hearer }), forget = Function({ values.Hearer }, {}),
--:     has_cards = Function({}, { Boolean }), on_gone = Function({ Function({ String }, {}) }, {}), close = Function({}, {}) }

local M = {}

local CARDS = "/dev/snd"
-- What ALSA reads besides what comes with it (alsa.conf, "@hooks"). Whatever is there and can't be read makes it refuse everything.
local SETTINGS, OF_HOME = { "/etc/asound.conf", "/etc/alsa" }, { ".asoundrc", ".config/alsa/asoundrc" }
-- EAGAIN, EBUSY
local IN_USE = { [11] = true, [16] = true }

function M.open(options)
	--: is(options, Options)
	local files, gone, hearers, last = options.files, {}, {}, 0
	--: is(gone, List(Function({ String }, {}))); is(hearers, Map(Number, Function({ List(Value) }, {})))
	local library, was_there = nil, false
	--: is(library, Optional(libraries.Library))
	local function exists(path)
		--: is(path, String)
		return files.stat(path) ~= nil
	end

	local function start()
		local may = libraries.nothing()
		local server = options.server
		if server then
			may.sockets[1], may.semaphores, may.may_be_open = server.socket, server.semaphores, server.may_be_open
			for i, path in ipairs(server.write) do may.write[i] = path end
			may.read[1] = server.plugins
			for _, path in ipairs(server.read) do if exists(path) then may.read[#may.read + 1] = path end end
			for name, value in pairs(server.environment) do may.environment[name] = value end
			may.environment.ALSA_PLUGIN_DIR = server.plugins
		else may.write[1] = CARDS end
		for _, path in ipairs(SETTINGS) do if exists(path) then may.read[#may.read + 1] = path end end
		local home = options.home
		if home then
			may.environment.HOME = home
			for _, name in ipairs(OF_HOME) do if exists(home .. "/" .. name) then may.read[#may.read + 1] = home .. "/" .. name end end
		end
		local what = { how = "alsa", name = "alsa", version = "", path = options.path, directories = {}, library = options.path, may = may, more = {} } --: is(what, libraries.What)
		local own, why = options.start(what)
		if not own then return nil, why end
		library, was_there = own, false
		-- One hearer of the process for all of ours, whose numbers outlive it: what it says begins with the number of the one that is meant.
		own:call("hear", { own:hearer(function(list)
			local f, rest = hearers[tonumber(list[1]) or 0], {}
			--: is(rest, List(Value))
			for i = 2, #list do rest[i - 1] = list[i] end
			if f then f(rest) end
			return nil
		end) }, function() end)
		own:on_change(function(state, reason)
			if library ~= own then return end
			if state == "there" then was_there = true end
			if state ~= "gone" then return end
			library = nil
			for _, f in ipairs(gone) do f(reason or "ALSA's process has ended") end
		end)
		return own
	end
	--: is_function(start, {}, { Optional(libraries.Library), Optional(String) })

	local function ask(name, list, is_change, told)
		local server = options.server
		if server and not exists(server.socket) then return results.later(options.tools, told, { is = "not now", why = "the sound server isn't there" }) end
		if not server and not exists(CARDS) then return results.later(options.tools, told, results.failed("this computer has no sound card")) end
		local own, why = library, nil
		if not own then own, why = start() end
		if not own then return results.later(options.tools, told, results.failed(why or "ALSA can't be started")) end
		local is_over = false
		local function tell(result)
			--: is(result, results.Result(List(Value)))
			if is_over then return end
			is_over = true
			told(result)
		end
		own:call(name, list, function(got, trouble)
			if got then return tell(results.done(got)) end
			local text, kind = trouble and trouble.text or "", trouble and trouble.kind or ""
			if trouble and IN_USE[trouble.code] then tell({ is = "not now", why = text })
			elseif kind ~= "gone" or not was_there then tell(results.failed(text))
			elseif is_change then tell({ is = "unclear", why = text })
			else tell({ is = "not now", why = text }) end
		end)
		-- A change can't be taken back, so what became of it is told.
		return { stop = function() if not is_change then tell({ is = "stopped" }) end end }
	end
	--: is_function(ask, { String, List(Value), Boolean, results.Told(List(Value)) }, { Running })
	local function hearer(f)
		last = last + 1
		hearers[last] = f
		return { kind = "hearer", id = last }
	end
	--: is_function(hearer, { Function({ List(Value) }, {}) }, { values.Hearer })
	local function forget(one)
		--: is(one, values.Hearer)
		hearers[one.id] = nil
	end
	local function on_gone(f)
		--: is(f, Function({ String }, {}))
		gone[#gone + 1] = f
	end
	local function close()
		local own = library
		if own then own:close() end
	end
	return { ask = ask, hearer = hearer, forget = forget, has_cards = function() return exists(CARDS) end, on_gone = on_gone, close = close }
end
--: is_function(M.open, { Options }, { Alsa })

function M.number_in(fields, name)
	--: is(fields, values.Fields); is(name, String)
	local value = fields.fields[name]
	return type(value) == "number" and value or 0
end
--: is_function(M.number_in, { values.Fields, String }, { Number })
function M.text_in(fields, name)
	--: is(fields, values.Fields); is(name, String)
	local value = fields.fields[name]
	return type(value) == "string" and value or ""
end
--: is_function(M.text_in, { values.Fields, String }, { String })
function M.boolean_in(fields, name)
	--: is(fields, values.Fields); is(name, String)
	return fields.fields[name] == true
end
--: is_function(M.boolean_in, { values.Fields, String }, { Boolean })
function M.fields_of(value)
	--: is(value, Optional(Value))
	if type(value) == "table" and value.kind == "fields" then return value end
	return { kind = "fields", fields = {} }
end
--: is_function(M.fields_of, { Optional(Value) }, { values.Fields })
function M.items_of(value)
	--: is(value, Optional(Value))
	if type(value) == "table" and value.kind == "items" then return value.items end
	return {}
end
--: is_function(M.items_of, { Optional(Value) }, { List(Value) })

return M
