# Vocabulary

The term for each concept in names, comments, docs and interface texts. One concept has one term everywhere, and one term has one meaning.

The user decided: names have to be *correct* from the words alone, whether or not they're short, common or used elsewhere; different meanings get
different names and the same meaning the same one, also for locals and parameters; a bare `type` is ambiguous (`c_type`, `lua_type`, `media_type`,
`data_type`); what tells kinds of errors apart is the field `discriminator`; conversions name the result first (`hex_from_bytes`). The terms below were chosen by an
LLM.

[texts.md](texts.md) has the rules and terms for interface texts. Its terms also apply to names: `image`, not `picture`; `video`, not `film`; `app`; `folder`; `URL`.

## Names that other files use

The user decided: there are never breaking changes, or else "our library isnt correct", and function names have to be "precise enough to never need changing".
That holds for each function, type, field and module that other files can use. The assistant's conclusions from it:

- If a function that is added later could rightly have the same name, the name is too vague. `find_entry` could find an entry by its name or by its ID, so the function is called `find_entry_by_name`.
- A name says everything that the caller can rely on. If the method makes a difference to the result, it's in the name or a parameter: `resize_lanczos`, not `resize_image`.
- `new`, `fast`, `simple` and the like only mean something beside what was there before.
- The name is one part of the promise. The others are what goes in, what comes out, what can go wrong and what the function is allowed to do.

## How to use it

