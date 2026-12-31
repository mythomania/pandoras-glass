-- Keys that call something up from anywhere, whichever program has the keyboard.
--
--   Keys: follow(wishes, follower): from started on, it hears of each press; Running.stop gives the keys back. All that a program wants are asked for at once, as some desktops ask the
--     person about them. Interrupted: the desktop refused, or the person did, or something isn't there that is needed for it
--   Wish: name: the same each time, by which the desktop remembers which key the person chose. what: what it does, for people
--     preferred: what it should be, if the person hasn't chosen anything yet and it isn't taken. key: as in the "key" of a window's event (window.window)
--   Heard: "assigned": how the person presses it now, for people; how: nil if there is no key for it. Where nobody says so, it isn't told. "pressed": the key was pressed

--: ShortcutTrigger = { key = String, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean }
--: ShortcutRequest = { shortcut_id = String, description = String, preferred_trigger = Optional(ShortcutTrigger) }
--: ShortcutAssignedEvent = { discriminator = "assigned", shortcut_request = ShortcutRequest, trigger_description = Optional(String) }
--: ShortcutPressedEvent = { discriminator = "pressed", shortcut_request = ShortcutRequest }
--: GlobalShortcutEvent = OneOf(ShortcutAssignedEvent, ShortcutPressedEvent)
local results = require("results")

--: GlobalShortcuts = { bind_shortcuts = Function({ List(ShortcutRequest), results.EventListener(GlobalShortcutEvent) }, { results.Operation }) }

return {}
