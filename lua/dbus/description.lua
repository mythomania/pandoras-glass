-- What a program on a bus says about its objects ("D-Bus Specification", "Introspection Data Format"), as data.
--
--   description.read(xml) -> a Description, or nil and why. The xml is what an object answers to Introspect, or a file from
--     share/dbus-1/interfaces, which many programs install and which often says more, in comments
--   description.with_docs(live, others) -> live, with the texts that others (List(Interface), such as from files) have about the
--     same members, where it has none itself. What there is, and its types, stays what the object said
--   description.member(interface, name) -> its Callable, Signal or Property, or nil for each
--
-- What descriptions don't say is nil or "" here, and never guessed:
--   - what a method changes, and whether it can be undone. A property that is read changes nothing by the specification
--   - which errors there are, and which of them only hold for now (dbus.notes)
--   - what a number, a text or a path stands for: an enumeration, a unit, a file. arg.docs has it in words, for some
--   - which keys a dictionary of variants, a{sv}, can have. For some, member.keys has what the documentation says
--   - the names of the fields of a struct
--   - what can stop something that has begun, or says how far it is
local types = require("dbus.signature_types")
local xml = require("dbus.xml")

local M = {}

-- notes: the annotations, by their full names.
-- name: "" if it has none.
--: Arg = { name = String, signature = String, docs = String, notes = Map(String, String) }
-- A key that a dictionary of variants of this member can have, from the documentation. is_result: it's in what comes back, for methods
-- often by a signal of another object.
--: Key = { name = String, signature = String, docs = String, is_result = Boolean }
-- is_silent: it never answers. is_old: it's only there for programs that still use it.
--: Callable = { name = String, inputs = List(Arg), outputs = List(Arg), docs = String, notes = Map(String, String), keys = List(Key), is_silent = Boolean, is_old = Boolean }
--: Signal = { name = String, args = List(Arg), docs = String, notes = Map(String, String), keys = List(Key), is_old = Boolean }
-- tells, when it changes: "value" and what it is now, "name" and only that it did, "never", or "constant": it doesn't change while the
-- object is there. is_said: whether the description says so; otherwise it's what the specification presumes, and often wrong.
--: Property = { name = String, signature = String, can_read = Boolean, can_write = Boolean, tells = String, is_said = Boolean, docs = String, notes = Map(String, String), is_old = Boolean }
--: Interface = { name = String, methods = List(Callable), signals = List(Signal), properties = List(Property), docs = String, notes = Map(String, String) }
-- children: the paths of the objects directly below, relative to this one. problems: what was left out, and why.
--: Description = { interfaces = List(Interface), children = List(String), problems = List(String) }

local SPEC = "org.freedesktop.DBus."
local TELLS = { ["true"] = "value", invalidates = "name", ["const"] = "constant", ["false"] = "never" }
--: is(TELLS, Map(String, String))

