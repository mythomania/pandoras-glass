-- What takes up the space below the folder of one window (disks.space_use), for the views that show it: measured when one of them wants it, and kept while the window is open.
--
--   measuring.new({ listing_of, changed, written }) -> a Measured
--     listing_of(key) -> a finding.listing Listing (space_use's) of what is below the folder with this key. changed(): something that a Measured says is different now
--     written: ui words, as everything.words' of
--   Keys are the names from the window's folder on, with "/" between them; "": that folder
--   Measured:
--     want(is_asked): somebody shows the sizes: the folder is measured unless it was. is_asked: the person asked for it, so also if a measuring was stopped
--     again(): measures the folder anew, if it was wanted. stop(): what is being measured ends; what is known so far stays
--     is_running(). says() -> how far it is, for people, such as "Measuring: 12,340 files"; nil: it isn't running
--     notes() -> what was measured and what the numbers leave out, for people; nil: nothing was measured
--     use(key) -> the space_use Use of what is there; nil: not known (yet), or too small to be kept
--     children(key) -> the keys of what is kept directly in it, the largest first. parent(key) -> nil: of the window's folder. name(key)
--     enter(key): a view shows the folder there as a whole: if the measuring that covers it kept too little of it, it's measured by itself
--     version() -> another number whenever something here is different
--     area(key) -> the same as use(key), as everything.squares has it: a Measured is the Areas of that view
--   measuring.supply(supply, measured, written) -> an arranging Supply that also has the parts that are `measured`: the bytes of each thing with its contents
--     A file has its own size before anything was measured. With folders in it that can't be read, it says "≥"
--
-- A measuring keeps what has at least space_use.SHARE of its bytes. So one of the window's folder says little about a folder far below; such a folder gets a measuring of its
-- own once a view enters it, and up to MOST of those are kept, each bounded as space_use says.
local arranging = require("everything.arranging")
local json = require("web.json")
local listing = require("finding.listing")
local space_use = require("disks.space_use")
local squares = require("everything.squares")
local texts = require("unicode.texts")

local M = {}

--: local Use = space_use.Use
--: Options = {
--:   listing_of = Function({ String }, { listing.Listing }),
--:   changed = Function({}, {}),
--:   written = Optional(arranging.Written),
--: }
-- root: the key of the folder it measures. uses: by key from the window's folder. state: "running", "done", "stopped", or "failed" with why.
--: Pass = {
--:   root = String,
--:   uses = Map(String, Use),
--:   state = String,
--:   why = Optional(String),
--:   files = Number,
--:   stop = Function({}, {}),
--: }
--: Measured = {
--:   want = Function({ Boolean }, {}),
--:   again = Function({}, {}),
--:   stop = Function({}, {}),
--:   is_running = Function({}, { Boolean }),
--:   says = Function({}, { Optional(String) }),
--:   notes = Function({}, { Optional(String) }),
--:   use = Function({ String }, { Optional(Use) }),
--:   children = Function({ String }, { List(String) }),
--:   parent = Function({ String }, { Optional(String) }),
--:   name = Function({ String }, { String }),
--:   enter = Function({ String }, {}),
--:   version = Function({}, { Number }),
--:   area = Function({ String }, { Optional(squares.Area) }),
--: }

--: extends(Measured, squares.Areas)

-- How many measurings of folders below the window's are kept.
local MOST = 6
-- A folder with less than this share of the measuring that covers it is measured by itself when it's entered: of what is in it, only what has 1 / (SHARE * COARSE) of it was kept.
local COARSE = 1 / 16
local NO_KEYS = {} --: is(NO_KEYS, List(String))

local function is_below(key, root)
	--: is(key, String); is(root, String)
	return root == "" or key == root or texts.starts(key, root .. "/")
end
--: is_function(is_below, { String, String }, { Boolean })

local function parent_of(key)
	--: is(key, String)
	if key == "" then return nil end
	return key:match("^(.*)/[^/]*$") or ""
end
--: is_function(parent_of, { String }, { Optional(String) })

function M.new(o)
	--: is(o, Options)
	-- passes: that of the window's folder first, then those of folders below it, the newest last. children: by key, made when asked for, and again after anything changed.
	local passes, version, children = {}, 0, nil --: is(passes, List(Pass)); is(children, Optional(Map(String, List(String))))
	local function tell()
		version, children = version + 1, nil
		o.changed()
	end
	-- The measuring that says most about a key: the one that began nearest to it and knows it.
	local function pass_of(key)
		--: is(key, String)
		local best = nil --: is(best, Optional(Pass))
		for _, pass in ipairs(passes) do
			if is_below(key, pass.root) and pass.uses[key] and (not best or texts.size(pass.root) >= texts.size(best.root)) then best = pass end
		end
		return best
	end
	--: is_function(pass_of, { String }, { Optional(Pass) })
	local function begin(root)
		--: is(root, String)
		local running, stop_it = o.listing_of(root).follow_changes, function() end --: is_function(stop_it, {}, {})
		local pass = { root = root, uses = {}, state = running and "running" or "failed", why = not running and "it can't be measured" or nil, files = 0, stop = function() stop_it() end } --: is(pass, Pass)
		passes[#passes + 1] = pass
		if not running then return end
		local function key_of(own)
			--: is(own, String)
			return root == "" and own or own == "" and root or root .. "/" .. own
		end
		--: is_function(key_of, { String }, { String })
		local going = running({ started = function() end, heard = function(changed)
			if pass.state ~= "running" then return end
			for _, key in ipairs(changed.gone) do pass.uses[key_of(key)] = nil end
			for _, row in ipairs(changed.rows) do
				local use = space_use.use_of(row)
				use.key = key_of(use.key)
				pass.uses[use.key] = use
			end
			tell()
		end, interrupted = function(why)
			if pass.state ~= "running" then return end
			pass.state, pass.why = "failed", why
			tell()
		end })
		stop_it = going.stop
		local follow = going.follow_progress
		if follow then
			follow(function(progress)
				if pass.state ~= "running" then return end
				pass.files = progress.done
				if progress.total then pass.state = "done" end
				tell()
			end)
		end
	end
	--: is_function(begin, { String }, {})
	local function stop()
		for _, pass in ipairs(passes) do
			if pass.state == "running" then
				pass.state = "stopped"
				pass.stop()
			end
		end
		tell()
	end
	local function running_pass()
		for _, pass in ipairs(passes) do if pass.state == "running" then return pass end end
		return nil
	end
	--: is_function(running_pass, {}, { Optional(Pass) })
	local function children_now()
		local known = children
		if known then return known end
		local all, bytes = {}, {} --: is(all, Map(String, List(String))); is(bytes, Map(String, Number))
		for _, pass in ipairs(passes) do
			for key, use in pairs(pass.uses) do
				local parent = parent_of(key)
				if not parent or pass_of(key) ~= pass then continue end
				local list = all[parent] or {}
				list[#list + 1], bytes[key] = key, use.bytes
				all[parent] = list
			end
		end
		for _, list in pairs(all) do
			table.sort(list, function(a, b)
				local one, other = bytes[a] or 0, bytes[b] or 0
				if one ~= other then return one > other end
				return a < b
			end)
		end
		children = all
		return all
	end
	--: is_function(children_now, {}, { Map(String, List(String)) })
	local function use(key)
		--: is(key, String)
		local pass = pass_of(key)
		return pass and pass.uses[key]
	end
	--: is_function(use, { String }, { Optional(Use) })
	local function count_text(n, one, many)
		--: is(n, Number); is(one, String); is(many, String)
		return n == 1 and "1 " .. one or json.number(n) .. " " .. many
	end
	--: is_function(count_text, { Number, String, String }, { String })
	local own = { want = function(is_asked)
		local first = passes[1]
		if not first then return begin("") end
		if is_asked and first.state ~= "running" and first.state ~= "done" then
			passes = {}
			begin("")
			tell()
		end
	end, again = function()
		if not passes[1] then return end
		stop()
		passes = {}
		begin("")
		tell()
	end, stop = stop, is_running = function() return running_pass() ~= nil end, says = function()
		local pass = running_pass()
		return pass and "Measuring: " .. count_text(pass.files, "file", "files") or nil
	end, notes = function()
		local first = passes[1]
		local all = first and first.uses[""]
		if not first or first.state == "running" then return nil end
		if first.state == "failed" then return "Can't measure: " .. (first.why or "") .. "." end
		if not all then return nil end
		local written = o.written
		local size = written and written("contained_bytes", all.bytes) or json.number(all.bytes) .. " bytes"
		local out = { (all.unknown > 0 and "At least " or "") .. size .. " in " .. count_text(all.files, "file", "files") } --: is(out, List(String))
		if first.state == "stopped" then out[#out + 1] = "stopped early" end
		if all.unknown > 0 then out[#out + 1] = count_text(all.unknown, "folder", "folders") .. " unreadable" end
		-- What holds for every measuring is in the hover texts of the actions that start one (everything.shipped), as this line is beside the name.
		return table.concat(out, " · ")
	end, use = use, children = function(key) return children_now()[key] or NO_KEYS end, parent = parent_of, name = function(key) return key:match("[^/]*$") or key end, enter = function(key)
		local pass, own_use = pass_of(key), use(key)
		local all = pass and pass.uses[pass.root]
		if not pass or not own_use or not all or not own_use.is_folder or pass.root == key or pass.state == "running" then return end
		local depth = 0
		for _ in (texts.after(key, pass.root) or ""):gmatch("/") do depth = depth + 1 end
		if own_use.bytes >= all.bytes * COARSE and depth < space_use.MOST_DEPTH / 2 then return end
		-- The window's folder is the first and stays.
		if #passes > MOST then
			local old = table.remove(passes, 2)
			if old and old.state == "running" then old.stop() end
		end
		begin(key)
		tell()
	end, version = function() return version end, area = function(key)
		local known = use(key)
		return known and { size = known.bytes, has_inside = known.is_folder, smaller_count = known.smaller_count, smaller_size = known.smaller_bytes } or nil
	end } --: is(own, Measured)
	return own
end
--: is_function(M.new, { Options }, { Measured })

function M.supply(supply, measured, written)
	--: is(supply, arranging.Supply); is(measured, Measured); is(written, Optional(arranging.Written))
	local function is_measured(part)
		--: is(part, String)
		for _, one in ipairs(arranging.parts) do if one.id == part then return one.measured == true end end
		return false
	end
	--: is_function(is_measured, { String }, { Boolean })
	local function bytes_of(key)
		--: is(key, String)
		local use = measured.use(key)
		if use then return use.bytes end
		if supply.is_folder(key) then return nil end
		local own = supply.value(key, "size")
		return type(own) == "number" and own or nil
	end
	--: is_function(bytes_of, { String }, { Optional(Number) })
	local own = { keys = supply.keys, mark = function(key)
		local mark, bytes = supply.mark(key), bytes_of(key)
		-- Another mark once it's measured, so that it's filed again.
		return mark and bytes and mark .. "~" .. bytes or mark
	end, name = supply.name, is_folder = supply.is_folder, value = function(key, part)
		if is_measured(part) then return bytes_of(key) end
		return supply.value(key, part)
	end, sorts = function(key, part)
		if is_measured(part) then return bytes_of(key) end
		return supply.sorts(key, part)
	end, said = supply.said, properties = function(key)
		local out, bytes = supply.properties(key), bytes_of(key)
		if bytes then out[#out + 1] = { is = "number", name = "contained_bytes", number = bytes } end
		return out
	end, text = function(key, part, count)
		if not is_measured(part) then return supply.text(key, part, count) end
		local use, bytes = measured.use(key), bytes_of(key)
		if not bytes then return "" end
		local text = written and written("contained_bytes", bytes) or tostring(bytes)
		return use and use.unknown > 0 and "≥ " .. text or text
	end, want = supply.want, there = supply.there, reading = supply.reading, is_read = supply.is_read, is_least = function(key, part)
		local use = is_measured(part) and measured.use(key) or nil
		return use ~= nil and use.unknown > 0
	end } --: is(own, arranging.Supply)
	return own
end
--: is_function(M.supply, { arranging.Supply, Measured, Optional(arranging.Written) }, { arranging.Supply })

return M
