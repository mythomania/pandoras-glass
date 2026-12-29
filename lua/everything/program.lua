-- The program: the open things, each in its own window (everything.thing_window), which actions are on which controls, and all state that is restored at the next start. It only accesses the system
-- through its options.
--
--   program.new(options) -> Program_; options:
--     reach; ways: the first one that supports a thing is used; windows: ui.window's; person; smalls: everything.smalls
--     open_with: nil: the system doesn't support it, or it isn't ready yet
--     share(path, bindings): opens the window for sharing what is there with other devices -> nil, or why it can't
--     shipped: the defaults: people, bindings, slots, layout. look: everything.look's. settings: everything.settings'. licenses: the folder with the licenses of what this program has from others. settings_file(): the path of its file, which is created if necessary, or nil and why. applied(path): if the program uses the file as a setting, its everything.way description
--     present(bindings) -> the everything.presentation for the windows of things
--     copies: everything.copies' Copies. places: addresses that aren't on the disk, such as the clipboard history: their names, and what is shown there when they're empty. shelf: everything.shelf's OnShelf. properties: everything.set_properties'; nil: properties can't be set here
--     trash: files.trash' Trash. date_text(): the current local time, such as "2026-12-26T21:15:00". shown(path): the path as displayed to users. file_with(name, content): the path of a file with this content for another program, or nil. home: the path of the user's home folder. own(): the path of the folder for things that are pasted without a target, which is created if necessary, or nil and why
--     is_file(path), read_file(path): access the disk, for paths that other programs pass to this one
--     find: creates an everything.looking for some roots. folder(path): the folder there
--     given_place(key) -> the path of a folder of the program's own for files that are made for other programs, which is there then, or nil
--     open_place(address, told): the folder on another machine at this address (folders.remote), for everything.files_between; nil: none are reached
--     open_inside: everything.opener's, and room(path): how many bytes can still be written there, or nil; both for everything.files_here
--     packing: files.packing's, for "Compress…"; nil: no archives are made here
--     anywhere: for calling up the search window while another program has the keyboard. keys(): keys.keys' Keys, or nil where the system has none. hint: what to tell a person who has to set the key
--       themselves, with the command for it. nil: that can't be done here
--     sources: what the search window searches besides the actions, the recently opened things and the files (everything.sources); nil: nothing
--     history: the record of what was done and can be undone (everything.history), which the windows tell of their steps; nil: there is none
--     journal: the state from the last run. unix_time, now_ms, wake: as in linux.system. log(message)
--   Program_: start(): restores the windows of the last run; opens the command palette if there were none. asked(paths, token): the program was started, possibly while already running, to open these files and folders; without any, it opens the command palette. token: as for ui.window's in_name_of, or nil. is_opening(): a window is being opened, or something is still being written
--     stays(): whether it's to go on without a window, until quit() is called. say(text): shows a message beside the front window. quit(): ends the program, and all windows are restored next time. is_ending(): whether that was called, or the desktop has ended. finish(): saves what isn't saved yet
--     open_list(listed): opens the command palette with this list (finder's Listed). open(at, name): in a window. front() -> the path of what the front window shows, or nil
--     confirm(asked): as in everything.confirm. small(at): the preview of a thing in the command palette, or nil until it's known
--     act(id, args, token, asker, done): does an action that was asked for from outside (`everything do`). args: a JSON object as text, or "". asker: everything.asks' Asker, who gets its
--       result. done(): other windows may open
--
-- Windows that the user closes aren't restored. Those that were open when the program ended, by "Quit", a crash or a shutdown, are.
local offered = require("everything.offered")
local arranging = require("everything.arranging")
local asking = require("everything.asks")
local notifiers = require("notifications.notifier")
local arounds = require("everything.around")
local bindings = require("ui.bindings")
local color_choosers = require("ui.color_chooser")
local changes = require("things.changes")
local confirms = require("everything.confirm")
local copying = require("everything.copies")
local remote_places = require("everything.remote_places")
local set_properties = require("everything.set_properties")
local saved_searches = require("everything.saved_searches")
local shelves = require("everything.shelf")
local starting_extensions = require("everything.starting.extensions")
local starts = require("everything.asked")
local described = require("web.described")
local declared = require("data.declared")
local deleting = require("everything.deleting")
local trash_places = require("everything.trash_place")
local disk = require("everything.disk")
local doing = require("everything.doing")
local files_here = require("everything.files_here")
local packings = require("files.packing")
local elements = require("ui.elements")
local finders = require("everything.finder")
local folders = require("folders.folder")
local following = require("everything.following")
local dropping = require("everything.dropping")
local handed = require("everything.handed")
local histories = require("everything.history")
local manys = require("everything.many")
local hash = require("web.hash")
local journals = require("everything.journal")
local json = require("web.json")
local listed = require("everything.listed")
local listing = require("finding.listing")
local lists = require("draw.list")
local indexed_folders = require("everything.indexed_folders")
local key_setting = require("everything.key_setting")
local looking = require("everything.looking")
local looks = require("everything.look")
local markings = require("ui.marking")
local links = require("everything.links")
local next_to = require("everything.next_to")
local paints = require("draw.paint")
local open_windows = require("everything.open_windows")
local opener = require("everything.opener")
local symbols = require("everything.symbols")
local palettes = require("ui.palette")
local raster = require("draw.raster")
local reaching = require("everything.reach")
local global_keys = require("keys.keys")
local notices = require("everything.notice")
local placed = require("window.placed")
local recently_closed = require("everything.recently_closed")
local pasting = require("everything.pasting")
local percent = require("web.percent")
local origins = require("everything.origins")
local results = require("results")
local helds = require("everything.held")
local stands = require("window.stands")
local hidings = require("everything.hiding")
local drop_surfaces = require("everything.drop_surface")
local seens = require("everything.seen")
local selections = require("window.selections")
local shipped = require("everything.shipped")
local slots = require("actions.slots")
local sources = require("everything.sources")
local smalls = require("everything.smalls")
local link_files = require("files.link_files")
local naming = require("loose.naming")
local property = require("finding.property")
local taking = require("loose.taking")
local texts_at = require("everything.texts_at")
local thing = require("everything.thing")
local presentations = require("everything.presentation")
local typing = require("ui.typing")
local own_settings = require("everything.settings")
local thing_windows = require("everything.thing_window")
local stepping = require("everything.stepping")
local travels = require("everything.travel")
local versions_of = require("everything.versions")
local visits = require("everything.visits")
local ui_windows = require("ui.window")
local trashes = require("files.trash")
local usages = require("actions.usage")
local values = require("web.values")
local way = require("everything.way")
local written = require("everything.written")
local keepings = require("everything.keeping")

local M = {}

--: local Json = json.Json
--: local Thing = thing.Thing
--: local Own = thing_windows.Own
--: Shipped = {
--:   anywhere = Map(String, global_keys.Preferred),
--:   sources = Map(String, shipped.Source),
--:   most_buttons = Number,
--:   changes = List(String),
--:   offers = List(String),
--:   groups = List(offered.Group),
--:   people = Map(String, shipped.Person),
--:   bindings = List(bindings.Binding),
--:   drops = Map(String, String),
--:   slots = Map(String, List(String)),
--:   layout = arounds.Layout,
--:   blank = paints.Image,
--: }
-- indexes: folders: everything.indexed_folders'. open(bindings, pending): opens everything.indexed_window -> nil, or why it can't
--: Indexes = { folders = indexed_folders.IndexedFolders, open = Function({ bindings.Bound, Optional(String) }, { Optional(String) }) }
-- has(path): whether that folder is one. set(path, is_one) -> nil, or why it couldn't be kept has_texts(path): whether the texts of its files are found, too, as it has an index
--: Notebooks = { has = Function({ String }, { Boolean }), set = Function({ String, Boolean }, { Optional(String) }), has_texts = Function({ String }, { Boolean }) }
-- hint(what, action, preferred): how the person sets a key where the desktop gives none. what: what it does, for people; action: the id of the one that it starts, nil for search
--: Anywhere = { keys = Optional(Function({}, { global_keys.Keys })), hint = Function({ String, Optional(String), Optional(global_keys.Preferred) }, { String }) }
-- first: the same as run, and it tells when what must be over before other windows open is over.
-- by: the same as run, with what lets its window come to the front (window.window's ask_to_show)
-- asked: for one that only another program can start, as it takes arguments and whoever asked gets its result (docs/asking.md): what was given, by the names of its needs,
--   that token, who asked, and what `first` gets. It calls the asker's finish itself
-- of: the name of what it concerns.
--: General = {
--:   of = Optional(String),
--:   label = Optional(String),
--:   id = String,
--:   run = Function({}, {}),
--:   first = Optional(Function({ Function({}, {}) }, {})),
--:   by = Optional(Function({ Optional(String) }, {})),
--:   asked = Optional(Function({ Map(String, Json), Optional(String), asking.Asker, Function({}, {}) }, {})),
--: }
-- target_of(at): the address of what a link leads to, with every link on the way resolved; the same address if there is none, or if the target doesn't exist
-- pick_color: as in everything.way. copy_color(): picks a color and copies it as text, without a window. lists: actions that open lists that aren't folders (everything.starting.lists)
-- capture_screen(told): takes a picture of all screens: told(the content of a PNG file, nil, what the person should know about it or nil); told(nil, why); told(nil, nil): the person refused. nil: not possible here
-- write_file(path, bytes): writes a file where another program asked for one; why, if it can't. nil: not here
-- blank_picture(): the content of a PNG file with nothing on it, to draw on; nil: none can be made here
-- notifier(): where the person is told that another program asks them something (notifications.notifier), or nil; nil: nowhere here
-- drafts(): the path of the folder for things that have no place yet, which is created if necessary, or nil and why. drafts_path: the same path, whether or not it exists
-- origin_of: everything.origins'. open_link(address, told): in the browser. told(why) if it can't. download: everything.downloads'
-- is_gone(at): everything.things_at's: nothing was at this address when it was looked for last; nil: nobody looks
-- stands(): window.stands' Stands, or nil
-- versions: check(told): told() once the program's files are newer than what runs. restart(): it's to start again once it has ended. nil: neither is possible
-- loses_changes(): whether what is changed now is gone when the computer starts anew (everything.starting.main)
--: Options = {
--:   loses_changes = Function({}, { Boolean }),
--:   remote = Optional(remote_places.Places),
--:   licenses = Optional(String),
--:   drop_draft = Function({ String }, {}),
--:   blank_picture = Optional(Function({}, { String })),
--:   write_file = Optional(Function({ String, String }, { Optional(String) })),
--:   notifier = Optional(Function({}, { Optional(notifiers.Notifier) })),
--:   capture_screen = Optional(Function({ Function({ Optional(String), Optional(String), Optional(String) }, {}) }, {})),
--:   drafts = Function({}, { Optional(String), Optional(String) }),
--:   drafts_path = String,
--:   move_all = Optional(Function({ String, String, List(folders.ToMove), Function({ List(folders.MovedItem), String }, {}) }, {})),
--:   given_place = Function({ String }, { Optional(String) }),
--:   open_inside = Function({ opener.Inside, results.Told(folders.Folder) }, { results.Running }),
--:   open_place = Optional(Function({ String, results.Told(folders.Folder) }, { results.Running })),
--:   room = Function({ String }, { Optional(Number) }),
--:   packing = Optional(packings.Packing),
--:   list = Function({ String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}), Optional(Boolean) }, {}),
--:   measure = Optional(Function({ String }, { Optional(listing.Listing) })),
--:   mount_image = Optional(Function({ String, Function({ Optional(String), String }, {}) }, {})),
--:   file_system_of = Function({ String }, { Optional(Number) }),
--:   versions = Optional(versions_of.Versions),
--:   stands = Function({}, { Optional(stands.Stands) }),
--:   hiding = hidings.Hiding,
--:   origin_of = Optional(Function({ String }, { Optional(thing_windows.Origin) })),
--:   open_link = Optional(Function({ String, Function({ String }, {}) }, {})),
--:   is_gone = Optional(Function({ String }, { Boolean })),
--:   keeping = Optional(keepings.Keeping),
--:   download = Optional(Function({ String, Function({ Optional(pasting.Downloaded), Optional(String) }, {}) }, { results.Running })),
--:   target_of = Function({ String }, { String }),
--:   color_dialog = Optional(color_choosers.Dialog), palette = Optional(List(color_choosers.Named)), pick_color = Optional(color_choosers.Pick),
--:   copy_color = Optional(Function({}, {})),
--:   lists = Optional(List(General)),
--:   notebooks = Optional(Notebooks),
--:   anywhere = Optional(Anywhere),
--:   sources = Optional(List(sources.Source)),
--:   indexes = Optional(Indexes),
--:   copies = copying.Copies,
--:   places = Map(String, saved_searches.Place),
--:   shelf = shelves.OnShelf,
--:   properties = Optional(set_properties.SetProperties),
--:   started_extensions = Optional(starting_extensions.StartedExtensions),
--:   conditions = Optional(Function({ Function({}, { List(String) }) }, { finders.Conditions })),
--:   searches = Optional(saved_searches.SavedSearches),
--:   hold_ending = Optional(Function({ Boolean }, {})),
--:   clock = Function({}, { arranging.Clock }),
--:   written = Optional(arranging.Written),
--:   open_with = Optional(thing_windows.OpenWith),
--:   present = Function({ bindings.Bound }, { presentations.Presentation }),
--:   reach = reaching.Reach,
--:   types = described.Types,
--:   ways = List(way.Way),
--:   smalls = smalls.Smalls,
--:   shipped = Shipped,
--:   look = looks.Looks,
--:   settings_file = Function({}, { Optional(String), String }),
--:   settings = own_settings.Settings,
--:   applied = Function({ String }, { Optional(way.Applied) }),
--:   share = Optional(Function({ String, bindings.Bound }, { Optional(String) })),
--:   windows = ui_windows.Windows,
--:   person = elements.Person,
--:   person_of = Optional(Function({ Function({}, { seens.Seen }) }, { elements.Person })),
--:   trash = trashes.Trash,
--:   shown = Function({ String }, { String }),
--:   file_with = Function({ String, String }, { Optional(String) }),
--:   follow = following.Follow,
--:   date_text = Function({}, { String }),
--:   home = String,
--:   own = Function({}, { Optional(String), Optional(String) }),
--:   is_file = Function({ String }, { Boolean }),
--:   read_file = Function({ String }, { Optional(String), Optional(String) }),
--:   kind = Function({ String }, { Optional(String) }),
--:   make_folders = Function({ String }, { Optional(String) }),
--:   copy = Function({ OneOf(folders.PlacedFile, folders.Subfolder), folders.NewPlace, results.Told(results.WithLosses(results.Nothing)) }, { Optional(results.Running) }),
--:   folder = Function({ String }, { folders.Folder }),
--:   find = Function({ Function({}, { List(looking.Root) }) }, { looking.Look }),
--:   journal = journals.Journal,
--:   history = Optional(histories.Record),
--:   unix_time = Function({}, { Number }),
--:   now_ms = Function({}, { Number }),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   log = Function({ String }, {}),
--: }
--: extends(thing_windows.Own, deleting.From)
--: extends(thing_windows.Own, trash_places.From)
--: Program = {
--:   remote_changed = Function({ String }, {}),
--:   look_again = Function({ String }, {}),
--:   act = Function({ String, String, Optional(String), asking.Asker, Function({}, {}) }, {}),
--:   capture_screen = Function({}, {}),
--:   show_waiting = Function({}, {}),
--:   dropped = Function({ selections.Given, Optional(presentations.Spot) }, {}),
--:   stays = Function({}, { Boolean }),
--:   start = Function({}, {}),
--:   say = Function({ String }, {}),
--:   notify = Function({ String, Function({}, {}) }, {}),
--:   asked = Function({ List(String), Optional(String) }, {}),
--:   show_shelf = Function({ Optional(String) }, {}),
--:   toggle_windows = Function({}, {}),
--:   is_opening = Function({}, { Boolean }),
--:   quit = Function({}, {}),
--:   is_ending = Function({}, { Boolean }),
--:   finish = Function({}, {}),
--:   open_list = Function({ finders.Listed }, { Optional(finders.Finder) }),
--:   open = Function({ String, String }, {}),
--:   front = Function({}, { Optional(String) }),
--:   confirm = Function({ confirms.Asked }, {}),
--:   small = Function({ String }, { Optional(palettes.Small) }),
--:   search = looking.Look,
--:   searched_folders = Function({}, { List(String) }),
--: }
-- key: everything.keeping's, of the file or folder.
--: Recent = { key = String, is_folder = Boolean }

local KIND = "folders.folder.Folder"
-- The delay between a change and saving it (ms). Typed text is saved immediately.
local KEEP_MS = 1000

local function nothing() end
local MOST_RECENT = 30
-- When the program starts, how long each window waits for the previous one (ms).
local PATIENCE_MS = 300
-- How often, and after how long, a new window is asked again for its place.
-- How far a reopened window is moved from one that covers its place: about the height of a title bar (logical pixels).
local TITLE_BAR = 32
local PLACE_TRIES, PLACE_AGAIN_MS = 10, 50
-- How long another program may take to say where something is from. What it gives itself may take longer.
local ANSWER_MS = 1000
-- What the program has just closed, such as the search window, fades out for this long on some desktops, and would be in a picture of the screen (as in everything.eyedropper).
local FADED_MS = 200
-- Where a file is from, as browsers, wget and curl write it down (freedesktop.org, CommonExtendedAttributes).
-- The delay until a message says that something is being opened, and the interval for repeating it, because messages in windows disappear by themselves (ms).
local LOADING_MS, AGAIN_MS = 600, 4000

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

local function name_of(path) return path:match("([^/]+)/*$") or path end
--: is_function(name_of, { String }, { String })

-- Identifies a thing in the saved state.
local function key_of(at)
	--: is(at, String)
	return disk.path_of(at) or at:match("^[^#]*") or at
