-- A folder is the things in it, each as it looks itself, and not a table of what they're called.
--
--   folder({ look, blank, reads }) -> a Way. look(size) -> the look with things of that size. blank: a picture with nothing on it
local changes = require("things.changes")
local controls = require("ui.control")
local json = require("web.json")
local lists = require("ui.list")
local looks = require("ui.looks")
local paints = require("draw.paint")
local thing = require("everything.thing")
local things = require("ui.things")
local tree = require("ui.tree")
local way = require("everything.way")

--: local Thing = thing.Thing
--: Options = { look = Function({ Number }, { looks.Sheet }), blank = paints.Image }

-- Logical pixels.
local WIDE, HIGH = 760, 540
local NONE = {} --: is(NONE, looks.Rule)

local function is_before(a, b)
	--: is(a, String)
	--: is(b, String)
	local one, other = a:lower(), b:lower()
	-- A name comes before the same with more behind it, whatever their endings are.
	local stem, other_stem = one:match("^(.+)%.[^.]*$") or one, other:match("^(.+)%.[^.]*$") or other
	if stem ~= other_stem then return stem < other_stem end
	if one == other then return a < b end
	return one < other
end

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local reach, types, folder_at, kept, noted = around.reach, around.types, around.part.at, around.kept, changes.new()
		local saved = around.saved
		local was, scale = type(saved) == "table" and saved.is == "object" and saved.fields.scale or nil, 1
		if type(was) == "number" then scale = was end
		local by_name, order, trouble, is_closed, token = {}, {}, nil, false, 0
		--: is(by_name, Map(String, Thing)); is(order, List(String)); is(trouble, Optional(String)); is(token, Number)
		local over = nil --: is(over, Optional(String))
		local look_again, is_told = nil, false
		--: is(look_again, Optional(Function({}, {})))
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))

		local source = { count = function()
			noted:read("all")
			return #order
		end, key_at = function(i) return order[i] end, index_of = function(key)
			local first, last = 1, #order + 1
			while first < last do
				local middle = math.floor((first + last) / 2)
				if is_before(order[middle] or "", key) then first = middle + 1 else last = middle end
			end
			return first, order[first] == key
		end, name = function(key) return key end } --: is(source, controls.Source)
		local choice = kept:choice("all")
		local list = nil --: is(list, Optional(lists.ListBox))
		local function chosen()
			local out = {} --: is(out, List(Thing))
			for _, key in ipairs(list and list:chosen() or {}) do
				local one = by_name[key]
				if one then out[#out + 1] = one end
			end
			return out
		end
		--: is_function(chosen, {}, { List(Thing) })
		local made = lists.new({ name = around.thing.name, source = source, asked = kept:asking():of(source), choice = choice, open = function(keys)
			local all = {} --: is(all, List(Thing))
			for _, key in ipairs(keys) do
				local one = by_name[key]
				if one then all[#all + 1] = one end
			end
			around.run("open", all)
		end })
		list = made
		made:ask()

		local function rule(name)
			--: is(name, String)
			return o.look(scale)[name] or NONE
		end
		--: is_function(rule, { String }, { looks.Rule })
		local function row(key)
			--: is(key, String)
			local one, seen = by_name[key], nil
			--: is(seen, Optional(things.Cell))
			local small = one and around.small(one)
			if small and small.picture then
				seen = { look = rule("small"), thing = { kind = "group", key = "middle", look = rule("middle"), children = { { kind = "picture", key = "picture", look = rule("seen"), picture = key, label = "" } } } }
			elseif one and thing.part(types, one, "folders.folder.Folder") then seen = { look = rule("place"), text = small and small.text or "" }
			elseif small and small.text then seen = { look = rule("words"), text = small.text }
			else seen = { look = rule("other"), text = key:match("%.(%w+)$") or "" } end
			return { seen, { look = rule("title"), text = key } }
		end
		--: is_function(row, { String }, { List(things.Cell) })

		local function came(all)
			--: is(all, Map(String, Thing))
			by_name, order = all, {}
			for name in pairs(all) do order[#order + 1] = name end
			table.sort(order, is_before)
			noted:wrote("all")
		end
		local view = { page = function()
			noted:read("page")
			noted:read("all")
			local main = { kind = "table", key = "all", look = rule("table"), row_look = rule("row"), states = { over == "" and "over" or nil }, name = around.thing.name, columns = { { name = "What it is" }, { name = "Name" } },
				source = source, row = row, row_states = function(key) return { over == key and "over" or nil } end, list = made } --: is(main, things.Thing)
			if #order == 0 then main = { kind = "text", key = "nothing", look = rule("nothing"), text = trouble or "Nothing is in here.", live = "status" } end
			return { title = around.thing.name, look = o.look(scale), top = {}, main = main }
		end, size = function() return WIDE, HIGH end, close = function(done)
			is_closed = true
			done()
		end, out = function() return { is = "object", fields = { scale = scale } } end,
			actions = way.no_actions, pictures = function(name)
				local one = by_name[name]
				local small = one and around.small(one)
				return small and small.picture or o.blank
			end, zoom = function(by)
				scale = math.max(0.5, math.min(4, scale * by))
				noted:wrote("page")
				around.keep()
			end, looked = function() if look_again then look_again() end end, reload = function(done)
				hearers[#hearers + 1] = done
				local all = {} --: is(all, List(Thing))
				for _, one in pairs(by_name) do all[#all + 1] = one end
				around.small_again(all)
				if look_again then look_again() end
			end, is_paper = true,
			things = { chosen = chosen, choose = function(one) choice:only({ one.name }) end, renamed = function(from, to) if choice:has(from) then choice:only({ to }) end end, over = function(paths)
				local now = nil --: is(now, Optional(String))
				if paths then
					now = ""
					for _, path in ipairs(paths) do
						for part in path:gmatch("[^/]+") do
							local one = by_name[tree.key_of(part)]
							if one and thing.part(types, one, "folders.folder.Folder") then now = one.name end
						end
					end
				end
				if now == over then return end
				over = now
				noted:wrote("page")
			end, at = function(paths)
				for _, path in ipairs(paths) do
					for part in path:gmatch("[^/]+") do
						local one = by_name[tree.key_of(part)]
						if one then return one end
					end
				end
				return nil
			end } } --: is(view, way.View)

		look_again = function()
			token = token + 1
			local mine = token
			thing.list(reach, types, folder_at, function(listed, why)
				if is_closed or mine ~= token then return end
				local all = {} --: is(all, Map(String, Thing))
				trouble = not listed and why or nil
				-- As file managers have it: what begins with a dot is for programs.
				for _, one in ipairs(listed or {}) do if one.name:sub(1, 1) ~= "." then all[one.name] = one end end
				came(all)
				local heard = hearers
				hearers = {}
				for _, hear in ipairs(heard) do hear(trouble) end
				if is_told then return end
				is_told = true
				told(view)
			end)
		end
		look_again()
		around.follow(folder_at, function() if look_again then look_again() end end)
	end
	local own = { id = "folder", shows = "folders.folder.Folder", open = open } --: is(own, way.Way)
	return own
end
