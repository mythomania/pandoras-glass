-- The files of this computer as its system has them, for the parts that are handed all of it: linux.files and windows.files do it. Everything else is handed Folders
-- (files.folder). Functions that can fail return nil, or false, and why, which names the path.
--
-- Paths are those of lua/path.lua on every system: names between "/", from "/". On Windows the first is a drive ("/C:/Users/me"), or "/UNC/server/share".
--
--   File: read(count) -> at most so many bytes, "" at the end. fill(room) -> how many bytes came into it, fewer only at the end. bytes(from, count): without going on from there
--     seek(offset), size(), close(); write(bytes) goes on where it is, and sync() waits until the disk has all of it, but for its name: sync_dir
--   open(path), create(path): a new one for this user alone; there must be none. in_memory(name, bytes): one without a place
--   read_file(path) -> its bytes. replace_file(path, bytes): in one step, and makes its directory
--   stat(path): of what a link leads to. status(path): of itself. kind(path) -> "dir", "file" for all else that is there, or nil, following links. is_link(path)
--   is_free(path): that nothing has this path: not that it can't be looked at
--   list(path) -> what is in a directory, by name
--   realpath(path), cwd()
--   sync_dir(path): waits until the disk has the names in it. make_private(path): a directory for this user alone, and those above it, unless it's there
--   rename(from, to): what has the new name is gone then. rename_to_free(from, to), add_name(from, to), make_link(leads_to, path), make_dir(path): fail if there is something. read_link(path)
--   attributes(path), set_attribute(path, name, text), remove_attribute(path, name): what programs have written about it, or what a link leads to, where the disk can keep that
--   hold(path, follows) -> { path, status(), close() }: that very thing until it's closed, or nil and why. path leads to it, and path .. "/NAME" to what is in it, whatever happens to its
--     name: on Windows, nobody can change that until then. follows: what a link leads to, and not the link
--   exchange(one, other): each gets the other's name, in one step; nil and why where that can't be done
--   can_write(path): whether its rights let this person write into it. Replacing a file asks only for those of its folder
--   set_rights(path, rights): as in Status. A system that has other rights than these does what is nearest
--   is_encrypted(path): whether it's encrypted by itself, with a key of its own, apart from what the whole disk is. nil: nobody knows
--   remove(path): a file or a link. remove_dir(path): an empty directory
--   shown(path) -> how people and other programs of this system write it
--   written(text) -> the path that somebody wrote that way, absolute or from the working directory, or nil
--
--   Heard(what, name): something happened to a folder that is watched, by linux.watching or windows.watching. name: in the folder, or "" for itself. what: "gone", or "went" for itself:
--     it isn't there any more, and nothing follows; "lost": too much happened at once, so look yourself. For all else something changed, which systems tell apart in their own ways
local memories = require("bind.memory")
local path = require("path")

--: Heard = Function({ String, String }, {})
--: Attribute = { name = String, text = String }
-- rights: of its user, its group and others to read (4), write (2) and run (1) it, as 3 digits in base 8. number: no two files on one `device` have the same at one time, but a new one can get that of one that's gone.
-- born: what else tells it from one that had its number before, such as when it was made; "" if nobody knows.
-- places: how many names it has. ctime: when anything about it was changed, which nobody can set by accident
--: Status = { kind = OneOf("file", "dir", "link", "other"), rights = Number, number = Number, device = Number, places = Number, size = Number, mtime = Number, mtime_ns = Number, ctime = Number, ctime_ns = Number, born = String }
--: Held = { path = String, status = Function({}, { Optional(Status), Optional(String) }), close = Function({}, {}) }
--: File = { path = String, fill = Method({ memories.Bytes }, { Optional(Number), Optional(String) }), read = Method({ Number }, { Optional(String), Optional(String) }), seek = Method({ Number }, { Optional(Boolean), Optional(String) }), size = Method({}, { Optional(Number), Optional(String) }), bytes = Method({ Number, Number }, { Optional(memories.View), Optional(String) }), write = Method({ memories.View }, { Optional(Boolean), Optional(String) }), sync = Method({}, { Optional(Boolean), Optional(String) }), close = Method({}, {}) }
--: Files = { open = Function({ String }, { Optional(File), Optional(String) }), create = Function({ String }, { Optional(File), Optional(String) }), in_memory = Function({ String, String }, { Optional(File), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }), replace_file = Function({ String, String }, { Optional(Boolean), Optional(String) }), stat = Function({ String }, { Optional(path.Stat), Optional(String) }), status = Function({ String }, { Optional(Status), Optional(String) }), kind = Function({ String }, { Optional(String) }), is_link = Function({ String }, { Boolean }), is_free = Function({ String }, { Boolean }), list = Function({ String }, { Optional(List(path.Entry)), Optional(String) }), realpath = Function({ String }, { Optional(String), Optional(String) }), cwd = Function({}, { Optional(String), Optional(String) }), sync_dir = Function({ String }, { Optional(Boolean), Optional(String) }), make_private = Function({ String }, { Optional(Boolean), Optional(String) }), rename = Function({ String, String }, { Optional(Boolean), Optional(String) }), rename_to_free = Function({ String, String }, { Optional(Boolean), Optional(String) }), is_encrypted = Function({ String }, { Optional(Boolean) }), exchange = Function({ String, String }, { Optional(Boolean), Optional(String) }), hold = Function({ String, Boolean }, { Optional(Held), Optional(String) }), add_name = Function({ String, String }, { Optional(Boolean), Optional(String) }), make_link = Function({ String, String }, { Optional(Boolean), Optional(String) }), read_link = Function({ String }, { Optional(String), Optional(String) }), attributes = Function({ String }, { Optional(List(Attribute)), Optional(String) }), set_attribute = Function({ String, String, String }, { Optional(Boolean), Optional(String) }), remove_attribute = Function({ String, String }, { Optional(Boolean), Optional(String) }), can_write = Function({ String }, { Boolean }), set_rights = Function({ String, Number }, { Optional(Boolean), Optional(String) }), make_dir = Function({ String }, { Optional(Boolean), Optional(String) }), remove_dir = Function({ String }, { Optional(Boolean), Optional(String) }), remove = Function({ String }, { Optional(Boolean), Optional(String) }), shown = Function({ String }, { String }), written = Function({ String }, { Optional(String) }) }

return {}
