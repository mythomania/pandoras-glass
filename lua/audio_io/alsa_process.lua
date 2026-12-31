-- ALSA's library in a process of its own (library_process/alsa.lua), for audio_io/alsa_pcm_streams.lua and audio_io/alsa_devices.lua. Each of them gets one of its own, so that looking at a card can't hold up what plays.
--
--   open(options) -> an Alsa. options:
--     start: what library_process.libraries gives. path: of libasound.so.2. files: linux.files. tools
--     home: the person's, whose .asoundrc can say which card is the usual one; nil: nobody's
--     server: nil for the kernel's cards; else what its plugin needs: { socket: the server's, which is there as long as the server is; read, write: other paths, as far as they are there; plugins: the directory where it is;
--       environment; semaphores: as in library_process.libraries' May; may_be_open: also where the kernel can't limit which sockets it reaches (Landlock, before the version that knows of them), so that it could speak to all programs of the person }
--   Alsa: the process is started when something is asked, and again if it has ended
--     ask(name, values, is_change, told): what library_process/alsa.lua has under this name. "not now" if the device is in use or the server isn't there, "failed" if there is no card. is_change: if the process ends meanwhile, it's "unclear"
--     hearer(f), forget(hearer): as those of a Library, but it can be handed to the next process, too
--     has_cards(): whether there is any at all
--     on_gone(f): f(why) each time that the process ends, with all lines in it
--     close(): ends the process
--   number_in(fields, name), text_in, boolean_in: what is there under this name, or 0, "" or false if it is something else. fields_of(value), items_of(value): the same for a value
local on_disk = require("files.file_system")
local libraries = require("library_process.libraries")
local linux_files = require("linux.files")
local results = require("results")
local values = require("library_process.protocol")

--: local Value = values.Value
--: local Running = results.Operation
--: Entry = { name = String }
--: Files = { stat = Function({ String }, { Optional(on_disk.Status), Optional(String) }), list = Function({ String }, { Optional(List(Entry)), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }
--: Server = { socket = String, read = List(String), write = List(String), plugins = String, environment = Map(String, String), semaphores = Boolean, may_be_open = Boolean }
--: Options = { start = Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) }), path = String, files = Files, tools = results.EventLoop, home = Optional(String), server = Optional(Server) }
--: Alsa = { ask = Function({ String, List(Value), Boolean, results.ResultCallback(List(Value)) }, { Running }), hearer = Function({ Function({ List(Value) }, {}) }, { values.CallbackReference }), forget = Function({ values.CallbackReference }, {}),
--:     has_cards = Function({}, { Boolean }), on_gone = Function({ Function({ String }, {}) }, {}), close = Function({}, {}) }

local M = {}

local CARDS = "/dev/snd"
-- What ALSA reads besides what comes with it (alsa.conf, "@hooks"). Whatever is there and can't be read makes it refuse everything.
local SETTINGS, OF_HOME = { "/etc/asound.conf", "/etc/alsa" }, { ".asoundrc", ".config/alsa/asoundrc" }
-- EAGAIN, EBUSY
local IN_USE = { [11] = true, [16] = true }

function M.open(options)
	--: is(options, Options)
	--: returns(Alsa)
	local files, gone, hearers, last = options.files, {}, {}, 0
	--: is(gone, List(Function({ String }, {}))); is(hearers, Map(Number, Function({ List(Value) }, {})))
	local library, was_there = nil, false
	--: is(library, Optional(libraries.Library))
	local function exists(path)
		--: is(path, String)
		--: returns(Boolean)
		return files.stat(path) ~= nil
	end

	local function start()
		--: returns(Optional(libraries.Library), Optional(String))
		local may = libraries.no_permissions()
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
		local what = { adapter_name = "alsa", name = "alsa", version = "", path = options.path, directories = {}, library = options.path, permissions = may, adapter_options = {} } --: is(what, libraries.LibraryDescription)
		local own, why = options.start(what)
		if not own then return nil, why end
		library, was_there = own, false
		-- One hearer of the process for all of ours, whose numbers outlive it: what it says begins with the number of the one that is meant.
		own:call("hear", { own:create_callback_reference(function(list)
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

	local function ask(name, list, is_change, told)
		--: is(name, String); is(list, List(Value)); is(is_change, Boolean); is(told, results.ResultCallback(List(Value)))
		--: returns(Running)
		local server = options.server
		if server and not exists(server.socket) then return results.deliver_later(options.tools, told, { discriminator = "not now", error_message = "the sound server isn't there" }) end
		if not server and not exists(CARDS) then return results.deliver_later(options.tools, told, results.failed("this computer has no sound card")) end
		local own, why = library, nil
		if not own then own, why = start() end
		if not own then return results.deliver_later(options.tools, told, results.failed(why or "ALSA can't be started")) end
		local is_over = false
		local function tell(result)
			--: is(result, results.Result(List(Value)))
			--: returns()
			if is_over then return end
			is_over = true
			told(result)
		end
		own:call(name, list, function(got, trouble)
			if got then return tell(results.success(got)) end
			local text, kind = trouble and trouble.text or "", trouble and trouble.discriminator or ""
			if trouble and IN_USE[trouble.code] then tell({ discriminator = "not now", error_message = text })
			elseif kind ~= "gone" or not was_there then tell(results.failed(text))
			elseif is_change then tell({ discriminator = "unclear", error_message = text })
			else tell({ discriminator = "not now", error_message = text }) end
		end)
		-- A change can't be taken back, so what became of it is told.
		return { cancel = function() if not is_change then tell({ discriminator = "stopped" }) end end }
	end
	local function hearer(f)
		--: is(f, Function({ List(Value) }, {}))
		--: returns(values.CallbackReference)
		last = last + 1
		hearers[last] = f
		return { discriminator = "hearer", id = last }
	end
	local function forget(one)
		--: is(one, values.CallbackReference)
		--: returns()
		hearers[one.id] = nil
	end
	local function on_gone(f)
		--: is(f, Function({ String }, {}))
		--: returns()
		gone[#gone + 1] = f
	end
	local function close()
		local own = library
		if own then own:close() end
	end
	return { ask = ask, hearer = hearer, forget = forget, has_cards = function() return exists(CARDS) end, on_gone = on_gone, close = close }
end

function M.number_in(fields, name)
	--: is(fields, values.Fields); is(name, String)
	--: returns(Number)
	local value = fields.fields[name]
	return type(value) == "number" and value or 0
end
function M.text_in(fields, name)
	--: is(fields, values.Fields); is(name, String)
	--: returns(String)
	local value = fields.fields[name]
	return type(value) == "string" and value or ""
end
function M.boolean_in(fields, name)
	--: is(fields, values.Fields); is(name, String)
	--: returns(Boolean)
	return fields.fields[name] == true
end
function M.fields_of(value)
	--: is(value, Optional(Value))
	--: returns(values.Fields)
	if type(value) == "table" and value.discriminator == "fields" then return value end
	return { discriminator = "fields", fields = {} }
end
function M.items_of(value)
	--: is(value, Optional(Value))
	--: returns(List(Value))
	if type(value) == "table" and value.discriminator == "items" then return value.items end
	return {}
end

return M
