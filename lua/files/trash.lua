-- The desktop's trash, implemented by linux.trash and windows.trash, so that files removed here appear there.
--
--   Trash: put(path, seen, told, as): moves the item to the trash. told(its new path, ""), or told(nil, why). Fails without removing anything if there is no trash
--       as: what is noted of it instead of its path and the current time, for undoing that it was put back; nil, or where the trash can't note that: as it is
--     put_back(path, to, seen, told): moves an item of the trash to `to`, which must be free. told(nil), or told(why)
--     add(path, content, told): adds this content, as if a file at that path had been removed. told as for put
--     delete(path, seen, told) -> a Running: deletes an item of the trash permanently. told(nil), or told(why). If it's stopped in a folder, part of it is deleted
--     is_in(path): whether that is in the trash. Items can have other names there
--     list(told): told(every item of every trash that this user has on the volumes that are there now). What has no noted origin isn't an item
--     noted(path) -> what is noted of the item at this path of the trash; nil: it isn't an item itself, as what is inside a trashed folder
--     folders() -> the folders that have the items directly in them now, for following changes
--     list, noted, folders: nil where the trash can only be put into
--   Noted: path: where it is in the trash. origin: the path that it had. trashed_at_unix_seconds: nil: unknown
-- Paths: as in files.on_disk. seen: the told_by of the folder.Entry when the user saw it; fails if another item is there now. nil: any item

local results = require("results")

--: Put = Function({ Optional(String), String }, {})
--: Told = Function({ Optional(String) }, {})
--: Noted = {
--:   path = String,
--:   origin = String,
--:   trashed_at_unix_seconds = Optional(Number),
--: }
--: Trash = {
--:   put = Function({ String, Optional(String), Put, Optional(Noted) }, {}),
--:   put_back = Function({ String, String, Optional(String), Told }, {}),
--:   add = Function({ String, String, Put }, {}),
--:   delete = Function({ String, Optional(String), Told }, { results.Running }),
--:   is_in = Function({ String }, { Boolean }),
--:   list = Optional(Function({ Function({ List(Noted) }, {}) }, {})),
--:   noted = Optional(Function({ String }, { Optional(Noted) })),
--:   folders = Optional(Function({}, { List(String) })),
--: }

return {}
