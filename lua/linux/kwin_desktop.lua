-- Asks KWin for something that only its scripts can do: each question is a script of its own, which KWin reads from a file, and which answers with a call over D-Bus. There is no other way in: what KWin offers on the bus itself knows
-- no windows, and a script that stays couldn't be asked anything.
--
--   kwin_desktop({ bus, script, files, directory, pid, wake, now_ms, log }) -> ask, for wayland.desktop_script_positions. bus: dbus.service's Bus of the session, which is used for nothing else. script: the text of data/kwin/placing.js. directory: where
--     a script can lie for a moment; only this user can read it
local json = require("web.json")
local scripted = require("wayland.desktop_script_positions")
local services = require("dbus.service")

--: Files = { replace_file_without_sync = Function({ String, String }, { Optional(Boolean), Optional(String) }), remove_file_or_link = Function({ String }, { Optional(Boolean), Optional(String) }) }
--: Options = { bus = services.Bus, script = String, files = Files, directory = String, pid = Number, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }

-- KWin answers in a few ms. Until this is over, a window waits for its place.
local PATIENCE_MS = 2000

--: Asked = { path = String, told = Function({ Optional(String), Optional(String) }, {}), expire = Function({}, {}) }

local function kwin_desktop(o)
	--: is(o, Options)
	--: returns(scripted.DesktopScriptRequestFunction)
	local service = o.bus.service("org.kde.KWin")
	local scripting = service.object("/Scripting")
	local own_name = "pdog.Placing.p" .. o.pid
	local waiting, count = {}, 0 --: is(waiting, Map(String, Asked))
	local early, trouble = {}, nil --: is(early, Optional(List(Function({}, {})))); is(trouble, Optional(String))

	local function finish(id, answer, why)
		--: is(id, String); is(answer, Optional(String)); is(why, Optional(String))
		--: returns()
		local one = waiting[id]
		if not one then return end
		waiting[id] = nil
		o.wake(one.expire, nil)
		o.files.remove_file_or_link(one.path)
		scripting.call({ interface = "org.kde.kwin.Scripting", member = "unloadScript", signature = "s", write = function(to) to:s(own_name .. "." .. id) end, silent = true }, function() end)
		one.told(answer, why)
	end

	o.bus.offer(own_name, function(call)
		if call.message.member ~= "Answer" then return call.refuse("org.freedesktop.DBus.Error.UnknownMethod", "there is only Answer") end
		local id, answer = call.body:s(), call.body:s()
		call.reply("", function() end)
		finish(id, answer, nil)
	end, function(problem)
		trouble = problem and problem.text
		local list = early or {}
		early = nil
		for _, go_on in ipairs(list) do go_on() end
	end)

	local function ask(request, told)
		--: is(request, String); is(told, Function({ Optional(String), Optional(String) }, {}))
		local before = early
		if before then
			before[#before + 1] = function() ask(request, told) end
			return
		end
		if trouble then return told(nil, trouble) end
		count = count + 1
		local id = tostring(count)
		local path = ("%s/%s.%s.js"):format(o.directory, own_name, id)
		local ok, why = o.files.replace_file_without_sync(path, ("const asked = {pid: %d, id: %s, to: %s, request: %s};\n"):format(o.pid, json.serialize(id), json.serialize(own_name), request) .. o.script)
		if not ok then return told(nil, why) end
		local function expire() finish(id, nil, "KWin doesn't respond") end
		waiting[id] = { path = path, told = told, expire = expire }
		o.wake(expire, o.now_ms() + PATIENCE_MS)
		scripting.call({ interface = "org.kde.kwin.Scripting", member = "loadScript", signature = "ss", write = function(to)
			to:s(path)
			to:s(own_name .. "." .. id)
		end }, function(got, problem)
			if not got then return finish(id, nil, problem and problem.text or "") end
			local number = got.body:i()
			local function run(object, failed)
				--: is(object, String); is(failed, Function({ String }, {}))
				--: returns()
				service.object(object).call({ interface = "org.kde.kwin.Script", member = "run", signature = "", write = function() end }, function(ran, why_not) if not ran then failed(why_not and why_not.text or "") end end)
			end
			-- Plasma 6, then 5.
			run("/Scripting/Script" .. number, function() run("/" .. number, function(why_not) finish(id, nil, why_not) end) end)
		end)
	end
	--: is(ask, scripted.DesktopScriptRequestFunction)
	return ask
end

return kwin_desktop
