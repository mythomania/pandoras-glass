# Lists of things that aren't files

A design. Built so far: steps 1, 2, 4 and 5 of the build order (5 under "As built: disk usage and the squares"): the folder's view over rows that are filed by key, as described under "The view" with the names that it got, the list of running programs, as described under "As built: lists and processes", the list of services, as described under "As built: services", and the list of what plays and records sound, under "As built: audio apps and devices". The user's words are in settled.md ("task manager, disk usage, io usage?", "adapters? systemd/other init systems?", "no complaints about more general", and the two lines on the squares view). Everything else here was concluded by an LLM. Questions for the user are at the end and in [questions.md](questions.md).

## What is missing

The app already shows lists that aren't folders of a disk: the shelf and the clipboard history. Both do it by being a `folders.Folder` with a line in `begins` (`startup/main.lua`), so the folder window shows them with its views, sorting, filter and actions. That works because their items are files. A process isn't a file, and three things stand in the way:

1. **The folder view reads `listed.Listed`, not properties.** A row is a name, a size, a date and whether it's a folder. The columns are the three entries of `arranging.parts`. The filter already works on `search.property` conditions, but only over those four values.
2. **Every change lists the folder again and sorts all of it** (`came` and `arrange` in `viewers/folder.lua`): O(n log n) per change. Fine for a folder that changes now and then, not for a list where rows change every second.
3. **Nothing brings a library's `list` to a window.** Each library has `list`, a `Key` and `find_one`, usually `properties_of`, often `follow`. `finding.sources.listed` already takes exactly these to make an index source. No such thing exists for showing.

So the piece is not a new kind of window or a "source" framework. It is: the folder's view over rows of properties that change by key, and one small interface that a library's list is handed through. A folder stays one supplier of such rows.

## The interface: `lua/search/item_list.lua`

The read part of a Folder (`list`, `find_one`, `subscribe_to_changes`), for things of any type:

```
Row(T)     = { key = Key(String), properties = List(property.Property), thing = T }
Changes(T) = { changed_rows = List(Row(T)), removed_keys = List(String) }
Listing(T) = {
  list           = ReadOnly(Function({ Told(Part(Row(T))) }, { Running })),
  find_one       = ReadOnly(Function({ String, Told(Optional(Row(T))) }, { Running })),
  subscribe_to_changes = Optional(ReadOnly(Function({ Follower(Changes(T)) }, { Running }))),
}
listing.of({ tools, list, key_of, find_one, properties_of, follow, again_ms }) -> Listing(T)
```

- **`listing.of` takes the record that `sources.listed` takes.** One description per kind gives both: the window's rows, and the index source for the search. Nothing else is written per library.
- **`properties`** are `search.property` values, the one format for saying things about anything (finding.md). The title is the property `title`. A number's unit is the end of its name (`memory_bytes`), which `pdog.display_text` already formats by. A row that belongs under another has the text property `parent_key`.
- **`thing`** is the library's own object (a `RunningProgram`, a `Service`), with its functions. Over HTTP it gets an address and `can` like any object in an answer; a row is addressed by its key, as a folder's entry is.
- **`subscribe_to_changes`** tells rows whose properties changed, new rows, and keys that are gone, in one batch. After `started` with `can_have_missed_events`, the window lists again. nil: the list can only be looked at again ("Reload", and `again_ms`).
- **A listing only works while somebody follows it.** No window, no sampling.
- **Why properties are in the row,** instead of the window calling `properties_of` on the thing: a page only has values; measured values (processor use) aren't fields of the thing; and it's the format that columns, sorting, the filter and the search all read.

To check when building: whether `lua/web/codecs_from_annotations` generates for a type function like `Listing(T)`. If not, each kind declares its own `Listing` with its concrete `thing`, and the view reads them by structure.

**Projections, and where each is chosen:**

| From => to | Is | Chosen |
|---|---|---|
| thing => properties | the library's `properties_of` | per kind, a line in `startup/lists.lua` |
| property => text of a cell | `words.of(name, value)` | per property name, in `shipped` |
| rows => page | the layout: `tiles`, `list`, `squares` | in general, per kind, per place, per window: the layers that the folder's `sort`, `filter` and `layout` already have |
| row => what opening it shows | the thing's Way | the list of Ways, as for everything |

## The view

**`viewers/folder.lua` is split, not copied.** Its body becomes `pdog/list_view.lua`: the view over `Rows`. Two Ways use it: `folder` (shows `folders.folder.Folder`, rows from the `Listed` it has today, so a folder window still keeps about 100 bytes per file) and `list` (shows `search.item_list.Listing`, rows from the listing through `reach`). What only folders have (finding in files, drops, cut, the held item) is passed in by the folder Way.

**As built:**

