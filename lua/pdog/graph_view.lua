-- Shows a graph (graphs.graph) on a plane, with an outline of its nodes beside it (docs/metadata.md, "ComfyUI workflow graphs"). It's view only.
--
--   graph_view.find(doc, chain) -> the entry that is a graph: the first in chain, or else in the file, preferably with positions. nil: none
--   graph_view.read(doc, entry) -> the Graph, or nil and why not
--   graph_view.new({ around, graph, name, wrote }) -> GraphView. wrote(): the page is another one
--     page(sheet, colors, top) -> a ui.page_description Page; top: what is above it. large(): for its picture
--     plane: ui.zoomable_plane's. ask(): the outline gets the focus. search(): shows the search field. end_search() -> whether it was shown. copy_value(): of what is selected
local around_ = require("pdog.viewer")
local changes = require("object_store.change_tracking")
local comfyui = require("graphs.comfyui")
local controls = require("ui.control")
local drawings = require("graphs.drawing")
local fields = require("ui.text_field")
local graphs = require("graphs.graph")
local language = require("data.language")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local selections = require("window.data_exchange")
local shown = require("ui.window_renderer")
local things = require("ui.page_description")

local M = {}

--: extends(drawings.Shown, shown.LargeImage)
--: Kind = OneOf("placed", "unplaced")
--: Reader = { kind_of = Function({ language.Doc, language.ContainerContent }, { Optional(Kind) }), read = Function({ String }, { Optional(graphs.ParsedGraph), Optional(String) }) }
local readers = { { kind_of = comfyui.detect_format, read = comfyui.read } } --: is(readers, List(Reader))

-- How deep a graph is looked for, and in how many entries.
local DEEPEST, MOST = 4, 200
-- Text heights: the indentation per level, and the width of the arrow before a node.
local LEVEL, ARROW = 1, 1.5
-- Values with more bytes are below their name instead of beside it.
local LONG = 24

--: Options = { around = around_.ViewerContext, graph = graphs.Graph, name = String, wrote = Function({}, {}) }
--: is_data_type(Options)
-- part: of the node: "input", "output" or "value", with this index; nil: the node itself.
--: Line = { key = String, node = graphs.Node, part = Optional(OneOf("input", "output", "value")), index = Number }
--: GraphView = { page = Function({ looks.StyleSheet, drawings.Colors, List(things.PageElement) }, { things.Page }), large = Function({}, { Optional(shown.LargeImage) }), plane = planes.PlaneView, ask = Function({}, {}), search = Function({}, {}), end_search = Function({}, { Boolean }), copy_value = Function({}, {}) }

local function kind_at(doc, one)
	--: is(doc, language.Doc); is(one, language.Entry)
	--: returns(Optional(Kind))
	if one.node_type ~= "record" then return nil end
	for _, reader in ipairs(readers) do
		local kind = reader.kind_of(doc, doc.get_container_content(one.value_from, one.key))
		if kind then return kind end
	end
	return nil
end

