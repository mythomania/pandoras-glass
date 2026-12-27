-- What somebody has changed of the appearance in this browser: colors, opacity, and how folders are sorted, filtered and laid out. It's on top of the computer's settings, which stay as they are, as a
-- phone may need something else, and a device that can only read can have it, too. As settings.toml, but in the browser's storage and as JSON: what is about single things by share, the rest for all of them.
--
--   look_here.new({ browser, look, computer, share, changed, log }) -> { changes, reset(), has_any() }
--     look: everything.look_layers' Look. computer: the table `appearance` of the computer's settings. share: what the shared thing is called. changed(): it looks otherwise now. changes: a Changing of everything.look_changes
local browsers = require("web.browser")
local declared = require("data.declared")
local json = require("web.json")
local look_changes = require("everything.look_changes")
local look_layers = require("everything.look_layers")

local M = {}

--: local Fields = declared.Fields
--: Options = { browser = browsers.Window, look = look_layers.Look, computer = Fields, share = String, changed = Function({}, {}), log = Function({ String }, {}) }
--: Look = { changes = look_changes.Changing, reset = Function({}, {}), has_any = Function({}, { Boolean }) }

-- What is about single things is kept as this and the name of the share.
local ALL = "settings"

function M.new(o)
	--: is(o, Options)
	local look, storage = o.look, o.browser.localStorage
	local mine, is_told = {}, false --: is(mine, Fields)

	local function show()
		look.set({ o.computer, mine })
		o.changed()
	end
	-- What was kept for all shares, or for this one.
	local function read_from(of)
		--: is(of, String)
		local text = storage.getItem(ALL .. of)
		if not text then return {} end
		local all, why = attempt(function()
			local value = json.read(text)
			return type(value) == "table" and value.is == "object" and value.fields or {}
		end)
		if not all then o.log("Can't read the appearance that was set here. " .. (why or "")) end
		return declared.fields_at(all or {}, { "appearance" })
	end
	--: is_function(read_from, { String }, { Fields })
	local function read()
		mine = read_from("")
		mine.by_path = read_from(" " .. o.share).by_path
	end
	local function keep()
		local general, single = {}, {} --: is(general, Fields); is(single, Fields)
		for name, one in pairs(mine) do if name == "by_path" then single[name] = one else general[name] = one end end
		local ok, why = attempt(function()
			for of, fields in pairs({ [""] = general, [" " .. o.share] = single }) do
				local all = {} --: is(all, Fields)
				all.appearance = { is = "object", fields = fields }
				storage.setItem(ALL .. of, json.write_any({ is = "object", fields = all }))
			end
			return true
		end)
		if ok or is_told then return end
		is_told = true
		o.log("This browser can't keep the appearance. " .. (why or ""))
	end
	local function fields()
		local all = {} --: is(all, Fields)
		all.appearance = { is = "object", fields = mine }
		return all
	end
	--: is_function(fields, {}, { Fields })

	read()
	show()
	-- Another tab has changed something; nil: everything was removed.
	o.browser.listen.storage(function(e)
		local key = e.key
		if key and key ~= ALL and key ~= ALL .. " " .. o.share then return end
		read()
		show()
	end)
	return { changes = look_changes.new({ look = look, again = function() end, fields = fields, write = function(all)
		mine = declared.fields_at(declared.applied(fields(), all), { "appearance" })
		keep()
		show()
		return nil
	end }), reset = function()
		mine = {}
		keep()
		show()
	end, has_any = function() return next(mine) ~= nil end }
end
--: is_function(M.new, { Options }, { Look })

return M
