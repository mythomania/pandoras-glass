-- A source of installed software: a package manager, a store of apps, or the bare files of programs that nobody manages. docs/software.md has the design and what each
-- source would take to change something; nothing here installs, removes or updates.
--
--   Source:
--     id: by which it's the same one next time ("nix", "flatpak-user"). name: for people ("Nix", "Flatpak")
--     list(told): everything that it has installed, with a loss for what it couldn't read
--     find_owner(path) -> the key of the package that the file or folder with this path belongs to, as of the last `list`; nil: none of them, or it wasn't listed yet.
--       path: resolved, without links on the way
--     list_updates(told): the packages for which a newer version is known, without fetching anything. nil: this source can't say without the network or its own tool
--     install, remove, update: what such a change takes with this source; nil: it can't be done through this source at all
--   Package:
--     key: the same one for the same package in every `list`, and never that of another of this source. name: as the source calls it
--     version. about: what it is, as the source describes it. size_bytes: what it takes on the disk when installed. installed_unix_seconds: since when it's there
--     is_requested: true: a person asked for it. false: something else needs it. nil: the source keeps no record of that
--     is_request_guessed: true: `is_requested` isn't recorded anywhere that the source reads, and it says what is likely
--     origin: where it came from: a repository, a remote, an address
--     folders: where its files are, each a folder or a file that is only its own. {}: they lie among those of others
--     settings: where it keeps its settings for this person, where the source knows that
--     needs: the keys of the packages of this source that it needs directly
--     program: the file that runs it, where the package is a single program (software.unmanaged_apps). entry: its .desktop file, where that isn't in `folders`
--   Need: what a change takes. privileges: administrator rights. declaration: what has to be edited because the installed software follows from it, said as a thing
--     ("the NixOS configuration"); nil: nothing is declared. restart: what has to be started again for it to count: "program", "session" or "computer"; nil: nothing
--   Update: key: of the package. version: the one that it would get
--   Disk: what a source reads with. All follow links except `link`. read_file(path) -> its bytes. read_beginning(path, count) -> its first bytes. list(path) -> the names in a folder. kind(path) -> "dir", "file", or nil.
--     size(path), changed(path): of a file, in bytes and as a time. real(path) -> the path without links. origin(path) -> where a browser says that a file was loaded from
local results = require("results")

--: local Running = results.Operation
--: Package = {
--:   key = results.Key(String),
--:   name = String,
--:   version = Optional(String),
--:   about = Optional(String),
--:   size_bytes = Optional(Number),
--:   installed_unix_seconds = Optional(Number),
--:   is_requested = Optional(Boolean),
--:   is_request_guessed = Optional(Boolean),
--:   origin = Optional(String),
--:   folders = List(String),
--:   settings = Optional(String),
--:   needs = List(String),
--:   program = Optional(String),
--:   entry = Optional(String),
--: }
--: ChangeRequirements = {
--:   privileges = Boolean,
--:   declaration = Optional(String),
--:   restart = Optional(OneOf("program", "session", "computer")),
--: }
--: Update = {
--:   key = String,
--:   version = String,
--: }
local Source = {} --: is_interface(Source)
Source.id = {} --: is_interface_field(Source.id, String)
Source.name = {} --: is_interface_field(Source.name, String)
Source.list = {} --: is_interface_field(Source.list, results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(Package))) }, { Running })))
function Source.find_owner(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
Source.list_updates = {} --: is_interface_field(Source.list_updates, Optional(results.ReadOnly(Function({ results.ResultCallback(List(Update)) }, { Running }))))
Source.install = {} --: is_interface_field(Source.install, Optional(ChangeRequirements))
Source.remove = {} --: is_interface_field(Source.remove, Optional(ChangeRequirements))
Source.update = {} --: is_interface_field(Source.update, Optional(ChangeRequirements))
local Disk = {} --: is_interface(Disk)
function Disk.read_file(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function Disk.read_beginning(file_path, byte_count)
	--: is(file_path, String); is(byte_count, Number)
	--: returns(Optional(String))
end
function Disk.list(folder_path)
	--: is(folder_path, String)
	--: returns(Optional(List(String)))
end
function Disk.find_file_type(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function Disk.size(file_path)
	--: is(file_path, String)
	--: returns(Optional(Number))
end
function Disk.read_modified_unix_seconds(file_path)
	--: is(file_path, String)
	--: returns(Optional(Number))
end
function Disk.real(item_path)
	--: is(item_path, String)
	--: returns(Optional(String))
end
function Disk.origin(item_path)
	--: is(item_path, String)
	--: returns(Optional(String))
end

return { Source = Source, Disk = Disk }
