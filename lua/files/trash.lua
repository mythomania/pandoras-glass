-- Where people put what they want to be rid of, and can have again: that of their desktop, so that they find it there, too. linux.trash and windows.trash do it.
--
--   Trash: put(path, seen, told): what is there goes to the trash. told(where it is now, ""), or told(nil, why). Fails where there is no trash, and then nothing is gone
--     put_back(path, to, seen, told): what is in the trash at that path is at `to` again, where nothing may be. told(nil), or told(why)
--     add(path, content, told): this content, as if a file at that path had been removed with it. told(nil), or told(why)
--     delete(path, seen, told) -> a Running: what is in the trash at that path is gone for good. told(nil), or told(why). If it's stopped in a folder, a part of it is gone
--     is_in(path): whether that is in the trash. What it's called there needn't be its name
-- Paths: as files.on_disk has them. seen: the told_by that a folder.Entry had when the person saw it; if another thing is there by now, that stays, and it fails. nil: whatever is there

local results = require("results")

--: Put = Function({ Optional(String), String }, {})
--: Told = Function({ Optional(String) }, {})
--: Trash = { put = Function({ String, Optional(String), Put }, {}), put_back = Function({ String, String, Optional(String), Told }, {}), add = Function({ String, String, Told }, {}), delete = Function({ String, Optional(String), Told }, { results.Running }), is_in = Function({ String }, { Boolean }) }

return {}
