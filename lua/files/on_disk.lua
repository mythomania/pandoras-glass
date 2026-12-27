-- Direct, blocking access to all files of the computer, implemented by linux.files and windows.files. Only for modules that are trusted with everything; others get Folders
-- (folders.folder). Functions that can fail return nil, or false, and a reason that includes the path.
--
-- Paths have the form of lua/path.lua on every system: names separated by "/", starting with "/". On Windows the first is a drive ("/C:/Users/me"), or "/UNC/server/share".
--
--   File: read(count) -> at most that many bytes, "" at the end. fill(room) -> the number of bytes read, fewer only at the end. bytes(from, count): doesn't move the position
--     seek(offset), size(), close(); write(bytes) writes at the position. sync() waits until the content is on the disk, but not the name: see sync_dir
--   open(path), create(path): a new file that only this user can access; fails if it exists. in_memory(name, bytes): a file without a path
--   read_file(path) -> its bytes. replace_file(path, bytes, may_be_lost): atomic; creates the directory. It waits for the disk (often some ms, sometimes seconds), so the program itself uses files.saving
--     instead. may_be_lost: it doesn't wait, but after a power cut, the file may be missing or empty
--   stat(path): follows links. status(path): doesn't. kind(path) -> "dir", "file" for everything else that exists, or nil; follows links. is_link(path)
--   is_free(path): true only if nothing exists there, not if that can't be determined
--   list(path) -> the content of a directory, by name
--   realpath(path), cwd()
--   sync_dir(path): waits until the names in it are on the disk. make_private(path): creates a directory that only this user can access, and its parents, unless it exists
--   rename(from, to): replaces what has the new name. rename_to_free(from, to), add_name(from, to), make_link(leads_to, path), make_dir(path): fail if the name exists. read_link(path)
--   make_unsynced_dir(path), make_unsynced_link(leads_to, path): as make_dir and make_link, but a power cut can undo them until sync_file_system(path), which waits for everything that was written to that file
--     system. nil where the system can't do that. set_changed(path, seconds, ns): the mtime; nil where that isn't supported
--   attributes(path), set_attribute(path, name, text), remove_attribute(path, name): extended attributes, where supported. They follow links
--   hold(path, follows) -> { path, status(), close() }: a handle to exactly this item, or nil and why. held.path refers to it, and held.path .. "/NAME" to its content, even if it's
--     renamed; on Windows, it can't be renamed while it's held. follows: whether to follow a link
--   exchange(one, other): swaps two names atomically; nil and why where that isn't supported
--   can_write(path): whether the file's own permissions allow writing. Replacing a file only requires those of its folder
--   set_rights(path, rights): as in Status. Systems with other permissions use the closest match
--   is_encrypted(path): whether it's encrypted individually, with its own key, regardless of disk encryption. nil: unknown
--   remove(path): a file or a link. remove_dir(path): an empty directory
--   shown(path) -> the path in the notation of this system
--   written(text) -> the path for text in that notation, absolute or relative to the working directory, or nil
--
--   Heard(what, name): an event in a folder watched by linux.watching or windows.watching. name: in the folder, or "" for the folder itself. what: "gone", or "went" for the folder itself: it
--     no longer exists, and no events follow; "lost": events were dropped, so list it again. Anything else is a change, with system-specific names
local memories = require("bind.memory")
local path = require("path")

--: Heard = Function({ String, String }, {})
--: Attribute = { name = String, text = String }
-- rights: 3 octal digits for user, group and others, each a sum of read (4), write (2) and run (1). number: the inode number, unique on a `device`, but reused after deletion.
-- born: distinguishes items that had the same number, such as the creation time; "" if unknown.
-- places: the number of hard links. ctime: the time of the last change of content or metadata. Programs can't set it
--: Status = { kind = OneOf("file", "dir", "link", "other"), rights = Number, number = Number, device = Number, places = Number, size = Number, mtime = Number, mtime_ns = Number, ctime = Number, ctime_ns = Number, born = String, is_hidden = Optional(Boolean) }
--: Held = { path = String, status = Function({}, { Optional(Status), Optional(String) }), close = Function({}, {}) }
--: File = { path = String, fill = Method({ memories.Bytes }, { Optional(Number), Optional(String) }), read = Method({ Number }, { Optional(String), Optional(String) }), seek = Method({ Number }, { Optional(Boolean), Optional(String) }), size = Method({}, { Optional(Number), Optional(String) }), bytes = Method({ Number, Number }, { Optional(memories.View), Optional(String) }), write = Method({ memories.View }, { Optional(Boolean), Optional(String) }), sync = Method({}, { Optional(Boolean), Optional(String) }), close = Method({}, {}) }
--: Files = { set_changed = Optional(Function({ String, Number, Number }, { Optional(Boolean), Optional(String) })), make_unsynced_dir = Optional(Function({ String }, { Optional(Boolean), Optional(String) })), make_unsynced_link = Optional(Function({ String, String }, { Optional(Boolean), Optional(String) })), sync_file_system = Optional(Function({ String }, { Optional(Boolean), Optional(String) })), open = Function({ String }, { Optional(File), Optional(String) }), create = Function({ String }, { Optional(File), Optional(String) }), in_memory = Function({ String, String }, { Optional(File), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }), replace_file = Function({ String, String, Optional(Boolean) }, { Optional(Boolean), Optional(String) }), stat = Function({ String }, { Optional(path.Stat), Optional(String) }), status = Function({ String }, { Optional(Status), Optional(String) }), kind = Function({ String }, { Optional(String) }), is_link = Function({ String }, { Boolean }), is_free = Function({ String }, { Boolean }), list = Function({ String }, { Optional(List(path.Entry)), Optional(String) }), realpath = Function({ String }, { Optional(String), Optional(String) }), cwd = Function({}, { Optional(String), Optional(String) }), sync_dir = Function({ String }, { Optional(Boolean), Optional(String) }), make_private = Function({ String }, { Optional(Boolean), Optional(String) }), rename = Function({ String, String }, { Optional(Boolean), Optional(String) }), rename_to_free = Function({ String, String }, { Optional(Boolean), Optional(String) }), is_encrypted = Function({ String }, { Optional(Boolean) }), exchange = Function({ String, String }, { Optional(Boolean), Optional(String) }), hold = Function({ String, Boolean }, { Optional(Held), Optional(String) }), add_name = Function({ String, String }, { Optional(Boolean), Optional(String) }), make_link = Function({ String, String }, { Optional(Boolean), Optional(String) }), read_link = Function({ String }, { Optional(String), Optional(String) }), attributes = Function({ String }, { Optional(List(Attribute)), Optional(String) }), set_attribute = Function({ String, String, String }, { Optional(Boolean), Optional(String) }), remove_attribute = Function({ String, String }, { Optional(Boolean), Optional(String) }), can_write = Function({ String }, { Boolean }), set_rights = Function({ String, Number }, { Optional(Boolean), Optional(String) }), make_dir = Function({ String }, { Optional(Boolean), Optional(String) }), remove_dir = Function({ String }, { Optional(Boolean), Optional(String) }), remove = Function({ String }, { Optional(Boolean), Optional(String) }), shown = Function({ String }, { String }), written = Function({ String }, { Optional(String) }) }

-- ELSEWHERE: why rename_to_free fails when both names are on different file systems, or different subvolumes of one.
return { ELSEWHERE = "it's on another file system" }
