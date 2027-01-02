-- Where things open in a page: from place to place in one window (pdog.navigation), as tabs of a window (pdog.tabs), and what the page's address is after each step.
-- Each step is one of the browser's history, so its Back and Forward do what the window's do if that is where they lead. The window's own Back and Forward add no step there.
--
--   going.new(options) -> Going
--     open(at, told, how): opens what is at that address, as browser_client.program does. go(at): the same in a window of its own, as a step of the browser's history. kept(at): what the page kept of the thing there, or nil
--     quietly(own, is_quiet): its view closes without the person closing a window. is_removed(at): it's in the trash, which has no folder above
--     name_of(at): what the thing there is called. link_to(at): the page's address for it. wanted(): the address of what the page's address names now
--     shows(at): whether a window shows it. is_open(own): whether that is still a window. own_of(id): the window with that id, if it's open
--     count(): how many windows and tabs are open. find(own, got): asks the person what to open; got(address). opens_in(thing, as_place): pdog.tabs'. changed(): something is different that is to be there after a reload
--   Going: travel, tabs: thing_window's
--     left(own): it's closed. state(own, out) -> out with what says which window's tab it is (pdog.tabs)
--     open_kept(state, open): for a window of before the reload, or one that was closed: open(into, done) is called once it's known whether the window that it was a tab of is there (then `into` shows it there);
--       done(its window), or done(nil) if it didn't get one of its own
--     from(at, window) -> whether the thing there goes on in that window, or is opened from it as from a folder: it is one that shows a place, and no window shows the thing yet
--     back_to(at, window) -> whether the window's Back or Forward leads there, and it goes there: for the browser's own Back and Forward
--     restore(own, state): the window has the Back and Forward that this state of an earlier one has
local browsers = require("web.browser")
local described = require("web.type_descriptions")
local json = require("web.json")
local presentations = require("pdog.presentation")
local reaching = require("pdog.resource_client")
local tabs = require("pdog.tabs")
local thing = require("pdog.resource")
local thing_windows = require("pdog.resource_window")
local travels = require("pdog.navigation")
local visits = require("pdog.navigation_history")

local M = {}

--: local Json = json.Json
--: local Own = thing_windows.ResourceWindow
-- How something is opened that isn't simply shown in a window of its own. state: what it's opened with, instead of what the page kept of it. into, from: the presentation of the window `from`, which shows it from now on (Own.again_here)
-- wanted: thing_window's; with `apart`, only what is shown as a place goes into `into`. is_back: it gets the Back and Forward that its window had. is_again: a place gets another window if one shows it already
--: How = {
--:   state = Optional(Json),
--:   into = Optional(presentations.Presentation),
--:   from = Optional(Own),
--:   wanted = Optional(thing_windows.ViewRequest),
--:   is_back = Optional(Boolean),
--:   is_again = Optional(Boolean),
--: }
--: Options = {
--:   browser = browsers.Window,
--:   reach = reaching.ResourceClient,
--:   types = described.TypeDescriptions,
--:   open = Function({ String, Function({ Optional(Own), String }, {}), How }, {}),
--:   go = Function({ String }, {}),
--:   kept = Function({ String }, { Optional(Json) }),
--:   quietly = Function({ Own, Boolean }, {}),
--:   is_removed = Function({ String }, { Boolean }),
--:   name_of = Function({ String }, { String }),
--:   link_to = Function({ String }, { String }),
--:   wanted = Function({}, { String }),
--:   shows = Function({ String }, { Boolean }),
--:   is_open = Function({ Own }, { Boolean }),
--:   own_of = Function({ Number }, { Optional(Own) }),
--:   count = Function({}, { Number }),
--:   window_replacements = thing_windows.WindowReplacements,
--:   find = Function({ Own, Function({ String }, {}) }, {}),
--:   opens_in = Function({ thing.Resource, Optional(Boolean) }, { String }),
--:   changed = Function({}, {}),
--: }
--: is_data_type(Options); extends(Options, thing_windows.WindowReplacementsDependency)
--: Going = {
--:   travel = thing_windows.Travel,
--:   tabs = thing_windows.Tabbing,
--:   left = Function({ Own }, {}),
--:   state = Function({ Own, Json }, { Json }),
--:   open_kept = Function({ Optional(Json), Function({ Optional(presentations.Presentation), Function({ Optional(Own) }, {}) }, {}) }, {}),
--:   from = Function({ String, Optional(Own) }, { Boolean }),
--:   back_to = Function({ String, Optional(Own) }, { Boolean }),
--:   restore = Function({ Own, Optional(Json) }, {}),
--: }

