-- Direct, blocking access to all files of the computer. linux.files and windows.files implement it. Only for modules that may access
-- everything; others get a folders.folder.Folder.
--
-- On every system, paths have the form described in lua/path.lua: names separated by "/", starting with "/". On Windows, the first name is
-- a drive ("/C:/Users/me"), or the path starts with "/UNC/server/share". A path that contains a zero byte is treated as one that doesn't
-- exist.
--
-- A function that fails returns nil and an error message that contains the path.
local memories = require("bind.memory")
local path = require("path")

-- The callback of linux.watcher and windows.file_watcher for an event in a watched directory. Takes the event type and the name of the
-- item, which is "" for the directory itself. Event types:
-- "gone": The directory doesn't exist any more, and no events follow.
-- "went": An item was moved out of the directory, or the directory itself was moved, after which no events follow.
-- "lost": Events were dropped, so the directory has to be listed again.
-- Every other event type means a change, and its name depends on the system.
--: FileSystemEventCallback = Function({ String, String }, {})
-- The attributes that programs have set, without the prefix "user." that they have on Linux (xattr(7)).
--: ExtendedAttribute = { name = String, text = String }
-- What status() returns about an item, without following a link.
-- permission_bits: The lower 9 bits of st_mode (inode(7)). Windows only distinguishes whether a file can be written to and, by its name,
--   whether it's a program.
-- inode_number: Unique within a device_id. It's reused after the item was deleted.
-- birth_time: Distinguishes items that had the same inode number. "" if unknown.
-- mtime, ctime: In seconds since 1970. ctime is the time of the last change of the content or the metadata, and programs can't set it.
-- has_sticky_bit: Only the owner of an item in this directory can rename or remove it. nil if that isn't so, or if the system doesn't have
--   such a bit.
--: FileStatus = { file_type = OneOf("file", "dir", "link", "other"), permission_bits = Number, inode_number = Number, device_id = Number, hard_link_count = Number, size = Number, mtime = Number, mtime_nsec = Number, ctime = Number, ctime_nsec = Number, birth_time = String, is_hidden = Optional(Boolean), has_sticky_bit = Optional(Boolean) }
-- The entries of a directory in the order in which the file system has them, read while they are requested.
-- device_id: Of the directory.
-- next(): Returns the next name, whether it's a directory, and its size in bytes, which is 0 for anything but a file. Returns nil at the
--   end, and also if the directory can't be read any further. Skips items that were removed in the meantime.
-- close(): Has to be called once no more entries are needed.
local DirectoryIterator = {} --: is_interface(DirectoryIterator)
DirectoryIterator.device_id = {} --: is_interface_field(DirectoryIterator.device_id, Number)
function DirectoryIterator.next()
	--: returns(Optional(String), Boolean, Number)
end
function DirectoryIterator.close()
	--: returns()
end
-- Refers to one item, even if it's renamed or another item gets its path. On Windows, it can't be renamed while the handle is open.
-- path: Leads to this item. path .. "/NAME" leads to an item in it.
local ItemHandle = {} --: is_interface(ItemHandle)
ItemHandle.path = {} --: is_interface_field(ItemHandle.path, String)
function ItemHandle.status()
	--: returns(Optional(FileStatus), Optional(String))
end
function ItemHandle.close()
	--: returns()
