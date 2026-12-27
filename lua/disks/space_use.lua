-- What takes up the space in a folder, on whatever disk or server that is: one pass over everything below it, which keeps little.
--
--   Use: one folder or file. key: its names from the measured folder on, with "/" between them; "": the measured folder itself
--     bytes: of all files in it, however deep, as they say it themselves: what a disk needs for them can be more or, with holes and the like, less. files: how many
--     unknown: how many folders in it couldn't be looked into, whose size isn't counted: with one of them, all of it is only "at least"
--     smaller_count, smaller_bytes: what is directly in it and isn't kept as a Use of its own, as it's too small or too deep
--   Links aren't followed. The same file under two names counts twice
--
--   space_use.tally(share, most_depth) -> a Tally: what a pass tells as it goes through the folders, depth first:
--     enter(name): a folder in the one that is open. add(name, bytes): a file, or anything else that isn't looked into, in it. fail(): the open one can't be read. leave(): it ends
--     uses() -> all that is kept, the measured folder first, also while it goes on. files(), bytes(): of everything so far
--     Kept: the measured folder, what is directly in it, and below that what isn't empty and has at least `share` of all bytes, down to most_depth folders deep. So memory
--       is bounded by 1 / share and the depth, and by how much is directly in the folder
--   space_use.walk(tools, share, most_depth, list, hear) -> stop(): a pass over what `list` says. list(key, told): told(what is directly in that folder), or told(nil): it can't be read
--     hear(State): now and then while it runs, and at its end
--   State: uses: as of a Tally. files, bytes: so far. is_done. why: it ended without measuring everything
--   space_use.listing(begin) -> a finding.listing Listing of it: a row for each Use, with its key, and the properties parent_key, contained_bytes, file_count, unknown_folder_count,
--     smaller_item_count, smaller_items_bytes, and kind "folder" for a folder. begin(hear) -> stop(): starts a pass, as `walk` with all but its last argument given
--     follow_changes: a pass starts, and the rows are told as they are known, then as they change. Its Running says how many files it has seen, with that as the total once it's done
--     list: a pass, and all rows at its end. find_one: from the pass that ended last
--   space_use.use_of(row) -> the Use that a row of such a listing says
local listing = require("finding.listing")
local property = require("finding.property")
local results = require("results")

local M = {}

--: Use = {
--:   key = String,
--:   is_folder = Boolean,
--:   bytes = Number,
--:   files = Number,
--:   unknown = Number,
--:   smaller_count = Number,
--:   smaller_bytes = Number,
--: }
-- unnamed_count, unnamed_bytes: files directly in it that count as kept until small ones are next given up there, but have no Node: each had less than the share of all
-- bytes when it came, and that only grows, so they are certain to be given up then. A pass meets mostly these, and a Node for each was most of what it cost.
-- bytes, files, unknown of a folder that the pass is in (is_open): without those of the folder in it that the pass is in too, which come when that one is left. So a file
-- costs the same however deep it is.
--: Node = {
--:   name = String,
--:   depth = Number,
--:   is_folder = Boolean,
--:   is_open = Boolean,
--:   bytes = Number,
--:   files = Number,
--:   unknown = Number,
--:   smaller_count = Number,
--:   smaller_bytes = Number,
--:   kept = List(Node),
--:   unnamed_count = Number,
--:   unnamed_bytes = Number,
--: }
--: Tally = {
--:   enter = Function({ String }, {}),
--:   add = Function({ String, Number }, {}),
--:   fail = Function({}, {}),
--:   leave = Function({}, {}),
--:   uses = Function({}, { List(Use) }),
--:   files = Function({}, { Number }),
--:   bytes = Function({}, { Number }),
--: }
--: Listed = {
--:   name = String,
--:   is_folder = Boolean,
--:   bytes = Number,
--: }
--: State = {
--:   uses = List(Use),
--:   files = Number,
--:   bytes = Number,
--:   is_done = Boolean,
--:   why = Optional(String),
--: }
-- A folder that a pass is in: all: what is in it, once known. at: how far the pass has come there.
--: Within = {
--:   key = String,
--:   all = Optional(List(Listed)),
--:   at = Number,
--: }
--: Begin = Function({ Function({ State }, {}) }, { Function({}, {}) })
--: Look = Function({ String, Function({ Optional(List(Listed)) }, {}) }, {})

