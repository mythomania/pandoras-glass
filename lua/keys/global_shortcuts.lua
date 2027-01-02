-- Global shortcuts: keys that work whichever program has the keyboard focus.

-- key: As in the key press events of window.window.
--: ShortcutTrigger = { key_name = String, has_shift = Boolean, has_ctrl = Boolean, has_alt = Boolean, has_super = Boolean }
-- shortcut_id: Must always be the same for the same shortcut, since the desktop remembers the user's choice by it.
-- description: What the shortcut does. The desktop can show it to the user.
-- preferred_trigger: The desktop can ignore it, for example if the user has already chosen another one.
--: ShortcutRequest = { shortcut_id = String, description = String, preferred_trigger = Optional(ShortcutTrigger) }
-- trigger_description: The keys that the user has to press, as text to display. nil: The desktop reports none.
--: ShortcutAssignedEvent = { discriminator = "assigned", shortcut_request = ShortcutRequest, trigger_description = Optional(String) }
--: ShortcutPressedEvent = { discriminator = "pressed", shortcut_request = ShortcutRequest }
--: GlobalShortcutEvent = OneOf(ShortcutAssignedEvent, ShortcutPressedEvent)
local results = require("results")

-- bind_shortcuts: Must be called once with all shortcuts, since some desktops ask the user about them. Interrupted if the desktop or the
-- user refuses, or if the desktop doesn't support global shortcuts. Canceling the operation releases the shortcuts.
local GlobalShortcuts = {} --: is_interface(GlobalShortcuts)
function GlobalShortcuts.bind_shortcuts(shortcut_requests, shortcut_event_listener)
	--: is(shortcut_requests, List(ShortcutRequest))
	--: is(shortcut_event_listener, results.EventListener(GlobalShortcutEvent))
	--: returns(results.Operation)
end

return { GlobalShortcuts = GlobalShortcuts }
