-- Shows a graph (graphs.graph) on a plane, with an outline of its nodes beside it (docs/metadata.md, "Graphs"). It's view only.
--
--   graph_view.find(doc, chain) -> the entry that is a graph: the first in chain, or else in the file, preferably with positions. nil: none
--   graph_view.read(doc, entry) -> the Graph, or nil and why not
--   graph_view.new({ around, graph, name, wrote }) -> GraphView. wrote(): the page is another one
--     page(sheet, colors, top) -> a ui.things Page; top: what is above it. large(): for its picture
--     plane: ui.plane's. ask(): the outline gets the focus. search(): shows the search field. end_search() -> whether it was shown. copy_value(): of what is selected
local around_ = require("everything.way")
local changes = require("things.changes")
local comfyui = require("graphs.comfyui")
local controls = require("ui.control")
local drawings = require("graphs.drawing")
local fields = require("ui.field")
local graphs = require("graphs.graph")
local language = require("data.language")
local lists = require("ui.list")
local looks = require("ui.looks")
local planes = require("ui.plane")
local selections = require("window.selections")
local shown = require("ui.shown")
local things = require("ui.things")

local M = {}

--: extends(drawings.Shown, shown.Large)
--: Kind = OneOf("placed", "unplaced")
--: Reader = { kind_of = Function({ language.Doc, language.Inside }, { Optional(Kind) }), read = Function({ String }, { Optional(graphs.Found), Optional(String) }) }
local readers = { { kind_of = comfyui.kind_of, read = comfyui.read } } --: is(readers, List(Reader))

-- How deep a graph is looked for, and in how many entries.
local DEEPEST, MOST = 4, 200
-- Text heights: the indentation per level, and the width of the arrow before a node.
local LEVEL, ARROW = 1, 1.5
-- Values with more bytes are below their name instead of beside it.
local LONG = 24

--: Options = { around = around_.Around, graph = graphs.Graph, name = String, wrote = Function({}, {}) }
-- part: of the node: "input", "output" or "value", with this index; nil: the node itself.
--: Line = { key = String, node = graphs.Node, part = Optional(OneOf("input", "output", "value")), index = Number }
--: GraphView = { page = Function({ looks.Sheet, drawings.Colors, List(things.Thing) }, { things.Page }), large = Function({}, { Optional(shown.Large) }), plane = planes.Plane, ask = Function({}, {}), search = Function({}, {}), end_search = Function({}, { Boolean }), copy_value = Function({}, {}) }

local function kind_at(doc, one)
	--: is(doc, language.Doc); is(one, language.Entry)
	if one.kind ~= "record" then return nil end
	for _, reader in ipairs(readers) do
		local kind = reader.kind_of(doc, doc.inside(one.value_from, one.key))
		if kind then return kind end
	end
	return nil
end
--: is_function(kind_at, { language.Doc, language.Entry }, { Optional(Kind) })