- **`pdog/list_view.lua`** is the view. A Way hands it a `Feed` (the kind of list, the address of a key, how to read again) and calls `came(has)` with all there is, or `changed(keys)`.
- **`pdog/list_sorting.lua`** has the kinds as data (`arranging.FOLDER`: parts, filter groups, default sort and layout) and `Supply`: what a list has by key (mark, name, value of a part, properties). `arranging.supply(listed)` makes one from a folder's listing.
- **`pdog/sorted_filtered_list.lua`** keeps which keys are shown and in which order: `show` (another order or filter, O(n log n)), `came` (the same list again: compared by mark, O(n + k log n)), `changed(keys)` (O(k log n)), and `count`, `key_at`, `index_of` in O(log n). It was first called `rows.lua` here; the page's table lines are `browser_client/table_rows.lua`.
- **`lua/object_store/ordered_keys.lua`** is the one new data structure: a treap with a count in each node, over a comparison of two keys. It gives `count`, `key_at`, `index_of`, `put` and `take` in O(log n). (`object_store.text_sorted_keys` does the same for one text and shifts an array, which is O(n) per move; it can move onto this later.)
- **Memory:** the order keeps 150 to 240 bytes per shown item (a mark, a value, the name as it's sorted, and seven numbers of the tree), measured with 30,000 files; before, it kept two lists of names. Sorting them takes 40 ms, and a listing in which nothing changed 0.7 ms.

- **Columns** are property names. `arranging.parts` becomes data: for each kind, `shipped.lists[kind]` names the columns it shows at first, their order and width. The "Columns" group of the layout chooser offers every property name that the loaded rows have, labeled by `shipped` or else `words.label(name)`. The header buttons sort, as now.
- **Sorting** by any property. Numbers and times begin descending, texts ascending (today's `begins_down`). `folders first` and natural names stay options of the folder's kind.
- **Filter.** The field beside the window takes what the search takes: `typed_search`, so words match any property and `state:failed` one of them. The groups of the chooser (today Type, Date modified, Size) become data per kind in `shipped`, each choice a list of conditions. Everything ends in `property.fits`, as now. Missing in `typed_search` and worth adding there, for the search as well: number ranges (`memory_bytes:1e9..`).
- **Tiles** show the thing's preview (`Way.small` for its type, or the plain tile), the title, and the chosen properties below it.
- **Opening a row** opens its thing with the Ways. A process or a service has none yet and shows by name; a view of a thing's properties is a small Way that can follow, and isn't part of this. (Built since: `viewers/list_row.lua`.)
- **In the search window,** each listing is one more `pdog.palette_sources` Source, asked when named (`in:processes firefox`), made by one adapter from `Listing` (`sources.found` over `finding.by_looking`). The lists themselves are found by their names, as "Shelf" is.

## As built: lists and processes

- **`lua/search/item_list.lua`** has `Row` (`key`, `name`, `properties`), `Changes` and `Listing`, without a type parameter: nothing in the code has one of its own. A kind of list declares its `Row` with the functions of its things directly on it, as a `PlacedFile` has `remove`, and a `Changes` and `Listing` of those: `lua/processes/program_rows.lua`. The checker doesn't take those for a `search.item_list.Listing` (a list of rows of one kind could get another kind's row put in), so a Way is made per kind and reads the rows as they are carried, where they're the same.
- **`listing.of`** isn't built: the processes don't come from a library's `list`, and the services have rows of their own kind (`schedules.service_rows`), made by `schedules.listed_services`. A function for any library's `list` would need rows with a type parameter, which nothing has (above).
- **`lua/pdog/viewers/list.lua`** is the Way: `list(o, { id, shows, row, kind })`. It follows first and lists then, keeps each row by key, and hands `pdog.list_view` a `Supply` over the rows' properties. What is done to a row goes to the row with that key as it is now, not to the version that was shown.
- **`lua/pdog/viewers/list_row.lua`** shows an opened row: `row({ id, shows, kind, gone, data })`, one Way for every kind of list. The row's properties become a JSON object that the Way for data shows as a tree, as the metadata Way does: each under the label of its column and written as the column writes it, then the properties without a column under their own names. The window follows the list, so the values are live and the list measures while only this window is open; "Reload" asks for the row again. A row that is gone shows nothing and says `gone` ("No longer running"); opening one fails with "Can't open “NAME”: no longer running." The row's functions are those of the window's thing and are kept current (Continue after Pause); they are in the search window, not in the marking menu.
- **`lua/pdog/list_types.lua`** has the kinds as data: for programs the columns, the default sort (processor, descending), and filter groups for state and memory. The id of a part is the property's name.
- **`lua/pdog/startup/lists.lua`** puts the listing into `begins` at `programs` and gives the action "Running programs" (`pdog do running_programs`). `linux.system` provides `create_process_listing(get_interval_ms)` (`lua/linux/process_listing.lua`), which gets `/proc`, signals and nothing else.
- **`lua/processes/process_rows.lua`** is the sampler. `processes.processes` got `one(pid, began)` for the row's functions.
- **Sort, filter and view** of such a list are settings, by the same mechanism as a folder's: a table per kind of list in each layer of `appearance` (`lists.programs`, `lists.folder`; settings.md, "Lists"), declared from the kind's data, read through `pdog.theme` and written by the window through `pdog.appearance_changes`. The Way has nothing of its own for this. The three actions that name the kind ("Use this order for all folders" and the like) are worded per kind in `shipped.list_labels`. What a list shows when nothing is in it is worded per kind too, in `shipped.list_empty` ("No drives", "History is empty"); it reaches the list view as the place's `empty` (`startup/lists.lua`'s `named`), as the shelf's and the trash's do. A folder says "Empty folder".
- **The view stays at the beginning** of such a list when rows come before the first one (`stays_at_beginning` of the view's `Feed`); a folder keeps what is seen in place, as before.
- **Offered on a row:** Pause or Continue, in the same place (`slot_group`), so that a second click never meets another action, and End. After each of them the row is read again at once, not with the next pass. "End now…" (`end_now`) only in the search, after a question: a function whose label in `shipped` is `is_destructive` and has a `question` asks first (`resource_window.lua`, `actions_for`).
- **Measured,** in a process namespace with 3,000 idle processes and 4 busy ones, on one core: listing `/proc` 3 to 5 ms; a pass 30 to 35 ms (3,770 files read, about 8 µs each, most of it the kernel making `stat`), in parts of 64 processes of under 1 ms each; 4 or 5 rows told. With the general way of reading a file (`linux.files.read_file`: five calls and a 64 KB buffer each) it was 90 to 130 ms, so `/proc` is read with one buffer in three calls. That is 1.5% of a core at 2 seconds and 3,000 processes, and 0.5% at 1,000, so the interval stays at 2 seconds and the sampler stays in the app's process.
- **Carrying a row** to a follower (JSON and its hash) costs about 0.3 ms, far more than reading it. So rows are listed and told in parts of 32 (about 14 ms each), and the first two times, when every row is new or gets its first rates, take 0.3 s per 1,000 processes in all.
- **In the search window,** running programs are a source (`lua/pdog/listing_source.lua`, registered in `startup/lists.lua`, named in `shipped.sources.programs`): a typed name offers the programs that have it, each with the note "Running program · PID 4321", up to 20, the best fitting first; Enter opens the row. `process NAME` or `in:processes NAME` narrows to them; an empty text offers none. A row whose name doesn't fit is found by the texts of its properties, after those that fit by name ("What a file gets, and a row", below). The row's actions are in the search of the window that Enter opens, as the search has no actions on a result. The source is the same for every kind of list: a kind gets one by a call of `add_source` in `startup/lists.lua` (its `list`, its kind, the note, the parts that tell rows of the same name apart) and an entry in `shipped.sources`. It calls the listing's `list` directly instead of `sources.found` over `finding.by_looking`, which the design named: nothing has to be carried or indexed for one comparison of names.
- **What a search costs:** nothing while no text is typed and nothing after the window closes, as the source never follows. Each typed text (after the 90 ms pause of the search window) lists once: one pass over `/proc` unless one ended within `live_list_interval_seconds`, then a comparison per row. Counted with 1,017 processes: 4,040 reads for the first text (every process is new: `stat`, `status`, `io`, `cmdline`), 3,100 for the second, 1,380 for three more keys within the interval together, 0 while the window is open and nothing is typed, 0 after it closed. A pass that a replaced text began runs to its end.
- **Not built of what is below:** the order standing still while a button is down or a menu is open, a view that keeps its place when scrolled down in a list that re-sorts (it follows rows that didn't move, as a folder does), tiles and squares for programs, `parent_key` shown as a tree, a page in the background that stops following.

## As built: services

"Services" (`pdog do services`) lists the system's and the user's services in one list: name, state, whether it's enabled, scope ("system" or "user"), running since, description. It is sorted by name, with filter groups for state and scope. Tried with runit only, as busybox has it, in a namespace with a folder of services made for it; nothing of the systemd part has run (below).

- **`lua/schedules/service_rows.lua`** has the row: `start_service`, `stop_service`, `restart_service`, `enable_service`, `disable_service`, each nil where it doesn't apply to the service as it is now, so that is what is offered. The names say "service" because a label in `shipped` is found by the function's name alone, and `restart` is the app's own.
- **`lua/schedules/listed_services.lua`** makes the listing from sources, one per init system and scope (`lua/schedules/service_sources.lua`: `list`, and `follow` with what changed). A source that can't be listed is a loss of the list and the others are shown; with no source at all the list says "Can't list services: no systemd or runit found."
- **systemd** (`lua/schedules/systemd_service_source.lua`): two calls list everything (`ListUnitsByPatterns`, `ListUnitFilesByPatterns`), and one more per running unit reads since when. Live by `PropertiesChanged` of all units through one match rule, `UnitNew` and `UnitRemoved`; after `UnitFilesChanged` or a reload the window lists again, as `UnitFileState` sends no signal. One rule per unit wasn't possible: a bus allows a connection a few hundred. `lua/schedules/systemd_service.lua` is one service, taken out of `systemd_services.lua`, which lists them as before.
- **runit** (`schedules.runit_services` through `service_sources.of_services`): each service is asked with `sv status`, 8 at a time. `follow` is new there: the service is asked again when `supervise/status` changes, which runsv writes at each change. A service that is added or removed shows after "Reload": runit tells nobody.
- **Authority** (`lua/pdog/startup/lists.lua`): `org.freedesktop.systemd1` of the system bus and of the session bus, if `/run/systemd/system` is there; the program `sv` and the folder of services, if `sv` is installed: the first of `/var/service`, `/run/runit/service`, `/etc/service` as "system", and `$SVDIR` as "user". Calls that change a system service of systemd carry D-Bus's flag for interactive authorization (`lua/dbus/interactive_authorization.lua`) and wait 5 minutes, so polkit asks with the desktop's dialog. What is refused is said with the reason that came back. Nothing can become root.
- **Asking and refusals:** "Stop service…", "Restart service…" and "Disable service…" ask first, by the question in `shipped` that any function of a thing can have (`resource_window.lua`, `actions_for`); starting and enabling don't. What the init system or its tool refuses is said as "Can't stop “NAME”: " with its own words after it (`say` in `listed_services.lua`). Both tried with runit only. "Stop service" right after "Start service" works since an address without a hash is looked up again (`web/resource_server.lua`); the second copy of each changed row that `startup/lists.lua` wrote for that is gone.
- **Never run:** everything of systemd: listing, signals, enabling and disabling, and the password dialog for a system service. It was written from the D-Bus interface's documentation and checked by reading.
- **Not built:** memory, processor and I/O per service from the cgroup files (the second step below); Undo (`take_back`, build step 3); following a systemd that comes back after its bus connection was lost (the window has to be reloaded); the search source.

## As built: audio apps and devices

"Audio apps and devices" (`pdog do sounds`) lists what the view "Sound connections" ([sound_connections.md](sound_connections.md)) shows with "Show idle audio" on: a row per tile, called as the tile is. It's for finding a thing and seeing what it's connected to; connecting stays the view's (the user on a list with a target per stream: "too hard to read"). Ordered by the coordinator, not by the user.

- **Rows:** `lua/pdog/sound_rows.lua` has the row; `lua/pdog/sound_stream_list.lua` makes the listing from the `SoundGraph` that the view shows, and is the only code of the list that knows it (`look`, `follow`, `disconnect`). What is shown, which things are one tile and what a tile is called come from `pdog.sound_connections` (`shown`, `lay`, `called`, `full_title`), as for the view: a place of an app is "Trial Voice Chat · game capture", a monitor "Trial Speakers · Monitor". Not rows: an app's own level meters, and the end of a remembered connection that isn't there.
- **Columns:** App (what the app is called), Direction ("plays": an app that gives sound, a device that takes it; "records": the other way; "both": a device that does both, one row), Connected to (the names of the rows at the other ends, sorted), Active (sound goes through it now, silence too), and Type (app, device, monitor), which isn't shown at first. Sorted by name; filter groups for direction and type. No level: carrying a row costs about 0.3 ms, and levels come 25 times a second.
- **Live** only when the sound server says that something changed (at most every 50 ms), and only while a window follows the list: then one look, the windows' titles asked once, the tiles laid out, and the rows that are others than before told. A window title that changes by itself shows with the next such change.
- **Opening a row** opens "Sound connections" with the row's thing selected, so that only its path isn't dimmed (`viewers/sound_connections.lua` with `of`: the same Way, for the type of the rows). The thing is shown there though it may be idle. A row whose thing is gone: "Can't open “NAME”: no longer there."
- **Offered on a row:** "Disconnect from everything" (`disconnect_all_audio`), where it's connected to something: every connection of its things, one after the other, as they are when it's called. No Undo: the lists have none (`take_back` isn't built). What the session manager connects again by its rules is connected again; a remembered connection comes back as after "Disconnect" in the view.
- **In the search window** it's a source like the running programs ("Audio apps and devices", `audio NAME` or `sound NAME`): rows by their names, with the note "Audio · App NAME". It looks once per typed text and follows nothing.
- **Tried** in a private PipeWire with a null sink, a made-up microphone and stand-ins for a game and a voice chat: the list, a row leaving when its app ended, "Disconnect from everything", the search, opening a row from the list and from the search. **Not tried:** a computer without PipeWire (the list isn't offered there), a row whose thing is gone when it's opened, a sound server that restarts while the list is open, many rows.

## As built: history

"History" (`pdog do history`) lists the steps that Undo and Redo have, of every open window: [history.md](history.md). It is the first list whose rows come from the app's own windows: `pdog/history.lua` makes the listing from what the windows tell it, reads them only when it's listed or followed, and tells the rows of the windows that changed. A row has "Go to this step" and "Undo this step and later ones"; opening it shows its properties. The search finds steps by name (`history WORDS`).

## As built: installed software

"Installed software" (`pdog do installed_software`) is one list of what is installed from every source that can be read: [software.md](software.md) has the sources, what each reads, how one program known from several sides becomes one row, and what installing, removing and updating would take. Ordered by the coordinator from the user's "why cant we edit and manage every os' settings/packages". Nothing is installed, removed or updated.

- **Rows:** `lua/software/software_rows.lua` has the row; `lua/software/installed_software.lua` joins the sources (`lua/software/software_source.lua`, one module per source beside it); `lua/pdog/startup/software.lua` gives them the files and the Nix database of this computer.
- **Columns:** Version, Source (one word, such as "NixOS" or "Flatpak-user"; a row that two sources have shows the first, and the filter counts it there), Size, Installed, "Installed as" (requested, dependency, or empty where the source doesn't say), Guessed ("Yes" where "requested" is only what the source takes to be likely); Package, Description and From are there and hidden. Sorted by name; filter groups for the source and for "Installed as". The icon is the desktop entry's.
- **Not live:** the sources are read when the list is opened or reloaded.
- **Opening a row** opens a page (`viewers/software.lua`, through the Way for documents as a character card): a table of what the columns have, then "Files" and "Settings" (links that open the folders), "Running" (links to rows of "Running programs"), "Needed by" and "Needs" (links to rows of this list), and "Changes": what installing, updating and removing through the source needs. A settings folder that was only found by its name says "(found by name)".
- **Icons of rows:** `pdog/thumbnails.lua` made previews only for files and folders. A thing that is neither is now handed to the Way that shows its type, if that Way has `small`; the software row's reads the icon file that the row names.
- **In the search window** it's a source like the running programs ("Installed software", `software NAME` or `package NAME`): rows by their names, with the note "Installed · Version 1.2 · Source NixOS". It answers from what was read last.
- **"Extensions"** is such a list too, of the extensions of other programs: [extensions.md](extensions.md). It isn't a source of the search window, as each search would start those programs.
- **Tried** against a made-up system (`data/tests/software/trial_root.js`) in the box, and read-only against this computer without a window (counts only). What was pressed and what wasn't is in software.md.

## As built: drives

"Drives" (search window, `pdog do drives`) lists the volumes a person would care about, a row each; a removable or optical drive, or an image, with no volume that can be shown gets one row of its own ("no file system"). It's a place, as a folder and the trash are (`way.View`'s `is_place`, which `ways.list` sets for a list whose `is_place` says so, and `list_kinds.places` for `pdog.navigation`): what is opened from it goes on in the same window, and Back returns to the list. Tried in the box against a stand-in for the disk service on a private bus, never against real disks in the app (questions.md, "Drives").

- **`lua/disks/disk.lua`** is the interface (`Disks`, `Disk`, `Volume`: tables with functions), **`lua/disks/udisks.lua`** its implementation over UDisks2 on the system's bus, **`lua/linux/local_disks.lua`** what this computer adds (who has files open below a folder, from `/proc`; the user id; opening an image file). Another system needs its own `Disks`; nothing above knows of UDisks.
- **`lua/disks/drive_list.lua`** turns that into a `Listing` of `lua/disks/drive_rows.lua` rows, with the texts a person reads. Shown by `ways.list` with the kind `drives` of `list_kinds`, as the other lists are.
- **What isn't listed:** volumes that UDisks marks as not to be shown (`HintIgnore`: recovery and system partitions), what holds no file system and isn't encrypted (swap, reserved partitions), loop devices that another user set up, and built-in disks without any volume.
- **Columns:** Name, Free, Used (a bar), Size, Mounted at, Type (internal, removable, optical, disk image), State (mounted, not mounted, locked, no file system); File system, Drive and Encrypted are there and hidden. Filters: Type and State. The bar is a `bar` part of the kind: the list view draws such a part as a meter (MeterElement of `ui.page_description`: a bar without a knob that takes no pointer and no keys; `role="meter"` in a page, a level bar for screen readers). A volume without a name is called by its size: "8.4 MB volume", "5.0 GB encrypted volume".
- **Opening a row** asks the row for its folder (`open_place`: mounts when it isn't mounted) and goes into that folder in the same tab, as into a folder. A locked volume has `unlock_place` instead: "Passphrase for “NAME”" is asked in a password field, then it is opened. Any row of any list with these two functions is opened this way (`program.lead`).
- **Actions:** Mount, Unmount, "Unlock…", Eject. What the system's volume ("/") can't do isn't offered. Unmount that fails because the volume is in use says by which programs: "Can't unmount “NAME”: in use by A, B." Eject unmounts all of the drive's volumes, then turns a removable drive off and says "“DRIVE” can be removed."; for an image it gives the loop device back, and the row goes.
- **Changes** come from UDisks while a list is followed, and free space is looked at again every 10 s then.
- **A disk image** (`.iso`, `.img`) in a folder has "Mount": the image is attached read-only, its first volume mounted, and the window goes into it. It's then a row of "Drives" until it's ejected there.
- **A notice** "“NAME” connected. Click to open." (the program's notices, `pdog/notice_window.lua`) appears when a removable or optical volume comes that can be opened; the setting `notify_connected_drives` turns it off. The bus is asked for this from 3 s after the start.
- **In the search window** it's a source ("Drives", `drive NAME` or `disk NAME`).
- **Not built:** partitioning and formatting (`plan_partitioning` in `udisks.lua` was written before and is still reached by nothing), phones (not volumes of UDisks), the web page (the rows are carried, the page doesn't list them).

## As built: columns whose values are inside the files

A film's length, a picture's dimensions and a film's frame rate are parts of folders like size and date, with one more field in their data (`of`, the kinds of file that have it; `lua/pdog/list_sorting.lua`).

- **One reader.** They are read by the `files.file_search.PropertyReader` that the index and the search have, so a value is the same property everywhere. `lua/pdog/file_properties.lua` builds that chain, for the app's process and for the process that keeps indexes (which had a shorter one before, without `video.container_metadata`; its files are read again once).
- **`lua/files/file_property_cache.lua`** gets them, what somebody looks at before the rest, and keeps them in memory by folder and name with the listing's mark of the file, for up to 100,000 files; beyond that, the folders that weren't asked about for the longest are forgotten. A value by another mark is never told.
- **From the index** where one has the folder and has read the file as it is: up to 256 files per question (`read_indexed_items` of `folders.folder_index`, answered by the process that searches, from the index file alone). The index's stamp of the file has to be the one that the listing's mark gives (time, size, inode, change time: `search.change_detection.stamp_from_metadata`) with the same version of the reader; then nothing is read. Files that the index leaves out (hidden, ignored, private) or hasn't read yet are read as below.
- **Read otherwise,** 4 files at a time, and saved in `$XDG_CACHE_HOME/pdog/columns/values`: one file, written 5 seconds after something was read, with the folder, name, mark and the columns' properties of up to 20,000 files (about 140 bytes each, so 3 MB at most), those of the folders asked about last. It's for this user only, as it has file names. A file from another version of the reader or other columns is ignored. What an index turns out to have is dropped from it, so a value is in one place.
- **A text in the index** is kept folded for searching, and since this also as it was put, if it's at most 200 bytes and folding changed it (`search/property_index.lua`): a column shows a font's family as the file says it.
- **Shown only,** a part is read for the rows and tiles that are drawn. A row is drawn again when its value has come, at most every 100 ms.
- **Sorted by it,** unknown values are last, in both directions, and the whole folder is read in the background while the view stays at its beginning. A folder with more such files than `most_files_read_to_sort` (5,000) is only read when asked ("Read all"); until then what is known is sorted. While it reads, the sort control stays above the list and counts ("Sort by dimensions ↓ · read 36 of 300 files"); its ✕, or "Stop reading", ends it.
- **Offered** in the choosers where the folder has files of those kinds.
- **Filtered by it:** the groups "Length" (under 4 min, 4 to 20 min, over 20 min: the bounds of video sites' filters; no length) and "Resolution" (under 1 MP, 1 to 5, 5 to 20, over 20; no dimensions) are data of the kind like its other groups, with `of` as a part has it, so `filter_length` and `filter_resolution` are settings. They are offered where the folder has such files. Megapixels rather than the longer side: it's what the column sorts by, and the same for portrait and landscape. `megapixels` is a property that the reader chain adds to what has a width and a height, so the index and the search have it too.
- **While such a choice is on,** the folder's files of those kinds are read (or taken from the index) as for sorting, with the same limit, "Read all" and "Stop reading"; the filter control counts ("6 of 300 · Under 4 min · read 36 of 300 files"), unless the sort control already does. A file that isn't read yet is hidden, also by "No length": nobody knows yet whether it has one. If files stay unread, the control says how many ("· 7 files not read"). The ✕ of the filter also stops what was only read for it.
- **Counts** beside the choices are there once every such file of the folder is read; a count of the files read so far would look like the folder's.
- **"No length" and "No dimensions"** are the files of those kinds in which the reader found none: truncated and broken ones.
- **Fonts:** "Family" and "Style" (`font_family`, `font_style`), where the folder has font files. `lua/font/properties.lua` is their link in the chain: it reads the name table alone (TrueType, OpenType, the first font of a collection, WOFF), in Lua, a few kilobytes per file, and chooses the names as the font's own window does (`text.font_names`). The process that draws fonts isn't started for a column. Not WOFF2: its tables are compressed as one, so the whole file would be unpacked for a name, and Brotli's dictionary would have to reach both processes.
- **Model weights (GGUF, safetensors):** "Architecture", "Parameters" (written short: 7.11 B), "Quantization" and "Context length" (`architecture`, `parameter_count`, `quantization`, `context_length_tokens`), of what `model_weights.model_weights` gives, which was in the chain already: what a folder of such files is sorted by. Its other facts (format, title, base model, tensor count, a LoRA's rank and alpha) stay in the search and the file's own window. These files have no kind in `files.file_categories`, so a part's `of` can also name endings (`.gguf .safetensors`).
- **Not built:** folders that aren't on the disk and folders in a page, where nothing is read.

## As built: disk usage and the squares

- **`lua/disks/disk_usage.lua`** measures: `create_disk_usage_accumulator` calculates the entries from a depth-first pass, `measure_disk_usage` runs one over anything that lists, and `create_disk_usage_listing` returns a `search.item_list` Listing of the result (rows with `parent_key`, `contained_bytes`, `file_count`, `unknown_folder_count`, `smaller_item_count`, `smaller_items_bytes`). `subscribe_to_changes` starts a pass and reports rows as they are known; its `Operation` counts the files and stops it.
- **Kept:** the measured folder, everything directly in it (so the column has a value for each row), and below that what isn't empty and has at least 1/4096 of all bytes, down to 24 folders. What isn't kept is counted in its folder as "smaller items". Measured on 455,750 files: 874 rows kept.
- **On a disk of this computer** the pass runs in the disk's process (`start_measurement`, `continue_measurement`, `stop_measurement` in `files/disk_worker_tasks.lua`; `measure_disk_usage` in `folders/disk_folder.lua`), and doesn't enter another file system. It goes on there between the program's requests (the second function of `disk_worker_tasks.create_disk_worker_tasks`, called by `files/disk_worker.lua`), so it doesn't wait for the program; a request is answered once 100 ms of it have passed. A folder that can be neither listed nor asked about, such as one whose path is longer than the system takes, counts as unreadable. It reads each folder with `iterate_directory_with_sizes` of `files/file_system.lua` (Linux: `getdents64` for many names at once, then one `statx` per file by its name in the open folder; elsewhere one `list_directory` and one `status` per name), in the order that the folder has. A file with less than the share of all bytes so far gets no node in the `DiskUsageAccumulator`, only a count in its folder. `pdog/startup/disk_usage.lua` hands it to views as `way.Around`'s `measure`. Anything else (an archive, a page) is walked through its lists by the folder Way.
- **Cost, measured** on 450,191 files in 8,201 folders (btrfs on NVMe, everything in the kernel's cache; a cold cache wasn't measured): the pass alone 0.43 s, where `du -s --apparent-size` takes 0.31 s and `ncdu -o /dev/null` 0.31 s; before `iterate_directory_with_sizes` it was 4.5 s. In a window, from choosing "View as squares" by the search until the squares are complete, 0.8 to 1.2 s (4.4 to 5.6 s before): the search looks through the same folders at that time, and the pass then waited for the program between its steps. Since it goes on by itself, a made-up home of 864,320 files in 121,553 folders takes 2.0 s in a window (4.8 s before; the pass alone 1.8 s, `du` 1.0 s). A cold cache still wasn't measured.
- **`lua/pdog/folder_size_measurement.lua`** keeps the result per window. A folder with less than 1/16 of the measuring that covers it is measured by itself when the squares enter it; up to 6 such measurings are kept.
- **The column** is the part `contained` of `arranging.FOLDER`, marked `measured`. Showing it, sorting by it or choosing the squares starts measuring. The control that needs it counts ("Measuring: 12340 files") and its ✕ stops, as does "Stop measuring". The line beside the name says the total and the limits. "Reload" measures again.
- **`lua/pdog/treemap.lua`** is the layout, over an `Areas` interface that `Measured` has, so it knows nothing of folders; a kind names the part in `squares_by`. It's a `plane` with marks, which got an optional `text`. The pointer comes through the plane's `Hand`.
- **Go into, go out:** the actions `go_into` and `go_out` (Alt+Down, Alt+Up; the wheel is bound to them in `shipped`). The target is a selected thing below the root, else the thing under the pointer, pinned from the first step until the pointer has moved 8 logical pixels or a button goes down; it's drawn as the thing under the pointer meanwhile.
- **Where the pointer is** is known to the squares from the plane's `Hand`, so only once it has moved over them: with the pointer at rest since before the squares were shown and nothing selected, "Go into" does nothing.
- **Not built:** subtracting what is trashed or moved in the window (Reload measures again); when it was measured; hatching for "smaller items" (they're a pale rectangle with the count); a treegrid with the same list for keyboard and screen readers, so squares are chosen with the pointer only; dragging a square out; squares for other kinds (none has `squares_by` and an `Areas` yet); the page side of a mark's text.

## Live updates and their cost

n: rows in the list. k: rows that changed in a tick. v: rows on the screen. c: conditions of the filter.

| Step | Cost |
|---|---|
| The listing finds what changed | its own; for processes O(n) per tick (below), for services O(k) |
| A changed row: filter, then remove and insert in the tree | O(c + log n) |
| A changed row that stays in place | O(1), and only its cells are redrawn if it's on screen |
| Drawing after a tick | O(v log n): the window asks `key_at` for the rows it shows |
| Another sort order or filter | O(n log n) once |
| Memory | the rows' properties: O(n × properties). A folder keeps its `Listed` instead |

- A row whose sort value didn't change isn't moved. Most processes are idle, so k is far below n.
- Nothing is redrawn or re-sorted as a whole. `noted:wrote("entry KEY")` redraws one row; `"all"` makes the view ask again for the visible range only.
- **The folder Way gets the same path:** a new `Listed` is compared with the old one by `mark`, and only what differs is applied. Listing the folder stays O(n); the sort no longer is.
- **Rows don't move under the hand.** While a pointer button is down on the list or a menu of it is open, the order stands still and values still update; the order catches up afterwards. Actions go by key, never by position, and a menu is about the row it was opened on. The selected row keeps its place on screen across a re-sort (`stays` in `controls.Source`, which exists for this).

## Actions that need care

Actions come from the thing's functions, as for files (`doing.actions_of`): what all selected things have is offered, in the marking menu, the search and beside the window. Labels are data in `shipped`, by type and function. An `Optional` function that is nil isn't offered (a program that can't be paused has no "Pause").

The app's rules, applied:

1. **A function marked `Destructive` asks first,** like "Delete permanently" (`pdog/confirmation_dialog.lua`): what goes, counted; Cancel has the focus; a held key asks once; not in the marking menu or the buttons, last in the search. `end_now` is marked so. The question says what ends with it: "End “firefox” and the 12 processes it started now? Unsaved work in them is lost."
2. **Everything else doesn't ask** (program.md: no confirmation where things can be undone), says what it did, and offers Undo where there is one.
3. **Undo is `take_back`, returned by the change** (program.md, "Planned"; today only `lua/chats` has it). This is the feature that needs it built: the field in `results.lua`, the logging that the composition root wraps around constructors, and `doing` turning it into a `way.Change`. What has one: `pause` (go on), `go_on` (pause), a service's `stop` (start, if it ran), `start` (stop, if it didn't), enabling and disabling at start. What has none: `ask_to_end`, `end_now`, `restart`. The notice then says so: "Asked “firefox” to end. This can't be undone."
4. **What the system refuses is said, not worked around.** A signal to another user's process fails with the kernel's reason. A system service asks through polkit, by the desktop's own dialog (the D-Bus call allows interactive authorization). The app has no way to become root.
5. **Many selected:** one question, with the count. A partial failure is `told(change, why)`, as for files.

## The web page

The page runs the same view code (javascript.md), so nothing is designed twice.

- **The table is real elements,** in `tbody` groups of 100, up to 30,000 rows, and names only beyond that (`page/rows.js`, measured in web.md). Lists of processes and services are far below that.
- **A change is one message on the page's WebSocket** with the changed rows; followers already travel there. Per changed row the page sets the text of its cells; a row that moves is one `insertBefore`. Group sizes drift from 100 and are evened out when the browser is idle.
- **Bandwidth:** only changed rows are sent. A tick of processes is the rows whose numbers changed.
- **A page in the background** stops following (`visibilitychange`), and lists again when it's back.
- **Squares** are a `plane` with marks, in both; a treegrid with the same `list` gives keyboard and screen reader access, as `ui.page_description` requires of marks.

## Authority

`startup/main.lua` and `startup/lists.lua` are the only code that makes listings, each from restricted parts, and puts them in `begins`. A view has an address and `reach`, nothing else.

| Listing | Is handed | Can therefore |
|---|---|---|
| processes | `linux.proc_and_sys` (reads `/proc`), `read_file` for `/proc` alone, `signal(pid, which)`, `watch` | read what `/proc` shows this user; signal what the kernel lets this user signal |
| services | the `org.freedesktop.systemd1` service object of the user bus, and of the system bus | what systemd and polkit allow this user |
| space in a folder | that one `Folder` | read names and sizes below it |

- A device that opens the shared page gets only what its `begins` has: the shared folder. Processes and services aren't in it unless `sharing` hands them, which is a setting to add when somebody wants it, off by default.
- Commands of processes can contain private things (`running_program.lua` says so). They are `Content` in the row, so the log leaves them out.

## The first three

### Processes

`lua/processes/processes.lua` gives `RunningPrograms`. It can't be used row by row: `measure` walks all processes to find one's children, so a table would be O(n²) per tick. The listing gets a sampler beside it, `lua/processes/process_rows.lua`, that makes one pass per tick:

- **Per tick:** list `/proc` (new and ended processes; Linux has no notification for these without `CAP_NET_ADMIN`), then per process read `stat` (state, parent, processor ticks, start time), `status` (`RssAnon` + `RssShmem`, user id) and `io`. That is three small files, about nine system calls per process, in slices of 64 so the app stays responsive. O(n) per tick; the kernel offers nothing cheaper. `cmdline` is read once per process, which is known by number and start time.
- **Only rows whose values changed are told.**
- **Properties:** `title`, `command` (Content), `process_number`, `parent_key`, `user_name`, `state`, `started_at`, `processor_share` (of one processor, since the last tick), `memory_bytes`, `read_bytes_per_second`, `written_bytes_per_second`, `read_bytes`, `written_bytes`. `words` needs the endings `_share` and `_bytes_per_second`.
- **I/O per process** is `/proc/PID/io` (kernels with `CONFIG_TASK_IO_ACCOUNTING`, which distributions have): `read_bytes` and `write_bytes` are what the process made the storage layer read and write, not what came from the cache; `rchar` and `wchar` count every read and write call, also to pipes, and aren't shown. Limits: only readable for one's own processes (others show nothing and sort last); writes are counted when the page is dirtied, not when it reaches the disk; a process's ended threads are included, its children aren't. Cost: one of the three reads above. Rejected: taskstats over netlink (needs `CAP_NET_ADMIN`); `smaps_rollup` for exact memory (milliseconds per large process).
- **The interval** is a setting, `live_list_interval_seconds`, 2 at first. Measure a tick with a few thousand processes before settling it; if a tick is more than a few milliseconds, the sampler moves to a process of its own, as the index did.
- **Whose processes:** all of them, as far as `/proc` shows. `processes.lua` already has `user_id` and `below` to hand out less.
- **Actions:** Pause, Continue, End (`ask_to_end`), Kill (`end_now`, asks first). They apply to the process with what it started, as `processes.lua` defines.

### Services (systemd, and other init systems)

The interface exists and names no init system: `schedules.service` (`Services`: `list`; `Service`: `start`, `stop`, `restart`, `at_start`, `follow`), implemented by `schedules/systemd_services.lua` and `schedules/runit_services.lua`. Timers and cron jobs are `schedules.task`, a second listing of the same shape.

- **Rows:** one listing with the system's and the user's services, told apart by the property `scope`. Properties: `title`, `note` (the description), `scope`, `state`, `starts_with_computer`, `running_since`.
- **Live by signals,** not by a clock: after `Subscribe`, systemd sends `UnitNew`, `UnitRemoved` and `PropertiesChanged`. Cost per change O(log n); nothing happens while nothing changes.
- **Memory, processor and I/O per service,** second step: systemd's properties `MemoryCurrent`, `CPUUsageNSec`, `IOReadBytes`, `IOWriteBytes` are computed when read and send no signal, so they're read from the service's cgroup files (`memory.current`, `cpu.stat`, `io.stat`) on the processes' tick, for running services only. A value is unknown where accounting is off (`systemd_units.number` already maps that).
- **Actions:** Start, Stop, Restart, Enable, Disable; none is `Destructive`; Undo as above.
- Other unit types (sockets, mounts, targets, slices) aren't listed at first: `Services` covers `*.service`.

### Disk usage

Not a list of its own and not in `begins`: it's a folder the user has opened, seen another way.

- **In the folder window:** a property `contained_bytes` ("Size with contents") that can be a column and a sort order, and a third layout, "Squares". Choosing either starts measuring that folder; neither is on by default.
- **Measuring** is `disks.disk_usage`, changed in three ways: it tells what it has while it runs (it only reports a count now); a folder below a set share of the whole (1/4096) keeps no children, so memory is bounded by that share and the depth, and going into such a folder measures it then; and the result is a `Listing` of entries with `parent_key`, `contained_bytes`, `file_count` and `unknown_folder_count`, so the view and the page read it like any other. One request gives all rows above the share.
- **Cost:** one pass, O(files below the folder), one `list` per folder. On a disk of this computer the pass runs in the disk process (`files/disk_worker_tasks`) with the cheap listing, not through one object per file. After that, a row changes only when the user trashes or moves something in this window (O(depth) to subtract). Changes by other programs aren't followed: the window says when it was measured, and "Reload" measures again.
- **Limits, said in the hover texts of the actions that measure** (the line beside the folder's name has only the size, the count, "At least", unreadable folders and "stopped early"): sizes are the files' own, not the blocks the disk uses (holes, compression and shared extents aren't seen: `File` has `size_bytes` only); a file with two names counts twice; links aren't followed; folders that couldn't be read make the total "at least". On disk, the pass stays on one file system.
- **Disks as a list** (name, size, free, and bytes read and written per second from `/sys/block/*/stat`) is `lua/disks`' `Disks` through `listing.of`, with no design of its own. That is the other reading of "io usage".

**The squares view.** Each row is a rectangle whose area is its `contained_bytes`, children inside their parent (squarified treemap: Bruls, Huizing, van Wijk). What shows is one folder, the *root* of the view, filling the window.

- **Drawn:** children are laid out while their parent is at least 24 logical pixels on its shorter side, so the work is bounded by the window's area, not by the number of files. What is too small, or below the kept share, is one hatched rectangle per folder: "1,204 smaller items". Names are written where they fit.
- **Sized by** `contained_bytes`. The layout takes any number property (`squares_by`), so processes by memory under their parents come for free.
- **Click** selects the innermost rectangle drawn under the pointer; a click on empty space clears the selection. The selection's actions are the file's own (Open, Move to trash, …).
- **Scrolling in** makes the root's child that leads to the *target* the new root: one level. **Scrolling out** makes the root's parent the root, up to the folder of the window. **Scrolling never changes the selection.**
- **The target** is the selected rectangle if it's below the root; otherwise the rectangle under the pointer. If the target is directly in the root and is a file, scrolling in does nothing.
- **Not by the wheel only:** "Go into" and "Go out" are actions with keys and buttons beside the window; the wheel is a pointer binding to them, in `shipped`, so it can be changed.
- **Open, what I'd take:** with nothing selected, the target is fixed at the first step and kept while the pointer rests (until it moves 8 pixels, the threshold `held.lua` uses, or a button is pressed). It's drawn as hovered while it's kept, even when the squares have rearranged and the pointer is over something else. Reason: after each step the layout is a different one, so "whatever is under the pointer now" walks down a path nobody chose, and scrolling out and in again wouldn't come back to the same place. The same holds while a measurement is still rearranging the squares.

## The other libraries

**Follow with a line in `startup/lists.lua` and labels in `shipped`,** because they have `list`, a key and properties, and their actions are functions on the thing:

- `lua/running`: podman containers and virtual machines (`RunningPrograms` too), systemd's own view of programs.
- `lua/schedules`: timers and cron jobs. `lua/disks`: disks and volumes. `lua/power`: batteries. `lua/networks`: networks (connect, forget). `lua/nearby`: Bluetooth and KDE Connect devices. `lua/sounds`: outputs, inputs, what plays. `lua/players`: players. `lua/printers`: printers and their jobs. `lua/downloads`: downloads. `lua/notifications`: notices.
- `lua/tasks`, `lua/people`, `lua/games`, `lua/feeds`, `lua/money`, `lua/agent_sessions`: these already have a `sources.listed` record, so the same record is their listing.
- `lua/marks`: bookmarks (`netscape.lua` reads the browsers' export format) and tags.

Each of those still needs its own access handed in `start.lua` (a bus name, a server, a file), which for accounts with a password is the open question 6 of program.md, not this design.

**Don't follow from this:**

- `lua/logs`: endless and searched, not listed. A log is a `Findable` with `follow`; it needs a view that reads from the newest and asks for more, which is the planned log view (program.md).
- `lua/mails`, `lua/chats`: a mailbox can be a listing, but reading and writing a mail or a thread is a Way of its own, and they need accounts.
- `lua/calendars`: events list fine; what the user asked for is a view "that isn't a big list". A month or week view is a layout over rows with a time property, and a kanban a layout over rows grouped by one property (boards.md has one for files). Each is one more layout beside `squares`, to design when wanted; the rows are there.
- Alarms, stopwatch, browser and YouTube or Spotify history: no library reads or keeps these yet.
- `lua/terminals`, `lua/repositories`, `lua/stores`, `lua/places`, `lua/language_models`: not lists.

## Build order

1. `object_store.ordered_keys`, `pdog.sorted_filtered_list`, `list_view.lua`; the folder Way on them with columns as data. No change in behavior, except that a change no longer sorts everything. *Built.*
2. `search.item_list`, the `list` Way, `startup/lists.lua`; processes. *Built, without the search source.*
3. `take_back`, and the question before `Destructive` functions. *The question is built, `take_back` isn't.*
4. Services. *Built, without the measured values and without Undo.*
5. `disk_usage` as a listing, `contained_bytes`, the squares layout.

## Open, for the user

1. **Squares, while the pointer rests:** does scrolling keep going toward the folder first scrolled toward, though the squares rearranged? Taken: yes, until the pointer moves.
2. **Squares, selection at or above the root:** then the selection gives no direction. Taken: the pointer's rectangle is the target.
3. **Asking before "End" and "Stop".** Taken: only "Kill" asks (it's the one marked destructive); "End" and stopping a service don't, and say that they can't be undone or offer Undo. Should ending something that this app itself runs under (the desktop session) ask too? Taken: yes, saying what ends with it.
4. **Rows standing still** while a button is down or a menu is open, and otherwise re-sorting every tick. Or should the order only change on a key or click? Taken: the first.
5. **Whose processes.** Taken: everyone's, as far as the system shows them.
6. **How often.** Taken: every 2 seconds, a setting.
7. **Sizes in disk usage:** the files' own sizes at first, with the limits said. Space actually taken on disk needs one more optional field on `File`. Taken: later.
8. **Which unit types.** Taken: services and timers; sockets, mounts and targets not yet.
9. **Processes and services in the shared page.** Taken: not handed to devices.

## As built: the trash (December 27, 2026)
"Trash" in the search (`pdog do trash`) shows what was moved to the trash, with putting back. Ordered by the coordinator after another session's words that the user passed on ("A trash view with restore. Trashing works, but the only way back is undo."); the open points are in questions.md ("The trash as a place").

- **What a system's trash can do** is `files.trash`' `Trash`. Beside `move_path_to_trash`, `delete_permanently` and `is_in_trash`, a trash that can be shown has `list_trash_items(callback)` (every item: its path in the trash, where it was, when it was trashed), `find_trash_info(path)` (the same for one item) and `list_trash_folders()` (the folders that hold items, to follow). `move_path_to_trash` takes the `TrashInfo` of an item that was in the trash before, so that undoing a move out of the trash keeps where it was and when it was trashed. Linux has them (`linux.trash`: the home trash and, for each mounted file system of `/proc/self/mountinfo`, `.Trash/$uid` if `.Trash` is a real folder with the sticky bit, and `.Trash-$uid`, as the freedesktop.org trash specification says). Windows' recycle bin would be a second implementation of these three; `windows.trash` doesn't have them, so there is no "Trash" there yet.
- **The list** is `files.trash_list`, a `files.trash_rows.TrashListing` (a `search.item_list` with the three properties above) at the address `trash`. While somebody follows it, it follows the trash's folders, lists again 100 ms after a change, and looks every 5 s for trashes that came or went with a disk.
- **The Way** `pdog.viewers.trash` shows it with `pdog.list_view` and the kind `trash` of `pdog.list_types`: the columns "Original location" and "Date trashed" beside size, date modified and type, newest first, with the layouts List and Tiles. A row's thing is the file or folder in the trash's folder itself, so it opens, previews, is dragged and is deleted as any file; a row is named as the item was called, not as the trash calls it. Not there, as they belong to the folder Way: Squares, columns read from inside files, sizes of folders with their content.
- **What is done there** is `pdog.trash_actions`: "Put back" (`put_back`) moves each chosen item to where it was through `pdog.undoable_actions`'s `put_back`, one step that Undo takes back; folders that are gone are made again; if a name is taken it asks: "Keep both" puts the item back with a number, and "Replace" moves what is there to the trash first (`pdog.confirmation_dialog`'s third button, `other`). "Empty trash…" (`empty_trash`) asks with the count and size through `pdog.permanent_deletion`. "Move to trash" isn't offered for what is in the trash, nor is "Rename".
- **As a place:** from a folder's window "Trash" shows in the same window, so Back leads to the folder; a folder in the trash is gone into in the same window and "Go to parent" leads back to the trash (the view's `is_place`, and `pdog.navigation`'s `is_place`, `above` and `to` for a place that has no path). Dropping on the trash moves to the trash (`pdog.drop_actions`'s verb `trash`); dragging out of it into a folder moves there, and undoing that puts the item into the trash again as it was.
- **The page** doesn't have it: a device is handed the shared folder only, and the rows' things are files of this computer.

## What a file gets, and a row (December 27, 2026)

The coordinator's pick of a topic, after the user's "not everything is a file. probably very little". Each list was pressed in a box for the nine things a file gets; the columns "was" are the branch before this, "is" after it. What was changed is under the table, what wasn't is in [questions.md](questions.md) ("Lists of things that aren't files").

**Pressed:** "Running programs" (the box's own processes), "Installed software" (a made-up system from `data/tests/software/trial_root.js`, behind `PDOG_SYSTEM_ROOT`), "History" (two files moved to the trash), "Drives" (a stand-in for the disk service on a private bus), "Trash" (the box's own data folder). **Not pressed:** "Services": the box has neither systemd nor runit, so the list says "Can't list services: no systemd or runit found." and has no row; pressing it would need the real system bus. "Audio apps and devices": the box has no sound server, so the action isn't offered and the search says "Can't list audio apps and devices: no PipeWire server found.". Both lists are shown by the same Way and the same view as "Running programs" (`viewers/list.lua`, `list_view.lua`), so what holds for its rows is expected of theirs; it wasn't seen.

| A file gets | Running programs | Installed software | History | Drives | Trash |
|---|---|---|---|---|---|
| **Found in the search by its own words** (a file: its name; what is in it and its properties where its folder is indexed) | was: by name only. is: also by the text of any property ("waiting", the command line, the user) and by a number that is exactly one of them (the PID) | was: by name only. is: also by version, source ("pacman"), package, description | was: by name only. is: also by the window it was done in and its state | was: by name only. is: also by type, state, file system, drive ("removable") | no: the trash has no search source (below) |
| **A window of its own, back after a restart** | yes: its properties, live; back after Quit and start | yes: its page | yes: its properties | Enter leads into the volume's folder, which comes back. The row's properties are a window through "Open as…", and it comes back | yes, as the file it is |
| **The shelf** | no: "Put on shelf" isn't offered | no | no | no | yes |
| **Dragged onto the shelf** | no: "This can't be put on the shelf." | the same | the same | the same | yes |
| **Dragged into a folder** | was: "122-251254476: This isn't supported." (its key, and a move that the row can't do). is: its window opens there | the same | the same | the same | yes: it's moved out of the trash, and Undo puts it back in |
| **Dragged onto a board or another window** | its window opens there; nothing is put on the board | the same | the same | the same | as a file |
| **The pointer menu** | yes: Pause or Continue, End, "End now…", Open, Close, the search; is: "Open as…" where there is room. Not there, as they need a path: Copy path, Rename, Move to trash, Info | Open, the search; is: "Open as…" | "Undo this step and later ones" or "Go to this step", Open; is: "Open as…" | Mount or Unmount, Eject, Open | as a file, with "Put back" |
| **"Open as…"** | was: not offered, and Ctrl+Shift+Enter opened it as Enter does. is: "Show as tree", "Show as text" | was: not offered. is: "Show formatted", "Show as text" | was: not offered. is: tree or text | was: not offered, and Ctrl+Shift+Enter mounted the volume and went in. is: tree or text of its properties | yes (was already) |
| **Next and previous item** | was: no. is: yes, through the list as its window shows it then, while that window is open | the same | the same | from a volume's folder: no, a folder is a place | was: no. is: yes |
| **Undo of what was done to it** | no: after Pause, Ctrl+Z does nothing and "History" has no step | nothing can be done to a row | its rows are the steps of Undo | no: after Mount, Ctrl+Z does nothing | yes: "Put back", and moving out |
| **A side preview** | yes: its properties | yes: its page | yes | yes | yes |

**Changed, in what every list uses:**

- **A row without functions has an address.** `lua/web/codecs_from_annotations` wrote a record as a thing with an address only if it had a function, and everything else as a copied value. A row of installed software has none, so it came without an address, the list's view dropped it, and the list was empty until its author declared a `remove_software` that no row has. The rule is now: a type has an address if it has functions, or if a `find_one(key)` of its interface tells it, as the way "…/list/KEY" has to lead somewhere whether or not anything can be done with what is there. `remove_software` is gone. `files.trash_rows.TrashRow` and `search.item_list.Row` have no functions either and are addressed now.
- **"Open as…" for any one thing in a list,** not only for a file (`resource_window.lua`): which views a thing has is its Ways' to say. With one view it says "“NAME” has only one view.", as for a file.
- **Next and previous item from any list** (`pdog/list_neighbors.lua`, handed out by `viewers/list.lua` and `viewers/trash.lua`): through the rows in the order and with the filter that the list's window has at the moment of the step, in O(log rows). It ends when that window is closed and isn't made again after a restart; a folder's goes on without its window (`folder_neighbors.lua`), as it lists the folder itself.
- **The search finds a row by the texts of its properties** (`listing_source.lua`), after the rows that fit by name; the search has one text for everything that is said of a thing ("wtf do you mean two", settled.md). Cost: one fold of the row's texts per row whose name doesn't fit; 3,000 rows of 270 bytes took 0.8 ms.
- **What isn't a file, dropped on a folder, opens** (`clipboard_actions.lua`), as it does where there is no folder; before, the folder tried to move it and said its key. Pasted into a folder or dropped on the trash, it says "Can't paste “NAME”: not a file." or "Can't move “NAME” to trash: not a file." (read, not pressed).
- **Texts:** "“NAME” is hidden by the filter" said the row's key, which for a file is its name ("“263-251205261” is hidden by the filter"); it says the name now. The empty side preview said "Select a file to preview it" in every list; it says "Select an item to preview it".

**Not changed, and why:**

- **The shelf, a board and a folder keep files.** (Since then the shelf and a board keep anything by its address: "Things kept by their address", below. A folder of the disk still keeps files.) A row on any of them needs one thing that doesn't exist: a reference to what is at an address, kept where a path is kept now. The shelf is closest: it already keeps a file as the address it was dragged with (`shelf_folder.lua`, `path_of`), and shows what isn't at its path as a link that leads nowhere. What such a reference is once the program has ended or the drive is gone is the user's (questions.md).
- **Undo.** `take_back` (above, "Actions that need care") isn't built, and what Undo means for a paused program or a mounted drive is the user's (questions.md).
- **The trash and the services have no search source.** A source lists once per typed text. For services that is two calls to systemd and one per running service; for the trash, each item's note is read. Both need the list kept between two texts first.
- **A list that changes by itself says "“NAME” is hidden by the filter"** for every new row that the filter hides, as a folder does for a file that somebody just made. In "Running programs" with a filter that is each program that starts.

## Things kept by their address (December 27, 2026)

The coordinator's pick: a web address, a row of a list (a running program, a drive, an installed package, a history step), anything with an address can be on the shelf, on a board,
in a saved search's place and in the search's results, by one mechanism and with no case per kind. Everything below was chosen by the agent that built it, except what is
marked as the coordinator's. What is the user's to decide is in [questions.md](questions.md) ("Things kept by their address").

**The rule that was wrong.** Every place that keeps or lists things took a thing to be a path on a disk. Each turned the address that it was handed into a path
(`disk.path_of`) and dropped or refused what had none: the shelf ("This can't be put on the shelf."), the action "Put on shelf" (offered only if every chosen thing had a
path), the saved search (a found thing without a path wasn't a row), the Way that shows a saved search (a row was a path, shown by listing its folder), a board's paste (only
what another program could give: files, bytes, text), and opening itself (an address was looked up in the app, so a web address needed its own branch where it was opened from).
The address is what all of them are handed, and it is what a thing is kept by now. A path is one thing that an address can turn out to be.

**The mechanism** is `lua/pdog/address_resolution.lua`, made once in `startup/main.lua` and handed to each place:

- `find(at, told)` says what is at an address now: `web` (a web address: nothing is asked, as whether it leads somewhere is the browser's to find out), `there` (with the
  thing, as any window gets it: its type, name, properties, functions), or `gone` (with the list's reason).
- `is_gone(at)` says whether the last look found nothing. The list view's "Missing" mark (`way.Around`'s `is_missing`, which was there for a file that is deleted
  while it's on the shelf) asks this for a link that has no path. So a gone thing looks the same in every place: its name, dimmed, with "Missing".
- `things_at.link(at, name)` is what stands for a thing where only its address and name are known: a link (`folders.folder`'s Link, the type that a symbolic link has)
  that leads to the address.

A kept thing is its address and the name that it had when it was kept. Nothing of its properties is copied.

| Place | Kept as | Shown as |
|---|---|---|
| **Shelf** (`shelf.lua`, `shelf_folder.lua`) | the address, in the entry of the clipboard history that the shelf is, as a file's was already (`handed.OWN`); the name beside it | a file or folder: itself, as before. Anything else: a link under its name; "Missing" if nothing is there. Enter opens what is there |
| **Saved search** (`saved_searches.lua`, `viewers/trash.lua`) | nothing is kept: a row has the `address` of a found thing that has no path (`search_rows.AT`) | a thing that is there: itself, with its own menu, actions and preview. A web address: a link under its title, with the URL as its path. A gone thing: a link, "Missing" |
| **Board** (`opening_boards.lua`) | a link item with the address in it (`links.to`): a web address as it is, an address of the app as `pdog:` and the address | what a link is on that kind of board: on a JSON Canvas the address, in Excalidraw the thing's name as a text with the link behind it. Following it opens what is there |
| **Search results** (`set_properties.lua`, `listing_source.lua`) | nothing is kept | a row of a list by its list's source, as before; a thing that the store has properties of, by "Properties": called as what is at its address is called now, and noted "Missing" if nothing is there |

**Opening** is one function for all of them (`program.lua`, `open_at`): a web address goes to the browser through the way that was there (`open_link`), anything else is
looked up in the app. The branch for web addresses where the search opens a result (`start.lua`) is gone. A link on a board that begins with `pdog:`
opens the thing at the address behind it (`links.own`, `follow_link`). In a document such a link isn't followed: the viewer lets only `http:`, `https:`, `mailto:` and
addresses without a scheme through (`pages/document_view.lua`), and widening that is a decision about what a document from anywhere may open (questions.md).

**Changed for every kind at once:**

- **"Put on shelf" is offered for every thing,** as shelf.md's design had it ("an action on every thing and copy"). Dropping onto the shelf keeps what no file can be made of
  by its address; before, a drop that came with no path was refused.
- **A saved search lists what it finds, whatever it is:** `bookmark:` lists the imported bookmarks, all of them (the search window shows 20), and `tag:watch` a running
  program that has that tag. A found thing is called by its title if it has one (`find_kept`).
- **"Set property…" on a web address:** a bookmark is a row in a saved search now, so it can be chosen, and what can be done with any thing can be done with it.

**Known limits:**

- **"Missing" is as old as the last look** (questions.md): the shelf looks when it's listed, a saved search when it searches or is reloaded. Neither follows the list
  that a kept thing is in.
- **A gone thing that a saved search finds is called by the end of its address** (a program: its process number and start time), as the store has its properties
  and not its name. On the shelf and on a board in Excalidraw the name is kept.
- **A link on a JSON Canvas shows the address,** not the thing's name: that format's link has only a URL. A board doesn't mark a link as missing; following it says so.
- **Dragged to another program,** a kept web address is given as a URL; a row of a list gives nothing that another program can take.
- **What opening a gone thing says** is what opening anything that isn't there says: "trial-clock: It no longer exists." (`find_thing` in `program.lua`, for every
  kind of thing; texts.md's form would be "Can't open “trial-clock”: no longer there.").
- **Not built:** a thing dropped into a folder of the disk (it opens, as before); the web page (it has no shelf and lists no saved searches); a board's link by a drop
  (things come onto a board by pasting, as before).

**Tried** in a private box (Hyprland, a made-up home, no network, no session bus), with keys and the pointer, seen in screenshots. Running programs: a made-up program
that only waits. Bookmarks: an exported file written for the run. Drives: the stand-in for the disk service on a private bus. Installed software and its history
step: a made-up system from `data/tests/software/trial_root.js` behind `PDOG_SYSTEM_ROOT`.

- **Saved search:** `bookmark:` saved from the search lists the three imported bookmarks by their titles with their URLs. On one: the menu (Open, "Open as…"), Enter
  (the browser is asked; the box has none, and a notice says "Can't open the link: …"), "Set property…" with `sea` ("Done: set “sea” on “Kite shop”"). A running
  program given the property `watch`: `tag:watch` saved lists it as "trial-clock" with "Running programs" as its path. An installed package given `keep`: `tag:keep`
  lists it under "Installed software", and is back after Quit and a new start.
- **Shelf:** "Put on shelf" as an action on a running program, an installed package, a drive and a history step; a bookmark and a running program dragged onto it (the
  bookmark is called by its title). Enter on the program's entry opens its window; Enter on the bookmark's asks the browser. After the program ended and "Reload":
  dimmed, "Missing". After the stand-in's card was taken out and "Reload": "CARD", "Missing". After Quit and a new start: the package still there, the drive and the
  history step "Missing"; Enter on a missing one: "trial-clock: It no longer exists."
- **Search results:** `tag:watch` offers "trial-clock" with "watch", `tag:keep` "libtrial1" with "keep": called by what is at the address, not by the end of it.
- **A gone thing in a saved search:** the program in `tag:watch` has its own actions in the menu (End, Pause, "End now…", Open). After it ended and "Reload": the row
  is "97-251680424" (the end of its address), dimmed, "Missing"; Enter says "97-251680424: It no longer exists."; the search offers it as "97-251680424" with
  "Missing · watch".
- **Board:** a running program's row copied (Ctrl+C) and pasted (Ctrl+V) on a JSON Canvas in editing; saved, the file has one item
  `{"type":"link","url":"pdog:programs/list/98-251675511",…}`, and the folder's picture of the board shows the address.
- **"Open link" on a board** (December 28): it was offered only for an item that has a link beside what it is (`belongs.link`, as Excalidraw has it), so not for a
  JSON Canvas link item, which is its address, whether to the web or to a thing of the app. Now it's offered for whatever a double click on the item follows
  (`painting.address`). Pressed with the pasted row selected (Ctrl+A), in editing and after "Done editing": while the program ran, its window opened; after it ended,
  "99-251781179: It no longer exists." The notice has the end of the address: a JSON Canvas link holds only a URL, so nothing there knows what the thing was called.
- **A link in a Markdown file** (`[Running programs](pdog:programs)`), pressed: nothing opens, as described above.

**Not tried:**

- **A double click on a pasted link on a board** (what follows a link to a web address there too, `viewing.open` and `open_address` in `viewers/board.lua`; one click
  only selects): in the box the pasted item was never in the visible part of the board's window, with the pointer on the board or off it, so no position could be
  pressed. The action below runs the same function.
- **Pasting onto an Excalidraw board,** and pasting a bookmark or a mixed copy (files and rows) onto any board.
- **A mixed drop on the shelf** (files and rows in one drag), and a drop out of an archive together with rows.
- **A thing by its address dragged from the shelf** to a folder, a board or another program.
- **Opening a web address with a browser there:** the box has no portal; only the failure notice was seen.
- **More than a few rows:** a saved search with thousands of bookmarks, the 2000 remembered gone addresses.
- **The web page,** and sound lists (the box has no sound server).

**A found row says where the thing is (December 28, 2026).** The coordinator's pick, in its words: a found row says where the thing is, whatever place that is (trash,
a server, a drive, a list of things not on a disk); it is not a mark for the trash.

- **The rule that was wrong:** where a thing is was said by each kind of row for itself, and only by those that had a folder at hand. A file row of the search names its
  folder, a row of a list names its list (`listing_source`), and the "Properties" source (`set_properties.lua`), which finds things by their address in the store, said
  only the properties (and the URL of a thing with a title). So a folder found by `for:harbor` read "Sub · for: harbor" in a folder, in another, and in the trash alike.
- **Now one function says it for any address** (`where_is` in `startup/main.lua`): a web address is itself; what is in the trash (`trash.is_in`) is "Trash"; a file or folder
  is in its folder, written with `~`; a row of a list is in the list, by its name. The "Properties" source puts it first in the row's note, and the place of a saved
  search shows it as the path of every row (`viewers/trash.lua`, `elsewhere.where`), so a trashed thing reads "Trash" there and not the trash's own folder.
- **Tried** in the box: `for:harbor` in the search window offers "Sub · ~/Things · for: harbor" and "trial-clock · Running programs · for: harbor"; after the folder was
  moved to the trash, "Sub · Trash · for: harbor". Saved as a place: "Sub" with "~/Things" and "trial-clock" with "Running programs"; after the folder was trashed and
  "Reload", "Sub" with "Trash".
- **Not tried:** a thing on a server or on a drive (it reads as its folder's path there, by the same function); a thing in an archive; a bookmark's row since the
  change (its URL is said once, first).
- **Known:** the file rows of the search still say their folder by the search's own text (the folder's name under the searched folder, "Pk"), not by this function; a
  path in the trash doesn't say which folder it was in.