function M.new(o)
	--: is(o, Options)
	--: returns(Going)
	local history, document = o.browser.history, o.browser.document

	-- The page's address after a window went from the thing at `was` to the one at `now`.
	-- A window that became active meanwhile has said its address itself, in the place of the one before (browser_client.program's activated).
	local function note_step(was, now, is_revisit)
		--: is(was, String); is(now, String); is(is_revisit, Boolean)
		--: returns()
		if is_revisit then
			if now ~= o.wanted() then history.replaceState(nil, "", o.link_to(now)) end
			return
		end
		if was == now then return end
		if now == o.wanted() then history.replaceState(nil, "", o.link_to(was)) end
		history.pushState(nil, "", o.link_to(now))
	end
	-- Whether the window's Back or Forward asked for what is opened next.
	local revisits = false
	local function revisiting(run)
		--: is(run, Optional(Function({}, {})))
		--: returns(Optional(Function({}, {})))
		return run and function()
			revisits = true
			run()
			revisits = false
		end
	end

	local groups = nil --: is(groups, Optional(tabs.Tabs))
	-- put_out does nothing: in a page a drag that ends outside every window is never reported as let go on the desktop (presentation.lua ends its drags with ended(false, false)).
	local all = tabs.new({ open_dragged_items_in_new_windows = function(_, _, _) end, open = function(at, _, state, into, told, wanted)
		local many = o.count()
		-- A tab that becomes a window gets one, whatever else shows its thing.
		o.open(at, function(new, why)
			-- A file has one window in a page: if it has one, that came forward, and is no tab of this window.
			if new and into and o.count() == many then told(nil, "") else told(new, why) end
		end, { state = state, into = into, wanted = wanted, is_again = into == nil })
	end,
		-- A page isn't told where the pointer is outside of it, and nothing drops a tab or a file on a strip here.
		get_desktop_window_service = function() return nil end, find_accepted_media_type = function() return nil end, open_dropped_files_as_tabs = function(given) given.finish_reading() end, prompt_for_new_tab = function(own)
			o.find(own, function(at)
				local now = groups
				if now and o.is_open(own) then now.open_at(at, o.name_of(at), own, nil) end
			end)
		end, quietly = function(own) o.quietly(own, true) end, find_window_by_id = o.own_of, on_state_changed = o.changed, now_ms = function() return o.browser.performance.now() end, opens_in = o.opens_in })
	groups = all

	local places = travels.new({ types = o.types, add_as_tab_beside_window = function(new, beside) all.join(new, beside, nil) end,
		-- A page's addresses have no paths on a disk: whatever is shown as a place is one, and the folder that lists a thing is the one above it.
		can_be_navigation_container = function() return true end, parent_of = function(at)
			local place, name = thing.split_entry_address(at)
			if not place or not name or o.is_removed(at) then return nil, "", "" end
			return place, o.name_of(place), name
		end, open = function(at, _, state, into, told, from, wanted)
			local is_revisit, was = revisits, from and from.resource.address or nil
			revisits = false
			-- It takes the place among the tabs that the one before it has.
			local slot = from and all.find_tab_slot(from) or nil
			local apart, asked = wanted and wanted.fallback_target, wanted --: is(asked, Optional(thing_windows.ViewRequest))
			if wanted and apart then
				local beside = apart.target_presentation
				asked = { view = wanted.view, views = wanted.views, fallback_target = { saved_state = nil, target_presentation = beside, opened = function(new) if beside and from then all.join(new, from, nil) end end } }
			end
			o.open(at, function(new, why)
				if new then
					if not (apart and not new.is_navigation_container()) then all.place_tab_in_slot(slot, new) end
					document.title = new.resource.name
					if was then note_step(was, new.resource.address, is_revisit) end
				end
				told(new, why)
			end, { state = state, into = into, from = from, wanted = asked, is_again = not from and not into })
		end, find_saved_state = o.kept,
		-- What the page kept of a thing stays, also while a window shows it.
		on_resource_reopened = function() end, quietly = o.quietly, window_replacements = o.window_replacements,
		-- Nothing goes to a thing's neighbors in a page.
		steps_of = function() return nil end, is_only_tab = function(own) return all.tabbing.list(own) == nil end })
	local travel = { get_current_entry = places.get_current_entry, prepare_navigation_to_neighbor = places.prepare_navigation_to_neighbor, show_neighbor = places.show_neighbor, navigate_into = places.navigate_into, prepare_navigation_to_address = places.prepare_navigation_to_address, list_parent_folders = places.list_parent_folders, show_in_parent_folder = places.show_in_parent_folder, prepare_navigation_back = function(own) return revisiting(places.prepare_navigation_back(own)) end, forward = function(own) return revisiting(places.forward(own)) end } --: is(travel, thing_windows.Travel)

	return { travel = travel, tabs = all.tabbing, left = all.remove_tab, state = all.state, open_kept = function(state, open)
		local kept = state or { discriminator = "object", fields = {} } --: is(kept, Json)
		all.restoring(kept, function(into) open(into, function(own) all.finish_tab_restoration(kept, own, into ~= nil) end) end)
	end, from = function(at, window)
		if not window or not window.is_navigation_container() or window.resource.address == at or o.shows(at) then return false end
		local from = window
		o.reach.find_resource(at, function(found)
			local one = found.discriminator == "done" and thing.read(o.types, found.value.type_name, found.value.value) or nil
			-- What can't be reached says so where it's opened.
			if found.discriminator ~= "done" or not one or not o.is_open(from) then return o.go(at) end
			local known = { address = at, versioned_address = found.value.address, type_name = one.type_name, name = one.name ~= "" and one.name or o.name_of(at), value = one.value, can = one.can } --: is(known, thing.Resource)
			if not places.navigate_into(known, from, false, nil) then o.go(at) end
		end)
		return true
	end, back_to = function(at, window)
		local been = window and window.visits
		if not window or not been or o.shows(at) then return false end
		local back, forth = been.next(false), been.next(true)
		local run = back and back.address == at and travel.prepare_navigation_back(window) or forth and forth.address == at and travel.forward(window) or nil
		if run then run() end
		return run ~= nil
	end, restore = function(own, state)
		local been = type(state) == "table" and state.discriminator == "object" and state.fields.visits or nil
		if been ~= nil then own.visits = visits.new(been) end
	end }
end

return M