-- A text without the indentation that all of its lines have. The first may start right after what opened the comment.
local function flush_left(text)
	--: is(text, String)
	--: returns(String)
	local first, rest = text:match("^[ \t]*([^\n]*)(.*)$")
	local least = nil
	for space in (rest or ""):gmatch("\n([ \t]*)%S") do
		if not least or #space < least then least = #space end
	end
	local out = (first or "") .. (rest or ""):gsub("\n" .. ("[ \t]"):rep(least or 0), "\n")
	return (out:gsub("[ \t]+\n", "\n"):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function all_text(element)
	--: is(element, xml.Element)
	--: returns(String)
	local parts = { element.text }
	for _, child in ipairs(element.children) do parts[#parts + 1] = all_text(child) end
	return table.concat(parts, "\n")
end

-- Telepathy's docstring and the doc of others stand inside; the comments of gtk-doc and of GDBus before.
local function docs_of(element)
	--: is(element, xml.Element)
	--: returns(String)
	for _, child in ipairs(element.children) do
		local kind = child.name:match("([^:]*)$")
		if kind == "docstring" or kind == "doc" then return flush_left(all_text(child)) end
	end
	return flush_left(element.comment)
end

local function notes_of(element)
	--: is(element, xml.Element)
	--: returns(Map(String, String))
	local notes = {}
	--: is(notes, Map(String, String))
	for _, child in ipairs(element.children) do
		local name = child.attributes.name
		if child.name == "annotation" and name then notes[name] = child.attributes.value or "" end
	end
	return notes
end

-- gtk-doc: "@name: text", up to the next one or an empty line.
local function docs_of_arg(docs, name)
	--: is(docs, String)
	--: is(name, String)
	--: returns(String)
	if name == "" then return "" end
	local found = ""
	for line in (docs .. "\n"):gmatch("([^\n]*)\n") do
		local about, text = line:match("^%s*@([%w_%-]+):%s*(.*)$")
		if found ~= "" then
			if about or not line:find("%S") then break end
			found = found .. " " .. line:gsub("^%s+", "")
		elseif about == name then
			found = text or ""
		end
	end
	return found
end

-- The two ways in which documentation writes a key with its type: ReStructuredText, as in "* ``modal`` (``b``)", and DocBook, as in
-- "<term>error_message s</term>".
local function keys_of(docs)
	--: is(docs, String)
	--: returns(List(Key))
	local keys, is_result = {}, false
	--: is(keys, List(Key))
	local last, depth = nil, 0
	--: is(last, Optional(Key))
	for line in (docs .. "\n"):gmatch("([^\n]*)\n") do
		local space, name, signature = line:match("^(%s*)[%*%-] ``([^`]+)`` ?%(``([^`]+)``")
		if not name then space, name, signature = line:match("^(%s*).-<term>([%w_%.%-]+) ([%a%(%){}]+)</term>") end
		if space and name and signature and types.parse_single_type(signature) then
			local key = { name = name, signature = signature, docs = "", is_result = is_result }
			--: is(key, Key)
			keys[#keys + 1] = key
			last, depth = keys[#keys], #space
		elseif line:find("%S") then
			local indent = #(line:match("^%s*") or "")
			if last and indent > depth then
				last.docs = (last.docs .. " " .. line:gsub("^%s+", ""):gsub("</?[%a]+>", "")):gsub("^ ", "")
			else
				last = nil
				if line:find("results get returned", 1, true) or line:find("results? .*via the") then is_result = true end
			end
		end
	end
	return keys
end

local function flag(notes, name)
	--: is(notes, Map(String, String))
	--: is(name, String)
	--: returns(Boolean)
	return notes[SPEC .. name] == "true"
end

function M.read(text)
	--: is(text, String)
	--: returns(Optional(Description), Optional(String))
	local root, why = xml.read(text)
	if not root then return nil, why end
	if root.name ~= "node" then return nil, "a description starts with <node>, not <" .. root.name .. ">" end
	local interfaces, children, problems = {}, {}, {}
	--: is(interfaces, List(Interface))
	--: is(children, List(String))
	--: is(problems, List(String))

	local function args_of(element, docs, where)
		--: is(element, xml.Element)
		--: is(docs, String)
		--: is(where, String)
		--: returns(List(Arg), List(Arg))
		local inputs, outputs = {}, {}
		--: is(inputs, List(Arg))
		--: is(outputs, List(Arg))
		for _, child in ipairs(element.children) do
			if child.name == "arg" then
				local signature, name = child.attributes.type or "", child.attributes.name or ""
				local one, trouble = types.parse_single_type(signature)
				if not one then error(where .. ": " .. (trouble or ""), 0) end
				local own = docs_of(child)
				local arg = { name = name, signature = signature, docs = own ~= "" and own or docs_of_arg(docs, name), notes = notes_of(child) }
				--: is(arg, Arg)
				local list = child.attributes.direction == "out" and outputs or inputs
				list[#list + 1] = arg
			end
		end
		return inputs, outputs
	end

	-- What can't be understood is left out, and the rest stays.
	local function keep(f)
		--: is(f, Function({}, {}))
		--: returns()
		local ok, trouble = pcall(function()
			f()
		end)
		if not ok then problems[#problems + 1] = trouble end
	end

	for _, element in ipairs(root.children) do
		local name = element.attributes.name or ""
		if element.name == "node" and name ~= "" then
			children[#children + 1] = name
		elseif element.name == "interface" then
			local methods, signals, properties = {}, {}, {}
			--: is(methods, List(Callable))
			--: is(signals, List(Signal))
			--: is(properties, List(Property))
			local notes, comment = notes_of(element), docs_of(element)
			if comment == "" and #interfaces == 0 then comment = flush_left(root.comment) end
			for _, member in ipairs(element.children) do
				keep(function()
					local own, docs, own_name = notes_of(member), docs_of(member), member.attributes.name or ""
					local where = name .. "." .. own_name
					if member.name == "method" then
						local inputs, outputs = args_of(member, docs, where)
						local method = { name = own_name, inputs = inputs, outputs = outputs, docs = docs, notes = own, keys = keys_of(docs),
							is_silent = flag(own, "Method.NoReply"), is_old = flag(own, "Deprecated") }
						--: is(method, Callable)
						methods[#methods + 1] = method
					elseif member.name == "signal" then
						local inputs, outputs = args_of(member, docs, where)
						-- Some write direction="out" for these, which means nothing.
						for _, arg in ipairs(outputs) do inputs[#inputs + 1] = arg end
						local signal = { name = own_name, args = inputs, docs = docs, notes = own, keys = keys_of(docs), is_old = flag(own, "Deprecated") }
						--: is(signal, Signal)
						signals[#signals + 1] = signal
					elseif member.name == "property" then
						local signature, access = member.attributes.type or "", member.attributes.access or ""
						local one, trouble = types.parse_single_type(signature)
						if not one then error(where .. ": " .. (trouble or ""), 0) end
						local said = own[SPEC .. "Property.EmitsChangedSignal"] or notes[SPEC .. "Property.EmitsChangedSignal"]
						local tells = said and TELLS[said]
						local property = { name = own_name, signature = signature, can_read = access ~= "write", can_write = access:find("write", 1, true) ~= nil,
							tells = tells or "value", is_said = tells ~= nil, docs = docs, notes = own, is_old = flag(own, "Deprecated") }
						--: is(property, Property)
						properties[#properties + 1] = property
					end
				end)
			end
			interfaces[#interfaces + 1] = { name = name, methods = methods, signals = signals, properties = properties, docs = comment, notes = notes }
		end
	end
	return { interfaces = interfaces, children = children, problems = problems }
end

function M.member(interface, name)
	--: is(interface, Interface)
	--: is(name, String)
	local method, signal, property
	for _, each in ipairs(interface.methods) do
		if each.name == name then method = each end
	end
	for _, each in ipairs(interface.signals) do
		if each.name == name then signal = each end
	end
	for _, each in ipairs(interface.properties) do
		if each.name == name then property = each end
	end
	return method, signal, property
end

local function args_with_docs(args, others)
	--: is(args, List(Arg))
	--: is(others, List(Arg))
	--: returns(List(Arg))
	local out = {}
	--: is(out, List(Arg))
	for place, arg in ipairs(args) do
		local other = others[place]
		local fits = other and other.signature == arg.signature
		out[place] = { name = arg.name == "" and fits and other and other.name or arg.name, signature = arg.signature,
			docs = arg.docs == "" and fits and other and other.docs or arg.docs, notes = arg.notes }
	end
	return out
end

local function longer(one, other)
	--: is(one, String)
	--: is(other, Optional(String))
	--: returns(String)
	return one == "" and other or one
end

function M.with_docs(live, others)
	--: is(live, Description)
	--: is(others, List(Interface))
	--: returns(Description)
	local interfaces = {}
	--: is(interfaces, List(Interface))
	for place, own in ipairs(live.interfaces) do
		local other = nil
		for _, each in ipairs(others) do
			if each.name == own.name then other = each end
		end
		interfaces[place] = own
		if other then
			local methods, signals, properties = {}, {}, {}
			--: is(methods, List(Callable))
			--: is(signals, List(Signal))
			--: is(properties, List(Property))
			for _, each in ipairs(own.methods) do
				local told = M.member(other, each.name)
				methods[#methods + 1] = told and { name = each.name, inputs = args_with_docs(each.inputs, told.inputs), outputs = args_with_docs(each.outputs, told.outputs),
					docs = longer(each.docs, told.docs), notes = each.notes, keys = #each.keys > 0 and each.keys or told.keys, is_silent = each.is_silent, is_old = each.is_old } or each
			end
			for _, each in ipairs(own.signals) do
				local _, told = M.member(other, each.name)
				signals[#signals + 1] = told and { name = each.name, args = args_with_docs(each.args, told.args), docs = longer(each.docs, told.docs), notes = each.notes,
					keys = #each.keys > 0 and each.keys or told.keys, is_old = each.is_old } or each
			end
			for _, each in ipairs(own.properties) do
				local _, _, told = M.member(other, each.name)
				properties[#properties + 1] = told and { name = each.name, signature = each.signature, can_read = each.can_read, can_write = each.can_write, tells = each.tells,
					is_said = each.is_said, docs = longer(each.docs, told.docs), notes = each.notes, is_old = each.is_old } or each
			end
			interfaces[place] = { name = own.name, methods = methods, signals = signals, properties = properties, docs = longer(own.docs, other.docs), notes = own.notes }
		end
	end
	return { interfaces = interfaces, children = live.children, problems = live.problems }
end

return M