function M.find(doc, chain)
	--: is(doc, language.Doc); is(chain, List(language.Entry))
	for _, one in ipairs(chain) do if kind_at(doc, one) then return one end end
	-- Breadth first, only through records.
	local level, unplaced, left = { doc.inside(language.WHOLE, "") }, nil, MOST --: is(level, List(language.Inside)); is(unplaced, Optional(language.Entry))
	for _ = 1, DEEPEST do
		local next_level = {} --: is(next_level, List(language.Inside))
		for _, inside in ipairs(level) do
			for i = 1, math.min(left, inside.count) do
				local one = inside.entry(i)
				left = left - 1
				if not one or one.kind ~= "record" then continue end
				local kind = kind_at(doc, one)
				if kind == "placed" then return one end
				if kind then unplaced = unplaced or one else next_level[#next_level + 1] = doc.inside(one.value_from, one.key) end
			end
		end
		level = next_level
	end
	return unplaced
end
--: is_function(M.find, { language.Doc, List(language.Entry) }, { Optional(language.Entry) })

function M.read(doc, one)
	--: is(doc, language.Doc); is(one, language.Entry)
	for _, reader in ipairs(readers) do
		if not reader.kind_of(doc, doc.inside(one.value_from, one.key)) then continue end
		local found, why = reader.read(doc.between(one.value_from, one.value_to))
		if not found then return nil, why end
		return graphs.new(found), nil
	end
	return nil, "it isn't a graph"
end
--: is_function(M.read, { language.Doc, language.Entry }, { Optional(graphs.Graph), Optional(String) })

local NONE = {} --: is(NONE, looks.Rule)
local MARKED = { name = "mark" } --: is(MARKED, looks.Rule)
-- Rules are cached, because a new table counts as a new rule.
local rules = {} --: is(rules, Map(String, looks.Rule))
local function rule_of(name, before, color)
	--: is(name, String); is(before, Optional(Number)); is(color, Optional(looks.Color))
	local text = ("%s %s %s"):format(name, before or "", color and color.value or "")
	local known = rules[text] or { name = name, before = before, color = color } --: is(known, looks.Rule)
	rules[text] = known
	return known
end
--: is_function(rule_of, { String, Optional(Number), Optional(looks.Color) }, { looks.Rule })

function M.new(o)
	--: is(o, Options)
	local graph, around, noted = o.graph, o.around, changes.new()
	local plane, choice = around.kept:plane("graph"), around.kept:choice("graph")
	local open, lines, index_of = {}, {}, {} --: is(open, Set(graphs.Node)); is(lines, List(Line)); is(index_of, Map(String, Number))
	local searched = nil --: is(searched, Optional(fields.Field))
	-- By node and port: "i1" or "o1".
	local linked = {} --: is(linked, Map(graphs.Node, Map(String, List(graphs.Link))))
	local function link_at(node, port, link)
		--: is(node, graphs.Node); is(port, String); is(link, graphs.Link)
		local ports = linked[node] or {}
		local all = ports[port] or {}
		all[#all + 1], ports[port], linked[node] = link, all, ports
	end
	for _, link in ipairs(graph.links) do
		link_at(link.from, "o" .. link.from_port, link)
		link_at(link.to, "i" .. link.to_port, link)
	end
	local function links_of(line)
		--: is(line, Line)
		return (linked[line.node] or {})[(line.part == "input" and "i" or "o") .. line.index] or {}
	end
	--: is_function(links_of, { Line }, { List(graphs.Link) })

	local function update()
		lines, index_of = {}, {}
		local function add(node, part, index)
			--: is(node, graphs.Node); is(part, Optional(OneOf("input", "output", "value"))); is(index, Number)
			local key = "n" .. node.index .. (part and "/" .. part .. index or "")
			local line = { key = key, node = node, part = part, index = index } --: is(line, Line)
			lines[#lines + 1] = line
			index_of[key] = #lines
		end
		for _, node in ipairs(graph.nodes) do
			add(node, nil, node.index)
			if not open[node] then continue end
			for i, value in ipairs(node.values) do if value.text ~= "" or value.name then add(node, "value", i) end end
			for i, port in ipairs(node.inputs) do
				local line = { key = "", node = node, part = "input", index = i } --: is(line, Line)
				-- What has a value is already there as that.
				if not port.value or #links_of(line) > 0 then add(node, "input", i) end
			end
			for i in ipairs(node.outputs) do add(node, "output", i) end
		end
		noted:wrote("lines")
	end
	-- What was open when it was saved.
	local active = choice.active
	local first = active and graph.nodes[tonumber(active:match("^n(%d+)")) or 0]
	if first and active and active:find("/", 1, true) then open[first] = true end
	update()

	local function line_of(key)
		--: is(key, Optional(String))
		noted:read("lines")
		return key and lines[index_of[key] or 0] or nil
	end
	--: is_function(line_of, { Optional(String) }, { Optional(Line) })
	local function toggle(node, is_open)
		--: is(node, graphs.Node); is(is_open, Boolean)
		if (open[node] == true) == is_open then return end
		open[node] = is_open or nil
		update()
	end
	local function go_to(node, key)
		--: is(node, graphs.Node); is(key, Optional(String))
		choice:only({ key or "n" .. node.index })
		plane:bring({ x = node.x, y = node.y, w = node.w, h = node.h })
	end
	-- Opens it so that as much as possible of what is in it is visible: a view scrolls to its active line, so first the last one is that, and then the node.
	local function open_whole(node)
		--: is(node, graphs.Node)
		if open[node] then return end
		toggle(node, true)
		local key = "n" .. node.index
		around.timers:after(0, function()
			local last = index_of[key]
			local line = last and lines[last]
			while last do
				local below = lines[last + 1]
				if not below or below.node ~= node then break end
				last, line = last + 1, below
			end
			if choice.active ~= key or not line or line.key == key then return end
			local below = line.key
			choice:activate(below)
			around.timers:after(0, function() if choice.active == below then choice:activate(key) end end)
		end)
	end
	local function has_more(node) return #node.values + #node.inputs + #node.outputs > 0 end
	--: is_function(has_more, { graphs.Node }, { Boolean })

	local source = { count = function()
		noted:read("lines")
		return #lines
	end, key_at = function(i)
		noted:read("lines")
		local line = lines[i]
		return line and line.key
	end, index_of = function(key)
		noted:read("lines")
		local at = index_of[key]
		if at then return at, true end
		-- That of the node, if it was closed.
		return index_of[key:match("^n%d+") or ""] or 1, false
	end, name = function(key)
		local line = lines[index_of[key] or 0]
		return line and line.node.title or ""
	end } --: is(source, controls.Source)

	local function copied()
		local out, said = {}, nil --: is(out, List(String)); is(said, Optional(String))
		for _, line in ipairs(lines) do
			if not choice:has(line.key) then continue end
			local node, value = line.node, line.part == "value" and line.node.values[line.index] or nil
			if value then
				out[#out + 1], said = value.text, value.name or "value"
			elseif line.part then
				local port = (line.part == "input" and node.inputs or node.outputs)[line.index]
				out[#out + 1], said = port and port.name or "", port and port.name or ""
			else
				out[#out + 1], said = node.title, node.title
				for _, each in ipairs(node.values) do out[#out + 1] = (each.name and each.name .. ": " or "") .. each.text end
			end
		end
		if #out == 0 then return nil, "" end
		local count = choice.count
		return table.concat(out, "\n"), count > 1 and count .. " entries" or said or ""
	end
	--: is_function(copied, {}, { Optional(String), String })

	local list = nil --: is(list, Optional(lists.ListBox))
	local function ask() if list then list:ask() end end
	list = lists.new({ name = "Nodes", source = source, asked = around.kept:asking():of(source), choice = choice, open = function(keys)
		local line = line_of(keys[1])
		if not line then return end
		if not line.part then
			if open[line.node] then return toggle(line.node, false) end
			return open_whole(line.node)
		end
		local link = line.part ~= "value" and links_of(line)[1]
		if link then go_to(line.part == "input" and link.from or link.to, nil) end
	end, first = function(e)
		local line = line_of(choice.active)
		if not line or e.ctrl or e.shift or e.alt then return false end
		if e.key == "right" and not line.part and has_more(line.node) then
			if not open[line.node] then open_whole(line.node) else
				local below = lines[(index_of[line.key] or 0) + 1]
				if below then choice:only({ below.key }) end
			end
		elseif e.key == "left" then
			if line.part then go_to(line.node, nil) else toggle(line.node, false) end
		else return false end
		return true
	end, copy = function()
		local text, said = copied()
		if text then around.say("Copied: " .. said) end
		return text
	end, level = function(key)
		local line = line_of(key)
		if not line then return nil, nil end
		local level = { level = line.part and 2 or 1, index = line.index, count = line.part and #line.node.values + #line.node.inputs + #line.node.outputs or #graph.nodes } --: is(level, controls.Level)
		return level, not line.part and has_more(line.node) and open[line.node] == true or nil
	end, pressed = function(key, p)
		local line = line_of(key)
		if not line or line.part or p.shift or p.ctrl then return false end
		if plane.pressed == key then
			-- Pressed in the graph: show what is in it.
			around.timers:after(0, function() open_whole(line.node) end)
			-- So that keys, such as those for copying, are about the node.
			ask()
			return false
		end
		if p.x > ARROW * around.person.style(16).size or not has_more(line.node) then return false end
		if open[line.node] then toggle(line.node, false) else open_whole(line.node) end
		return true
	end })

	-- The next line after the active one that contains this, also in nodes that are closed.
	local function find(wanted)
		--: is(wanted, String)
		wanted = wanted:lower()
		if wanted == "" then return end
		local now = line_of(choice.active)
		local count, from = #graph.nodes, now and now.node.index or 1
		-- Where in the first node to go on: 0: at the node itself, then its values.
		local after = now and (now.part == "value" and now.index or now.part and #now.node.values or 0) or -1
		for step = 0, count do
			local node = graph.nodes[(from + step - 1) % count + 1]
			if not node then break end
			if (step > 0 or after < 0) and (node.title .. "\n" .. node.type):lower():find(wanted, 1, true) then return go_to(node, nil) end
			for i, value in ipairs(node.values) do
				if step == 0 and i <= after or not ((value.name or "") .. "\n" .. value.text):lower():find(wanted, 1, true) then continue end
				toggle(node, true)
				-- An empty one has no line.
				return go_to(node, index_of["n" .. node.index .. "/value" .. i] and "n" .. node.index .. "/value" .. i or nil)
			end
		end
		if now and not now.part and (now.node.title .. "\n" .. now.node.type):lower():find(wanted, 1, true) then return end
		around.say("Not found")
	end
	local function end_search()
		if not searched then return false end
		searched = nil
		o.wrote()
		ask()
		return true
	end
	--: is_function(end_search, {}, { Boolean })

	local drawing, drawn_with, large, large_of = nil, nil, nil, nil --: is(drawing, Optional(drawings.Drawing)); is(drawn_with, Optional(drawings.Colors)); is(large, Optional(shown.Large)); is(large_of, Optional(graphs.Node))
	local marks = {} --: is(marks, List(planes.Mark))
	for i, node in ipairs(graph.nodes) do marks[i] = { key = "n" .. i, look = nil, states = nil, x = node.x, y = node.y, w = node.w, h = node.h } end

	local function row_in(sheet)
		--: is(sheet, looks.Sheet)
		local function pale(name) return rule_of(name, 0.75, (sheet.much or NONE).color) end
		--: is_function(pale, { String }, { looks.Rule })
		return function(key)
			--: is(key, String)
			local line = line_of(key)
			local out = {} --: is(out, List(things.Cell))
			if not line then return out end
			local node, part = line.node, line.part
			if not part then
				local children = {} --: is(children, List(things.Thing))
				if has_more(node) then children[1] = { kind = "group", key = "mark", look = MARKED, children = { { kind = "text", key = "sign", look = sheet[open[node] and "open" or "closed"] or NONE, text = "" } } } end
				children[#children + 1] = { kind = "text", key = "said", look = rule_of("said", nil, nil), text = node.title }
				out[1] = { look = rule_of("name", nil, nil), thing = { kind = "group", key = "in", look = sheet["in"], children = children } }
				local about = {} --: is(about, List(String))
				if node.type ~= node.title then about[1] = node.type end
				if node.state then about[#about + 1] = node.state end
				if #about > 0 then out[2] = { look = pale("value"), text = table.concat(about, " · ") } end
				return out
			end
			local name = rule_of("name", LEVEL + ARROW, nil)
			if part == "value" then
				local value = node.values[line.index]
				if not value then return out end
				local is_long = #value.text > LONG or graphs.long(value)
				out[1] = { look = name, text = value.name or is_long and "" or tostring(line.index) }
				if is_long and not value.name then out[1] = { look = rule_of("comment", LEVEL + ARROW, nil), text = value.text }
				else out[2] = { look = is_long and rule_of("comment", LEVEL + ARROW + 0.75, nil) or rule_of("value", 0.75, nil), text = value.text } end
				return out
			end
			local port, others = (part == "input" and node.inputs or node.outputs)[line.index], {} --: is(others, List(String))
			for _, link in ipairs(links_of(line)) do others[#others + 1] = (part == "input" and link.from or link.to).title end
			local type = port and port.type
			out[1] = { look = rule_of("name", LEVEL + ARROW, (sheet.much or NONE).color), text = port and port.name or "" }
			out[2] = { look = pale("value"), text = (#others > 0 and (part == "input" and "from " or "to ") .. table.concat(others, ", ") or "Not connected") .. (type and " · " .. type or "") }
			return out
		end
	end
	--: is_function(row_in, { looks.Sheet }, { Function({ String }, { List(things.Cell) }) })
	-- A table's rows are kept as long as this function is the same.
	local row, row_with = nil, nil --: is(row, Optional(Function({ String }, { List(things.Cell) }))); is(row_with, Optional(looks.Sheet))

	return { plane = plane, ask = ask, search = function()
		local own = searched or fields.new({ text = "", now_ms = around.now_ms }, nil)
		searched = own
		own.on:select_all()
		own:ask()
		o.wrote()
	end, end_search = end_search, copy_value = function()
		local text, said = copied()
		if not text then return end
		around.copy(selections.text(text))
		around.say("Copied: " .. said)
	end, large = function()
		local colors = drawn_with
		if not colors then return nil end
		local own = drawing or drawings.new(graph, { style = function(size) return around.person.style(size) end, colors = colors })
		drawing = own
		choice:the_active()
		local key = choice.active
		local node = key and graph.nodes[tonumber(key:match("^n(%d+)")) or 0]
		if not large or large_of ~= node then large, large_of = own:showing(node), node end
		return large
	end, page = function(sheet, colors, top)
		--: is(sheet, looks.Sheet); is(colors, drawings.Colors); is(top, List(things.Thing))
		if colors ~= drawn_with then drawing, large, drawn_with = nil, nil, colors end
		local now, all = searched, {} --: is(all, List(things.Thing))
		for i, one in ipairs(top) do all[i] = one end
		if graph.left_out then all[#all + 1] = { kind = "text", key = "left_out", look = sheet.trouble, text = "Too large to show everything. Left out: " .. graph.left_out } end
		if now then
			all[#all + 1] = { kind = "field", key = "search", label = "Find", field = now, search = true, done = function(how)
				if how == "enter" then
					find(now:text())
					now:ask()
					o.wrote()
				elseif how == "escape" then end_search() end
			end }
		end
		if not row or row_with ~= sheet then row, row_with = row_in(sheet), sheet end
		local rows = row
		return { title = o.name, look = sheet, top = all, main = { kind = "plane", key = "graph", label = o.name, w = graph.w, h = graph.h, picture = "graph", plane = plane, marks = marks, list = list },
			side = { kind = "group", key = "outline", label = "Nodes", children = { { kind = "table", key = "nodes", look = sheet.table, row_look = sheet.row, name = "Nodes", columns = { { name = "Name" }, { name = "Value" } }, source = source, row = rows, list = list } } } }
	end }
end
--: is_function(M.new, { Options }, { GraphView })

return M