function M.find_graph(doc, chain)
	--: is(doc, language.Doc); is(chain, List(language.Entry))
	--: returns(Optional(language.Entry))
	for _, one in ipairs(chain) do if kind_at(doc, one) then return one end end
	-- Breadth first, only through records.
	local level, unplaced, left = { doc.get_container_content(language.WHOLE, "") }, nil, MOST --: is(level, List(language.ContainerContent)); is(unplaced, Optional(language.Entry))
	for _ = 1, DEEPEST do
		local next_level = {} --: is(next_level, List(language.ContainerContent))
		for _, inside in ipairs(level) do
			for i = 1, math.min(left, inside.count) do
				local one = inside.entry(i)
				left = left - 1
				if not one or one.node_type ~= "record" then continue end
				local kind = kind_at(doc, one)
				if kind == "placed" then return one end
				if kind then unplaced = unplaced or one else next_level[#next_level + 1] = doc.get_container_content(one.value_from, one.key) end
			end
		end
		level = next_level
	end
	return unplaced
end

function M.read(doc, one)
	--: is(doc, language.Doc); is(one, language.Entry)
	--: returns(Optional(graphs.Graph), Optional(String))
	for _, reader in ipairs(readers) do
		if not reader.kind_of(doc, doc.get_container_content(one.value_from, one.key)) then continue end
		local found, why = reader.read(doc.get_text_range(one.value_from, one.value_to))
		if not found then return nil, why end
		return graphs.new(found), nil
	end
	return nil, "it isn't a graph"
end

local NONE = {} --: is(NONE, looks.StyleRule)
local MARKED = { name = "mark" } --: is(MARKED, looks.StyleRule)
-- Rules are cached, because a new table counts as a new rule.
local rules = {} --: is(rules, Map(String, looks.StyleRule))
local function rule_of(name, before, color)
	--: is(name, String); is(before, Optional(Number)); is(color, Optional(looks.Color))
	--: returns(looks.StyleRule)
	local text = ("%s %s %s"):format(name, before or "", color and color.value or "")
	local known = rules[text] or { name = name, padding_inline_start_rem = before, text_color = color } --: is(known, looks.StyleRule)
	rules[text] = known
	return known
end

function M.new(o)
	--: is(o, Options)
	--: returns(GraphView)
	local graph, around, noted = o.graph, o.around, changes.create_change_log()
	local plane, choice = around.kept:get_plane_view("graph"), around.kept:get_list_selection("graph")
	local open, lines, index_of = {}, {}, {} --: is(open, Set(graphs.Node)); is(lines, List(Line)); is(index_of, Map(String, Number))
	local searched = nil --: is(searched, Optional(fields.Field))
	-- By node and port: "i1" or "o1".
	local linked = {} --: is(linked, Map(graphs.Node, Map(String, List(graphs.Link))))
	local function link_at(node, port, link)
		--: is(node, graphs.Node); is(port, String); is(link, graphs.Link)
		--: returns()
		local ports = linked[node] or {}
		local all = ports[port] or {}
		all[#all + 1], ports[port], linked[node] = link, all, ports
	end
	for _, link in ipairs(graph.links) do
		link_at(link.source_node, "o" .. link.from_port, link)
		link_at(link.target_node, "i" .. link.to_port, link)
	end
	local function links_of(line)
		--: is(line, Line)
		--: returns(List(graphs.Link))
		return (linked[line.node] or {})[(line.part == "input" and "i" or "o") .. line.index] or {}
	end

	local function update()
		lines, index_of = {}, {}
		local function add(node, part, index)
			--: is(node, graphs.Node); is(part, Optional(OneOf("input", "output", "value"))); is(index, Number)
			--: returns()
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
		noted:record_change("lines")
	end
	-- What was open when it was saved.
	local active = choice.active_key
	local first = active and graph.nodes[tonumber(active:match("^n(%d+)")) or 0]
	if first and active and active:find("/", 1, true) then open[first] = true end
	update()

	local function line_of(key)
		--: is(key, Optional(String))
		--: returns(Optional(Line))
		noted:record_read("lines")
		return key and lines[index_of[key] or 0] or nil
	end
	local function toggle(node, is_open)
		--: is(node, graphs.Node); is(is_open, Boolean)
		--: returns()
		if (open[node] == true) == is_open then return end
		open[node] = is_open or nil
		update()
	end
	local function go_to(node, key)
		--: is(node, graphs.Node); is(key, Optional(String))
		--: returns()
		choice:set_selected_keys_and_activate_first({ key or "n" .. node.index })
		plane:scroll_into_view({ x = node.x, y = node.y, width = node.w, height = node.h })
	end
	-- Opens it so that as much as possible of what is in it is visible: a view scrolls to its active line, so first the last one is that, and then the node.
	local function open_whole(node)
		--: is(node, graphs.Node)
		--: returns()
		if open[node] then return end
		toggle(node, true)
		local key = "n" .. node.index
		around.timers:schedule_after(0, function()
			local last = index_of[key]
			local line = last and lines[last]
			while last do
				local below = lines[last + 1]
				if not below or below.node ~= node then break end
				last, line = last + 1, below
			end
			if choice.active_key ~= key or not line or line.key == key then return end
			local below = line.key
			choice:set_active_key(below)
			around.timers:schedule_after(0, function() if choice.active_key == below then choice:set_active_key(key) end end)
		end)
	end
	local function has_more(node)
		--: is(node, graphs.Node)
		--: returns(Boolean)
		return #node.values + #node.inputs + #node.outputs > 0
	end

	local source = { count_items = function()
		noted:record_read("lines")
		return #lines
	end, find_key_at = function(i)
		noted:record_read("lines")
		local line = lines[i]
		return line and line.key
	end, find_index_of = function(key)
		noted:record_read("lines")
		local at = index_of[key]
		if at then return at, true end
		-- That of the node, if it was closed.
		return index_of[key:match("^n%d+") or ""] or 1, false
	end, get_name = function(key)
		local line = lines[index_of[key] or 0]
		return line and line.node.title or ""
	end } --: is(source, controls.ItemSource)

	local function copied()
		--: returns(Optional(String), String)
		local out, said = {}, nil --: is(out, List(String)); is(said, Optional(String))
		for _, line in ipairs(lines) do
			if not choice:is_key_selected(line.key) then continue end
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
		local count = choice.selected_count
		return table.concat(out, "\n"), count > 1 and count .. " entries" or said or ""
	end

	local list = nil --: is(list, Optional(lists.ListBox))
	local function ask() if list then list:request_focus() end end
	list = lists.new({ name = "Nodes", item_source = source, source_queries = around.kept:get_item_query_queue():create_queries_for_source(source), list_selection = choice, open_items = function(keys)
		local line = line_of(keys[1])
		if not line then return end
		if not line.part then
			if open[line.node] then return toggle(line.node, false) end
			return open_whole(line.node)
		end
		local link = line.part ~= "value" and links_of(line)[1]
		if link then go_to(line.part == "input" and link.source_node or link.target_node, nil) end
	end, on_key_before_list = function(e)
		local line = line_of(choice.active_key)
		if not line or e.is_ctrl_pressed or e.is_shift_pressed or e.is_alt_pressed then return false end
		if e.key_name == "right" and not line.part and has_more(line.node) then
			if not open[line.node] then open_whole(line.node) else
				local below = lines[(index_of[line.key] or 0) + 1]
				if below then choice:set_selected_keys_and_activate_first({ below.key }) end
			end
		elseif e.key_name == "left" then
			if line.part then go_to(line.node, nil) else toggle(line.node, false) end
		else return false end
		return true
	end, get_copied_text = function()
		local text, said = copied()
		if text then around.show_message("Copied: " .. said) end
		return text
	end, get_tree_position = function(key)
		local line = line_of(key)
		if not line then return nil, nil end
		local level = { depth = line.part and 2 or 1, sibling_index = line.index, sibling_count = line.part and #line.node.values + #line.node.inputs + #line.node.outputs or #graph.nodes } --: is(level, controls.TreePosition)
		return level, not line.part and has_more(line.node) and open[line.node] == true or nil
	end, on_press_before_list = function(key, p)
		local line = line_of(key)
		if not line or line.part or p.is_shift_pressed or p.is_ctrl_pressed then return false end
		if plane.pressed_mark_key == key then
			-- Pressed in the graph: show what is in it.
			around.timers:schedule_after(0, function() open_whole(line.node) end)
			-- So that keys, such as those for copying, are about the node.
			ask()
			return false
		end
		if p.x > ARROW * around.person.get_text_style(16).size or not has_more(line.node) then return false end
		if open[line.node] then toggle(line.node, false) else open_whole(line.node) end
		return true
	end })

	-- The next line after the active one that contains this, also in nodes that are closed.
	local function find(wanted)
		--: is(wanted, String)
		--: returns()
		wanted = wanted:lower()
		if wanted == "" then return end
		local now = line_of(choice.active_key)
		local count, from = #graph.nodes, now and now.node.index or 1
		-- Where in the first node to go on: 0: at the node itself, then its values.
		local after = now and (now.part == "value" and now.index or now.part and #now.node.values or 0) or -1
		for step = 0, count do
			local node = graph.nodes[(from + step - 1) % count + 1]
			if not node then break end
			if (step > 0 or after < 0) and (node.title .. "\n" .. node.node_type):lower():find(wanted, 1, true) then return go_to(node, nil) end
			for i, value in ipairs(node.values) do
				if step == 0 and i <= after or not ((value.name or "") .. "\n" .. value.text):lower():find(wanted, 1, true) then continue end
				toggle(node, true)
				-- An empty one has no line.
				return go_to(node, index_of["n" .. node.index .. "/value" .. i] and "n" .. node.index .. "/value" .. i or nil)
			end
		end
		if now and not now.part and (now.node.title .. "\n" .. now.node.node_type):lower():find(wanted, 1, true) then return end
		around.show_message("Not found")
	end
	local function end_search()
		--: returns(Boolean)
		if not searched then return false end
		searched = nil
		o.wrote()
		ask()
		return true
	end

	local drawing, drawn_with, large, large_of = nil, nil, nil, nil --: is(drawing, Optional(drawings.Drawing)); is(drawn_with, Optional(drawings.Colors)); is(large, Optional(shown.LargeImage)); is(large_of, Optional(graphs.Node))
	local marks = {} --: is(marks, List(planes.PlaneMark))
	for i, node in ipairs(graph.nodes) do marks[i] = { key = "n" .. i, style_rule = nil, state_names = nil, x = node.x, y = node.y, width = node.w, height = node.h } end

	local function row_in(sheet)
		--: is(sheet, looks.StyleSheet)
		--: returns(Function({ String }, { List(things.TableCell) }))
		local function pale(name)
			--: is(name, String)
			--: returns(looks.StyleRule)
			return rule_of(name, 0.75, (sheet.much or NONE).text_color)
		end
		return function(key)
			--: is(key, String)
			local line = line_of(key)
			local out = {} --: is(out, List(things.TableCell))
			if not line then return out end
			local node, part = line.node, line.part
			if not part then
				local children = {} --: is(children, List(things.PageElement))
				if has_more(node) then children[1] = { discriminator = "group", key = "mark", style_rule = MARKED, children = { { discriminator = "text", key = "sign", style_rule = sheet[open[node] and "open" or "closed"] or NONE, text = "" } } } end
				children[#children + 1] = { discriminator = "text", key = "said", style_rule = rule_of("said", nil, nil), text = node.title }
				out[1] = { style_rule = rule_of("name", nil, nil), page_element = { discriminator = "group", key = "in", style_rule = sheet["in"], children = children } }
				local about = {} --: is(about, List(String))
				if node.node_type ~= node.title then about[1] = node.node_type end
				if node.state then about[#about + 1] = node.state end
				if #about > 0 then out[2] = { style_rule = pale("value"), text = table.concat(about, " · ") } end
				return out
			end
			local name = rule_of("name", LEVEL + ARROW, nil)
			if part == "value" then
				local value = node.values[line.index]
				if not value then return out end
				local is_long = #value.text > LONG or graphs.is_multiline(value)
				out[1] = { style_rule = name, text = value.name or is_long and "" or tostring(line.index) }
				if is_long and not value.name then out[1] = { style_rule = rule_of("comment", LEVEL + ARROW, nil), text = value.text }
				else out[2] = { style_rule = is_long and rule_of("comment", LEVEL + ARROW + 0.75, nil) or rule_of("value", 0.75, nil), text = value.text } end
				return out
			end
			local port, others = (part == "input" and node.inputs or node.outputs)[line.index], {} --: is(others, List(String))
			for _, link in ipairs(links_of(line)) do others[#others + 1] = (part == "input" and link.source_node or link.target_node).title end
			local type = port and port.data_type
			out[1] = { style_rule = rule_of("name", LEVEL + ARROW, (sheet.much or NONE).text_color), text = port and port.name or "" }
			out[2] = { style_rule = pale("value"), text = (#others > 0 and (part == "input" and "from " or "to ") .. table.concat(others, ", ") or "Not connected") .. (type and " · " .. type or "") }
			return out
		end
	end
	-- A table's rows are kept as long as this function is the same.
	local row, row_with = nil, nil --: is(row, Optional(Function({ String }, { List(things.TableCell) }))); is(row_with, Optional(looks.StyleSheet))

	return { plane = plane, ask = ask, search = function()
		local own = searched or fields.new({ text = "", now_ms = around.now_ms }, nil)
		searched = own
		own.edited_text:select_all()
		own:request_focus()
		o.wrote()
	end, end_search = end_search, copy_value = function()
		local text, said = copied()
		if not text then return end
		around.copy(selections.create_text_source(text))
		around.show_message("Copied: " .. said)
	end, large = function()
		local colors = drawn_with
		if not colors then return nil end
		local own = drawing or drawings.new(graph, { style = function(size) return around.person.get_text_style(size) end, colors = colors })
		drawing = own
		choice:get_active_key()
		local key = choice.active_key
		local node = key and graph.nodes[tonumber(key:match("^n(%d+)")) or 0]
		if not large or large_of ~= node then large, large_of = own:showing(node), node end
		return large
	end, page = function(sheet, colors, top)
		--: is(sheet, looks.StyleSheet); is(colors, drawings.Colors); is(top, List(things.PageElement))
		if colors ~= drawn_with then drawing, large, drawn_with = nil, nil, colors end
		local now, all = searched, {} --: is(all, List(things.PageElement))
		for i, one in ipairs(top) do all[i] = one end
		if graph.omitted_content then all[#all + 1] = { discriminator = "text", key = "left_out", style_rule = sheet.trouble, text = "Too large to show everything. Left out: " .. graph.omitted_content } end
		if now then
			all[#all + 1] = { discriminator = "field", key = "search", accessible_name = "Find", text_field = now, is_search_field = true, on_editing_ended = function(how)
				if how == "enter" then
					find(now:get_text())
					now:request_focus()
					o.wrote()
				elseif how == "escape" then end_search() end
			end }
		end
		if not row or row_with ~= sheet then row, row_with = row_in(sheet), sheet end
		local rows = row
		return { title = o.name, style_sheet = sheet, header_elements = all, main_element = { discriminator = "plane", key = "graph", accessible_name = o.name, content_width = graph.w, content_height = graph.h, picture_name = "graph", plane_view = plane, marks = marks, list_box = list },
			sidebar = { discriminator = "group", key = "outline", accessible_name = "Nodes", children = { { discriminator = "table", key = "nodes", style_rule = sheet.table, row_style_rule = sheet.row, accessible_name = "Nodes", columns = { { name = "Name" }, { name = "Value" } }, item_source = source, create_row_cells = rows, list_box = list } } } }
	end }
end

return M