end
--: is_function(key_of, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local reach, all, recent, is_due, is_ending, opening = o.reach, {}, {}, false, false, 0
	--: is(all, List(Own)); is(recent, List(Recent)); is(opening, Number)
	-- not_shown: things that couldn't be opened this time, for example because a disk isn't connected. They're kept for the next start.
	local not_shown, left = {}, {} --: is(not_shown, List(Json)); is(left, List(Json))
	-- waiting: things that don't have their window yet, by index in `left`. leaving: closed windows whose last changes aren't finished yet, by number. put_away: the ones that the user has closed.
	local waiting, leaving, put_away = {}, {}, {} --: is(waiting, Map(Number, Json)); is(leaving, Map(Number, Json)); is(put_away, Set(Number))
	-- The text in the command palette, if it's open.
	local finding = nil --: is(finding, Optional(String))
	local finder = nil --: is(finder, Optional(finders.Finder))
	local use_state, slot_state = {}, {}
	-- As in the table `desktop` of the settings: whether a key of the desktop calls up the search window, and whether the program stays when its last window closes. Both are off until the person turns them on.
	-- drops: whether what is dropped where no window is opens here (everything.drop_surface). Off as well, as it takes clicks.
	local has_key, stays, drops = false, false, false --: is(has_key, Boolean); is(stays, Boolean); is(drops, Boolean)
	-- Whether they have been told that what they copy is remembered.
	local knows_copies, introduction = false, nil --: is(knows_copies, Boolean); is(introduction, Optional(String))
	-- What was picked in the search window, by the text that was typed for it.
	local chosen_state = sources.no_choices()
	--: is(use_state, usages.State); is(slot_state, slots.State)

	-- Saved state ---------------------------------------------------------------------------------------------

	-- What lasts beyond a run has each thing as its key, so that it's the same thing after another program moved it. Without it, a thing is kept as its address.
	local kept = o.keeping or require("everything.keeping").new({})
	-- Where a kept thing is by now, as its address, after a look at whether it's still where it was.
	local function at_now(key)
		--: is(key, String)
		kept.look(key)
		return kept.at(key)
	end
	--: is_function(at_now, { String }, { String })
	local function kept_visits(was)
		--: is(was, Optional(Json))
		return require("everything.kept_places").visits(visits.new(was), kept)
	end
	--: is_function(kept_visits, { Optional(Json) }, { visits.Visits })
	local function recent_path(one)
		--: is(one, Recent)
		return disk.path_of(kept.at(one.key))
	end
	--: is_function(recent_path, { Recent }, { Optional(String) })
	-- A window's state as it's written, with the key of its thing where its address is. The state of a window that isn't open stays so, as its thing can be moved meanwhile.
	local function with_at(state, at_of)
		--: is(state, Json); is(at_of, Function({ String }, { String }))
		if type(state) ~= "table" or state.is ~= "object" or type(state.fields.at) ~= "string" then return state end
		local fields = {} --: is(fields, Map(String, Json))
		for name, one in pairs(state.fields) do fields[name] = one end
		fields.at = at_of(values.text(state.fields.at))
		return { is = "object", fields = fields }
	end
	--: is_function(with_at, { Json, Function({ String }, { String }) }, { Json })
	local saved = o.journal:load()
	attempt(function()
		if saved == nil then return true end
		local f = values.fields(saved)
		if f.windows ~= nil then left = values.items(f.windows) end
		if f.finding ~= nil then finding = values.text(f.finding) end

		if f.knows_copies ~= nil then knows_copies = values.boolean(f.knows_copies) end
		if f.recent ~= nil then
			for _, one in ipairs(values.items(f.recent)) do
				local r = values.fields(one)
				-- path: from before things were kept by their keys.
				recent[#recent + 1] = { key = r.key ~= nil and values.text(r.key) or kept.key(disk.at_of(reach, values.text(r.path))), is_folder = values.boolean(r.is_folder) }
			end
		end
		if f.use ~= nil then
			for name, one in pairs(values.fields(f.use)) do
				local c, uses = values.fields(one), {} --: is(uses, Map(String, usages.Use))
				for id, use in pairs(values.fields(c.uses)) do
					local u = values.fields(use)
					uses[id] = { weight = values.number(u.weight), at = values.number(u.at) }
				end
				use_state[name] = { clock = values.number(c.clock), uses = uses }
			end
		end
		if f.chosen ~= nil then
			local function uses_of(one)
				--: is(one, Optional(Json))
				local c, uses = values.fields(one), {} --: is(uses, Map(String, sources.Use))
				for id, use in pairs(values.fields(c.uses)) do
					local u = values.fields(use)
					uses[id] = { weight = values.number(u.weight), at = values.number(u.at) }
				end
				return { clock = values.number(c.clock), uses = uses }
			end
			--: is_function(uses_of, { Optional(Json) }, { sources.Uses })
			local c = values.fields(f.chosen)
			-- A list, as the order says which text goes first once there are too many.
			for _, one in ipairs(values.items(c.typed)) do
				local t = values.fields(one)
				local text = values.text(t.text)
				chosen_state.typed[text] = uses_of(t.uses)
				chosen_state.order[#chosen_state.order + 1] = text
			end
			chosen_state.all = uses_of(c.all)
		end
		if f.slots ~= nil then
			for name, one in pairs(values.fields(f.slots)) do
				local s, ids, placed = values.fields(one), {}, {} --: is(ids, Map(Number, String)); is(placed, Set(String))
				for slot, id in pairs(values.fields(s.ids)) do
					local at = tonumber(slot)
					-- Actions that no longer exist lose their slot.
					if at and o.shipped.people[values.text(id)] then ids[at] = values.text(id) end
				end
				for _, id in ipairs(values.items(s.placed)) do placed[values.text(id)] = true end
				slot_state[name] = { ids = ids, placed = placed, began = s.began ~= nil and values.text(s.began) or nil }
			end
		end
		if f.settings ~= nil then o.settings.restore(f.settings) end
		return true
	end)

	local save_soon = nil --: is(save_soon, Optional(Function({}, {})))
	local done_in = require("everything.kept_places").written(written.new({ journal = o.journal, saved = type(saved) == "table" and saved.is == "object" and saved.fields.written or nil, unix_time = o.unix_time, now_ms = o.now_ms, wake = o.wake, changed = function() if save_soon then save_soon() end end, trouble = function(why)
		o.log("Unsaved changes can't be backed up: " .. why)
		for _, one in ipairs(all) do one.say("Can't back up unsaved changes: " .. why .. ". Save the file to keep them.") end
	end }), kept, function(path) return disk.at_of(reach, path) end, disk.path_of)
	-- Its entries have a key where their address was.
	local closed = recently_closed.new({ saved = type(saved) == "table" and saved.is == "object" and saved.fields.closed or nil, unix_time = o.unix_time })
	closed.moved(function(at)
		local key = not require("everything.keeping").is_key(at) and kept.key(at)
		if key and key ~= at then return key, nil end
		return nil, nil
	end)
	-- Windows, by id, that end without the person having closed them for good or bad: what they showed is answered, or they open anew.
	local is_passing = {} --: is(is_passing, Set(Number))
	-- Those that are shown in a part of another window (open_inside); whether their state is in done_in.
	local insides = {} --: is(insides, Map(Own, Boolean))
	-- done(): it's on the disk, or failed.
	-- What a tab's state says about its window (everything.tabs), once there are tabs.
	local tab_state = function(_, out) return out end --: is(tab_state, Function({ Own, Json }, { Json }))
	local take_as = function(_) return nil end --: is(take_as, Function({ selections.Given }, { Optional(String) }))
	local take_tabs = function(_, _) end --: is(take_tabs, Function({ selections.Given, Own }, {}))
	local end_tabs = function(_) end --: is(end_tabs, Function({ List(Own) }, {}))
	local put_out = function(_, _, _) end --: is(put_out, Function({ String, Own, Optional(presentations.Spot) }, {}))
	local function keep(done)
		--: is(done, Function({}, {}))
		local open, lines, use, placed_in = {}, {}, {}, {}
		--: is(open, List(Json)); is(lines, List(Json)); is(use, Map(String, Json)); is(placed_in, Map(String, Json))
		for i, one in ipairs(all) do open[i] = tab_state(one, one.out()) end
		local function written_out()
			for i, one in ipairs(open) do open[i] = with_at(one, kept.key) end
		end
		--: is_function(written_out, {}, {})
		for one in pairs(insides) do
			local key, is_elsewhere = key_of(one.thing.at), false
			for _, other in ipairs(all) do is_elsewhere = is_elsewhere or one.is_shared() and other.is_shared() and key_of(other.thing.at) == key end
			if not is_elsewhere then
				insides[one] = true
				done_in.stands(key, one.out(), one.is_unsaved())
			end
		end
		local numbers = {} --: is(numbers, List(Number))
		for number in pairs(leaving) do numbers[#numbers + 1] = number end
		table.sort(numbers)
		for _, number in ipairs(numbers) do open[#open + 1] = leaving[number] end
		for i in ipairs(left) do open[#open + 1] = waiting[i] end
		for _, one in ipairs(not_shown) do open[#open + 1] = one end
		written_out()
		for i, one in ipairs(recent) do lines[i] = object({ key = one.key, is_folder = one.is_folder }) end
		for name, context in pairs(use_state) do
			local uses = {} --: is(uses, Map(String, Json))
			for id, one in pairs(context.uses) do uses[id] = object({ weight = one.weight, at = one.at }) end
			use[name] = object({ clock = context.clock, uses = object(uses) })
		end
		for name, own in pairs(slot_state) do
			local ids, placed = {}, {} --: is(ids, Map(String, Json)); is(placed, List(Json))
			for slot, id in pairs(own.ids) do ids[tostring(slot)] = id end
			for id in pairs(own.placed) do placed[#placed + 1] = id end
			placed_in[name] = object({ ids = object(ids), placed = { is = "list", items = placed }, began = own.began or "" })
		end

		local function uses_out(own)
			--: is(own, sources.Uses)
			local uses = {} --: is(uses, Map(String, Json))
			for id, one in pairs(own.uses) do uses[id] = object({ weight = one.weight, at = one.at }) end
			return object({ clock = own.clock, uses = object(uses) })
		end
		--: is_function(uses_out, { sources.Uses }, { Json })
		local typed = {} --: is(typed, List(Json))
		for _, text in ipairs(chosen_state.order) do
			local own = chosen_state.typed[text]
			if own then typed[#typed + 1] = object({ text = text, uses = uses_out(own) }) end
		end
		if not is_ending then finding = finder and finder.words() end
		o.journal:keep(object({ settings = o.settings.out(), finding = finding, knows_copies = knows_copies, written = done_in.out(), closed = closed.out(), windows = { is = "list", items = open }, recent = { is = "list", items = lines }, use = object(use), chosen = object({ typed = { is = "list", items = typed }, all = uses_out(chosen_state.all) }), slots = object(placed_in) }), done)
	end
	-- At logout, windows are told to end, and what changed in the last second would be lost.
	local hold_ending = o.hold_ending or function() end
	local function keep_now()
		if not is_due then return end
		is_due = false
		keep(function() hold_ending(is_due) end)
	end
	local function save()
		if is_due or is_ending then return end
		is_due = true
		hold_ending(true)
		o.wake(keep_now, o.now_ms() + KEEP_MS)
	end
	-- What they have to know about the clipboard history has been shown.
	local function introduced()
		knows_copies, introduction = true, nil
		save()
	end
	save_soon = save
	o.settings.changed(save)
	local usage = usages.new(use_state, save)
	local chosen = sources.chosen(chosen_state, save)
	local by_use = slots.new({ is_apart = function(id)
		local person = o.shipped.people[id]
		return person ~= nil and person.is_apart == true
	end, group = function(id)
		local person = o.shipped.people[id]
		return person and person.slot_group
	end, count = markings.SLOTS, usage = usage, state = slot_state, changed = save })
	-- Those who have this table look into it each time, so it stays the same one when the settings change.
	local bound = bindings.bind(o.shipped.bindings, {}, nil)
	o.settings.follow(function(settings)
		local own_keys, own_pointer = settings.key_bindings.value, settings.pointer_bindings.value
		local new = bindings.bind(key_setting.with_own(o.shipped.bindings, key_setting.named(own_keys, own_pointer), function(id) return o.shipped.people[key_setting.action_of(id)] ~= nil end), own_keys, own_pointer)
		bound.by_press, bound.by_id, bound.in_text, bound.held, bound.with_key = new.by_press, new.by_id, new.in_text, new.held, new.with_key
		typing.bind(own_keys)
		return {}
	end)
	local windows = o.present(bound)
	local key_setter = nil --: is(key_setter, Optional(key_setting.Setter))

	-- Open things ------------------------------------------------------------------------------------------------

	local function remember(at, is_folder)
		--: is(at, String)
		--: is(is_folder, Boolean)
		if not disk.path_of(at) then return end
		local key = kept.key(at)
		for i, one in ipairs(recent) do
			if one.key == key then
				table.remove(recent, i)
				break
			end
		end
		table.insert(recent, 1, { key = key, is_folder = is_folder })
		if #recent > MOST_RECENT then table.remove(recent) end
		save()
	end
	-- The new path of something that was at `path`, after `from` was renamed to `to`; nil if it isn't affected.
	local function after(path, from, to)
		--: is(path, String); is(from, String); is(to, String)
		if path == from then return to end
		return path:sub(1, #from + 1) == from .. "/" and to .. path:sub(#from + 1) or nil
	end
	--: is_function(after, { String, String, String }, { Optional(String) })
	local open_place = o.open_place
	local here = files_here({ between = open_place and require("everything.files_between")({ reach = reach, folder = o.folder, place = open_place }) or nil, copy = o.copy, reach = reach, folder = o.folder, trash = o.trash, open_inside = o.open_inside, room = o.room, wake = o.wake, now_ms = o.now_ms, packing = o.packing })
	-- Files for other programs with what things in an archive are, which have no path (docs/archives.md): each is unpacked once for the version of the archive that it's in.
	local function files_of(things, told)
		--: is(things, List(Thing)); is(told, Function({ Optional(List(String)) }, {}))
		local paths = {} --: is(paths, List(String))
		local function go_on(i)
			--: is(i, Number)
			local one = things[i]
			if not one then return told(paths) end
			local place = disk.inside_of(thing.place(one.at)) and o.given_place(hash.hex(hash.sha256(one.seen)):sub(1, 24))
			if not place then return told(nil) end
			local path = place .. "/" .. one.name
			paths[i] = path
			if o.kind(path) then return go_on(i + 1) end
			local running = here.copy(one, disk.folder_at(reach, place), one.name, function(why)
				if why then
					o.log("Can't unpack “" .. one.name .. "” for another program: " .. why)
					return told(nil)
				end
				go_on(i + 1)
			end)
			if not running then told(nil) end
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(files_of, { List(Thing), Function({ Optional(List(String)) }, {}) }, {})
	local tools = { now_ms = o.now_ms, wake = o.wake, unix_time = o.unix_time } --: is(tools, manys.Tools)
	local many = { of = manys.of, whole = function(list, told) return manys.whole(list, tools, told) end } --: is(many, way.Manys)
	local move_all = o.move_all
	-- Shows a window's thing again where it is by now (travel's again), going through the folder it was opened from where that is by now. after(at) -> the new address of what has moved, or nil.
	-- nil until there is travel.
	local again_at = nil --: is(again_at, Optional(Function({ Own, Function({ String }, { Optional(String), Optional(String) }) }, {})))
	-- A file or folder, with all that is in it, is at another address: this program moved it, or another one did and it was found again (everything.keeping). Whatever keeps
	-- a thing by its key needs nothing here; this is for what shows a thing, and for what is kept by path because people write it so (the settings).
	local function after_move(from_at, to_at)
		--: is(from_at, String); is(to_at, String)
		local from, to = disk.path_of(from_at), disk.path_of(to_at)
		if not from or not to then return end
		local elsewhere = {} --: is(elsewhere, List(Own))
		for _, one in ipairs(all) do
			local path = disk.path_of(one.thing.at)
			local now = path and after(path, from, to)
			if now then
				one.moved(now == to and to_at or disk.at_of(reach, now), name_of(now))
				elsewhere[#elsewhere + 1] = one
			end
			if path and from:match("^(.*)/") == path and to:match("^(.*)/") == path then one.renamed(name_of(from), name_of(to)) end
		end
		o.shelf.moved(from, to, after)
		local function moved_to(at)
			--: is(at, String)
			local path = disk.path_of(at)
			local now = path and after(path, from, to)
			if now then return now == to and to_at or disk.at_of(reach, now), name_of(now) end
			return nil, nil
		end
		--: is_function(moved_to, { String }, { Optional(String), Optional(String) })
		local trouble = o.look.changes.moved(function(path) return after(path, from, to) end)
		if trouble then o.log("The settings of " .. from .. " can't be changed: " .. trouble) end
		-- Only once everything that is kept by the address has the new one, as the new view asks for it there.
		local show_again = again_at
		if show_again then for _, one in ipairs(elsewhere) do show_again(one, moved_to) end end
		save()
	end
	--: is_function(after_move, { String, String }, {})
	kept.follow(function(moves)
		for _, one in ipairs(moves) do
			local to = one.to
			if to then after_move(one.from, to) end
		end
	end)
	local work = doing.new({ many = many, move_all = move_all and function(from_at, to_at, items, told)
		local from, to = disk.path_of(from_at), disk.path_of(to_at)
		if not from or not to then return told({}, "Moving several items at once isn't supported here.") end
		move_all(from, to, items, told)
	end or nil, path_of = disk.path_of, files = here, reach = reach, types = o.types, is_wanted = function(name)
		local person = o.shipped.people[name]
		return person ~= nil and person.of_interface == true
	end, moved = function(from_at, to_at)
		kept.moved(from_at, to_at)
		after_move(from_at, to_at)
	end, changed = function(folder_at)
		local path = disk.path_of(folder_at)
		for _, one in ipairs(all) do if disk.path_of(one.thing.at) == path then one.looked() end end
	end, another = function(at)
		local path = disk.path_of(at)
		local folder = path and path:match("^(.*)/")
		for _, one in ipairs(all) do
			local own = disk.path_of(one.thing.at)
			if own and (own == path or own == (folder == "" and "/" or folder)) then one.looked() end
		end
	end })

	local texts = texts_at.new({ folder = o.folder, written = done_in, now_ms = o.now_ms, at_of = function(path) return disk.at_of(reach, path) end, windows = function()
		local out = {} --: is(out, Map(String, texts_at.Open))
		for _, one in ipairs(all) do
			local path = disk.path_of(one.thing.at)
			-- Of several windows with one file, one where it's a text.
			if path and (not out[path] or one.text()) then out[path] = { field = one.text, is_unsaved = one.is_unsaved, save = one.save } end
		end
		return out
	end })
	-- Until all windows of the last run are open again. What is asked for before start() waits, too.
	local program, is_starting = nil, true --: is(program, Optional(thing_windows.Program)); is(is_starting, Boolean)
	local function notice(text, clicked)
		--: is(text, String); is(clicked, Optional(Function({}, {})))
		local close, why = notices.open({ seen = function() return o.look.seen(nil, nil) end, bindings = bound, windows = o.windows, person = o.person, now_ms = o.now_ms, wake = o.wake, log = o.log }, text, clicked)
		if why then o.log(why) end
		return close
	end
	--: is_function(notice, { String, Optional(Function({}, {})) }, { Optional(Function({}, {})) })

	-- For things that take long to open, such as remote files, or the first picture while a virus scanner checks the program. The message is shown in the front window, or in its own if there is none.
	local slow, said_in, close_notice = {}, nil, nil --: is(slow, List(String)); is(said_in, Optional(Own)); is(close_notice, Optional(Function({}, {})))
	-- How many questions are open (everything.confirm). The notice in a window of its own would lie on one that the opening itself asks, such as for a password.
	local open_questions = 0
	local function tell_slow()
		local first, front, close = slow[1], all[#all], close_notice
		if close and (not first or front or open_questions > 0) then
			close()
			close_notice = nil
		end
		if not first or is_ending then
			if said_in then said_in.say("") end
			said_in = nil
			return
		end
		local text = #slow == 1 and "Opening “" .. first .. "”…" or "Opening " .. #slow .. " items…"
		if front then
			front.say(text)
			said_in = front
			o.wake(tell_slow, o.now_ms() + AGAIN_MS)
		elseif not close_notice and open_questions == 0 then close_notice = notice(text, nil) end
	end
	--: is_function(tell_slow, {}, {})
	-- Returns a function to call once it's open or has failed.
	local function loading(name)
		--: is(name, String)
		local is_over, is_slow = false, false
		o.wake(function()
			if is_over then return end
			slow[#slow + 1], is_slow = name, true
			tell_slow()
		end, o.now_ms() + LOADING_MS)
		return function()
			is_over = true
			if not is_slow then return end
			for i, one in ipairs(slow) do if one == name then table.remove(slow, i) break end end
			tell_slow()
		end
	end
	--: is_function(loading, { String }, { Function({}, {}) })

	-- as: the id of a Way with `asked`, or nil (see thing_window.open).
	-- How many windows were opened so far, including those that are closed.
	local opened_count = 0
	-- The desktop knows a new window only after a moment. If it decides the sizes itself, as for tiled windows, nothing is changed.
	local function put_next_to(by, new)
		--: is(by, Own); is(new, Own)
		local tries = 0
		local go = function() end --: is(go, Function({}, {}))
		local function again()
			tries = tries + 1
			if tries < PLACE_TRIES then o.wake(go, o.now_ms() + PLACE_AGAIN_MS) end
		end
		go = function()
			by.reshape(function(from)
				new.reshape(function(room)
					local wide, high = by.size()
					local w, h = new.size()
					-- Without the positions, both rooms begin at 0. A new window is usually placed in the middle, over the other one.
					if from.x == 0 and from.y == 0 and room.x == 0 and room.y == 0 then
						new.is_over()
						return nil
					end
					local box, is_over = next_to(room, { x = room.x - from.x, y = room.y - from.y, w = wide, h = high }, w, h)
					if is_over then new.is_over() end
					return box
				end, again)
				return nil
			end, again)
		end
		go()
	end
	--: is_function(put_next_to, { Own, Own }, {})
	local function through_of(saved)
		--: is(saved, Json)
		local path = attempt(function() return values.text(values.fields(saved).through) end)
		return path
	end
	--: is_function(through_of, { Json }, { Optional(String) })
	-- spot: where a new window should be. is_again: also if there's a window with it. Those of the last run are opened as they were, so with `before` it's the same.
	-- Windows, by id, whose things were permanently deleted, so nothing may be kept of them.
	local is_deleted = {} --: is(is_deleted, Map(Number, Boolean))
	local function find_thing(at, name, told)
		--: is(at, String); is(name, String); is(told, Function({ Optional(Thing), String }, {}))
		reach.find(at, function(found)
			if found.is ~= "done" then return told(nil, name .. ": " .. results.why(found)) end
			local one = thing.read(o.types, found.value.type, found.value.value)
			if not one then return told(nil, "Can't open “" .. name .. "”.") end
			if one.type == thing.LINK then return told(nil, "Can't open “" .. name .. "”: the link's target “" .. values.text(one.value.leads_to) .. "” doesn't exist.") end
			-- The result includes the available functions, but its address or name can be missing.
			local own = { at = thing.place(at), seen = found.value.at, type = one.type, name = one.name ~= "" and one.name or name, value = one.value, can = one.can } --: is(own, Thing)
			told(own, "")
		end)
	end
	--: is_function(find_thing, { String, String, Function({ Optional(Thing), String }, {}) }, {})
	-- The folder at a path of this computer, as a thing to be shown.
	local function find_folder(path, say, opened)
		--: is(path, String); is(say, Function({ String }, {})); is(opened, Function({ Thing }, {}))
		find_thing(disk.at_of(reach, path), path:match("([^/]+)/*$") or path, function(place, why)
			if not place then return say(why) end
			opened(place)
		end)
	end
	--: is_function(find_folder, { String, Function({ String }, {}), Function({ Thing }, {}) }, {})
	-- A thing that stands for a place, such as a drive (disks.drive_rows), is opened as that place -> whether it's such a thing. Its open_place tells the path of the folder,
	-- after making it reachable; one that is locked has unlock_place, which takes the passphrase that ask(label, got) gets from the person (nil: nobody can be asked here).
	-- opened(place): the folder, to be shown; say(why): it couldn't be.
	local function lead(one, ask, say, opened)
		--: is(one, Thing); is(ask, Optional(Function({ String, Function({ String }, {}) }, {}))); is(say, Function({ String }, {})); is(opened, Function({ Thing }, {}))
		local can_open, can_unlock = one.can.open_place == true, one.can.unlock_place == true
		if not can_open and not can_unlock then return false end
		-- Without a version: what can be done with it is another thing after each step.
		local at = thing.place(one.at)
		local function open()
			reach.call(at, "open_place", nil, function(result)
				if result.is ~= "done" then return say(results.why(result)) end
				local path = result.value.value
				if type(path) ~= "string" then return say("Can't open “" .. one.name .. "”.") end
				find_folder(path, say, opened)
			end)
		end
		--: is_function(open, {}, {})
		if can_open then
			open()
			return true
		end
		if not ask then
			say("Can't open “" .. one.name .. "”: it's locked. Unlock it in “Drives”.")
			return true
		end
		ask("Passphrase for “" .. one.name .. "”", function(secret)
			reach.call(at, "unlock_place", secret, function(result)
				if result.is ~= "done" then return say(results.why(result)) end
				open()
			end)
		end)
		return true
	end
	--: is_function(lead, { Thing, Optional(Function({ String, Function({ String }, {}) }, {})), Function({ String }, {}), Function({ Thing }, {}) }, { Boolean })
	-- What was done in a view that is closed now. all: the windows without this one.
	local function keep_closed(own, out, is_unsaved, is_wanted)
		--: is(own, Own); is(out, Json); is(is_unsaved, Boolean); is(is_wanted, Boolean)
		local key, is_elsewhere = key_of(own.thing.at), false
		for _, one in ipairs(all) do is_elsewhere = is_elsewhere or one ~= own and one.is_shared() and key_of(one.thing.at) == key end
		-- The next window of the file isn't for comparing.
		if own.against then
			local rest = {} --: is(rest, Map(String, Json))
			for name, one in pairs(values.fields(out)) do if name ~= "against" then rest[name] = one end end
			out = object(rest)
		end
		if own.as or is_deleted[own.id] then -- Nothing of it is kept.
		elseif not own.is_shared() then done_in.left(key, out, is_unsaved, is_wanted)
		-- What isn't saved is still in the other window.
		elseif not is_elsewhere then done_in.closed(key, out, is_unsaved, is_wanted) end
	end
	--: is_function(keep_closed, { Own, Json, Boolean, Boolean }, {})
	-- For a view that uses a thing without opening it (everything.way).
	local function key_inside(at) return key_of(o.target_of(o.shelf.real_at(at))) end
	--: is_function(key_inside, { String }, { String })
	local function kept_view(at)
		--: is(at, String)
		local was = done_in.before(key_inside(at))
		return type(was) == "table" and was.is == "object" and was.fields.view or nil
	end
	--: is_function(kept_view, { String }, { Optional(Json) })
	local function keep_view(at, view)
		--: is(at, String); is(view, Json)
		local key = key_inside(at)
		if done_in.is_unsaved(key) then return end
		for _, one in ipairs(all) do if key_of(one.thing.at) == key then return end end
		for one in pairs(insides) do if key_of(one.thing.at) == key then return end end
		local was, new = done_in.before(key), {} --: is(new, Map(String, Json))
		if type(was) == "table" and was.is == "object" then for name, value in pairs(was.fields) do new[name] = value end else new = {} end
		new.view = view
		done_in.closed(key, object(new), false, true)
	end
	--: is_function(keep_view, { String, Json }, {})
	-- It isn't one of `all`: it's restored with what it's in, if at all, and what counts windows doesn't count it.
	local function open_inside(one, windows, told)
		--: is(one, Thing); is(windows, presentations.Presentation); is(told, Function({ Optional(Own), String }, {}))
		local at, now = o.target_of(o.shelf.real_at(one.at)), program
		-- At the address that a window of the file has, the one by its path: a file on a board is reached through its vault, and a text is the same in two views only if they have the same address (everything.open_text).
		local path = disk.path_of(at)
		if path then at = disk.at_of(reach, path) end
		find_thing(at, one.name, function(found, why)
			if not found or not now or is_ending then return told(nil, why) end
			local was = done_in.before(key_of(at))
			thing_windows.open(now, found, was, function(own, trouble)
				if own and was then done_in.took(key_of(at)) end
				if own then insides[own] = false end
				told(own, trouble)
			end, nil, nil, { windows = windows, gone = function(own, _, out, is_unsaved, is_wanted)
				if insides[own] then done_in.took(key_of(own.thing.at)) end
				insides[own] = nil
				keep_closed(own, out, is_unsaved, is_wanted)
				return false
			end, left = nothing, restored = nothing, came_forward = nothing })
		end)
	end
	--: is_function(open_inside, { Thing, presentations.Presentation, Function({ Optional(Own), String }, {}) }, {})
	-- The everything.stepping of folders that have no window, or none any more. Required here, as this function is at LuaJIT's limit of 60 upvalues.
	local places = require("everything.folder_steps").places({ list = function(at, before, told) o.list(at, before, told) end, clock = o.clock, follow = o.follow, at_of = function(path) return disk.at_of(reach, path) end, seen = function(id, path) return o.look.seen(id, o.shown(path)) end })
	-- into: the presentation that shows it, instead of a window of its own (Own.again_here)
	-- onto: the window it was dropped on. The end of a drag gives no window the keyboard: one that shows it already only comes forward, and nothing happens if that is `onto` itself.
	-- wanted.apart: with `into`: only what is shown as a place (Own.is_place) is shown there. Anything else opens as without `before`, `is_again` and `into`: a window that shows it already comes forward;
	--   otherwise it's shown in apart.into, or in a window of its own, and apart.opened(its window) is called. apart.saved is filled in here.
	local function open_at(at, name, before, told, as, spot, is_again, into, onto, wanted)
		--: is(wanted, Optional(thing_windows.Wanted))
		local apart = wanted and wanted.apart
		--: is(onto, Optional(Own))
		--: is(into, Optional(presentations.Presentation))
		--: is(is_again, Optional(Boolean))
		--: is(spot, Optional(presentations.Spot))
		--: is(as, Optional(String))
		--: is(at, String); is(name, String)
		--: is(before, Optional(Json))
		--: is(told, Function({ Optional(Own), String }, {}))
		at = o.shelf.real_at(at)
		-- A web address is the browser's to show, wherever it's opened from.
		if links.is_web(at) then
			local open_link = o.open_link
			if not open_link then return told(nil, "Can't open “" .. name .. "”: no browser can be asked here.") end
			open_link(at:sub(1, 2) == "//" and "https:" .. at or at, function(why) notice(why, nil) end)
			return told(nil, "")
		end
		-- So saving never replaces a link by a file.
		local asked_path = disk.path_of(at)
		at = o.target_of(at)
		local path = disk.path_of(at)
		local through = asked_path ~= path and asked_path or nil
		for _, one in ipairs(all) do
			if path and (apart and not one.is_place() or not is_again and not before) and one.as == as and not one.against and disk.path_of(one.thing.at) == path then
				one.through = through
				if onto then
					if one ~= onto then one.come_forward() end
					return told(one, "")
				end
				one.come_forward()
				if wanted and wanted.view then one.show_as(wanted.view) end
				-- Hyprland and sway only mark it as urgent then.
				one.go_to()
				return told(one, "")
			end
		end
		if is_ending then
			-- With `before`, the caller keeps the state.
			if not before then
				local fields = { at = at } --: is(fields, Map(String, Json))
				if as then fields.as = as end
				not_shown[#not_shown + 1] = object(fields)
			end
			return told(nil, "")
		end
		-- Its state from the last run if it couldn't be opened at the start, or from when its window was closed, and whether it's the latter.
		local function kept_state()
			for _, one in ipairs(not_shown) do
				local there = attempt(function() return values.text(values.fields(one).at) end)
				if path and there and values.fields(one).as == as and values.fields(one).against == nil and disk.path_of(kept.at(there)) == path then return one, false end
			end
			if as then return nil, false end
			local put_away = done_in.before(key_of(at))
			return put_away, put_away ~= nil
		end
		--: is_function(kept_state, {}, { Optional(Json), Boolean })
		local was, is_put_away = before, false --: is(was, Optional(Json)); is(is_put_away, Boolean)
		if was == nil then was, is_put_away = kept_state() end
		local own_was, own_put_away = nil, false --: is(own_was, Optional(Json)); is(own_put_away, Boolean)
		if apart then own_was, own_put_away = kept_state() end
		opening = opening + 1
		local loaded = loading(name)
		local function finish(own, why)
			--: is(own, Optional(Own)); is(why, String)
			opening = opening - 1
			loaded()
			if own then
				local is_apart = apart ~= nil and not own.is_place()
				local given, had = before, was
				if is_apart then given, had, is_put_away = nil, own_was, own_put_away end
				local from = given and values.fields(given).steps
				if given then own.visits = kept_visits(values.fields(given).visits) end
				if from ~= nil then own.hand(places.read(from)) end
				if through then own.through = through elseif had then own.through = through_of(had) end
				if is_put_away then done_in.took(key_of(at)) end
				if not given and not as then closed.returned(kept.key_at(at) or thing.place(at)) end
				all[#all + 1] = own
				opened_count = opened_count + 1
				for i, one in ipairs(not_shown) do if one == had then table.remove(not_shown, i) break end end
				save()
				remember(own.thing.at, own.folder() ~= nil)
				local opened = apart and apart.opened
				if is_apart and opened then opened(own) end
			else o.log(why) end
			told(own, why)
		end
		--: is_function(finish, { Optional(Own), String }, {})
		find_thing(at, name, function(one, why)
			local now = program
			if not one or not now then return finish(nil, why) end
			local asked = wanted --: is(asked, Optional(thing_windows.Wanted))
			if wanted and apart then asked = { view = wanted.view, views = wanted.views, apart = { saved = own_was, into = apart.into, opened = nil } } end
			thing_windows.open(now, one, was, finish, as, spot, nil, into, asked)
		end)
	end
	--: is_function(open_at, { String, String, Optional(Json), Function({ Optional(Own), String }, {}), Optional(String), Optional(presentations.Spot), Optional(Boolean), Optional(presentations.Presentation), Optional(Own), Optional(thing_windows.Wanted) }, {})

	local find_for_tab = function(own) end --: is(find_for_tab, Function({ Own }, {}))
	-- Required here, as this function is at LuaJIT's limit of 60 upvalues.
	local tab_groups = require("everything.tabs").new({ open = function(at, name, state, into, told, wanted, spot) open_at(at, name, state, told, nil, spot, true, into, nil, wanted) end, stands = o.stands, find = function(own) find_for_tab(own) end,
		own_of = function(id)
			for _, one in ipairs(all) do if one.id == id then return one end end
			return nil
		end, takes = function(given) return take_as(given) end, take = function(given, onto) take_tabs(given, onto) end,
		quietly = function(own) is_passing[own.id] = true end, put_out = function(text, own, spot) put_out(text, own, spot) end, changed = save, now_ms = o.now_ms, opens_in = function(one, as_place)
			local now = o.settings.now().tabs
			return (as_place or thing.part(o.types, one, KIND)) and now.open_folder_in.value or now.open_file_in.value
		end })
	tab_state, end_tabs = tab_groups.state, tab_groups.ending
	-- The trash as a place (everything.trash_place), once what it asks with is there.
	local trash_place = nil --: is(trash_place, Optional(trash_places.TrashPlace))
	-- Asked for here, as this function has as many of the file's modules as LuaJIT lets it use.
	local TRASH = require("everything.trash_place").PLACE
	local on_disk = require("everything.travel_disk")
	local travel = travels.new({ visits = kept_visits, is_place = function(at) return at == TRASH or require("everything.list_kinds").places[at] == true or require("everything.saved_searches").is_at(at) or on_disk.is_place(at) end, parent_of = function(at)
		return on_disk.parent_of(reach, at, function(inside)
			if trash_place then return trash_place.above(inside) end
			return nil, ""
		end)
	end, types = o.types, open = function(at, name, state, into, told, from, wanted)
		-- It takes the place among the tabs that the one before it has.
		local slot = tab_groups.hold(from)
		local apart, asked = wanted and wanted.apart, wanted --: is(asked, Optional(thing_windows.Wanted))
		if wanted and apart then
			local beside = apart.into
			asked = { view = wanted.view, views = wanted.views, apart = { saved = nil, into = beside, opened = function(new) if beside then tab_groups.join(new, from, nil) end end } }
		end
		open_at(at, name, state, function(new, why)
			if new and not (apart and not new.is_place()) then tab_groups.take(slot, new) end
			told(new, why)
		end, nil, nil, true, into, nil, asked)
	end, before = function(at) return done_in.before(key_of(at)) end, took = function(at) done_in.took(key_of(at)) end, quietly = function(own, is_quiet) is_passing[own.id] = is_quiet or nil end, steps_of = places.read, is_alone = function(own) return tab_groups.tabbing.list(own) == nil end })

	-- Opens a closed window again, as it was.
	-- Its state, but beside a window of the same size that has its place, so that both are seen.
	local function in_free_place(state)
		--: is(state, Json)
		local fields = {} --: is(fields, Map(String, Json))
		for name, one in pairs(values.fields(state)) do fields[name] = one end
		local place = placed.read(fields.place)
		if not place then return state end
		local taken = {} --: is(taken, List(placed.Place))
		for _, one in ipairs(all) do
			local its = placed.read(values.fields(one.out()).place)
			if its and its.screen == place.screen and its.workspace == place.workspace and math.abs(its.w - place.w) <= 1 and math.abs(its.h - place.h) <= 1 then taken[#taken + 1] = its end
		end
		local is_free = false
		while not is_free do
			is_free = true
			for _, its in ipairs(taken) do
				if math.abs(its.x - place.x) <= 1 and math.abs(its.y - place.y) <= 1 then
					place.x, place.y, is_free = place.x + TITLE_BAR, place.y + TITLE_BAR, false
				end
			end
		end
		fields.place = placed.out(place)
		return object(fields)
	end
	--: is_function(in_free_place, { Json }, { Json })
	local function reopen(entry)
		--: is(entry, recently_closed.Entry)
		closed.take(entry)
		local at = at_now(entry.at)
		local path = disk.path_of(at)
		if kept.is_missing(entry.at) or path and o.kind(path) == nil then
			save()
			return notice("Can't reopen “" .. entry.name .. "”: the file no longer exists.", nil)
		end
		if at == shelves.PLACE then for _, one in ipairs(all) do if one.thing.at == at then
			one.come_forward()
			return one.go_to()
		end end end
		-- A tab comes back into its window, if that is still there.
		tab_groups.restoring(entry.state, function(into)
			open_at(at, path and name_of(path) or entry.name, into and entry.state or in_free_place(entry.state), function(own, trouble)
				tab_groups.restored(entry.state, own, into ~= nil)
				if own then
					if not entry.as then done_in.took(key_of(own.thing.at)) end
					if into then tab_groups.tabbing.show(own) end
				else
					notice(trouble ~= "" and trouble or "Can't reopen “" .. entry.name .. "”.", nil)
				end
			end, entry.as, nil, true, into)
		end)
	end
	--: is_function(reopen, { recently_closed.Entry }, {})
	local function reopen_last()
		local last = closed.all()[1]
		if not last then return nil end
		return { name = last.name, run = function() reopen(last) end }
	end
	--: is_function(reopen_last, {}, { Optional(recently_closed.Last) })

	-- The shelf opens anew each time, so that it's on the workspace that the person is on, where they may be dragging something just now.
	local reopening, shelf_token, shows_shelf = nil, nil, false --: is(reopening, Optional(Number)); is(shelf_token, Optional(String)); is(shows_shelf, Boolean)
	local function show_shelf(token)
		--: is(token, Optional(String))
		shelf_token = token or shelf_token
		for _, one in ipairs(all) do
			if one.thing.at == shelves.PLACE then
				reopening = one.id
				is_passing[one.id] = true
				return one.close()
			end
		end
		-- As it was, but not where it was: its place includes the workspace.
		local before = done_in.before(shelves.PLACE)
		local fields = {} --: is(fields, Map(String, Json))
		if before then for name, one in pairs(values.fields(before)) do if name ~= "place" then fields[name] = one end end end
		fields.at = shelves.PLACE
		open_at(shelves.PLACE, shelves.TITLE, object(fields), function(own, why)
			local by = shelf_token
			shelf_token = nil
			if own and by then
				o.windows:in_name_of(by)
				own.come_forward()
			elseif not own then o.log(why) end
		end)
	end
	--: is_function(show_shelf, { Optional(String) }, {})

	-- Pasting and dropping ------------------------------------------------------------------------------------------

	-- Without a target folder: saves it in the folder for such things (own) and opens it in a window.
	local function own_folder(told)
		--: is(told, Function({ Optional(String), String }, {}))
		local path, why = o.own()
		if not path then return told(nil, why or "") end
		told(disk.folder_at(reach, path), "")
	end
	--: is_function(own_folder, { Function({ Optional(String), String }, {}) }, {})
	local pasted = pasting.new({ stays = o.shelf.stays, many = many, download = o.download, reach = reach, types = o.types, work = work, key = function(at)
		at = o.shelf.real_at(at)
		return disk.path_of(at) or at
	end, cancel_key = function() return bindings.shown(bound, "cancel") end, busy = function(by) opening = opening + by end, log = o.log, wake = o.wake, now_ms = o.now_ms, own_folder = own_folder, open = function(at, name, told, spot, onto) open_at(at, name, nil, told, nil, spot, nil, nil, onto) end })
	local add, copy = pasted.add, pasted.copy
	local dropping_here = dropping.new({ keys = o.shipped.drops, can_link = true, holds = o.shelf.holds, trashes = function(at) return at == TRASH end })
	local function small_of(path, told)
		--: is(path, String); is(told, Function({ way.Small }, {}))
		local at, ask = disk.at_of(reach, path), nothing --: is(ask, Function({}, {}))
		local reader = changes.reader(function() o.wake(ask, o.now_ms()) end)
		ask = function()
			local small = changes.reading(reader, function() return o.smalls.small_at(at) end)
			if small then told(small) end
		end
		ask()
		return function()
			o.wake(ask, nil)
			changes.forget(reader)
		end
	end
	--: is_function(small_of, { String, Function({ way.Small }, {}) }, { Function({}, {}) })
	local held = helds.new({ small_at = small_of, small = o.smalls.of_bytes, most_bytes = function() return o.settings.now().max_drag_preview_megabytes.value * 1000000 end, now_ms = o.now_ms, wake = o.wake })
	-- is_read: called once `given` isn't needed any more.
	-- spot: where what is opened should be.
	local function take(given, folder, from, is_read, spot, into)
		--: is(spot, Optional(presentations.Spot))
		--: is(into, Optional(Own))
		if into and given.types[handed.OWN] then
			return given.read(handed.OWN, function(text)
				given.done()
				local _, ats = handed.read(text or "")
				for _, at in ipairs(ats) do tab_groups.open_at(at, name_of(at), into) end
			end)
		end
		local does = dropping_here.verb(given, folder)
		given = held.of(given)
		--: is(given, selections.Given)
		--: is(folder, Optional(Thing))
		--: is(from, Optional(Own))
		--: is(is_read, Optional(Function({}, {})))
		local folder_at = folder and o.shelf.real(folder).seen
		if folder and o.shelf.holds(folder.at) then
			return o.shelf.take(given, function(change, why)
				if from then from.did(change, why) elseif why ~= "" then o.log(why) end
				if is_read then is_read() end
			end)
		end
		local many_ones, many_verb = manys.given(given.types)
		if many_ones and folder_at then
			given.done()
			pasted.put_list(many_ones, many_verb, folder_at, from, does)
			if is_read then is_read() end
			return
		end
		if given.types[handed.OWN] then
			opening = opening + 1
			return given.read(handed.OWN, function(text)
				given.done()
				if text and folder_at and given.types[shelves.MARK] then o.shelf.handed(text, does) end
				if text then pasted.put(text, folder_at, from, spot, does) end
				opening = opening - 1
				if is_read then is_read() end
			end)
		end
		opening = opening + 1
		taking.take(given, { is_there = function(path) return o.is_file(path) or o.kind(path) == "dir" end, later = function(fn) o.wake(fn, o.now_ms() + ANSWER_MS) end }, function(came, why)
			opening = opening - 1
			if is_read then is_read() end
			if why and from then from.say(why) end
			local stamp = o.date_text():gsub("T", " "):gsub(":", ".")
			local function told(change, trouble) if from then from.did(change, trouble) elseif trouble ~= "" then o.log(trouble) end end
			--: is(told, doing.Done)
			-- All of them are one step to undo.
			local found, left = {}, 0 --: is(found, List(Thing)); is(left, Number)
			for _, one in ipairs(came) do if one.path and folder_at then left = left + 1 end end
			for _, one in ipairs(came) do
				local path, bytes, text, link = one.path, one.bytes, one.text, one.link
				if path then
					local at = disk.at_of(reach, path)
					-- Without a target folder, a file is only opened where it is.
					if not folder_at and into then
						tab_groups.open_at(at, name_of(path), into)
						continue
					end
					if not folder_at then
						open_at(at, name_of(path), nil, function(_, trouble)
							if trouble ~= "" then if from then from.say(trouble) else o.log(trouble) end end
						end, nil, spot)
						continue
					end
					opening = opening + 1
					reach.find(at, function(result)
						opening, left = opening - 1, left - 1
						local there = result.is == "done" and thing.read(o.types, result.value.type, result.value.value) or nil
						if there then found[#found + 1] = { at = at, seen = result.is == "done" and result.value.at or at, type = there.type, name = name_of(path), value = there.value, can = there.can }
						else told(nil, name_of(path) .. ": " .. (result.is ~= "done" and results.why(result) or "can't read the file.")) end
						if left > 0 or #found == 0 then return end
						if does == "trash" then work.remove(found, told)
						elseif does == "move" then pasted.move(found, folder_at, from, told)
						elseif does == "link" then work.link(found, folder_at, told)
						else copy(found, folder_at, from, told) end
					end)
				elseif does == "trash" then continue
				elseif bytes then
					local source = one.from
					local name = naming.of_bytes(one.name, source, one.type) or "Image " .. stamp .. naming.ending(one.type)
					-- Without network access there's nothing to offer.
					local said = source and o.download and one.is_converted and "Pasted the browser's converted copy. “Download original” gets the original file." or nil
					add(name, bytes, folder_at, from, nil, said, source and origins.properties(source, one.is_converted == true) or nil, spot)
				elseif link then add(link_files.name(link, one.title), link_files.content(link), folder_at, from, nil, nil, nil, spot)
				elseif text then add("Text " .. stamp .. (one.type == "text/html" and ".html" or ".txt"), text, folder_at, from, nil, nil, nil, spot) end
			end
		end)
	end
	--: is_function(take, { selections.Given, Optional(Thing), Optional(Own), Optional(Function({}, {})), Optional(presentations.Spot), Optional(Own) }, {})
	take_tabs = function(given, onto) take(given, nil, onto, nil, nil, onto) end
	put_out = function(text, own, spot) pasted.put(text, nil, own, spot, nil) end

	local function takes(given)
		--: is(given, selections.Given)
		return given.types[handed.OWN] and handed.OWN or taking.type_of(given.types)
	end
	--: is_function(takes, { selections.Given }, { Optional(String) })
	take_as = takes

	-- Search ----------------------------------------------------------------------------------------------------------

	local function small_in_finder(at)
		--: is(at, String)
		local small = o.smalls.small_at(at)
		return small and { picture = small.picture, text = small.text } or nil
	end
	--: is_function(small_in_finder, { String }, { Optional(palettes.Small) })
	-- The folders to search: recently opened ones, and the one for pasted things. Folders inside another one of them are left out.
	local function roots()
		local paths, out = {}, {} --: is(paths, List(String)); is(out, List(looking.Root))
		local own = o.own()
		if own then paths[1] = own end
		for _, one in ipairs(recent) do
			local path = one.is_folder and recent_path(one)
			if path and o.kind(path) == "dir" then paths[#paths + 1] = path end
		end
		for i, path in ipairs(paths) do
			local is_inside = false
			for k, other in ipairs(paths) do is_inside = is_inside or k ~= i and (path:sub(1, #other + 1) == other .. "/" or path == other and k < i) end
			if not is_inside then out[#out + 1] = { at = disk.folder_at(reach, path), name = name_of(path), folder = o.folder(path), path = path } end
		end
		return out
	end
	--: is_function(roots, {}, { List(looking.Root) })
	local look = o.find(roots)
	local function short(path)
		--: is(path, String)
		return path:sub(1, #o.home + 1) == o.home .. "/" and "~" .. path:sub(#o.home + 1) or path
	end
	--: is_function(short, { String }, { String })
	-- base: the folder that ./ and ../ go from; nil: the home folder.
	local function complete(typed, told, base)
		--: is(typed, String)
		--: is(told, Function({ List(finders.Known) }, {}))
		--: is(base, Optional(String))
		-- A copied path often ends with a line break, which a field of one line has as a space: it's left out if nothing begins with the name that ends so.
		local bare, tell = typed:match("^(.-)%s+$"), told
		if bare then told = function(all) if #all > 0 then tell(all) else complete(bare, tell, base) end end end
		-- As it's pasted from elsewhere: in quotation marks, or as a file:// address.
		local quote = typed:match("^[\"']")
		if quote then typed = typed:sub(2):gsub(quote .. "$", "") end
		if typed:sub(1, 7) == "file://" then typed = percent.decoded(typed:sub(8)) end
		local from = base or o.home
		while typed:sub(1, 3) == "../" do typed, from = typed:sub(4), from:match("^(.+)/[^/]+$") or "/" end
		if typed:sub(1, 2) == "./" or from ~= (base or o.home) then typed = (from == "/" and "" or from) .. "/" .. typed:gsub("^%./", "") end
		local path = typed == "~" and o.home .. "/" or typed:sub(1, 2) == "~/" and o.home .. typed:sub(2) or typed
		local place, begins = path:match("^(.*/)([^/]*)$")
		if not place or not begins then return told({}) end
		if o.kind(place) ~= "dir" then return told({}) end
		local folder_at, out = disk.folder_at(reach, place == "/" and place or (place:gsub("/+$", ""))), {}
		--: is(out, List(finders.Known))
		if begins == "" and place ~= "/" then
			local own = place:gsub("/+$", "")
			out[1] = { at = disk.at_of(reach, own), name = name_of(own), is_folder = true, note = short(own) }
		end
		o.list(folder_at, nil, function(all)
			local names, wanted = {}, begins:lower() --: is(names, List(String))
			for _, name in ipairs(all and all.names or {}) do
				if name:lower():sub(1, #begins) == wanted and (begins:sub(1, 1) == "." or name:sub(1, 1) ~= ".") then names[#names + 1] = name end
			end
			table.sort(names, function(a, b) return a:lower() < b:lower() end)
			for _, name in ipairs(names) do
				local at = all and all.index[name]
				if all and at then out[#out + 1] = { at = thing.in_folder(reach, folder_at, name), name = name, is_folder = all.is_folder(at), note = short(place .. name) } end
			end
			told(out)
			-- What is hidden is only offered once its name is begun.
		end, begins ~= "")
	end
	--: is_function(complete, { String, Function({ List(finders.Known) }, {}), Optional(String) }, {})

	-- If all windows are on workspaces that aren't visible, the user is told, because otherwise the program would seem not to have started.
	-- The compositor can say it again for each window, as after it was restarted: the new message replaces the last one.
	local hidden_on, close_hidden = {}, nil --: is(hidden_on, Map(Number, String)); is(close_hidden, Optional(Function({}, {})))
	local function tell_hidden()
		if is_starting or is_ending or finder or #all == 0 then return end
		local names, is_named = {}, {} --: is(names, List(String)); is(is_named, Set(String))
		for _, one in ipairs(all) do
			local name = hidden_on[one.id]
			if not name then return end
			if not is_named[name] then names[#names + 1], is_named[name] = name, true end
		end
		table.sort(names, function(a, b) return (tonumber(a) or math.huge) < (tonumber(b) or math.huge) or tonumber(a) == tonumber(b) and a < b end)
		local many, last = #all, table.remove(names) or ""
		hidden_on = {}
		if close_hidden then close_hidden() end
		close_hidden = notice((many == 1 and "1 window" or many .. " windows") .. " restored on " .. (#names == 0 and "workspace " .. last or "workspaces " .. table.concat(names, ", ") .. " and " .. last), function()
				local front = all[#all]
				if front then front.go_to() end
			end)
	end
	--: is_function(tell_hidden, {}, {})
	local drop_surface = nil --: is(drop_surface, Optional(drop_surfaces.DropSurface))
	local function follow_drops()
		local surface = drop_surface
		if not drops then
			if surface then surface.close() end
			return
		end
		if not surface then
			surface = drop_surfaces.new({ windows = o.windows, person = o.person, stands = o.stands, seen = function() return o.look.seen(nil, nil) end, takes = takes, take = function(given, spot) take(given, nil, nil, nil, spot) end,
				problem = function(why) notice("Can't accept drops on the desktop: " .. why, nil) end, log = o.log, now_ms = o.now_ms, wake = o.wake })
			drop_surface = surface
		end
		surface.open()
	end
	-- Whether "Hide all windows" put the windows away (window.stands' set_hidden): they're open as before, and the desktop doesn't show them.
	local is_hidden = false
	local quit
	local function toggle_windows()
		local now, shown = not is_hidden, finder
		if now and shown then shown.close() end
		-- As when the app is started by this: its windows come back after it, and are to be seen.
		if now and #all == 0 then return end
		o.hiding.set(now, function(ok, why) if ok then is_hidden = now else notice((now and "Can't hide windows" or "Can't show windows") .. (why and ": " .. why or "") .. ".", nil) end end)
	end
	quit = function()
		if is_ending then return end
		-- A start restores the windows where they are, so they come back first.
		if is_hidden then
			return o.hiding.set(false, function()
				is_hidden = false
				if quit then quit() end
			end)
		end
		o.windows:tell_places()
		done_in.settle()
		o.settings.flush()
		keep(function() hold_ending(false) end)
		end_tabs(all)
		is_ending = true
		local now = finder
		if now then now.close() end
		if drop_surface then drop_surface.close() end
		for _, one in ipairs(all) do one.close() end
		-- The others, such as a notice or a question, would keep the program running.
		o.windows:close_all()
	end
	local has_newer = false
	local function restart()
		if o.versions then o.versions.restart() end
		quit()
	end
	-- Keys that the desktop gives: followed while the person wants any. is_new: the wish that they asked for just now ("find", or the id of an action), so they're told how it's pressed, or what to do if the desktop gives none.
	local key_running, find_anywhere = nil, nil --: is(key_running, Optional(results.Running)); is(find_anywhere, Optional(Function({}, {})))
	-- The actions that the person wants a key from anywhere for, besides search (desktop.global_shortcuts).
	local shortcuts = {} --: is(shortcuts, List(String))
	-- Does an action that needs no window. token: lets its window come to the front. Set below, where they are.
	-- asker: who gets its result, as `everything do` ends with it and prints it (everything.asked's EXIT). done(): other windows may open now.
	local act = function(id, args, token, asker, done) done() end --: is(act, Function({ String, String, Optional(String), asking.Asker, Function({}, {}) }, {}))
	-- Nobody waits for what a key starts: what went wrong is said here.
	local nobody = { input = function() return nil end, who = function() return nil end, known = function() end, gone = function() end, finish = function(_, why) if why ~= "" then notice(why, nil) end end } --: is(nobody, asking.Asker)
	local FIND = { name = "find", what = "Search files and actions", preferred = { key = "space", shift = false, ctrl = false, alt = false, super = true } } --: is(FIND, global_keys.Wish)
	local function follow_key(is_new)
		--: is(is_new, Optional(String))
		local anywhere, before = o.anywhere, key_running
		key_running = nil
		if before then before.stop() end
		if not anywhere or not has_key and #shortcuts == 0 then return end
		-- All at once: a desktop asks the person about them together.
		local wishes = {} --: is(wishes, List(global_keys.Wish))
		if has_key then wishes[1] = FIND end
		for _, id in ipairs(shortcuts) do
			local person = o.shipped.people[id]
			if person then wishes[#wishes + 1] = { name = id, what = person.label, preferred = o.shipped.anywhere[id] } else o.log("desktop.global_shortcuts: there is no action " .. id) end
		end
		local function hint()
			for _, wish in ipairs(wishes) do
				if wish.name == is_new then notice(anywhere.hint(wish.what, wish.name ~= FIND.name and wish.name or nil, wish.preferred), nil) end
			end
			is_new = nil
		end
		local keys = anywhere.keys
		if not keys then return hint() end
		if #wishes == 0 then return end
		key_running = keys().follow(wishes, { started = function() end, interrupted = function(why)
			--: is(why, String)
			o.log("No key from anywhere: " .. why)
			hint()
		end, heard = function(heard)
			local name = heard.wish.name
			if heard.is == "pressed" then
				if name ~= FIND.name then act(name, "", nil, nobody, nothing) elseif find_anywhere then find_anywhere() end
			-- Only the key that somebody turned on just now is told.
			elseif name ~= is_new then return
			elseif heard.how then
				notice("“" .. heard.wish.what .. "”: " .. heard.how .. " from anywhere.", nil)
				is_new = nil
			else hint() end
		end })
	end
	--: is_function(follow_key, { Optional(String) }, {})
	local function change(one)
		--: is(one, declared.Change)
		local why = o.settings.change({ one })
		if why then notice(why, nil) end
		return why == nil
	end
	--: is_function(change, { declared.Change }, { Boolean })
	key_setter = key_setting.new({ defaults = o.shipped.bindings, own = function() return o.settings.now().key_bindings.value end, bound = bound, name = function(id)
		local person = o.shipped.people[id]
		return person and person.label
	end, keep = function(id, keys) return change(o.settings.now().key_bindings.to(id, keys)) end })
	-- wants_key: the wish that they asked for here just now.
	local is_started, wants_key = false, nil --: is(wants_key, Optional(String))
	local function set_key(is_on)
		--: is(is_on, Boolean)
		wants_key = is_on and FIND.name or nil
		change(o.settings.now().desktop.global_search_shortcut.to(is_on))
		wants_key = nil
	end
	--: is_function(set_key, { Boolean }, {})
	-- Whether the desktop is asked for a key for this action.
	local function set_shortcut(id, is_on)
		--: is(id, String); is(is_on, Boolean)
		local ids = {} --: is(ids, List(String))
		for _, one in ipairs(shortcuts) do if one ~= id then ids[#ids + 1] = one end end
		if is_on then ids[#ids + 1] = id end
		wants_key = is_on and id or nil
		change(o.settings.now().desktop.global_shortcuts.to(ids))
		wants_key = nil
	end
	--: is_function(set_shortcut, { String, Boolean }, {})
	o.settings.follow(function(settings)
		local own = settings.desktop
		local key, dropped, wanted = own.global_search_shortcut.value, own.accept_drops_on_desktop.value, own.global_shortcuts.value
		local is_other_key, is_other_drops = key ~= has_key or table.concat(wanted, "\n") ~= table.concat(shortcuts, "\n"), dropped ~= drops
		has_key, drops, stays, shortcuts = key, dropped, own.keep_running_without_windows.value, wanted
		if is_started and is_other_key then follow_key(wants_key) end
		if is_started and is_other_drops then follow_drops() end
		return {}
	end)
	-- A picture of all screens, as a draft in a window of its own (docs/capture.md).
	local is_capturing = false
	-- So many actions that were asked for from outside haven't told yet that windows may open.
	local acting = 0
	-- The path of the folder that the last draft was saved into. Not its address: that is of the folder as it was then, and it has changed by what was saved.
	local last_place = nil --: is(last_place, Optional(String))
	-- Opens a draft, behind which the windows of the last run are restored first if they aren't yet: set below.
	local open_new = function(at, name, said) end --: is(open_new, Function({ String, String, Optional(String) }, {}))
	local function is_draft(at)
		--: is(at, String)
		local path = disk.path_of(at)
		return path ~= nil and path:sub(1, #o.drafts_path + 1) == o.drafts_path .. "/"
	end
	--: is_function(is_draft, { String }, { Boolean })
	-- What another program asks about, and what forgets a window's unsaved changes: both set below.
	local forget_window = function(own) end --: is(forget_window, Function({ Own }, {}))
	local open_for_ask = function(path, token, types) end --: is(open_for_ask, Function({ String, Optional(String), Boolean }, {}))
	-- Which program's asks the notifications are about: set below.
	local tell_asks = function() end --: is(tell_asks, Function({}, {}))
	local asked_now = asking.new({ path_of = disk.path_of, read_file = o.read_file, place_text = short, forget = function(own) forget_window(own) end, write_out = function(from, to)
		local bytes, why = o.read_file(from)
		local write = o.write_file
		if not bytes or not write then return why or "it can't be written here" end
		local trouble = write(to, bytes)
		if trouble then return trouble end
		o.drop_draft(from)
		return nil
	end, changed = function()
		for _, own in ipairs(all) do own.ask_changed() end
		tell_asks()
	end, unix_time = o.unix_time, now_ms = o.now_ms, wake = o.wake })
	local function window_of(ask)
		--: is(ask, asking.Ask)
		for _, one in ipairs(all) do if disk.path_of(one.thing.at) == ask.path then return one end end
		return nil
	end
	--: is_function(window_of, { asking.Ask }, { Optional(Own) })
	-- Brings the window of something that waits for the person; with "waits" for closing, there may be none.
	local function go_to_ask(ask)
		--: is(ask, asking.Ask)
		local own = window_of(ask)
		if not own then return open_for_ask(ask.path, nil, false) end
		own.come_forward()
		-- Hyprland and sway only mark it as urgent then.
		own.go_to()
	end
	--: is_function(go_to_ask, { asking.Ask }, {})
	-- What waits for the person (docs/asking.md), the oldest first, as rows of a list: those that the words fit, by the name, by who asks or by the question.
	local function waiting_rows(typed)
		--: is(typed, String)
		local out, now = {}, o.unix_time() --: is(out, List(palettes.Item))
		for _, ask in ipairs(asked_now.list()) do
			local says, question = asked_now.says(ask), ask.how.question
			if finders.matches(ask.name, typed) or finders.matches(says, typed) or question and finders.matches(question, typed) then
				local minutes = math.floor((now - ask.since) / 60)
				local since = minutes < 1 and "just now" or minutes < 60 and minutes .. " min ago" or math.floor(minutes / 60) .. " h ago"
				local own = window_of(ask)
				-- The key of its thing, as the row of its window has it: in the search both are one row, this one.
				out[#out + 1] = { replaces = true, key = own and own.thing.at or ask.path, label = ask.name, words = says .. " " .. (question or ""), note = says .. (question and ": " .. question or "") .. " · " .. since, hint = nil,
					run = function() go_to_ask(ask) end }
			end
		end
		return out
	end
	--: is_function(waiting_rows, { String }, { List(palettes.Item) })
	local show_waiting = function() end --: is(show_waiting, Function({}, {}))
	local notifier = o.notifier
	local ask_notices = notifier and require("everything.ask_notices").new({ notifier = notifier, list = asked_now.list, says = asked_now.says, open = go_to_ask, now_ms = o.now_ms, wake = o.wake }) or nil
	if ask_notices then tell_asks = ask_notices.follow end
	-- hear: instead of opening it: hear(its address, its name), or hear(nil, why there is none), where "" is that the person refused.
	local function capture_screen(done, hear)
		--: is(done, Function({}, {})); is(hear, Optional(Function({ Optional(String), String }, {})))
		local take = o.capture_screen
		if not take or is_capturing or is_ending then
			if hear then hear(nil, not take and "The screen can't be captured here." or is_ending and "Everything is quitting." or "A screenshot is being taken already.") end
			return done()
		end
		is_capturing = true
		local function failed(why)
			--: is(why, String)
			is_capturing = false
			if hear then hear(nil, "Can't take a screenshot: " .. why) else notice("Can't take a screenshot: " .. why, nil) end
			done()
		end
		local function go()
			take(function(content, why, said)
				if not content then
					if why then return failed(why) end
					is_capturing = false
					if hear then hear(nil, "") end
					return done()
				end
				local path, trouble = o.drafts()
				if not path then return failed(trouble or "there is no folder for it") end
				local name = "Screenshot " .. o.date_text():gsub("T", " "):gsub(":", ".") .. ".png"
				work.add(name, content, disk.folder_at(reach, path), function(change, no, at)
					if not change then return failed(no) end
					local _, own_name = thing.place_of(at)
					is_capturing = false
					if hear then
						if said then notice(said, nil) end
						hear(at, own_name or name)
					else open_new(at, own_name or name, said) end
					done()
				end)
			end)
		end
		-- The search window that this was chosen in must not be in the picture.
		local before = finder
		finder = nil
		if not before then return go() end
		before.close()
		o.wake(go, o.now_ms() + FADED_MS)
	end
	-- What can be done without any window, besides the source "program": id and what it does.
	local function general_actions()
		local out = {} --: is(out, List(General))
		local function add(id, run)
			--: is(id, String); is(run, Function({}, {}))
			out[#out + 1] = { id = id, run = run }
		end
		--: is_function(add, { String, Function({}, {}) }, {})
		local function say(text)
			--: is(text, String)
			notice(text, nil)
		end
		--: is_function(say, { String }, {})
		local last = reopen_last()
		if last then out[#out + 1] = { id = "reopen_closed", run = last.run, of = last.name } end
		-- Asked for with a start, it opens after the windows of the last run, in front of them.
		out[#out + 1] = { id = "shelf", run = function() show_shelf(nil) end, by = function(token) if is_starting then shows_shelf, shelf_token = true, token else show_shelf(token) end end }
		add("clipboard_history", o.copies.show)
		out[#out + 1] = { id = "hide_all_windows", run = toggle_windows, label = is_hidden and "Show all windows" or nil }
		add("waiting", function() show_waiting() end)
		if o.copy_color then add("pick_color", o.copy_color) end
		for _, one in ipairs(o.lists or {}) do out[#out + 1] = one end
		if o.capture_screen then out[#out + 1] = { id = "capture_screen", run = function() capture_screen(nothing, nil) end, first = function(done) capture_screen(done, nil) end } end
		-- `show` and `ask` (docs/asking.md): about a path, about what the asker had on its standard input, or about something new. The last two are drafts.
		local function ask_about(shows, given, token, asker, done)
			--: is(shows, Boolean); is(given, Map(String, Json)); is(token, Optional(String)); is(asker, asking.Asker); is(done, Function({}, {}))
			local function refuse(why)
				--: is(why, String)
				asker.finish(starts.EXIT.wrong, why)
				done()
			end
			--: is_function(refuse, { String }, {})
			local texts = {} --: is(texts, Map(String, String))
			for name, value in pairs(given) do
				local is_need = name == "thing" or name == "new" or name == "name" or name == "question" or not shows and (name == "returns" or name == "closing")
				if not is_need then return refuse("“" .. (shows and "show" or "ask") .. "” has no argument “" .. name .. "”.") end
				if type(value) ~= "string" then return refuse("“" .. name .. "” must be a string.") end
				texts[name] = value
			end
			local returns, closing, new, name = texts.returns or "path", texts.closing or "ends", texts.new or "text", texts.name
			if not asking.RETURNS[returns] then return refuse("“returns” is “path” or “content”.") end
			if not asking.CLOSING[closing] then return refuse("“closing” must be “ends”, “waits”, “accepts” or “gives up”.") end
			if name and (name == "" or name:find("/", 1, true)) then return refuse("“name” can't be empty or contain “/”.") end
			local how = { shows = shows, question = texts.question, returns = returns, closing = closing, is_new = false, writes_to = nil } --: is(how, asking.How)
			local function begin(path, called)
				--: is(path, String); is(called, String)
				local ask, why = asked_now.begin(path, called, how, asker)
				if not ask then return refuse(why or "") end
				-- Whoever asks may have written the file anew since it was last open, as `git commit` does: where the cursor was then is nowhere now. So it opens as if for the first time,
				-- unless something typed into it is still unsaved, which belongs where it was.
				local key = key_of(disk.at_of(reach, path))
				if not shows and not window_of(ask) and not done_in.is_unsaved(key) then done_in.forget(function(one) return one == key end) end
				-- Being asked is being asked to write, so it opens for that; what is only shown opens as usual.
				open_for_ask(path, token, not shows)
				done()
			end
			--: is_function(begin, { String, String }, {})
			local path = texts.thing
			if path and o.kind(path) then return begin(path, name_of(path)) end
			if path and (shows or o.kind(path:match("^(.+)/[^/]+$") or "/") ~= "dir") then return refuse("“" .. path .. "” doesn't exist.") end
			local function draft(called, content)
				--: is(called, String); is(content, String)
				local folder, trouble = o.drafts()
				if not folder then return refuse(trouble or "Can't create the drafts folder.") end
				-- The program doesn't end meanwhile, if this came as its last window closed.
				acting = acting + 1
				work.add(called, content, disk.folder_at(reach, folder), function(change, no, at)
					acting = acting - 1
					local there = change and disk.path_of(at)
					if not there then return refuse(no) end
					begin(there, name_of(there))
				end)
			end
			--: is_function(draft, { String, String }, {})
			-- As an editor does with a path where nothing is: an empty text, which is only written there when it's accepted.
			if path then
				how.writes_to = path
				return draft(name_of(path), "")
			end
			local input = asker.input()
			if input then return draft(name or "Untitled.txt", input) end
			how.is_new = true
			if new == "text" then return draft(name or "Untitled.txt", "") end
			if new == "picture" then
				local blank = o.blank_picture
				if not blank then return refuse("Can't create a new image here.") end
				return draft(name or "Untitled.png", blank())
			end
			if new ~= "screenshot" then return refuse("“new” is “text”, “picture” or “screenshot”.") end
			acting = acting + 1
			capture_screen(function() acting = acting - 1 end, function(at, said)
				local there = at and disk.path_of(at)
				-- The person refused it: that is their answer.
				if not there and said == "" then
					asker.finish(starts.EXIT.given_up, "")
					return done()
				end
				if not there then return refuse(said) end
				begin(there, said)
			end)
		end
		--: is_function(ask_about, { Boolean, Map(String, Json), Optional(String), asking.Asker, Function({}, {}) }, {})
		out[#out + 1] = { id = "ask", run = nothing, asked = function(given, token, asker, done) ask_about(false, given, token, asker, done) end }
		out[#out + 1] = { id = "show", run = nothing, asked = function(given, token, asker, done) ask_about(true, given, token, asker, done) end }
		local indexes, with, look = o.indexes, o.open_with, o.look
		if indexes then add("indexed_folders", function()
			local why = indexes.open(bound, nil)
			if why then say(why) end
		end) end
		add("edit_look", function()
			local path, why = o.settings_file()
			if path then open_at(disk.at_of(reach, path), name_of(path), nil, function(_, trouble) if trouble ~= "" then say(trouble) end end) else say(why) end
		end)
		local licenses = o.licenses
		if licenses then add("licenses", function() open_at(disk.at_of(reach, licenses), name_of(licenses), nil, function(_, trouble) if trouble ~= "" then say(trouble) end end) end) end
		if look.is_dark() then add("look_light", function() look.changes.by("light") end) else add("look_dark", function() look.changes.by("dark") end) end
		if look.changes.said() then add("look_desktop", function() look.changes.by(nil) end) end
		if with then
			local is_on = with.is_on()
			add(is_on and "not_open_with" or "open_with", function()
				local ok, why = with.set(not is_on)
				say(not ok and "Can't change the “Open with” menus: " .. (why or "") or is_on and "Removed from “Open with” menus" or "Added to “Open with” menus")
			end)
		end
		add("quit", quit)
		return out
	end
	--: is_function(general_actions, {}, { List(General) })
	act = function(id, args, token, asker, done)
		local finish = asker.finish
		for _, one in ipairs(general_actions()) do
			if one.id == id then
				local given, asked = {}, one.asked --: is(given, Map(String, Json))
				if args:find("%S") then
					local read = json.read_any(args)
					if type(read) ~= "table" or read.is ~= "object" then
						finish(starts.EXIT.wrong, "The arguments of “" .. id .. "” must be a JSON object.")
						return done()
					end
					given = read.fields
				end
				if asked then return asked(given, token, asker, done) end
				if next(given) ~= nil then
					finish(starts.EXIT.wrong, "“" .. id .. "” takes no arguments.")
					return done()
				end
				local first, by = one.first, one.by
				if not first then
					if by then by(token) else one.run() end
					finish(starts.EXIT.accepted, "")
					return done()
				end
				acting = acting + 1
				return first(function()
					acting = acting - 1
					finish(starts.EXIT.accepted, "")
					done()
				end)
			end
		end
		finish(starts.EXIT.wrong, "There is no action “" .. id .. "” that works without a window.")
		done()
	end
	local function open_finder(from, wants, words, picked, list, selects)
		--: is(from, Optional(Own)); is(wants, String); is(words, String); is(list, Optional(finders.Listed)); is(selects, Optional(Boolean))
		local here = from and disk.path_of(from.thing.at)
		local base = here and (o.kind(here) == "dir" and here or here:match("^(.+)/[^/]+$")) or nil --: is(base, Optional(String))
		--: is(picked, Function({ Optional(String) }, {}))
		local before = finder
		finder = nil
		if before then before.close() end
		local mine = nil --: is(mine, Optional(finders.Finder))
		local wants_folder = wants == "folder"

		-- What this search has listed, by the keys of its items.
		local found = {} --: is(found, Map(String, stepping.Known))
		-- among: the stepping through what was listed, for what was picked there; nil: a path was typed, and that names a folder.
		local function open_found(at, name, among)
			--: is(among, Optional(stepping.Stepping))
			local path = disk.path_of(at)
			-- A folder is a place itself.
			local steps = (not path or o.kind(path) ~= "dir") and (among or path and places.named(path)) or nil
			-- "Go to location": the window goes to the folder, or to what is shown as one. Any other file opens a window of its own.
			if selects and from and path then
				find_thing(at, name, function(one, trouble)
					if not one then return from.say(trouble) end
					if travel.into(one, from, false, steps) then return end
					open_at(at, name, nil, function(new, why)
						if new and steps then new.hand(steps) end
						if why ~= "" then from.say(why) end
					end)
				end)
				return
			end
			if wants == "tab" and from then return tab_groups.open_at(at, name, from, steps) end
			-- What the search finds opens from the window that asked as from a folder: a place goes on there, if the settings say so. One that has a window is gone to instead.
			local is_shown = false
			for _, one in ipairs(all) do is_shown = is_shown or path ~= nil and not one.as and not one.against and disk.path_of(one.thing.at) == path end
			if from and not list and not is_shown then
				local asked = from
				find_thing(at, name, function(one, trouble)
					if not one then return asked.say(trouble) end
					local where = tab_groups.tabbing.opens_in(one, false)
					local goes = where == "same_tab" or tab_groups.tabbing.opens_in(one, true) == "same_tab"
					if goes and travel.into(one, asked, where == "same_tab", steps, nil, where == "new_tab") then return end
					if where == "new_tab" then return tab_groups.open_at(at, name, asked, steps) end
					open_at(at, name, nil, function(new, why)
						if new and steps then new.hand(steps) end
						if why ~= "" then asked.say(why) end
					end)
				end)
				return
			end
			open_at(at, name, nil, function(new, trouble)
				if new and steps then new.hand(steps) end
				if trouble ~= "" and from then from.say(trouble) end
			end)
		end
		--: is_function(open_found, { String, String, Optional(stepping.Stepping) }, {})
		local function steps_found()
			local now = mine
			if not now then return nil end
			local items, is_cut = now.listed()
			local list = {} --: is(list, List(stepping.Known))
			for _, item in ipairs(items) do list[#list + 1] = found[item.key] end
			-- Required here, as this function is at LuaJIT's limit of 60 upvalues.
			return require("everything.stepping").fixed(list, function(there)
				local path = disk.path_of(there)
				return not path or o.kind(path) ~= nil
			end, is_cut)
		end
		--: is_function(steps_found, {}, { Optional(stepping.Stepping) })
		local function item_of(one, is_first)
			--: is(one, finders.Known); is(is_first, Boolean)
			-- Two sources can know the same file by different addresses.
			local key = disk.path_of(one.at) or one.at
			found[key] = { at = one.at, name = one.name }
			return { is_first = is_first, key = key, label = one.name, note = one.note, hint = nil, small = function() return small_in_finder(one.at) end, run = function()
				if wants_folder then return picked(one.at) end
				open_found(one.at, one.name, steps_found())
			end }
		end
		--: is_function(item_of, { finders.Known, Boolean }, { palettes.Item })
		-- Once the user has asked for contents, all searches until the palette closes include them.
		local reads_all = false --: is(reads_all, Boolean)
		local function always(id, ask)
			--: is(id, String); is(ask, sources.Ask)
			local said = o.shipped.sources[id]
			return { id = id, label = said and said.label or id, scope = said and said.scope or {}, asked = "always", is_at_once = id ~= "files", open = function(_) return { ask = ask }, nil end }
		end
		--: is_function(always, { String, sources.Ask }, { sources.Source })
		local searched = {} --: is(searched, List(sources.Source))
		if not wants_folder then
			searched[#searched + 1] = always("actions", function(typed, add, ended)
				local out, all = {}, nil --: is(out, List(sources.Entry)); is(all, Optional(List(palettes.Item)))
				if from then all = from.actions()
				else
					local general = {} --: is(general, List(palettes.Item))
					for _, one in ipairs(general_actions()) do
						local person = o.shipped.people[one.id]
						if person then general[#general + 1] = { key = "do " .. one.id, is_destructive = person.shows_danger, is_last = person.is_last, label = (one.label or person.label) .. (one.of and " “" .. one.of .. "”" or ""), words = person.words, note = person.about or "", hint = bindings.shown(bound, one.id), run = one.run } end
					end
					all = general
				end
				for _, one in ipairs(all or {}) do if finders.begins(one.label .. " " .. (one.words or ""), typed) then
					-- Before anything is typed, the actions stay in their order, which is by use; what is marked as last stays last.
					if typed == "" then one.is_first = not one.is_last else one.is_last = nil end
					local person = o.shipped.people[one.key:match("^do (.*)$") or ""]
					if typed ~= "" and person and person.is_apart then one.is_offer = true end
					out[#out + 1] = { item = one, fit = nil }
				end end
				add(out)
				ended()
				return nil
			end)
			searched[#searched + 1] = always("windows", function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				-- `all` has the last used one at the end. The one that this was called from is where the person is already.
				if typed:find("%S") then for i = #all, 1, -1 do
					local one = all[i]
					if one and one ~= from and finders.matches(one.thing.name, typed) then
						local path = disk.path_of(one.thing.at)
						-- The key of its thing, as rows of files have it: an open thing is one row, this one.
						out[#out + 1] = { item = { key = one.thing.at, label = one.thing.name, note = (path and short(path:match("^(.+)/[^/]+/*$") or "/") .. " · " or "") .. "Open window" .. (one.is_unsaved() and " · Unsaved" or ""), run = function()
							one.come_forward()
							one.go_to()
						end }, fit = nil }
					end
				end end
				add(out)
				ended()
				return nil
			end)
		end
		if not wants_folder then
			searched[#searched + 1] = always("closed", function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				for i, one in ipairs(closed.all()) do if finders.matches(one.name, typed) then
					local at = kept.at(one.at)
					local path = disk.path_of(at)
					local place = path and short(path:match("^(.+)/[^/]+/*$") or "/") .. " · " or ""
					local is_there = not kept.is_missing(one.at) and (not path or o.kind(path) ~= nil)
					out[#out + 1] = { item = { key = "closed " .. i, label = one.name, note = place .. (is_there and "Closed " or "No longer exists · Closed ") .. recently_closed.since(one, o.unix_time()), small = function() return is_there and small_in_finder(at) or nil end, run = function() reopen(one) end }, fit = nil }
				end end
				add(out)
				ended()
				return nil
			end)
			searched[#searched + 1] = always("waiting", function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				if typed:find("%S") then for _, one in ipairs(waiting_rows(typed)) do out[#out + 1] = { item = one, fit = nil } end end
				add(out)
				ended()
				return nil
			end)
			-- What was made here and has no place yet, such as a screenshot, and isn't in a window: it stays until somebody saves or deletes it (docs/capture.md).
			searched[#searched + 1] = always("drafts", function(typed, add, ended)
				if not typed:find("%S") or o.kind(o.drafts_path) ~= "dir" then
					ended()
					return nil
				end
				local folder_at, is_open = disk.folder_at(reach, o.drafts_path), {} --: is(is_open, Map(String, Boolean))
				for _, one in ipairs(all) do is_open[one.thing.at] = true end
				o.list(folder_at, nil, function(listed)
					local out = {} --: is(out, List(sources.Entry))
					for _, name in ipairs(listed and listed.names or {}) do
						local at = thing.in_folder(reach, folder_at, name)
						if not is_open[at] and finders.matches(name, typed) then
							out[#out + 1] = { item = { key = at, label = name, note = "Draft · Unsaved", run = function() open_at(at, name, nil, function(_, trouble) if trouble ~= "" then notice(trouble, nil) end end) end }, fit = nil }
						end
					end
					add(out)
					ended()
				end)
				return nil
			end)
			searched[#searched + 1] = always("program", function(typed, add, ended)
				local out = {} --: is(out, List(sources.Entry))
				local function offer(id, run)
					--: is(id, String); is(run, Function({}, {}))
					local person = o.shipped.people[id]
					if person and (typed ~= "" or not from) and finders.begins(person.label .. " " .. (person.words or ""), typed) then out[#out + 1] = { item = { is_first = typed == "" or nil, is_destructive = person.shows_danger, key = "do " .. id, label = person.label, words = person.words, note = "", run = run }, fit = nil } end
				end
				--: is_function(offer, { String, Function({}, {}) }, {})
				if o.anywhere then offer(has_key and "no_key_anywhere" or "key_anywhere", function() set_key(not has_key) end) end
				-- A key from anywhere for each action that proposes one. The ids of these two are the action's with "_key", and "no_" before it.
				if o.anywhere then
					local ids = {} --: is(ids, List(String))
					for _, one in ipairs(general_actions()) do if o.shipped.anywhere[one.id] then ids[#ids + 1] = one.id end end
					for _, id in ipairs(ids) do
						local is_on = false
						for _, one in ipairs(shortcuts) do is_on = is_on or one == id end
						offer(is_on and "no_" .. id .. "_key" or id .. "_key", function() set_shortcut(id, not is_on) end)
					end
				end
				if has_newer then offer("restart", restart) end
				offer(stays and "no_stay" or "stay", function()
					local is_on = not stays
					if change(o.settings.now().desktop.keep_running_without_windows.to(is_on)) then notice(is_on and "Everything keeps running without windows. “Quit” stops it." or "Everything quits when its last window closes.", nil) end
				end)
				offer(o.copies.is_on() and "clipboard_off" or "clipboard_on", function() o.copies.set_on(not o.copies.is_on()) end)
				if typed ~= "" then offer("clear_clipboard", o.copies.clear) end
				offer(drops and "no_drops" or "drops", function()
					local is_on = not drops
					if change(o.settings.now().desktop.accept_drops_on_desktop.to(is_on)) and is_on then notice("Files dropped on the desktop now open in Everything. Clicks on the desktop don't reach the wallpaper or desktop shell.\nTo turn off: “Stop accepting drops on the desktop”.", nil) end
				end)
				-- A folder of notes is named where it is shown.
				local notebooks, front = o.notebooks, all[#all]
				local folder = front and disk.path_of(front.thing.at)
				if notebooks and folder and o.kind(folder) == "dir" then
					local is_one = notebooks.has(folder)
					offer(is_one and "no_notes_here" or "notes_here", function()
						local why = notebooks.set(folder, not is_one)
						notice(why or (is_one and "Notes in “" .. short(folder) .. "” are no longer searched." or "Notes in “" .. short(folder) .. "” are now searched." .. (notebooks.has_texts(folder) and "" or "\nNames only. “Index this folder” adds their text.")), nil)
					end)
				end
				add(out)
				ended()
				return nil
			end)
		end
		searched[#searched + 1] = always("recent", function(typed, add, ended)
			local out = {} --: is(out, List(sources.Entry))
			for _, one in ipairs(recent) do
				local path = recent_path(one)
				if path and o.kind(path) and finders.matches(name_of(path), typed) and (one.is_folder or not wants_folder) then
					out[#out + 1] = { item = item_of({ at = disk.at_of(reach, path), name = name_of(path), is_folder = one.is_folder, note = short(path) }, typed == ""), fit = nil }
				end
			end
			if finders.begins("Home folder", typed) then out[#out + 1] = { item = item_of({ at = disk.at_of(reach, o.home), name = "Home folder", is_folder = true, note = "" }, typed == ""), fit = nil } end
			add(out)
			ended()
			return nil
		end)
		searched[#searched + 1] = always("files", function(typed, give, ended, again)
			if not typed:find("%S") then
				ended()
				return nil
			end
			return look(typed, function(found)
				local more = {} --: is(more, List(sources.Entry))
				for _, one in ipairs(found) do
					local is_folder = one.thing.type == "folders.folder.Subfolder"
					if is_folder or not wants_folder then
						more[#more + 1] = { item = item_of({ at = one.thing.at, name = one.thing.name, is_folder = is_folder, note = table.concat(one.places, " / ") .. (one.line and " · " .. one.line or "") }, false), fit = one.rank >= 4 and one.rank or nil }
					end
				end
				give(more)
			end, function(is_left_out)
				local name, offers = typed:match("^%s*(.-)%s*$") or typed, {} --: is(offers, List(sources.Entry))
				if not wants_folder then
					if is_left_out then
						offers[#offers + 1] = { item = { is_offer = true, stays = true, key = "contents", label = "Search file contents for “" .. name .. "”", note = "", hint = nil, small = nil, run = function()
							reads_all = true
							again()
						end }, fit = nil }
					end
					local searches = o.searches
					if searches and not searches.has(name) then
						offers[#offers + 1] = { item = { is_offer = true, key = "save search", label = "Save search “" .. name .. "”", note = "", hint = nil, small = nil, run = function()
							searches.save(name, function(change, why)
								if from then from.did(change, why) elseif why ~= "" then o.log(why) end
								if change then open_found(searches.at_of(name), name, nil) end
							end)
						end }, fit = nil }
					end
					offers[#offers + 1] = { item = { is_offer = true, key = "new text", label = "New text file “" .. name .. "”", note = "", hint = nil, small = nil, run = function() add((name:gsub("/", " ")) .. ".txt", "", nil, from, function(own) if own then own.begin_typing() end end) end }, fit = nil }
				end
				give(offers)
				ended()
			end, wants_folder and "names" or reads_all and "all" or "indexed")
		end)
		if not wants_folder then for _, one in ipairs(o.sources or {}) do searched[#searched + 1] = one end end
		local introduced_by = not list and not wants_folder and introduction or nil
		local lost = o.loses_changes() and thing_windows.LOSES or nil
		local message = lost and introduced_by and lost .. "\n" .. introduced_by or lost or introduced_by
		local function scopes()
			local out, has = {}, {} --: is(out, List(String)); is(has, Set(String))
			for _, source in ipairs(searched) do for _, word in ipairs(source.scope) do if not has[word] then out[#out + 1], has[word] = word, true end end end
			return out
		end
		--: is_function(scopes, {}, { List(String) })
		local conditions = not list and not wants_folder and o.conditions and o.conditions(scopes) or nil
		local new, why = finders.open({ conditions = conditions, keys = key_setter and { shown = function(id) return bindings.shown(bound, id) end, listen = key_setter.listen } or nil, message = message, list = list, show = windows.open_palette, wants = wants, words = words, quit = quit, reopen = reopen_last, picked = picked, sources = searched, chosen = chosen, wake = o.wake, selects = selects, complete = function(typed, told) complete(typed, told, base) end, open = function(at, name) open_found(at, name, nil) end, small = small_in_finder, seen = function() return o.look.seen(nil, nil) end, blank = o.shipped.blank, now_ms = o.now_ms,
			takes = takes, take = function(given, is_read) take(given, nil, nil, is_read) end, closed = function(lost)
				if finder == mine then finder = nil end
				if lost and not is_ending then
					keep(nothing)
					is_ending = true
				end
			end })
		mine, finder = new, new
		if not new then
			o.log(why or "there is no window")
			picked(nil)
		elseif introduced_by then introduced() end
		return new
	end
	--: is_function(open_finder, { Optional(Own), String, String, Function({ Optional(String) }, {}), Optional(finders.Listed), Optional(Boolean) }, { Optional(finders.Finder) })
	show_waiting = function()
		open_finder(nil, "all", "", function() end, { title = "Waiting for you", help = "Name, app or question", nothing = function(words) return words == "" and "No app is waiting for you" or "No results for “" .. words .. "”" end,
			ask = function(words, add)
				add(waiting_rows(words))
				return nil
			end })
	end
	local function find(from)
		--: is(from, Optional(Own))
		open_finder(from, "all", "", function() end, nil)
	end
	-- Called from outside the program's windows, the same key closes it again.
	find_anywhere = function()
		local now = finder
		if now then now.close() else find(nil) end
	end

	local function switch(from, is_same)
		--: is(from, Own); is(is_same, Boolean)
		local others, type_now = {}, from.way() --: is(others, List(Own))
		-- `all` has the last used one at the end.
		for i = #all, 1, -1 do
			local one = all[i]
			if one and one ~= from and (not is_same or one.way() == type_now) then others[#others + 1] = one end
		end
		if #others == 0 then return nil end
		return function()
			local out = {} --: is(out, List(open_windows.Window))
			for i, one in ipairs(others) do
				local path = disk.path_of(one.thing.at)
				out[i] = { id = one.id, at = one.thing.at, name = one.thing.name, folder = path and short(path:match("^(.+)/[^/]+/*$") or "/") or "", type = one.way() or "", is_unsaved = one.is_unsaved(), go_to = function()
					one.come_forward()
					-- Hyprland and sway only mark it as urgent then.
					one.go_to()
				end }
			end
			open_finder(from, "all", "", function() end, open_windows.listed(out, is_same and "Switch to another window of this type" or "Switch window", small_in_finder))
		end
	end
	--: is_function(switch, { Own, Boolean }, { Optional(Function({}, {})) })

	-- For a folder of the disk: its path in the search, selected, where a path is completed as it's typed and Enter goes there.
	local function go_to_location(from)
		--: is(from, Own)
		local path = disk.path_of(from.thing.at)
		if not path or o.kind(path) ~= "dir" then return nil end
		return function() open_finder(from, "all", (short(path):gsub("/*$", "/")), function() end, nil, true) end
	end
	--: is_function(go_to_location, { Own }, { Optional(Function({}, {})) })
	local function go_to_symbol(from)
		--: is(from, Own)
		local field = from.text()
		local list = field and symbols.listed(field, function(place) field:show_place(place) end)
		if not list then return nil end
		return function() open_finder(from, "all", "", function() end, list) end
	end
	--: is_function(go_to_symbol, { Own }, { Optional(Function({}, {})) })

	local function whole(list, told)
		--: is(list, List(Thing)); is(told, Function({ List(Thing) }, {}))
		return many.whole(list, told)
	end
	--: is(whole, shelves.Whole)
	-- The actions for a copy in the clipboard history, in addition to those for any file.
	local with_copies = { actions_of = function(all_of_them, tell, mover)
		local out = work.actions_of(all_of_them, tell, mover)
		-- What is in the trash keeps its name: the trash has noted where it was under the name that it has there.
		local place, is_trashed = trash_place, #all_of_them > 0
		for _, one in ipairs(all_of_them) do is_trashed = is_trashed and place ~= nil and place.is_in(one) end
		if is_trashed then
			for i = #out, 1, -1 do if (out[i] or { id = "" }).id == "rename" then table.remove(out, i) end end
		end
		for _, one in ipairs(o.copies.actions_of(all_of_them, tell)) do out[#out + 1] = one end
		for _, one in ipairs(o.shelf.actions_of(all_of_them, tell, whole)) do out[#out + 1] = one end
		for _, one in ipairs(o.properties and o.properties.actions_of(all_of_them, tell) or {}) do out[#out + 1] = one end
		for _, one in ipairs(o.started_extensions and o.started_extensions.extension_actions(all_of_them, tell) or {}) do out[#out + 1] = one end
		return out
	end, unpack = work.unpack, pack = work.pack, move = work.move, link = work.link, copy = work.copy, remove = work.remove, add = work.add, add_all = work.add_all, put_in_trash = work.put_in_trash, put_back = work.put_back, again = function(data) return o.started_extensions and o.started_extensions.change_kept(data) or work.again(data) end } --: is(with_copies, doing.Doing)

	local change_files = { copy = function(one, folder, told)
		local function done(change, why) told(change, why) end
		--: is(done, doing.Done)
		work.copy({ one }, disk.folder_at(reach, folder), done)
	end, remove = function(path, told)
		local function done(change, why) told(change, why) end
		--: is(done, doing.Done)
		local at = disk.at_of(reach, path)
		reach.find(at, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			local there = thing.read(o.types, found.value.type, found.value.value)
			if not there then return told(nil, "This type of item isn't supported.") end
			there.at, there.seen = thing.place(at), found.value.at
			work.remove({ there }, done)
		end)
	end } --: is(change_files, way.ChangeFiles)
	local share = o.share
	local deletes = nil --: is(deletes, Optional(deleting.Deleting))
	local function confirm(asked)
		--: is(asked, confirms.Asked)
		local closed = asked.closed
		open_questions = open_questions + 1
		tell_slow()
		local why = confirms.open({ now_ms = o.now_ms, seen = function() return o.look.seen(nil, nil) end, bindings = bound, windows = o.windows, person = o.person, log = o.log }, { field = asked.field, typed = asked.typed, is_destructive = asked.is_destructive, is_ready = asked.is_ready, question = asked.question, about = asked.about, yes = asked.yes, no = asked.no, run = asked.run, closed = function()
			open_questions = open_questions - 1
			if closed then closed() end
			tell_slow()
		end })
		if why then o.log(why) end
	end
	local indexes = o.indexes
	local function is_below(path, outer)
		--: is(path, String); is(outer, String)
		return path == outer or path:sub(1, #outer + 1) == outer .. "/"
	end
	-- The path on this computer's disk, or the address on another machine as people see it (folders.remote_address.shown).
	local function where_of(at)
		--: is(at, String)
		local remote = o.remote
		return disk.path_of(at) or remote and remote.shown(at) or nil
	end
	--: is_function(where_of, { String }, { Optional(String) })
	-- The folders on other machines that something is being deleted from, by their addresses as people see them. deleting takes them for paths.
	local far_folders = {} --: is(far_folders, Map(String, folders.Folder))
	-- The things there are gone for good: their windows close, and their unsaved changes, undo steps and place in the index go with them.
	local function gone(paths)
		--: is(paths, List(String))
		local function is_gone(path)
			--: is(path, String)
			for _, one in ipairs(paths) do if is_below(path, one) then return true end end
			return false
		end
		--: is_function(is_gone, { String }, { Boolean })
		local open = {} --: is(open, List(Own))
		for i, one in ipairs(all) do open[i] = one end
		for _, one in ipairs(open) do
			local path = where_of(one.thing.at)
			if path and is_gone(path) then
				is_deleted[one.id] = true
				one.close()
			end
		end
		done_in.forget(is_gone)
		closed.forget(function(key)
			local path = disk.path_of(kept.at(key))
			return path ~= nil and is_gone(path)
		end)
		for i = #recent, 1, -1 do
			local one = recent[i]
			local path = one and recent_path(one)
			if path and is_gone(path) then table.remove(recent, i) end
		end
		if indexes then for _, path in ipairs(paths) do indexes.folders.deleted(path) end end
		o.smalls.forget(paths)
		save()
	end
	--: is_function(gone, { List(String) }, {})
	deletes = deleting.new({ folder = function(path) return far_folders[path] or o.folder(path) end, trash = o.trash, file_system_of = o.file_system_of, confirm = confirm, shown = function(path) return short(o.shown(path)) end, count_unsaved = function(path)
		local found, count = {}, 0 --: is(found, Set(String))
		for _, key in ipairs(done_in.unsaved()) do if is_below(key, path) then found[key] = true end end
		for _, one in ipairs(all) do
			local own = disk.path_of(one.thing.at)
			-- Its window knows best.
			if own and is_below(own, path) then found[own] = one.is_unsaved() or nil end
		end
		for _ in pairs(found) do count = count + 1 end
		return count
	end, deleted = gone, busy = function(by) opening = opening + by end, cancel_key = function() return bindings.shown(bound, "cancel") end, now_ms = o.now_ms, wake = o.wake })
	trash_place = require("everything.trash_place").new({ trash = o.trash, reach = reach, kind = o.kind, make_folders = o.make_folders, find = find_thing, confirm = confirm, shown = function(path) return short(o.shown(path)) end, put_back = work.put_back, remove = work.remove,
		delete = function(items, from, as) if deletes then deletes.ask(items, from, as) end end })
	-- What somebody can do about the index of the folder at this path. say: beside the window that asks.
	local function indexing_of(path, say)
		--: is(path, String); is(say, Function({ String }, {}))
		if not indexes then return nil end
		local folders = indexes.folders
		local function open(pending)
			--: is(pending, Optional(String))
			local why = indexes.open(bound, pending)
			if why then say(why) end
		end
		--: is_function(open, { Optional(String) }, {})
		local own = { can_add = function() return folders.can_add(path) end, add = function()
			local offer = folders.offer(path)
			if not offer then return say("Can't index this folder.") end
			if offer.why then return open(path) end
			local why = folders.add(path, true)
			say(why or "Indexing this folder…")
		end, searched = function()
			if not folders.is_automatic() then return end
			local offer = folders.offer(path)
			if not offer or offer.why then return end
			say(folders.add(path, false) or "Indexing this folder…")
		end, info = function()
			local info = folders.info(path)
			return info and { said = info.said, is_done = info.is_done } or nil
		end, open = function() open(nil) end, recheck = function(done)
			local place = folders.place(path)
			if place then place.index.look_again(function(looked) if looked.is == "done" then done() else return end end) end
		end } --: is(own, way.Indexing)
		return own
	end
	--: is_function(indexing_of, { String, Function({ String }, {}) }, { Optional(way.Indexing) })
	-- What somebody means who searches in files while a file is open: the innermost folder around it that a window shows; or else the repository that it's in, or its own folder.
	local function folder_around(path)
		--: is(path, String)
		local best, folder = nil, path:match("^(.+)/[^/]*$") --: is(best, Optional(String))
		for _, one in ipairs(all) do
			local own = one.folder()
			local there = own and disk.path_of(own.at)
			if there and path:sub(1, #there + 1) == there .. "/" and #there > #(best or "") then best = there end
		end
		if best then return best end
		local at = folder
		while at do
			if o.kind(at .. "/.git") then return at end
			at = at:match("^(.+)/[^/]*$")
		end
		return folder
	end
	--: is_function(folder_around, { String }, { Optional(String) })
	-- Writes a new file and goes on with it in place of this window: with its place, view, texts and their undo steps. What is unsaved here is in the new file, so nothing of it stays with
	-- the original. taken(is_taken): whether own.out() leaves that out. The steps of the window itself, such as a rename, are about the original and don't go along.
	local function save_as(own, name, content, folder_at, taken, finished)
		--: is(own, Own); is(name, String); is(content, way.Content); is(folder_at, String); is(taken, Function({ Boolean }, {})); is(finished, Function({}, {}))
		opening = opening + 1
		local function failed(why)
			--: is(why, String)
			opening = opening - 1
			taken(false)
			own.say("Not saved: " .. why)
			finished()
		end
		--: is_function(failed, { String }, {})
		last_place = disk.path_of(folder_at) or last_place
		work.add(name, content, folder_at, function(change, why, at)
			if not change then return failed(why) end
			local from, to, is_elsewhere = own.thing.at, disk.path_of(at) and at or thing.place(at), false
			local _, new_name = thing.place_of(to)
			for _, one in ipairs(all) do is_elsewhere = is_elsewhere or one ~= own and one.is_shared() and key_of(one.thing.at) == key_of(from) end
			taken(true)
			done_in.settle()
			local state = {} --: is(state, Map(String, Json))
			for field, one in pairs(values.fields(own.out())) do if field ~= "done" and field ~= "undone" and field ~= "session" then state[field] = one end end
			state.at = to
			if own.is_shared() then for field, text in pairs(done_in.texts(key_of(from))) do done_in.adopt(key_of(to), field, text) end end
			open_at(to, new_name or name, object(state), function(new, trouble)
				if not new then return failed(trouble) end
				opening = opening - 1
				is_deleted[own.id], is_passing[own.id] = true, true
				own.close()
				if not is_elsewhere then done_in.forget(function(one) return one == key_of(from) end) end
				local draft = is_draft(from) and disk.path_of(from)
				if draft then
					o.drop_draft(draft)
					gone({ draft })
				end
				new.say("Saved as “" .. new.thing.name .. "”")
				finished()
			end, nil, nil, true)
		end)
	end
	--: is_function(save_as, { Own, String, way.Content, String, Function({ Boolean }, {}), Function({}, {}) }, {})
	local asking_folder = nil --: is(asking_folder, Optional(Own))
	forget_window = function(own)
		local key = key_of(own.thing.at)
		is_deleted[own.id] = true
		done_in.forget(function(one) return one == key end)
	end
	find_for_tab = function(own) open_finder(own, "tab", "", function() end, nil) end
	again_at = function(own, after)
		local steps, show = own.steps, travel.again
		local out = steps and steps.out
		local wrote = out and out()
		local had = wrote ~= nil and values.fields(wrote) or {} --: is(had, Map(String, Json))
		local at = had["at"]
		local now = type(at) == "string" and after(at) or nil
		if now then
			local fields = {} --: is(fields, Map(String, Json))
			for name, one in pairs(had) do fields[name] = one end
			fields.at = now
			own.hand(places.read(object(fields)))
		end
		if show then show(own) end
	end
	program = { travel = travel, steps_in = places.in_folder, tabs = tab_groups.tabbing, asking = asked_now.row, loses = o.loses_changes, closing = function(own, is_lost, go_on)
		-- A window that goes with the program or the desktop wasn't closed by the person: whoever asked hears that the program ended.
		if is_lost or is_ending then return go_on() end
		is_passing[own.id] = asked_now.row(own.thing.at) ~= nil or is_passing[own.id]
		-- The program doesn't end with its last window while an answer is being written.
		opening = opening + 1
		asked_now.closed(own, function()
			opening = opening - 1
			go_on()
		end)
	end, open_inside = open_inside, is_draft = is_draft, color_dialog = o.color_dialog, palette = o.palette, pick_color = o.pick_color, kept_view = kept_view, keep_view = keep_view, confirm = confirm, find_around = function(path, text, from)
		local folder = folder_around(path)
		if not folder then return end
		open_at(disk.at_of(reach, folder), name_of(folder), nil, function(own, trouble)
			if own then own.find_in_files(text) elseif trouble ~= "" then from.say(trouble) end
		end)
	end, indexing_of = indexing_of, change_files = change_files, files_at = function(at, say)
			local path = disk.path_of(at)
			return path and { indexing = indexing_of(path, say), path = path, texts = texts, open = function(which, place, told)
				open_at(disk.at_of(reach, which), name_of(which), nil, function(own, trouble)
					local field = own and own.go_to_text()
					if field and own then
						field:show_place(place)
						if told then told(field) end
						-- Not that it was open already.
						own.say("")
					end
					local front = all[#all]
					if trouble ~= "" and front then front.say(trouble) end
				end)
			end } or nil
		end, cut = pasted.cut, move = pasted.move, unpack = pasted.unpack, pack = o.packing and pasted.pack or nil, pack_formats = o.packing and o.packing.formats or nil, lead = lead, mount_image = o.mount_image and function(path, say, opened)
			local mount = o.mount_image
			if mount then mount(path, function(place, why) if place then find_folder(place, say, opened) else say(why) end end) end
		end or nil, held = held, restart = function() return has_newer and restart or nil end, origin_of = function(at)
			local path = disk.path_of(at)
			return path and o.origin_of and o.origin_of(path) or nil
		end, open_link = o.open_link, follow_link = function(from, address, say)
			if links.is_web(address) then
				if o.open_link then o.open_link(address:sub(1, 2) == "//" and "https:" .. address or address, say) end
				return
			end
			local own = links.own(address)
			if own then return open_at(own, own:match("([^/]*)$") or own, nil, function(_, trouble) if trouble ~= "" then say(trouble) end end) end
			local here = disk.path_of(from)
			local path = here and links.path(here, address)
			if not path then return say("Can't open link: " .. address) end
			if not o.kind(path) then return say("“" .. name_of(path) .. "” doesn't exist.") end
			open_at(disk.at_of(reach, path), name_of(path), nil, function(_, trouble) if trouble ~= "" then say(trouble) end end)
		end, download_from = pasted.download, stop_copying = function(own)
			local is_any = deletes ~= nil and deletes.stop(own)
			return pasted.stop_copying(own) or is_any
		end, delete = function(things, own)
			local items = {} --: is(items, List(deleting.Item))
			for _, one in ipairs(things) do
				local path = disk.path_of(one.at)
				if path then items[#items + 1] = { path = path, told_by = thing.told_by(one), through = one.at == own.thing.at and own.through or nil } end
				local remote, around = o.remote, thing.place_of(one.at)
				local there, address = remote and remote.shown(one.at), remote and around and remote.address_of(around)
				local folder, key = remote and address and remote.folder(address), there and there:match("^(.*)/[^/]+$")
				if not path and there and folder and key then
					far_folders[key] = folder
					items[#items + 1] = { path = there, told_by = thing.told_by(one), through = nil }
				end
			end
			if deletes and #items == #things then deletes.ask(items, own) end
		end, trash = trash_place and { at = trash_place.at, title = "Trash", is_in = trash_place.is_in, holds = trash_place.holds, put_back = trash_place.put_back, empty = trash_place.empty } or nil, clock = o.clock, written = o.written, share = share and function(path, own)
			local why = share(path, bound)
			if why then own.say(why) end
		end or nil, open_with = o.open_with, reach = reach, types = o.types, ways = o.ways, people = o.shipped.people, bindings = bound, follow = o.follow, buttons = { most = o.shipped.most_buttons, changes = o.shipped.changes, offers = o.shipped.offers, groups = o.shipped.groups }, first_slots = o.shipped.slots, layout = o.shipped.layout, look = o.look, open_licenses = o.licenses and function(own)
			local path = o.licenses or ""
			open_at(disk.at_of(reach, path), name_of(path), nil, function(_, trouble) if trouble ~= "" then own.say(trouble) end end)
		end or nil, open_look = function(own)
			local path, why = o.settings_file()
			if not path then return own.say(why) end
			open_at(disk.at_of(reach, path), name_of(path), nil, function(_, trouble) if trouble ~= "" then own.say(trouble) end end)
		end,
		list = function(folder_at, before, told, with_hidden) o.list(folder_at, before, told, with_hidden) end, measure = o.measure, doing = with_copies, small = o.smalls.small, small_again = o.smalls.again, usage = usage, slots = by_use, windows = windows, person_of = o.person_of or function() return o.person end, now_ms = o.now_ms, log = o.log, save = save,
		open = function(one, steps, view) open_at(one.at, one.name, nil, function(new, trouble)
			if new and steps then new.hand(steps) end
			local front = all[#all]
			if trouble ~= "" and front then front.say(trouble) end
		end, nil, nil, nil, nil, nil, view and { view = view } or nil) end, views_of = function(one, hear)
			--: is(one, Thing); is(hear, Function({ List(String), String, Map(String, way.Default) }, {}))
			local at, now = o.target_of(o.shelf.real_at(one.at)), program
			find_thing(at, one.name, function(found, why)
				if not found or not now or is_ending then return hear({}, why, {}) end
				local is_heard = false
				-- With what its window was closed with, as that is what it opens with.
				thing_windows.open(now, found, done_in.before(key_of(at)), function(_, trouble) if not is_heard then hear({}, trouble, {}) end end, nil, nil, nil, nil, { views = function(ids, defaults)
					is_heard = true
					hear(ids, "", defaults)
				end })
			end)
		end, view_setting = function(id)
			local one = o.settings.now().default_view[id]
			if not one then return nil end
			return { value = one.value, set = function(value)
				local now = o.settings.now().default_view[id]
				if now then o.settings.change({ now.to(value) }) end
			end }
		end, compare = function(a, b, by)
			-- The older one is the base.
			local first, second = a.value.changed_at_unix_seconds, b.value.changed_at_unix_seconds
			if type(first) == "number" and type(second) == "number" and first > second then a, b = b, a end
			for _, one in ipairs(all) do if one.against == a.at and key_of(one.thing.at) == key_of(b.at) or one.against == b.at and key_of(one.thing.at) == key_of(a.at) then
				one.come_forward()
				return one.go_to()
			end end
			open_at(b.at, b.name, object({ against = object({ at = a.at, name = a.name }) }), function(new, trouble)
				if trouble ~= "" and by then by.say(trouble) end
				if new and by then put_next_to(by, new) end
			end, nil, nil, true)
		end, reopen_closed = reopen_last, history = o.history, open_history = o.history and function(words)
			local history = o.history
			-- A window of the list whose filter has these words, as a person would type them there.
			if history then open_at(history.at, history.title, object({ view = object({ filter = object({ text = words }) }) }), function(_, trouble) if trouble ~= "" then o.log(trouble) end end) end
		end or nil, open_again = function(one, by, steps, view)
			open_at(one.at, one.name, nil, function(new, trouble)
				if new and steps then new.hand(steps) end
				if trouble ~= "" and by then by.say(trouble) end
				if new and by and (new.folder() or by.thing.at == new.thing.at) then put_next_to(by, new) end
			end, nil, nil, true, nil, nil, view and { view = view } or nil)
		end, open_as = function(one, as, by)
			local count = opened_count
			open_at(one.at, one.name, nil, function(new, trouble)
				local front = all[#all]
				if trouble ~= "" and front then front.say(trouble) end
				if new and by and opened_count > count then put_next_to(by, new) end
			end, as)
		end, find = find, switch = switch, go_to_symbol = go_to_symbol, revisit_text = require("everything.jumps").revisit, go_to_location = go_to_location,
		place_actions = function(from)
			local remote, out = o.remote, {} --: is(out, List(thing_windows.PlaceAction))
			for i, one in ipairs(remote and remote.actions(from.thing.at, from.thing.name, from.folder() ~= nil, from.say) or {}) do out[i] = { id = one.id, run = one.run } end
			local searches = o.searches
			local words = searches and searches.words_at(from.thing.at)
			if searches and words and searches.has(words) then out[#out + 1] = { id = "remove_saved_search", run = function() searches.remove(words, function(change, why) from.did(change, why) end) end } end
			return out
		end,
		pick_folder = function(from, got) open_finder(from, "folder", "", function(at) got(at) end, nil) end,
		choose = function(from, list) open_finder(from, "all", "", function() end, list) end,
		-- The number of windows that show folders.
		folders = function()
			local out = 0
			for _, one in ipairs(all) do if one.folder() then out = out + 1 end end
			return out
		end, asked = nil, many = many, sample = function(names, all_there, folder_at) return manys.sample(names, all_there, reach, folder_at) end, drops = dropping_here, offer = function(what, verb)
			-- Archives are read-only (docs/archives.md).
			local from_archive = false
			for _, one in ipairs(what) do from_archive = from_archive or disk.inside_of(thing.place(one.at)) ~= nil end
			local is_many = manys.of(what) ~= nil
			local on_shelf, usual = nil, "" --: is(on_shelf, Optional(selections.Offered))
			if not is_many then on_shelf, usual = o.shelf.offered(what, verb) end
			if verb == "carry" then
				local reals, can_move = {}, not from_archive --: is(reals, List(Thing)); is(can_move, Boolean)
				if on_shelf then
					can_move = false
					for i, one in ipairs(what) do
						reals[i] = o.shelf.real(one)
						can_move = can_move or disk.path_of(o.shelf.real_at(one.at)) ~= nil
					end
				end
				dropping_here.carry(on_shelf and reals or what, on_shelf and usual or from_archive and "copy" or "move", can_move)
			end
			if on_shelf then return on_shelf end
			return not manys.of(what) and o.copies.offered(what) or manys.offer(what, verb, tools, from_archive, function(all) return handed.offer(all, verb, disk.path_of, o.shown, o.read_file, files_of) end)
		end, takes = takes, take = function(given, folder, from, is_read, spot) take(given, folder, from, is_read, spot, nil) end, can_cut = o.shelf.can_cut, is_missing = function(one)
			if one.type ~= thing.LINK then return false end
			local at = o.shelf.real_at(one.at)
			local path, is_gone = disk.path_of(at), o.is_gone
			if path then return o.kind(path) == nil end
			return is_gone ~= nil and is_gone(at)
		end, empty_text_of = function(at)
			local place = o.places[at]
			return place and place.empty
		end, path_of = function(at)
			local path = disk.path_of(o.shelf.real_at(at))
			local remote = o.remote
			if not path then return remote and remote.shown(at) end
			return o.shown(path)
		end, says_of = function(at)
			local path, remote = disk.path_of(at), o.remote
			if not path then return remote and remote.says(at) end
			return o.trash.is_in(path) and "In the trash" or nil
		end, file_with = function(name, content)
			local path = o.file_with(name, content)
			return path and percent.file(path)
		end, add = function(name, content, folder_at, own, said) add(name, content, folder_at, own, nil, said) end, save_as = save_as, places = { now = nil, changed = function()
			for _, own in ipairs(all) do own.placing() end
			-- The folder window that was only opened for the question.
			local now, extra = program, asking_folder
			if now and now.places and not now.places.now and extra then
				asking_folder = nil
				is_passing[extra.id] = true
				extra.close()
			end
		end, show = function(at)
			-- A draft has no folder: where the last one went, or home.
			local folder = is_draft(at) and disk.at_of(reach, last_place or o.home) or (thing.place_of(at))
			local count = opened_count
			if folder then open_at(folder, name_of(disk.path_of(folder) or ""), nil, function(own, trouble)
				if trouble ~= "" then notice(trouble, nil) end
				if own and opened_count > count then asking_folder = own end
			end) end
		end, add = function(name, content, folder_at, own, opens, told)
			last_place = disk.path_of(folder_at) or last_place
			add(name, content, folder_at, own, function(_, why) told(why == "") end, "Saved in " .. name_of(disk.path_of(folder_at) or ""), nil, nil, opens)
		end }, came_forward = function(own)
			asked_now.seen(own.thing.at)
			if o.versions and not has_newer then
				o.versions.check(function()
					if has_newer then return end
					has_newer = true
					own.say("A new version is available.")
				end)
			end
			if is_starting or is_ending or all[#all] == own then return end
			for i, one in ipairs(all) do if one == own then
				table.remove(all, i)
				all[#all + 1] = own
				break
			end end
			save()
		end, restored = function(own, workspace)
			hidden_on[own.id] = workspace
			tell_hidden()
		end, kept_at_once = function() keep(nothing) end, edited = function(own, name, how, edit, field)
			done_in.heard(key_of(own.thing.at), name, how, edit, field)
			local history = o.history
			if history then history.edited(edit, how, own.thing.at) end
		end,
		applied = function(at)
			local path = disk.path_of(at)
			return path and o.applied(path) or nil
		end, texts = function(at) return done_in.texts(key_of(at)) end, adopt = function(at, name, text) done_in.adopt(key_of(at), name, text) end, gone = function(own, is_lost, out, is_unsaved, is_wanted)
			out = tab_groups.state(own, out)
			tab_groups.left(own)
			keep_closed(own, out, is_unsaved, is_wanted)
			-- If the connection to the compositor was lost, all windows are gone, but the user hasn't closed them.
			if is_lost and not is_ending then
				keep(nothing)
				is_ending = true
			end
			if not is_ending and not is_deleted[own.id] and not is_passing[own.id] then closed.add({ at = kept.key(own.thing.at), name = own.thing.name, as = own.as, state = out }) end
			is_passing[own.id] = nil
			for i, one in ipairs(all) do if one == own then table.remove(all, i) break end end
			leaving[own.id], opening = out, opening + 1
			if not is_ending then put_away[own.id] = true end
			save()
			return not is_ending
		end, quit = quit, left = function(own)
			opening = opening - 1
			if put_away[own.id] then leaving[own.id] = nil end
			save()
			if own.id == reopening then
				reopening = nil
				show_shelf(nil)
			end
		end }

	-- Paths to open that arrive while the windows of the last run are being restored. They're opened afterwards, so that they're in front.
	local to_open, by_token = {}, nil --: is(to_open, List(String)); is(by_token, Optional(String))
	local function look_for_one() if not is_starting and opening == 0 and #all == 0 and #to_open == 0 and not finder and not finding then find(nil) end end
	-- What was handed over before everything was open again.
	local dropped = {} --: is(dropped, List({ given = selections.Given, spot = Optional(presentations.Spot) }))
	open_new = function(at, name, said)
		local path = disk.path_of(at)
		if said then notice(said, nil) end
		if is_starting and path then
			to_open[#to_open + 1] = path
			return
		end
		open_at(at, name, nil, function(own, cannot) if not own and cannot ~= "" then notice(cannot, nil) end end)
	end
	-- What was asked for to be written into (docs/asking.md), until its window is there.
	local typed_at = {} --: is(typed_at, Set(String))
	local function open_asked()
		local paths, token = to_open, by_token
		to_open, by_token = {}, nil
		for i, path in ipairs(paths) do
			open_at(disk.at_of(reach, path), name_of(path), nil, function(own, trouble)
				local types = typed_at[path]
				typed_at[path] = nil
				if own and types then own.begin_typing() end
				if own and o.kind(path) ~= "dir" then own.hand(places.named(path)) end
				if own then
					-- A token can only be used once.
					if token and i == #paths then
						o.windows:in_name_of(token)
						own.come_forward()
					end
					return
				end
				local front = all[#all]
				if front then front.say(trouble) end
				look_for_one()
			end)
		end
	end
	--: is_function(open_asked, {}, {})
	open_for_ask = function(path, token, types)
		by_token = token or by_token
		to_open[#to_open + 1] = path
		if types then typed_at[path] = true end
		if not is_starting then open_asked() end
	end
	local function introduce_copies()
		local text, front = introduction, all[#all]
		-- The search window has said it itself.
		if not text or is_ending then return end
		if opening > 0 or finder then return o.wake(introduce_copies, o.now_ms() + PATIENCE_MS) end
		if front then
			-- It covers what is behind it, so it goes with the first key or click.
			local stop = front.say_until(text)
			o.windows:when_used(function() stop() end)
		else notice(text, o.copies.show) end
		introduced()
	end
	-- A window of the last run, as a tab of the window that has the others of its window, if that is there by now.
	local function open_kept(state, at, name, as, done)
		--: is(state, Json); is(at, String); is(name, String); is(as, Optional(String)); is(done, Function({ Optional(Own) }, {}))
		tab_groups.restoring(state, function(into)
			open_at(at, name, state, function(own)
				tab_groups.restored(state, own, into ~= nil)
				done(own)
			end, as, nil, nil, into)
		end)
	end
	--: is_function(open_kept, { Json, String, String, Optional(String), Function({ Optional(Own) }, {}) }, {})
	return { start = function()
		for i, one in ipairs(left) do waiting[i] = one end
		introduction = not knows_copies and o.copies.introduction(bindings.shown(bound, "clipboard_history")) or nil
		-- The last used window is opened last, so that it's in front again. Slow ones, such as remote files, don't delay the others.
		local function go_on(i)
			--: is(i, Number)
			local one, is_on = left[i], false
			if not one then
				is_starting = false
				is_started = true
				follow_key(nil)
				follow_drops()
				if shows_shelf then show_shelf(shelf_token) end
				open_asked()
				for _, each in ipairs(dropped) do take(each.given, nil, nil, nil, each.spot) end
				look_for_one()
				tell_hidden()
				introduce_copies()
				return
			end
			local function next_one()
				if is_on then return end
				is_on = true
				go_on(i + 1)
			end
			local at, name, as = nil, "", nil --: is(at, Optional(String)); is(as, Optional(String))
			attempt(function()
				local fields = values.fields(one)
				at = at_now(values.text(fields.at))
				as = type(fields.as) == "string" and fields.as or nil
				return true
			end)
			local there = at
			if there then
				local place = o.places[there]
				local remote = o.remote
				name = place and place.name or remote and remote.name(there) or name_of(disk.path_of(there) or there)
				open_kept(with_at(one, function() return there end), there, name, as, function(own)
					waiting[i] = nil
					if not own then not_shown[#not_shown + 1] = one end
					look_for_one()
					next_one()
				end)
				if not is_on then o.wake(next_one, o.now_ms() + PATIENCE_MS) end
			else
				waiting[i] = nil
				next_one()
			end
		end
		--: is_function(go_on, { Number }, {})
		is_starting = true
		go_on(1)
		local words = finding
		finding = nil
		if words then open_finder(nil, "all", words, function() end, nil) else look_for_one() end
	end, act = function(id, args, token, asker, done) act(id, args, token, asker, done) end, capture_screen = function() capture_screen(nothing, nil) end, show_waiting = function() show_waiting() end, quit = quit, is_ending = function() return is_ending end, say = function(text)
		local own = all[#all]
		if own then own.say(text) else notice(text, nil) end
	end, asked = function(paths, token)
		if #paths == 0 then
			if find_anywhere then find_anywhere() end
			return
		end
		by_token = token or by_token
		for _, path in ipairs(paths) do to_open[#to_open + 1] = path end
		if not is_starting then open_asked() end
	end, remote_changed = function() for _, own in ipairs(all) do own.placing() end end,
		-- A server is asked again: the previews that failed while it was away are made, and its windows look.
		look_again = function(server)
			local remote = o.remote
			if not remote then return end
			o.smalls.again_where(function(at) return remote.server_of(at) == server end)
			for _, own in ipairs(all) do if remote.server_of(own.thing.at) == server then own.looked() end end
		end,
		toggle_windows = toggle_windows, show_shelf = function(token)
		if is_starting then shows_shelf, shelf_token = true, token else show_shelf(token) end
	end, dropped = function(given, spot)
		if is_starting then dropped[#dropped + 1] = { given = given, spot = spot } else take(given, nil, nil, nil, spot) end
	end, is_opening = function() return opening > 0 or acting > 0 end, open_list = function(list) return open_finder(nil, "all", "", function() end, list) end, open = function(at, name)
		local function say(text)
			--: is(text, String)
			local own = all[#all]
			if own then own.say(text) else notice(text, function() end) end
		end
		--: is_function(say, { String }, {})
		local function open(to, called)
			--: is(to, String); is(called, String)
			open_at(to, called, nil, function(_, trouble) if trouble ~= "" then say(trouble) end end)
		end
		--: is_function(open, { String, String }, {})
		-- A web address has no window here: it opens where links do. This is the one way to open what is at an address, so whoever is given one needs no way of its own.
		if links.is_web(at) then
			local open_link = o.open_link
			if not open_link then return say("Can't open “" .. name .. "”: web addresses can't be opened here.") end
			-- The reason is a whole sentence ("Can't open the link: …"), as where a link in a document is pressed.
			return open_link(at, say)
		end
		-- What is on a disk is itself. Anything else can stand for a place, such as a drive, and is opened as that place.
		if disk.path_of(at) then return open(at, name) end
		find_thing(at, name, function(one) if not one or not lead(one, nil, say, function(place) open(place.at, place.name) end) then open(at, name) end end)
	end, notify = function(text, clicked) notice(text, clicked) end, front = function()
		local own = all[#all]
		return own and disk.path_of(own.thing.at) or nil
	end, stays = function() return stays end, small = small_in_finder, search = look, searched_folders = function()
		local out = {} --: is(out, List(String))
		for i, root in ipairs(roots()) do out[i] = root.path end
		return out
	end, confirm = confirm, finish = function()
		-- Whoever asked hears that nobody answers any more, so nothing waits for the person.
		if ask_notices then ask_notices.stop() end
		done_in.settle()
		keep(nothing)
	end }
end
--: is_function(M.new, { Options }, { Program })

return M