end
-- An open file with a position, at which read, read_into and write continue.
-- read_into(buffer): Returns the number of bytes read, which is less than the size of the buffer only at the end of the file.
-- read(max_byte_count): Returns "" at the end of the file.
-- seek(offset): From the start of the file.
-- size(): In bytes.
-- read_at(offset, byte_count): Returns fewer bytes only at the end of the file. Neither uses nor changes the position.
-- sync(): Waits until the disk has the content. The name is stored separately: see FileSystem.sync_directory.
--: OpenFile = {
--:   path = String,
--:   read_into = Method({ memories.Bytes }, { Optional(Number), Optional(String) }),
--:   read = Method({ Number }, { Optional(String), Optional(String) }),
--:   seek = Method({ Number }, { Optional(Boolean), Optional(String) }),
--:   size = Method({}, { Optional(Number), Optional(String) }),
--:   read_at = Method({ Number, Number }, { Optional(memories.View), Optional(String) }),
--:   write = Method({ memories.View }, { Optional(Boolean), Optional(String) }),
--:   sync = Method({}, { Optional(Boolean), Optional(String) }),
--:   close = Method({}, {}),
--: }
-- Functions that are missing where the system has nothing like them:
-- is_on_memory_file_system(path): Returns whether the content is lost when the computer restarts. Returns nil if it can't be determined.
-- find_volume_id(path): Returns an identifier of the file system, or its subvolume, that the item itself is on. In contrast to device_id,
--   it stays the same after a restart on every file system. Returns nil if it can't be determined.
-- iterate_directory_with_sizes(path): Faster than list_directory and status for very large directories. Doesn't follow a link.
-- set_modification_time(path, seconds, nanoseconds): Follows links.
-- create_directory_without_sync(path), create_link_without_sync(target, path): Like create_directory and create_link, but they can be lost
--   in a power cut until sync_file_system has been called.
-- sync_file_system(path): Waits until the disk has everything that was written to the file system of the path.
--
-- Reading and writing whole files:
-- create_private_file(path): Creates a file that only this user can access and opens it for writing. Fails if the path exists.
-- create_memory_file(name, bytes): Creates a file that has no path. Its position is at its end. The name is only used in error messages.
-- replace_file(path, bytes): Replaces the file atomically, or creates it and its directories. Waits until the disk has it, which often
--   takes some ms and sometimes seconds, so the app itself uses files.save_queue.
-- replace_file_without_sync(path, bytes): The same without waiting. After a power cut, the file can be missing or empty.
--
-- Looking at items:
-- stat(path): Follows links. status(path) doesn't.
-- find_file_type(path): Returns "dir", or "file" for anything else that exists. Follows links. Returns nil if nothing is there or it can't
--   be determined.
-- is_path_free(path): Returns true only if nothing has this path, and false if that can't be determined.
-- list_directory(path): Returns the entries sorted by name.
-- is_encrypted_individually(path): Returns whether the file system encrypts this item with a key of its own, regardless of disk encryption.
--   Returns nil if unknown.
-- can_write(path): Returns whether the permissions allow writing to the content. Replacing a file only requires permission for its
--   directory.
-- list_extended_attributes(path), set_extended_attribute(path, name, text), remove_extended_attribute(path, name): Follow links. Removing
--   an attribute that doesn't exist succeeds.
-- open_item_handle(path, follows_link)
--
-- Changing names:
-- sync_directory(path): Waits until the disk has the names in this directory.
-- create_private_directories(path): Creates the directory, which only this user can access, and its missing parents. Does nothing if it
--   exists.
-- rename_and_replace(old_path, new_path): Replaces what has the new name.
-- rename_without_replacing(old_path, new_path): Fails if the new name exists. Where the file system can't check that in the same step, such
--   as NFS, it checks before.
-- exchange_names(path, other_path): Exchanges the names of two items atomically. Fails where the file system can't do that, such as NFS,
--   and on Windows.
-- create_hard_link(existing_path, new_path), create_link(target, path), create_directory(path): Fail if the path exists.
-- set_permissions(path, permission_bits): Follows links.
--
-- Paths in the notation of this system:
-- path_from_native_path(text): Resolves a relative path against the working directory. Returns nil if the text isn't a path.
local FileSystem = {} --: is_interface(FileSystem)
FileSystem.is_on_memory_file_system = {} --: is_interface_field(FileSystem.is_on_memory_file_system, Optional(Function({ String }, { Optional(Boolean) })))
FileSystem.find_volume_id = {} --: is_interface_field(FileSystem.find_volume_id, Optional(Function({ String }, { Optional(String) })))
FileSystem.iterate_directory_with_sizes = {} --: is_interface_field(FileSystem.iterate_directory_with_sizes, Optional(Function({ String }, { Optional(DirectoryIterator), Optional(String) })))
FileSystem.set_modification_time = {} --: is_interface_field(FileSystem.set_modification_time, Optional(Function({ String, Number, Number }, { Optional(Boolean), Optional(String) })))
FileSystem.create_directory_without_sync = {} --: is_interface_field(FileSystem.create_directory_without_sync, Optional(Function({ String }, { Optional(Boolean), Optional(String) })))
FileSystem.create_link_without_sync = {} --: is_interface_field(FileSystem.create_link_without_sync, Optional(Function({ String, String }, { Optional(Boolean), Optional(String) })))
FileSystem.sync_file_system = {} --: is_interface_field(FileSystem.sync_file_system, Optional(Function({ String }, { Optional(Boolean), Optional(String) })))
function FileSystem.open_file_for_reading(file_path)
	--: is(file_path, String)
	--: returns(Optional(OpenFile), Optional(String))