1. Names that come from a protocol, a C library, a file format or a platform API are kept as they are there. Names in generated files are changed in their generator.
2. Fields, types and modules are used across folders. They're renamed in the whole repository in one step, with `rename.lua --list`, before anyone works folder by folder.
3. Then `rename.lua --rules` for locals and parameters, and a list for what it leaves: [Renaming](#renaming).
4. Comments, docs and texts are rewritten by hand, after the names they mention.
5. If a term is missing here, add it here first. Don't choose one in a single file.

A field name can be declared only once (`lua/pdog/conventions.lua`), so a field needs a specific name: not `callback` but `on_page_loaded`, not `index` but `selected_row_index`. Locals and parameters
use the general term. If two types have the same field with the same meaning, declare that with `extends`.

## Functions and events

| Term | Meaning | Replaces |
|---|---|---|
| `callback` | a function parameter that receives a result or reports an event | `told`, `tell`, `hear`, `heard`, `ended`, `done` (parameter) |
| `on_<event>` | a callback for one of several events, or a field with a callback | `changed`, `ended`, `gone`, `run` |
| `listener` | an object with several callbacks, registered for repeated events | `hear`, `Follower`, `hearer`, `On` |
| `subscribe`, `unsubscribe` | start and stop receiving events | `follow`, `hear_changes` |
| `notify_<whom>` | call the registered listeners | `tell`, `tell_all`, `say` |
| `result` | what an asynchronous operation returns: success or an error | `got`, `found`, `made`, `read` (parameter) |
| `cancel` | stop an operation at the caller's request | `give_up`, `call_off`, `stop` for operations |
| `stop` | end something that runs until it's stopped: playback, a timer, a process | |
| `continuation` | a function parameter that does the rest | `go_on`, `next_` |
| `run_next_step`, `read_next_chunk`, … | a function that continues; named after what it does. `continue` is a keyword | `go_on`, `next_one`, `go` |
| `schedule` | call a function later from the event loop | `wake` |
| `dependencies` | the functions and objects passed to a constructor | `here`, `o`, `tools` |
| `host` | what the program that runs a script gives it: files, output, arguments, as in "host environment" of ECMAScript | `outside` in lua/annotated_lua |
| `options` | optional settings of a call | `how`, `o`, `opts` |
| `context` | what the surrounding component provides | `around` |

## Errors

| Term | Meaning | Replaces |
|---|---|---|
| `error_message` | text that describes an error | `why`, `trouble`, `wrong`, `problem` (String) |
| `error_result` | a result that isn't a success | `trouble`, `why` (Trouble) |
| `discriminator` | the field whose literal value tells the cases of a union apart | `is`, `kind`, `type`, `tag` |
| `success`, `failed`, `unavailable`, `unknown`, `canceled` | the cases of a result, after the gRPC status codes | `"done"`, `"failed"`, `"not now"`, `"unclear"`, `"stopped"` |
| `skipped`, `ignored` | left out on purpose | "left out" |
| `data_loss` | something an operation couldn't keep or read | `loss`, `lose`, `lost` |
| `unsupported` | not implemented for this input | "isn't done here", "can't be told" |
| `invalid` | doesn't conform to the format | "isn't as it should be", "wrong" |

`discriminator` applies to every union, not only to errors. The messages between the app and its web pages have it too. Files, settings and the messages of keeper processes keep the names that they were first written with.

## Words with several meanings

Decide by the type and role, in this order. If none applies, name the thing for what it holds.

| Word | If it is | Term |
|---|---|---|
| `told`, `tell`, `hear` | a function parameter that returns nothing | `callback` |
| | a local function that calls listeners | `notify_<whom>` |
| | a boolean or a state | what is known: `is_reported` |
| `why` | a String | `error_message` |
| | the error cases of a Result | `error_result` |
| | a reason that isn't an error | `reason` |
| `trouble` | a String | `error_message` |
| | results.Trouble | `error_result` |
| | another record | the name of its type |
| `one` | the variable of a loop | the singular of the list: `for _, entry in ipairs(entries)` |
| | one of two compared values, with `other` | `entry`, `other_entry` |
| | the number one | `ONE` or the literal |
| `other` | the second of two compared values | `other_<type>` |
| `own` | a record that is built and returned | the name of its type |
| | something of this object, as opposed to that of others | `this_<noun>` |
| | made by this app, not by a library | `built_in_<noun>` |
| `at` | an index into a list | `index` |
| | a position in a string, from 1 | `position` |
| | an index into a buffer or image, from 0 | `offset` |
| | a String with an address of the app's interfaces | `address` |
| | a String with a path on a disk | `path` |
| | coordinates | `x`, `y`, `position_px` |
| | a point in time | `<event>_at_unix_seconds`, `<event>_at_ms` |
| `from`, `to` | the first and last byte or index | `start_<unit>`, `end_<unit>`: `start_position`, `end_ms` |
| | a source and a destination | `source`, `destination` |
| `out` | a list of strings for `table.concat` | `parts` |
| | another list that is returned | the plural of what it holds |
| | a buffer that is written | `destination` |
| | an output stream | `output` |
| `said` | the standard error output of a process | `stderr_text`, `stderr_parts` |
| | text for the user | `message`, `label` |
| | what a file or message contains | the name of the field or value |
| `given` | arguments | `arguments` |
| | a value that the caller chose | `requested_<noun>` |
| `found`, `got`, `made`, `read` | a Result | `result` |
| | a value | the noun of its type |
| `known`, `kept` | a cache | `<noun>_cache`, or `<nouns>_by_<key>` for a map |
| | an entry of a cache | `cached_<noun>` |
| | saved to disk | `saved_<noun>` |
| `seen` | a set of keys that were already visited | `seen` (correct) |
| | the current state of something observed | `current_<noun>` |
| `wanted` | what a caller asks for | `requested_<noun>` |
| | what a test expects | `expected` |
| `now` | the current time | `now_ms`, `now_unix_seconds` |
| | the current value | `current_<noun>` |
| `there` | whether something exists | `exists`, `is_present` |
| | the remote side | `remote_<noun>` |
| `most`, `least` | a limit | `max_<noun>`, `min_<noun>`, as a constant `MAX_…` |
| `left` | what remains | `remaining_<noun>` |
| | the left side | `left` (correct) |
| `rest` | what remains of a text or list | `remaining_text`, `remaining_<nouns>` |
| `whole` | the complete content | `content`, `full_<noun>` |
| | an integer | `integer`; as a function `is_integer`, `parse_integer` |
| `wide`, `high` | a size | `width`, `height` |
| | the upper bound, with `low` | `high` (correct) |
| `by` | a factor | `factor` |
| | a difference | `delta` |
| | a user or program | `author`, `caller` |
| `on` | whether something is active | `is_enabled` |
| | what something lies on | the name of that thing |
| `what`, `which`, `how`, `who`, `where` | anything | the noun that answers the question: `format`, `options`, `user`, `folder_path` |
| `look` (noun) | appearance | `style` |
| `look`, `look_at` (verb) | read or check something | `read_…`, `check_…`, `inspect_…` |
| `look_again` | | `refresh`, `reload` |
| `thing` | something with an address in web.codec | `resource` |
| | an element of a page or window | `element` |
| `about` | text about something | `description` |
| | the subject | the name of the subject |
| `big`, `small`, `long` | a size, a length | a number with its unit, or `is_large` |
| `small` | a preview image | `thumbnail` |
| `beside`, `around`, `inside`, `outside`, `over`, `under` | a neighbor, container or layer | `adjacent_…`, `surrounding_…`, `inner_…`, `outer_…`, `overlay`, `background` |
| `type` | | `c_type`, `lua_type`, `media_type`, `data_type`, … |
| `kind` | tells the cases of a union apart | `discriminator` |
| | a category | `<noun>_category`, or the term of the format |
| `name` | | with its noun where the owner isn't obvious: `file_name`, `user_name` |
| `begins`, `ends` | the first bytes of a file | `first_bytes` |
| | a start or an end | `start_<unit>`, `end_<unit>` |
| `hold`, `held` | a key or button | `press_and_hold`, `is_pressed` |
| | dragged content | `dragged_<noun>` |
| | kept in memory | `cached_<noun>` |
| `taken` | already in use | `is_occupied`, `used_<nouns>` |
| `gone` | | `is_deleted`, `is_disconnected`, `is_closed` |
| `again` | | `retry_…`, `reload_…`, `restored_<noun>` |
| `let_go` | | `release` |

## Verbs for functions

| Term | Meaning | Replaces |
|---|---|---|
| `<result>_from_<source>` | convert without side effects; returns nil if that isn't possible | `text_of(value)`, `number_of`, `fields_of` |
| `find_<noun>` | search; nil if there is none | `<noun>_of`, `look_for` |
| `get_<noun>` | return something that always exists | `<noun>_of` |
| `list_<nouns>` | return all | `all_of`, `<nouns>_of` |
| `read_`, `write_`, `parse_`, `serialize_`, `encode_`, `decode_` | as in every standard library | `take in`, `put`, `say` |
| `create_`, `open_`, `close_`, `delete_`, `rename_`, `move_`, `copy_` | | `make`, `take away`, `put` |
| `add_`, `insert_`, `remove_`, `replace_`, `set_` | | `put`, `take_out`, `lose` |
| `load_`, `save_`, `restore_`, `discard_` | from and to storage | `take_back`, `keep`, `forget` |
| `update_`, `refresh_`, `invalidate_` | | `look_again`, `again` |
| `measure_`, `layout_`, `draw_` | the steps of showing a UI | `lay`, `place`, `paint` where nothing is painted |
| `is_`, `has_`, `can_` | returns a boolean | `whether`, `fits`, `holds` |
| `flush`, `commit`, `apply` | | `settle`, `put out` |

## Shared types

From reading their declarations. Other files use them, so everyone has to use the new name.

| Now | Term | Is |
|---|---|---|
| results.Told(T) | `ResultCallback(T)` | function that receives a Result(T) |
| results.Trouble | `ErrorResult` | the cases of a Result without a value |
| results.Done, NotNow, Unclear, Stopped | `Success`, `Unavailable`, `UnknownOutcome`, `Canceled` | the cases of a Result |
| results.Running | `Operation` | a running asynchronous operation that can be canceled and reports progress |
| results.Steps, ProgressingSteps | `OperationSequence`, `OperationSequenceWithProgress` | several operations as one |
| results.Follower(T) | `EventListener(T)` | `on_started`, `on_event`, `on_interrupted` |
| results.Gap | `SubscriptionStart` | whether events may have been missed |
| results.Part(T) | `ListPage(T)` | one page of a long list |
| results.Loss, WithLosses(T) | `DataLoss`, `WithDataLosses(T)` | |
| results.Writing(T) | `ContentWriter(T)` | write, finish, cancel |
| results.Tools | `EventLoop` | the current time and scheduling |
| results.Nothing | `NoValue` | the value of operations that return none |
| results.Login | `Credentials` | user name and password |
| way.Way | `Viewer` | shows things of one type; VS Code calls this a custom editor |
| way.View | `View` | an open thing |
| way.Around | `ViewerContext` | what the window provides to a viewer |
| way.Small, SmallOf | `Thumbnail`, `ThumbnailRequest` | a preview in a list |
| way.Held, Hovered, Given | `DraggedItem`, `HoveredItem`, `ExportedFile` | |
| way.Change | `UndoableChange` | with undo and redo |
| reach.Reach | `ResourceClient` | finds, calls and subscribes to resources by address. docs/backlog.md plans to replace it |
| reach.Found, Got | `ResourceValue`, `CallValue` | |
| pdog.resource.Thing | `Resource` | the value at an address |
| ui.page_description.Thing | `PageElement` | an element of a page description |
| ui.elements.Person | `UserPreferences` | font size, text direction, dark mode |
| ui.elements.Arrange | `LayoutManager` | measures and places child elements, as GtkLayoutManager does |
| ui.style_sheets.Rule, Sheet | `StyleRule`, `StyleSheet` | |
| pdog.theme.Seen | `Theme` | the style sheets and colors of the current appearance |
| pdog.ways.also.Other | `AlternativeView` | another view of the same thing |
| object_store.change_tracking.Changes, Reader | `ChangeLog`, `ChangeReader` | |
| web.codec.Carried(T) | `JsonCodec(T)` | converts values of an interface to JSON and back |
| commands.process_runner.On | `ProcessListener` | output, error output and end of a process |
| web.codec.Side | `Endpoint` | what differs between the two ends of the connection: the computer registers objects, the page sends requests |
| web.codec.Callable | `RemoteMethod` | a function that the other end can call, with whether it can be repeated or destroys something |
| web.codec.Told, Heard | `EncodedResult`, `DecodedResult` | a Result whose value is JSON text, or JSON that was read |
| web.codec.Holds, `holds` | `Sensitivity`, `sensitivity` | nothing private, content or a password |
| folders.folder.InAnother | `SubfolderOnlyFields` | the fields that a Subfolder has besides those of a Folder |
| `told_by` of folder entries | `entity_tag` | identifies one version of an entry, as HTTP's ETag does (RFC 9110, 8.8.3). WebDAV and S3 give exactly that; on a disk it's made of device, inode, size and time |
| ui.control.Is | `ControlProperties` | role, name, state and event handlers of a control |
| ui.element_tree.Hub | `TreeState` | state shared by all nodes of an element tree |
| media.live_media.On | `LiveMediaListener` | `on_image`, `on_sound`, `on_samples_lost` |
| agent_sessions.running_session.Live | `RunningSession` | a session whose program runs, for the implementation that feeds it |
| games.game.Play | `GameSession` | one run of a game, from its launch to its end |
| games.game.Entry | `LibraryEntry` | a game in a library, whether or not it's installed |

**Type names declared in many files** are vague in each: `Options`, `Found`, `Known`, `Shown`, `Seen`, `Held`, `Kept`, `Own`, `Said`, `Heard`, `Asked`, `Wanted`, `Drawn`, `Laid`, `Place`, `Spot`, `At`, `On`, `Look`, `How`, `What`, `One`, `Whole`,
`Work`, `Waiting`. Name each for its content with the noun of its module: `Options` → `<Constructor>Options`; `Found` → `SearchResult` or the noun; `Place` → `Position`, `Rectangle` or `Location`; `Shown` → `RenderedElement` or the noun; `Wanted` → `<Noun>Request`.

## Terms by subject

Folders and files:

| Term | Meaning |
|---|---|
| `FileEntry`, `file_entry` | a file under its name in a folder |
| hard link | another directory entry of the same file: `add_hard_link`, `known_hard_link_count`. `Link` alone is always a symbolic link |
| `has_same_path`, `is_same_as` | two entries have the same path in their storage; two entries are the same item |
| `EntryDestination`, `destination` | where an entry is copied or moved to |
| `create_…_entry`, `add_…` | make the object for an existing item; make the item in the storage |
| `CompactListing` | names, sizes and times of a folder's entries, without an object for each |
| `entity_tag`, `version_tag` | identifies the version of an entry; the serialized status of an entry on a disk, from which the entry can be made again |
| `stamp` | an opaque text that changes whenever an item does, "" if unknown. An `entity_tag` is one |
| `temporary_path` | the hidden `.NAME.part-…` that is renamed when it's complete |
| `skip_reason` | why an entry isn't searched |
| `permission_bits` | the lower nine bits of st_mode (inode(7)) |
| `link_target` | the path that a symbolic link contains |
| `item handle` | refers to one item on a disk, whatever happens to its path |
| `extended attribute` | a named value that the file system stores with a file (xattr(7)) |
| `app folder`, `fallback folder` | a folder with files of the app itself; the folder in memory that is used if it can't be written to |
| `trash directory`, `info file`, `top directory` | as in the trash specification of freedesktop.org |
| `container format` | a type of file that contains files, such as an archive or a program |
| `embedded part` | a range of bytes in a file that can be opened as a file |
| `archive item`, `archive listing` | one file, folder or link in an archive; all of them, with what the archive can't preserve when it's changed |
| `archive segment` | bytes, or a range of the old archive, from which a changed archive is assembled |
| `unpacked_bytes_before_…` | how much has to be unpacked before the content can be read |
| `data_losses` | what an operation can't preserve, each with its item and the reason |
| `property cache` | properties that were read from inside files, kept by folder, name and version |

Search and indexes:

| Term | Meaning |
|---|---|
| `pass` | one complete listing of a source to update its index |
| `change_set`, `changed_item` | what changed in a source since a previous state |
| `changed_rows`, `removed_keys` | what changed in a list that is shown: the rows that are new or different, and the keys of those that are no longer in it. Not `deleted_keys`: the program may have ended, or the drive may be unplugged |
| `candidate`, `cursor` | an item that an index finds and that still has to be checked; reads candidates in batches |
| `matches_conditions` | whether properties match a list of conditions |
| `property_type` | the type of a property, not its "kind" |
| `case_fold_…` | convert texts for a comparison that ignores case, as in Unicode |
| `fold_for_search` | converts a text to a form in which texts are equal that a search treats as the same: also without accents, and with Hiragana for Katakana |
| `encode_texts`, `decode_texts` | a list of strings as one string with length prefixes |

Disks, with the terms of UDisks2 and the Linux manual pages:

| Term | Meaning |
|---|---|
| `disk`, `volume` | a drive, or a file that is attached as one; a partition that can contain files, or a whole disk without a partition table |
| `partitioning` | the partitions that a disk has or will have |
| `mount_point` | the path of the folder in which a volume is mounted |
| `volume_format` | the file system or encryption format of a volume, such as "ext4" |
| `available_bytes` | what the user can still write, as `f_bavail` of statvfs(3) |
| `is_locked` | a volume is encrypted and its passphrase is required |
| `eject` | unmount all volumes of a disk so that it can be removed |
| `contained_bytes` | the sum of the sizes of all files in a folder, at any depth |

Linux, with the terms of its manual pages:

| Term | Meaning |
|---|---|
| `descriptor` | a file descriptor, as a `libc.Descriptor`; `fd` for the field and for short scopes |
| `errno` | the number of an error of a system call; an `error_message` is made from it |
| `socket_event_loop` | waits for descriptors and times, and calls their handlers (`linux.socket_event_loop`) |
| `process_id` | the number of a process |
| `exit_status` | how a process ended: its exit code or the signal that ended it |
| `daemon` | a process that keeps running without the app, one for each folder (`linux.daemon`) |
| `kernel info` | what /proc and /sys say about the computer (`linux.proc_and_sys`) |
| `sysfs attribute` | a file in /sys with one value |
| `mount_source` | what is mounted: a device or a remote folder |
| `compositor GPU` | the graphics card that the compositor draws with |
| `format modifier` | how the pixels of an image are arranged in memory (drm_fourcc.h) |

Commands and processes:

| Term | Meaning |
|---|---|
| `PathCapability` | a path together with the right to read or write there |
| `sandboxed` | confined to the paths and the network access that a program was given |
| `readable_files` | what a sandboxed process may read |
| `cpu_ms` | time that a process has calculated, as opposed to elapsed time |
| `operand`, `option name`, `subcommand` | as in the POSIX Utility Conventions |
| `synopsis form` | one way to call a command, a line of SYNOPSIS |
| `value placement` | how a value follows the option's name: next argument, joined, or after "=" |
| `format directive` | a letter of a format string, such as `%H` |
| `stderr`, `stderr_text` | the standard error of a process as an option or stream; its text |

Connections and the web page:

| Term | Meaning |
|---|---|
| `endpoint` | the computer's or the page's side of a codec |
| `<noun>_codec`, `types_hash` | converts the values of one type or module; changes when these types change |
| `remote_method` | a function that the other end can call |
| registered object | an object that `Endpoint.register_object` gave an address |
| `ResourceServer` | finds and calls the resources that a device has access to |
| `HostedSite` | a UI that is served to other devices |
| `shared_object` | a record of functions that a page can call |
| `invitation` | the token and link that let one device in, once |
| `serve_<noun>` | handles a request of the other end |

Services and their protocols:

| Term | Meaning |
|---|---|
| `Service`, `service_description` | the operations of a server or program with their types, whatever the protocol is |
| service `Operation` | one thing that a service can be asked to do, as in OpenAPI. Not a `results.Operation`, which is running |
| `effect` | what repeating an operation does: `"read_only"`, `"idempotent"`, `"non_idempotent"` or `"unknown"`, as in RFC 9110, 9.2 |
| `CallOutcome` | how a call to a service ended, in more detail than a `Result` |
| `deviations` | where a value differs from the type that the service declares |
| `Gap` | a part of a description that is missing or isn't supported |
| `Route` | how an operation is sent as an HTTP request |
| `security_scheme`, `security_requirements` | as in OpenAPI |
| `named_types` | the types that others refer to by name |
| `xml_mapping`, `xml_namespace` | how a field is written in XML; the namespace of an element or attribute |
| `any_of`, `all_of` | as in JSON Schema |
| `rule`, `grammar` | as in ABNF, RFC 5234 |
| content line, component, property, parameter | as in RFC 5545 and RFC 6350 |

The object store:

| Term | Meaning |
|---|---|
| `Store`, `StoreManager` | gives access to stored objects as one author; gives access to everything |
| `StoredObject`, `ObjectSnapshot` | an object that can be changed; the same as it is or was, only for reading |
| `Author` | the program or the user that made a change |
| `Content` | bytes of any size that never change, identified by their SHA-256 |
| `create_limited_store` | returns a store for one object and its descendants |
| `change_number` | identifies a change, in the order in which they were made |

Time, windows and actions:

| Term | Meaning |
|---|---|
| `clock` | seconds from 1970-01-01 00:00 to what a wall clock shows, without a time zone. A point in time is `unix_seconds` |
| `day_number` | days since 1970-01-01 |
| `recurrence rule`, `occurrence`, `interval` | as in RFC 5545 |
| `check_interval_ms`, `retry_ms`, `retry_after_ms` | how often a source without notifications is checked; the delay before a retry; when an unavailable operation can be tried again, nil if unknown |
| `window role`, `reserved space` | ordinary or pinned to the screen; what a pinned window keeps free at an edge |
| client-side decorations | title bar and border that the program draws |
| `native_window` | on Windows: a Win32 window, as opposed to `window`, which is a window of the program and can get another `native_window` |
| `monitor`, `work_area` | a screen, as desktops and the Win32 API call it; its area without what the desktop keeps free, such as bars and the taskbar |
| `ResizeEdge` | the edge or corner of a window that a resize moves: `"n"`, `"ne"`, `"e"` and so on, clockwise |
| `DropEffect` | what happens to dragged or copied data at its target, as in the HTML and Win32 APIs: `"copy"`, `"move"` or `"link"` |
| `show_state` | on Windows, as in the Win32 API: `"normal"`, `"minimized"` or `"maximized"` |
| `app bar`, virtual desktop, container | on Windows, as in the Win32 API: a window for which an edge of a monitor is kept free; what the Task View switches; an AppContainer |
| cancelable operation | what one place can cancel, the latest first. Not a `results.Operation` |

Drawing, images and screens:

| Term | Meaning |
|---|---|
| `display_list`, `operation` | the recorded content of a window or group; one thing that it draws |
| `painter` | carries out a display list, with the processor or the graphics card |
| `surface` | an image in memory that can be drawn on, with a clip |
| `logical pixel`, `device pixel` | the unit of the UI; a pixel of the screen. `scale` is the number of device pixels per logical pixel |
| `shape`, `paint` | what is filled; what it's filled with: a color, a gradient, an image or a video frame |
| `coverage` | how much of each pixel a shape covers, from 0 to 1 |
| `affine`, `transform` | the six numbers of a linear map with a translation; one that is applied to a group |
| `image_pyramid` | an image in several sizes, each a `mipmap_level` that is loaded in `tile`s |
| `scaling`, `kernel`, `taps` | how an image is resampled; the weight of a source pixel by its distance; the calculated weights |
| `straight` alpha | the color values aren't premultiplied. Without this word, they are |
| `<unit>_per_<unit>` | a ratio of sizes: `source_pixels_per_pixel`, `pixels_per_unit` |
| `backdrop` | what is behind something that is drawn |

Text and fonts, with the terms of Unicode, OpenType and HarfBuzz where they exist:

| Term | Meaning |
|---|---|
| `code_point`, grapheme cluster | a number of Unicode; what a user sees as one character (UAX #29) |
| `byte_offset`, `start_byte`, `end_byte` | a place in a text in UTF-8, from 0; the byte at `end_byte` isn't part of the range any more |
| `caret`, `anchor`, `selection` | the end of a selection that moves; the one that stays; what is between them |
| `affinity` | at which of two places a caret position is displayed, for example at a wrapped line: "down" or "up" |
| `preedit` | the text that an input method is composing |
| `embedding_level`, `base_direction` | as in the bidirectional algorithm (UAX #9) |
| `break opportunity`, `mandatory break` | where a line can or has to end (UAX #14) |
| `script_tag`, `language` | an ISO 15924 code; a BCP 47 tag |
| `face`, `font_file` | one font with chosen axis values and features; the file, which can contain several |
| `font_list` | faces in the order in which they are asked for a character. `itemize` divides a text into runs with one face each |
| `glyph_id`, `advance`, `units_per_em` | as in OpenType |
| `shape` a text | choose and position its glyphs, as HarfBuzz does |
| `ink_box` | the smallest rectangle around what is drawn, as opposed to the advance and the line height |
| `viewport_layout` | the part of a long text that is laid out, near what is visible |
| `edit`, `replacement` | one undo step; what it replaces at one place |
| `base`, `region` | the version that a text is compared with; whole lines that differ |

Images:

| Term | Meaning |
|---|---|
| `stored_…`, `displayed_…` | in the orientation in which the file has the pixels; as it's shown, after the EXIF orientation was applied |
| `crop_rectangle` | the part of an image to read or keep, in pixels of the image as displayed |
| `mipmap_level` | the image reduced by 2^n; 0 is the original. An image without pixels, such as an SVG, also has negative levels, which are larger. `finest_mipmap_level` is the largest version, `coarsest_mipmap_level` the first one that fits into one tile |
| `tile` | a square part of a mipmap level |
| `thumbnail`, `preview` | a small version for lists that the program makes; one that a file already contains, or a stored `thumbnail` |
| vector image | an image without pixels, such as an SVG |
| embedded image | an image inside a vector image. One inside a file of another format is an extracted image |
| flattened image | the image that a file with layers, such as a Krita file, contains for programs that can't combine the layers |
| `render_overlay` | returns what is drawn over an image |
| `metadata_block` | the bytes of one standard, such as EXIF, in an image file |
| MCU, `mcu` | minimum coded unit: the smallest group of blocks in a JPEG that can be copied by itself (ITU-T T.81) |
| `croppable_jpeg` | a JPEG whose blocks can be copied without decoding them |
| `data_loss_message` | what a new image file lacks compared to the original, for the user |

SVG files, with the terms of SVG 2 and CSS:

| Term | Meaning |
|---|---|
| `scene` | an SVG document as groups, shapes and images, in which all references are resolved |
| `bounding_box`, `ink_box` | the box that `objectBoundingBox` refers to, without the stroke; everything that can be painted |
| `view_box`, `viewport_size` | the `viewBox` attribute; the size that percentages refer to |
| `uses_bounding_box_units` | coordinates are fractions of the bounding box (`objectBoundingBox`) instead of user units |
| `presentation attribute`, `declaration` | an attribute that sets a CSS property; a property with its value in CSS |
| `subpath`, `flatten` | the part of a path from one "move to" to the next; approximate its curves with lines |
| `filter_primitive` | one step of a filter, such as `feGaussianBlur` |
| `influence_radius` | how far apart two pixels can be if a filter lets one change the other |
| `shaping_request` | a text with its fonts and language, encoded for the program, which shapes it |
| `required_resources`, resolved SVG | the texts and images that the sandboxed process needs; the SVG file together with them |

The user interface:

| Term | Meaning |
|---|---|
| element, `PageElement` | the smallest part of a UI (`ui.elements`); a part of a page that is described by its meaning (`ui.page_description`) |
| control, `ControlProperties` | what an element means to the user, and the input that it accepts |
| node | the element tree's record of an element while it exists |
| layout manager, layout style | measures and places the children of an element; the property of a style sheet from which one is made |
| `item_source`, item | the entries of a list by their keys. An item is a list's, a row a table's, a mark a plane's |
| active item, selected items | where the keyboard continues; what commands apply to |
| embedded UI, `NestedUiContext` | a UI inside a part of another one, with its own state |
| attached popup, adjacent control | a popup beside or above a window, possibly outside of its bounds; a control in one, next to the window |
| key input, pointer input | a key or button with its modifiers as text, such as "ctrl+z". `binding`: the command that it runs |
| stroke | a press that is dragged on and gives several controls the same value |
| preferred width, minimum width | the two widths that `measure_intrinsic_widths` returns, the minimum first |
| `_px`, `_rem` | logical pixels; multiples of the size of the user's text |

Sound, video and media:

| Term | Meaning |
|---|---|
| `sample` | the values of all channels at one time, also in counts and rates: `sample_count`, `samples_per_second`, `first_sample`. PipeWire, PulseAudio and ALSA call this a frame; here, `frame` is only an image of a video |
| `interleaved_samples` | the values of all channels of the first sample, then those of the second, and so on |
| `gain`, `volume` | the factor by which a sound is amplified; the same as a setting of the user |
| `track` | one of several sounds or subtitles of a video: `sound_track`, `subtitle_track`. In a music player, an entry of its queue |
| `ImageComposition`, `SoundComposition`, `VideoComposition` | describes how sources are combined, without the result |
| `source` | what provides the pixels or samples of a composition |
| `StepRenderer`, `StepMixer` | carries out single operations of a composition, on images or sound |
| `keyframe`; `key_frame` | a point of an animated value; an image of a video that can be decoded without others |
| `timestamp_seconds`, `position_seconds` | when an image or sample belongs in its stream; where playback or reading is |
| `duration_seconds` | how long something is. Only the search property `length_seconds` keeps its name, because users write it |
| `timestamp_ticks` | a time in the unit of a file or stream, its time base |
| `waveform_peaks`, `pair` | the minimum and maximum of each stretch of samples, for drawing a waveform; one such minimum and maximum |
| `planes` | the samples of a video frame as the decoder returned them, before their conversion to RGB |
| `seek`, `scrub` | go to a position; follow the user's drag along the timeline |
| `live_media` | arrives in real time: a camera, a microphone, a screen or a stream |
| `recording`, `segment` | live media saved to files; one of the consecutive files |
| `is_lossless` | the result has exactly the same pixels or samples |
| `bits_per_second` | a bitrate |
| `mixing_space` | whether colors are mixed as linear light or as encoded sRGB |
| `port`, `connection` | as in PipeWire and JACK: an input or output for one channel of an app or device; an output that is connected to an input |
| `sink`, `source` of a sound server | as in PulseAudio: a device or stream that takes sound; one that provides it |

HTML pages and formulas, with the terms of the HTML and DOM standards, CSS, MathML Core and OpenType where they exist:

| Term | Meaning |
|---|---|
| `quirks_mode`, `is_quirks_mode` | the mode of a page as in the HTML standard; whether it's "quirks", as opposed to "limited" |
| `token`, `insertion_mode`, `active formatting element` | as in the HTML standard's parsing algorithm |
| `declaration`, `cascade`, `computed style` | as in CSS: a property with its value; how the winning one is chosen; the result for an element |
| `box`, `box_fragment` | a box before layout, without a size; a box or a part of one after layout |
| `inline formatting context`, `line box`, `atomic inline` | as in CSS |
| `replaced element`, `natural_size` | as in CSS: an element whose content comes from outside of CSS, such as an image; the image's own size |
| `text_block` | the text of one inline formatting context. A position in a page is a `text_block_index` and a `byte_offset` |
| `leaf` | a part of a page that is laid out and drawn by itself, one below the other |
| `activatable` | what a press activates: a link or the `<summary>` of a `<details>` |
| `unsupported_feature` | a use of HTML, CSS or MathML that isn't supported, with its place in the source |
| user agent style sheet | the default styles of elements |
| web engine, `EngineView` | a browser engine in its own process that draws a page; a page that it shows |
| `PageLoader` | loads a web page to read its text, links and forms, without showing it |
| structured data, item, property | as in microdata. Also for JSON-LD and Open Graph |
| `stretchy` operator, `glyph_assembly`, `italic_correction` | as in MathML Core and the MATH table of OpenType |
| `element_box` | where an element of a formula is, by its baseline |

Documents:

| Term | Meaning |
|---|---|
| `Document` | what was read from the content of a file. Immutable: a change creates another one |
| `DocumentReader`, `DocumentWriter` | reads documents of its formats; creates the content of a new file |
| `block` | a paragraph, a heading, a list, a table and so on. A `text_block` has a text of its own |
| `mark` | what is known about a range of a block's text: a style, a link, a footnote, a comment |
| `text_style` | how a range of a text looks, such as "strong" |
| `destination` | where a link leads or an image is, as the document says it, as in CommonMark |
| `thematic break` | a line across, as in CommonMark |
| `footnote` | a footnote or an endnote of a document. In lua/notes, a `note` is something that the user writes |
| `placeholder` | what the source has where the document shows another text |
| `passage` | a range of the text of one block |
| `suggested_replacements`, `insertion`, `deletion` | tracked changes that can be accepted or rejected |
| `source_segment` | a part of a block's text with the part of the source that it comes from |
| `part` of a document | one of the texts in its content, such as an XML file in a docx file |
| `syntax_context`, `segment_context` | what a format needs to know about a place to write text there |
| `DocumentSyntax` | the functions of a format that can be changed in place: parsing it and writing changes into its source |
| `BlockRule`, `InlineRule` | one kind of block or inline syntax that the Markdown or Org parser recognizes |
| `style_document` | a document or style sheet whose look a converted document gets |
| `SyntaxNode`: `node_type`, `grammar_name` | a node of a program's syntax tree: its type in any language, and the one in the grammar |

Help while editing and highlighting, with the terms of tree-sitter and the Language Server Protocol where they exist:

| Term | Meaning |
|---|---|
| `language_assistant` | finds problems, completions, definitions, references and explanations for a text |
| `problem`, `diagnostic` | something that an assistant reports about a text; the same as the protocol sends it |
| `problem_fix`, `file_edit` | edits that solve a problem; one replacement in a file |
| `reference` | a place where a name is used. The user reads "Uses" |
| `source_excerpt` | the line of a place and its text, for a list of results |
| `highlight_name` | what a part of a text is, such as "comment": the name of a capture in a highlight query |
| `highlighted_range` | a part of a text with its highlight name |
| `grammar`, `query`, `capture`, `injection` | as in tree-sitter. An injection is a part of a text in another language |
| `language_id` | what the protocol calls a language, as opposed to the name in `writing.languages` |
| `shebang` | the first line of a script, starting with `#!` |

Keyboard, input methods and global shortcuts:

| Term | Meaning |
|---|---|
| `keycode` | the number of a physical key, as in the keymap: evdev's + 8 |
| `keysym` | the number of what a key means, such as a letter or Escape, as in xkbcommon. `key_name` is our name of a key in events and shortcuts |
| `layout` | one of the layouts of a keymap, such as German. Keymaps and the Wayland protocol call it a group. `layout_index` is from 0, `layout_number` from 1 |
| `level` | which keysyms a key has with certain modifiers, such as with Shift |
| real modifier, virtual modifier | one of the eight modifiers of the X protocol; one that a keymap declares and maps to real ones, such as Alt |
| `modifier_mask` | modifiers as bits. `effective_modifier_mask`: the pressed, latched and locked ones together |
| Compose sequence, dead key | keys that type a character together, as listed in a Compose file; a key that changes the next letter, such as an accent |
| `locale_data` | the X locale data, which contains the Compose files |
| `committed_text`, `surrounding_deletion` | text that an input method inserts; how much text around the selection it deletes |
| `trigger` | the keys of a global shortcut, as the XDG portal calls them |

In all parts:

| Term | Meaning |
|---|---|
| `subscribe_to_changes`, `subscribe_to_progress` | call an `EventListener` for each event until the operation is canceled |
| `expect_<type>`, `checked_<noun>` | return the value if it's valid, otherwise raise an error |
| `process_pending_work`, `schedule_processing` | do what is due and return when there is more; request that from the event loop |
| `pending_<noun>` | waits to be sent or answered |
| `create_step_function` | makes a function that runs a body up to its next pause at each call |
| `Unobserved(T)`, `<value>_wrapper` | not reported to observers; a `ValueWrapper` of `call_observer` |
| `data_losses` | a list of `DataLoss` |

## Modules and files

A module is named for what it provides: a noun, singular or plural, or `<noun>_<verb>ing` if it's a process. Based on the first line of each file, not on its code. These are proposals. Files in folders that are cleaned up already have their new names.

| Now | Term |
|---|---|
| `kept`, `keeping`, `keeper`, `held`, `holding` | `storage`, `cache`, `<noun>_store`, `<noun>_daemon` for a process that owns something |
| `reach`, `reaching` | `<noun>_client`: terminals/client → `terminal_client` |
| `serving` | `<noun>_server` |
| `telling` | `<noun>_protocol`, `event_stream`: search/index_protocol → `indexer_protocol`; web/event_stream → `event_stream` |
| `asking` | a different thing in each: dbus → `interactive_authorization`, in_page → `resource_requests`, pages → `json_pipe`, ui → `item_queries`, pdog/starting → `question_dependencies` |
| `apart`, `locked` | `<noun>_process`, `sandboxed_process` |
| `companions`, `companion` | `worker_processes`, `worker` |
| `own_<noun>` | `app_<noun>` if it's the app's: own_places → `app_folders`; `lua_<noun>` if it's the implementation in Lua: own_painter → `lua_renderer` |
| `<noun>_here`, `<noun>_there` | `local_<noun>`, `remote_<noun>` |
| `on_disk`, `in_store`, `in_files` | `file_system_<noun>`, `store_<noun>`, `file_<noun>` |
| `drawn`, `shown`, `showing` | `<noun>_renderer` |
| `looks`, `look`, `dress`, `styles` | `styles`, `appearance`, `style_resolver`, `css` |
| `ways` | `viewers` |
| `smalls` | `thumbnails` |
| `lays` | `layout_styles`, and `layouts` for the folder |
| `signs` | `icons` |
| `visits`, `travel` | `navigation_history`, `navigation` |
| `doing` | `file_operations`, `undoable_actions` |
| `drafted`, `written` | `draft_file`, `open_text_store` |
| `passing` | `single_instance` in pdog/starting; `temporary_files` in files; `data_exchange` in windows |
| `leading` | `link_resolution` |
| `stand_ins` | `fallback_folders` |
| `left_out` | `ignore_rules` |
| `earlier` | `previous_versions` |
| `origins` | `download_sources` |
| `squares` | `treemap` |
| `person` | `user_preferences` |
| `meaning` | `accessibility_tree` |
| `near`, `popped`, `beside` | `attached_popup`, `menu_popup`, `adjacent_controls` |
| `faded`, `edged`, `shifted` | `window_fade`, `window_border`, `offset_drawing` |
| `weak` | `weak_map` |

## Phrases in comments, docs and texts

Write what programmers write in API documentation: the subject, a verb in the present tense, the exact term. No sentence that only paraphrases the name. If a sentence starts with a phrase from the left column, rewrite the sentence instead of
replacing words.

| Phrase | Write |
|---|---|
| "the person", "somebody", "whoever uses it" | the user |
| "whoever calls it", "who asks for it" | the caller |
| "nobody", "nothing can" | the passive or "not": "isn't used", "can't be read" |
| "is told", "is told of", "hears" | is called with, is notified of, receives |
| "told(x)", "told(nil)" in a signature | calls back with x; "callback(x)" |
| "what is there", "what there is" | the current value, the content, the existing entries |
| "the one that", "those that", "one that is" | the noun: "the entry that" |
| "what is in it" | its content, its entries |
| "goes on", "goes on with" | continues, resumes |
| "is over", "has ended" | has finished |
| "is gone" | was deleted, was closed, was disconnected |
| "is left out", "leaves out" | is skipped, omits |
| "asks for", "is asked for" | requests, is requested |
| "looks at", "is looked at" | reads, checks |
| "stands for" | represents, means |
| "stands in for" | replaces, is the fallback for |
| "belongs to" | is part of, is owned by |
| "it says", "says so", "says what" | contains, specifies, returns |
| "knows of", "is known" | has access to, is defined, is cached |
| "hands", "is handed" | passes, receives |
| "keeps", "is kept" | stores, caches, retains |
| "takes" (time, a value) | lasts, accepts |
| "gives", "gets" | returns, receives |
| "comes back" | is restored, returns |
| "at once" | immediately; "at the same time" if that is meant |
| "as it was", "as it is" | unchanged |
| "one after the other" | sequentially |
| "for each: …" lists of clauses | a list with one line for each field |
| "beside each other" (samples) | interleaved |
| "let go", "held down" | released, pressed |
| "with nothing to read" | with an empty standard input |
| "goes wrong", "what is wrong" | fails, the error |
| "far away" | remote |
| "in pieces", "a few at a time" | in chunks, incrementally |
| "made-up" | fake, test |
| "a stranger's", "from strangers" | untrusted |
| "shut in", "can reach nothing" | sandboxed |

Interface texts: only facts the user can use. Remove a text that repeats what the window shows ("104 of 104 keys have a sound") or that says that something is missing without consequence
("It doesn't say who made it"). No period after a label or a single phrase; “…” if an operation is running or needs more input.

## Renaming

`lua/annotated_lua/rename.lua` renames symbols by declaration, not by text, and changes nothing if a rename would alter the program:

```
git ls-files -z '*.lua' > files
bin/pdog start=annotated_lua.run rename.lua --rules --to-read lua/key_sounds < files
bin/pdog start=annotated_lua.run rename.lua --write --rules --list names.txt lua/key_sounds < files
```

A line in the list is `path:line old new`, with the line of the declaration. The rules are in `lua/pdog/naming_rules.lua`. The file list has to contain all Lua files, because fields and types are renamed everywhere.

- **Refused:** a new name that would shadow or be shadowed by another local, hide a global, or is a keyword. The old name stays, and a more specific new name is needed.
- **Verified for each file:** every name resolves to the same declaration as before, and the bytecode is identical except for renamed fields. In a function with more than 256 constants LuaJIT can choose other instructions for the same program; there the syntax trees are compared.
- **Not renamed, printed as "look at":** uses of a field whose type isn't known, mostly in tests and lua/annotated_lua, which have no types.
- **Not supported:** string literals such as `"not now"`, field and type names in comments and docs, and JavaScript in page/, which reads the fields of Lua values by name.
- **Files that our programs make:** renamed along. Those made from annotations get the new names when their generator runs again. For the others `rename.lua` prints "has to write" with the generator: change the names there.
- Afterwards run the generators and `all.lua --check`. It also reports a field name that is now declared twice.

`lua/annotated_lua/move_files.lua` moves files and folders and rewrites what names them: `require`, paths, module names in strings, comments and docs, and file lists such as those in `lua/pdog/conventions.lua` and `.github`. A line in its list is `old_path new_path`.

```
git ls-files -z > files
bin/pdog start=annotated_lua.run move_files.lua --list moves.txt < files
```

- **Verified:** every `require` leads to the same file as before. If one doesn't, nothing is written. It also refuses two files whose names differ only in case, which are one file on Windows.
- **Printed as "look at":** a file name without its folder, and a module name in a comment of a file that has a local with the same first word.
- **Not seen:** names that code puts together from parts, such as the endings `_carried`, `_types` and `_watched` in the generators. After `--write`, run the generators and `all.lua --check`.
- A file in page/ that stands for a Lua module has the same path, so it needs a line of its own.
