-- The desktop's trash, implemented by linux.trash and windows.trash, so that files removed here appear there.
--
--   Trash: put(path, seen, told): moves the item to the trash. told(its new path, ""), or told(nil, why). Fails without removing anything if there is no trash
--     put_back(path, to, seen, told): moves an item of the trash to `to`, which must be free. told(nil), or told(why)
--     add(path, content, told): adds this content, as if a file at that path had been removed. told(nil), or told(why)
--     delete(path, seen, told) -> a Running: deletes an item of the trash permanently. told(nil), or told(why). If it's stopped in a folder, part of it is deleted
--     is_in(path): whether that is in the trash. Items can have other names there
-- Paths: as in files.on_disk. seen: the told_by of the folder.Entry when the user saw it; fails if another item is there now. nil: any item

local results = require("results")

--: Put = Function({ Optional(String), String }, {})
--: Told = Function({ Optional(String) }, {})
--: Trash = { put = Function({ String, Optional(String), Put }, {}), put_back = Function({ String, String, Optional(String), Told }, {}), add = Function({ String, String, Told }, {}), delete = Function({ String, Optional(String), Told }, { results.Running }), is_in = Function({ String }, { Boolean }) }

return {}