-- A share of all bytes below which nothing is kept, and how deep folders are kept: what a view of this shows is far above both.
M.SHARE, M.MOST_DEPTH = 1 / 4096, 24
-- With fewer kept than this, nothing is given up for being small.
local LEAST_KEPT = 8192
-- How long a pass goes on before it says how far it is (ms).
local TOLD_MS = 250

local NO_NODES = {} --: is(NO_NODES, List(Node))

function M.tally(share, most_depth)
	--: is(share, Number); is(most_depth, Number)
	local root = { name = "", depth = 0, is_folder = true, is_open = true, bytes = 0, files = 0, unknown = 0, smaller_count = 0, smaller_bytes = 0, kept = {}, unnamed_count = 0, unnamed_bytes = 0 } --: is(root, Node)
	-- open: the folders that the pass is in, the measured one first. count: how many nodes are kept; after: how many were, when small ones were last given up everywhere.
	local open, count, after = { root }, 1, 0 --: is(open, List(Node))
	local all_bytes, all_files = 0, 0
	local function count_of(node)
		--: is(node, Node)
		local n = 1 + node.unnamed_count
		for _, one in ipairs(node.kept) do n = n + count_of(one) end
		return n
	end
	--: is_function(count_of, { Node }, { Number })
	-- What is directly in the measured folder stays, as a list of that folder says each of them. So does a folder that the pass is in, whose bytes aren't all known.
	local function give_up(node, least)
		--: is(node, Node); is(least, Number)
		if node.depth == 0 then return end
		node.smaller_count, node.smaller_bytes, count = node.smaller_count + node.unnamed_count, node.smaller_bytes + node.unnamed_bytes, count - node.unnamed_count
		node.unnamed_count, node.unnamed_bytes = 0, 0
		local kept = {} --: is(kept, List(Node))
		for _, one in ipairs(node.kept) do
			-- An empty one never stays: while nothing has bytes, `least` is 0 and would keep them all, and each that comes would go through all of them again.
			if one.is_open or one.bytes > 0 and one.bytes >= least and one.depth <= most_depth then
				kept[#kept + 1] = one
			else
				node.smaller_count, node.smaller_bytes, count = node.smaller_count + 1, node.smaller_bytes + one.bytes, count - count_of(one)
			end
		end
		node.kept = kept
	end
	--: is_function(give_up, { Node, Number }, {})
	local function give_up_all(node, least)
		--: is(node, Node); is(least, Number)
		give_up(node, least)
		for _, one in ipairs(node.kept) do if #one.kept > 0 or one.unnamed_count > 0 then give_up_all(one, least) end end
	end
	--: is_function(give_up_all, { Node, Number }, {})
	-- One more is kept in `into`, as a Node or unnamed.
	local function count_one(into)
		--: is(into, Node)
		count = count + 1
		-- A folder with very many files: those that are small beside the folder alone are small beside everything.
		if #into.kept + into.unnamed_count > 2 / share then give_up(into, share * all_bytes) end
		if count > math.max(LEAST_KEPT, 2 * after) then
			give_up_all(root, share * all_bytes)
			after = count
		end
	end
	--: is_function(count_one, { Node }, {})
	local function put(node)
		--: is(node, Node)
		local into = open[#open] or root
		into.kept[#into.kept + 1] = node
		count_one(into)
	end
	--: is_function(put, { Node }, {})
	local own = { enter = function(name)
		local node = { name = name, depth = #open, is_folder = true, is_open = true, bytes = 0, files = 0, unknown = 0, smaller_count = 0, smaller_bytes = 0, kept = {}, unnamed_count = 0, unnamed_bytes = 0 } --: is(node, Node)
		put(node)
		open[#open + 1] = node
	end, add = function(name, bytes)
		local into = open[#open] or root
		into.bytes, into.files, all_bytes, all_files = into.bytes + bytes, into.files + 1, all_bytes + bytes, all_files + 1
		if #open > most_depth then
			into.smaller_count, into.smaller_bytes = into.smaller_count + 1, into.smaller_bytes + bytes
			return
		end
		-- What is directly in the measured folder is never given up.
		if into.depth > 0 and (bytes == 0 or bytes < share * all_bytes) then
			into.unnamed_count, into.unnamed_bytes = into.unnamed_count + 1, into.unnamed_bytes + bytes
			return count_one(into)
		end
		put({ name = name, depth = #open, is_folder = false, is_open = false, bytes = bytes, files = 1, unknown = 0, smaller_count = 0, smaller_bytes = 0, kept = NO_NODES, unnamed_count = 0, unnamed_bytes = 0 })
	end, fail = function()
		local into = open[#open] or root
		into.unknown = into.unknown + 1
	end, leave = function()
		local node = open[#open]
		if #open < 2 or not node then return end
		table.remove(open)
		node.is_open = false
		local into = open[#open] or root
		into.bytes, into.files, into.unknown = into.bytes + node.bytes, into.files + node.files, into.unknown + node.unknown
		give_up(node, share * all_bytes)
	end, uses = function()
		local out = {} --: is(out, List(Use))
		-- Of the i-th folder that the pass is in: what the folders in it that the pass is in have so far.
		local bytes_below, files_below, unknown_below = {}, {}, {} --: is(bytes_below, Map(Number, Number)); is(files_below, Map(Number, Number)); is(unknown_below, Map(Number, Number))
		local bytes, files, unknown = 0, 0, 0
		for i = #open, 1, -1 do
			local one = open[i]
			bytes_below[i], files_below[i], unknown_below[i] = bytes, files, unknown
			if one then bytes, files, unknown = bytes + one.bytes, files + one.files, unknown + one.unknown end
		end
		local function tell(node, key)
			--: is(node, Node); is(key, String)
			local at = node.is_open and node.depth + 1 or 0
			out[#out + 1] = { key = key, is_folder = node.is_folder, bytes = node.bytes + (bytes_below[at] or 0), files = node.files + (files_below[at] or 0), unknown = node.unknown + (unknown_below[at] or 0), smaller_count = node.smaller_count + node.unnamed_count, smaller_bytes = node.smaller_bytes + node.unnamed_bytes }
			for _, one in ipairs(node.kept) do tell(one, key == "" and one.name or key .. "/" .. one.name) end
		end
		--: is_function(tell, { Node, String }, {})
		tell(root, "")
		return out
	end, files = function() return all_files end, bytes = function() return all_bytes end } --: is(own, Tally)
	return own
end
--: is_function(M.tally, { Number, Number }, { Tally })

function M.walk(tools, share, most_depth, list, hear)
	--: is(tools, results.Tools); is(share, Number); is(most_depth, Number); is(list, Look); is(hear, Function({ State }, {}))
	local tally, is_over, told_at = M.tally(share, most_depth), false, tools.now_ms()
	-- The folders that it is in, the measured one first.
	local within = { { key = "", all = nil, at = 0 } } --: is(within, List(Within))
	local function tell(is_done, why)
		--: is(is_done, Boolean); is(why, Optional(String))
		told_at = tools.now_ms()
		hear({ uses = tally.uses(), files = tally.files(), bytes = tally.bytes(), is_done = is_done, why = why })
	end
	--: is_function(tell, { Boolean, Optional(String) }, {})
	local go_on
	-- Lists the folder that was entered last. -> whether the answer is there already.
	local function look()
		local here, has_come, is_asking = within[#within], false, true
		if not here then return true end
		list(here.key, function(found)
			if is_over then return end
			has_come, here.all = true, found or {}
			if not found then
				if #within == 1 then
					is_over = true
					return tell(true, "the folder can't be read")
				end
				tally.fail()
			end
			-- Not from within the list, as folders in folders would make the stack ever deeper.
			if not is_asking then tools.wake(go_on, tools.now_ms()) end
		end)
		is_asking = false
		return has_come
	end
	--: is_function(look, {}, { Boolean })
	go_on = function()
		while not is_over do
			local here = within[#within]
			local all = here and here.all
			if not here or not all then
				if not look() then return end
				continue
			end
			here.at = here.at + 1
			local one = all[here.at]
			if not one then
				table.remove(within)
				if #within == 0 then
					is_over = true
					return tell(true, nil)
				end
				tally.leave()
			elseif one.is_folder then
				tally.enter(one.name)
				within[#within + 1] = { key = here.key == "" and one.name or here.key .. "/" .. one.name, all = nil, at = 0 }
			else
				tally.add(one.name, one.bytes)
			end
			if tools.now_ms() - told_at >= TOLD_MS then
				tell(false, nil)
				-- Others have their turn.
				return tools.wake(go_on, tools.now_ms())
			end
		end
	end
	tools.wake(go_on, tools.now_ms())
	return function() is_over = true end
end
--: is_function(M.walk, { results.Tools, Number, Number, Look, Function({ State }, {}) }, { Function({}, {}) })

local NAMES = { bytes = "contained_bytes", files = "file_count", unknown = "unknown_folder_count", smaller_count = "smaller_item_count", smaller_bytes = "smaller_items_bytes" }

local function row_of(use)
	--: is(use, Use)
	local key = use.key
	local parent, name = key:match("^(.*)/([^/]*)$")
	local properties = { { is = "number", name = NAMES.bytes, number = use.bytes }, { is = "number", name = NAMES.files, number = use.files }, { is = "number", name = NAMES.unknown, number = use.unknown },
		{ is = "number", name = NAMES.smaller_count, number = use.smaller_count }, { is = "number", name = NAMES.smaller_bytes, number = use.smaller_bytes } } --: is(properties, List(property.Property))
	if key ~= "" then properties[#properties + 1] = { is = "text", name = listing.PARENT, text = parent or "" } end
	if use.is_folder then properties[#properties + 1] = { is = "text", name = "kind", text = "folder" } end
	local row = { key = key, name = name or key, properties = properties } --: is(row, listing.Row)
	return row
end
--: is_function(row_of, { Use }, { listing.Row })

function M.use_of(row)
	--: is(row, listing.Row)
	local use = { key = row.key, is_folder = false, bytes = 0, files = 0, unknown = 0, smaller_count = 0, smaller_bytes = 0 } --: is(use, Use)
	for _, one in ipairs(row.properties) do
		if one.is == "text" then
			if one.name == "kind" and one.text == "folder" then use.is_folder = true end
		elseif one.is == "number" then
			local n = one.number
			if one.name == NAMES.bytes then use.bytes = n elseif one.name == NAMES.files then use.files = n elseif one.name == NAMES.unknown then use.unknown = n
			elseif one.name == NAMES.smaller_count then use.smaller_count = n elseif one.name == NAMES.smaller_bytes then use.smaller_bytes = n end
		else end
	end
	return use
end
--: is_function(M.use_of, { listing.Row }, { Use })

local function is_same(one, other)
	--: is(one, Use); is(other, Use)
	return one.bytes == other.bytes and one.files == other.files and one.unknown == other.unknown and one.smaller_count == other.smaller_count and one.smaller_bytes == other.smaller_bytes and one.is_folder == other.is_folder
end
--: is_function(is_same, { Use, Use }, { Boolean })

function M.listing(begin)
	--: is(begin, Begin)
	local last = {} --: is(last, List(Use))
	local own = { list = function(told)
		local steps = results.steps_with_progress()
		local stop = begin(function(state)
			steps.tell_progress({ done = state.files, total = state.is_done and state.files or nil, unit = "files" })
			if not state.is_done then return end
			local why = state.why
			if why then return told(results.failed(why)) end
			local rows = {} --: is(rows, List(listing.Row))
			for i, use in ipairs(state.uses) do rows[i] = row_of(use) end
			last = state.uses
			told(results.part(rows, nil, nil))
		end)
		steps.now({ stop = function()
			stop()
			told({ is = "stopped" })
		end })
		return steps.running
	end, find_one = function(key, told)
		local found = nil --: is(found, Optional(listing.Row))
		for _, use in ipairs(last) do if use.key == key then found = row_of(use) end end
		told(results.done(found))
		return { stop = function() end }
	end, follow_changes = function(follower)
		local steps, known = results.steps_with_progress(), {} --: is(known, Map(String, Use))
		follower.started({ can_have_missed_some = false })
		local stop = begin(function(state)
			local rows, gone, now = {}, {}, {} --: is(rows, List(listing.Row)); is(gone, List(String)); is(now, Map(String, Use))
			for _, use in ipairs(state.uses) do
				local was = known[use.key]
				now[use.key] = use
				if not was or not is_same(was, use) then rows[#rows + 1] = row_of(use) end
			end
			for key in pairs(known) do if not now[key] then gone[#gone + 1] = key end end
			known = now
			if #rows > 0 or #gone > 0 then follower.heard({ rows = rows, gone = gone }) end
			if state.is_done and not state.why then last = state.uses end
			local why = state.why
			if why then follower.interrupted(why) end
			steps.tell_progress({ done = state.files, total = state.is_done and state.files or nil, unit = "files" })
		end)
		steps.now({ stop = stop })
		return steps.running
	end } --: is(own, listing.Listing)
	return own
end
--: is_function(M.listing, { Begin }, { listing.Listing })

return M