end
function FileSystem.create_private_file(file_path)
	--: is(file_path, String)
	--: returns(Optional(OpenFile), Optional(String))
end
function FileSystem.create_memory_file(file_name, file_content)
	--: is(file_name, String); is(file_content, String)
	--: returns(Optional(OpenFile), Optional(String))
end
function FileSystem.read_file(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
function FileSystem.replace_file(file_path, file_content)
	--: is(file_path, String); is(file_content, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.replace_file_without_sync(file_path, file_content)
	--: is(file_path, String); is(file_content, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.stat(item_path)
	--: is(item_path, String)
	--: returns(Optional(path.Stat), Optional(String))
end
function FileSystem.status(item_path)
	--: is(item_path, String)
	--: returns(Optional(FileStatus), Optional(String))
end
function FileSystem.find_file_type(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function FileSystem.is_link(item_path)
	--: is(item_path, String)
	--: returns(Boolean)
end
function FileSystem.is_path_free(item_path)
	--: is(item_path, String)
	--: returns(Boolean)
end
function FileSystem.list_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(List(path.DirectoryEntry)), Optional(String))
end
function FileSystem.realpath(item_path)
	--: is(item_path, String)
	--: returns(Optional(String), Optional(String))
end
function FileSystem.get_working_directory()
	--: returns(Optional(String), Optional(String))
end
function FileSystem.sync_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.create_private_directories(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.rename_and_replace(source_path, destination_path)
	--: is(source_path, String); is(destination_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.rename_without_replacing(source_path, destination_path)
	--: is(source_path, String); is(destination_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.is_encrypted_individually(item_path)
	--: is(item_path, String)
	--: returns(Optional(Boolean))
end
function FileSystem.exchange_names(first_path, second_path)
	--: is(first_path, String); is(second_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.open_item_handle(item_path, is_followed)
	--: is(item_path, String); is(is_followed, Boolean)
	--: returns(Optional(ItemHandle), Optional(String))
end
function FileSystem.create_hard_link(target_path, link_path)
	--: is(target_path, String); is(link_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.create_link(target_path, link_path)
	--: is(target_path, String); is(link_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.read_link(link_path)
	--: is(link_path, String)
	--: returns(Optional(String), Optional(String))
end
function FileSystem.list_extended_attributes(item_path)
	--: is(item_path, String)
	--: returns(Optional(List(ExtendedAttribute)), Optional(String))
end
function FileSystem.set_extended_attribute(item_path, attribute_name, attribute_value)
	--: is(item_path, String); is(attribute_name, String); is(attribute_value, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.remove_extended_attribute(item_path, attribute_name)
	--: is(item_path, String); is(attribute_name, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.can_write(item_path)
	--: is(item_path, String)
	--: returns(Boolean)
end
function FileSystem.set_permissions(item_path, permission_bits)
	--: is(item_path, String); is(permission_bits, Number)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.create_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.remove_empty_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.remove_file_or_link(item_path)
	--: is(item_path, String)
	--: returns(Optional(Boolean), Optional(String))
end
function FileSystem.native_path_from_path(item_path)
	--: is(item_path, String)
	--: returns(String)
end
function FileSystem.path_from_native_path(native_path_text)
	--: is(native_path_text, String)
	--: returns(Optional(String))
end

-- DIFFERENT_FILE_SYSTEM: The error message of rename_without_replacing on Linux if the two names are on different file systems, or on
--   different subvolumes of one.
return { DIFFERENT_FILE_SYSTEM = "it's on another file system", DirectoryIterator = DirectoryIterator, ItemHandle = ItemHandle, FileSystem = FileSystem }
