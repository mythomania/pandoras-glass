-- The window of the command palette on the desktop.
--
--   desktop_palette({ windows, person, bindings, blurs, log }) -> everything.presentation's open_palette
local bindings = require("ui.bindings")
local controls = require("ui.control")
local edged = require("ui.edged")
local effects = require("backdrop.effects")
local elements = require("ui.elements")
local presentations = require("everything.presentation")
local selections = require("window.selections")
local shown = require("ui.shown")
local ui_windows = require("ui.window")

--: Options = { windows = ui_windows.Windows, person = elements.Person, bindings = bindings.Bound, blurs = Function({ Boolean }, {}), log = Function({ String }, {}) }

local WIDE, HIGH = 620, 440

--: extends(ui_windows.Opened, presentations.PaletteWindow)

local function desktop_palette(tools)
	--: is(tools, Options)
	return function(o)
		--: is(o, presentations.PaletteOptions)
		local commands = o.commands
		return tools.windows:open({ title = o.title, person = tools.person, kept = o.kept, takes_keys = true, bare = true, floats = true, size = function() return WIDE, HIGH end, min_w = 240, min_h = 160,
			edge = edged(function()
				local seen = o.seen()
				return seen.line, seen.round.window
			end), behind = function(can, is_free)
				tools.blurs(can)
				if not effects.asks_blur(o.seen().backdrop.finder) then return nil end
				return is_free and o.seen().round.window or 0
			end, frame = function(root) return root end, paused = function() end, log = tools.log, root = shown.new({ person = tools.person, kept = o.kept, page = o.page, pictures = o.pictures }),
			passing = { lifted = function() return nil, nil end, copied = function() return nil end, takes = function(given) return o.takes(given) end, over = function() end, take = o.take },
			with = function(inside)
				commands["put beside"] = { run = function()
					local given = inside.win:given("clipboard")
					if not given or selections.text_type(given.types) or not o.takes(given) then return false end
					o.take(given)
					return true
				end }
				return { event = function(e)
					if e.type ~= "key" then return false end
					local key = { key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time } --: is(key, controls.Key)
					if o.hear and o.hear(key) then return true end
					local name = bindings.of_key(key)
					return name ~= nil and bindings.run(tools.bindings, commands, "palette", name, true, { x = nil, y = nil, is_held = false, on = nil })
				end, after = function() end, show = function() end, is_drawn = function() return true end, next_ms = function() return nil end, close = function() end, field = function() return nil, 0, 0, nil end }
			end, closed = o.closed })
	end
end
--: is_function(desktop_palette, { Options }, { Function({ presentations.PaletteOptions }, { Optional(presentations.PaletteWindow), Optional(String) }) })

return desktop_palette
