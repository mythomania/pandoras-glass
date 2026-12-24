-- Objects that a wrapper changes though its rules are kept: those that are compared with their own `self`, or found by
-- it as a key. In a wrapped object `self` is the wrapper: section 6 of docs/types.md.
--
-- same_object(file, extends) -> state, for the last time that a file is gone through:
--   state.wrapped(named, at), state.compared(named, at): that values of this type are wrapped, or compared. at: a place
--     as in source_file.lua; for `compared` with its `code`, or a Parameter of a generic function that does it
--   state.finish(report): puts what importers need into the file, and reports what doesn't go together.
--     report(at, message, more)
-- In the file: wrapped, compared, handed_on: { type, at }[], each type once. handed_on: the classes and definition
-- tables with a method that uses `self` for something else than its fields, its methods and `return self`. All three with
-- those of the files that it requires. So whatever runs together is seen together at the latest in the file that is run.
local syntax = require("syntax")
local wording = require("wording")

local ipairs, type = ipairs, type

local KINDS = { "wrapped", "compared", "handed_on" }

-- The first place where a method hands on `self`, or compares it. `return self` doesn't count: whoever called the method
-- had that object already, and gets the same again.
local function find_self(node, declarations, is_inner)
	if node.type == "Name" then
		local declaration = node.name == "self" and declarations[node]
		return type(declaration) == "table" and declaration.type == "FunctionDecl" and node or nil
	elseif node.type == "Annotation" then
		return nil
	end
	for _, field in ipairs(syntax.children[node.type]) do
		local inner = node[field]
		local is_owner = field == "object" and (node.type == "Index" or node.type == "MethodCall")
		if type(inner) == "table" and not (is_owner and inner.type == "Name") then
			for _, one in ipairs(inner.type and { inner } or inner) do
				local is_back = node.type == "Return" and one.type == "Name" and not is_inner
				local found = not is_back and find_self(one, declarations, is_inner or one.type == "Function")
				if found then
					return found
				end
			end
		end
	end
	return nil
end

return function(file, extends)
	local state, has = {}, {}

	local function add(kind, named, at)
		if not has[kind][named] then
			has[kind][named] = true
			file[kind][#file[kind] + 1] = { type = named, at = at }
		end
	end
	for _, kind in ipairs(KINDS) do
		file[kind], has[kind] = {}, {}
		for _, other in ipairs(file.required) do
			for _, one in ipairs(other[kind] or {}) do
				if not has[kind][one.type] then
					has[kind][one.type] = true
					file[kind][#file[kind] + 1] = one
				end
			end
		end
	end

	function state.wrapped(named, at)
		add("wrapped", named, at)
	end
	function state.compared(named, at)
		add("compared", named, at)
	end

	local function place(one, which)
		local at = one.at
		while at.kind == "Parameter" do
			at = at.places[which]
		end
		return at
	end

	function state.finish(report)
		for _, made in ipairs(file.tables_in_order) do
			for _, key in ipairs(made.order) do
				local entry = made.entries[key]
				local found = entry.kind == "function" and entry.method and find_self(entry.func, file.declarations)
				if found then
					add("handed_on", made.type, { file = file.path, from = found.from, to = found.to })
				end
			end
		end
		if #file.wrapped == 0 or #file.compared == 0 then
			return
		end
		for _, wrapped in ipairs(file.wrapped) do
			for _, object in ipairs(file.handed_on) do
				for _, compared in ipairs(extends(object.type, wrapped.type) and file.compared or {}) do
					if extends(object.type, compared.type) then
						local here, there = place(object), place(compared, "compared")
						local is_same = here.file == there.file and here.from >= there.from and here.to <= there.to
						report(place(wrapped), "'self' of a wrapped " .. object.type.name .. " is the wrapper, so "
							.. there.code .. " takes it for another object" .. (object.type ~= wrapped.type and ", and "
							.. wording.a(wrapped.type.name) .. " can be " .. wording.a(object.type.name) or ""), {
							places = { { file = there.file, from = there.from, to = there.to, text = "compared here" },
								not is_same and { file = here.file, from = here.from, to = here.to,
									text = "'self' is handed on here" } or nil },
							text = "compare something that both have, such as a number or a name", cause = wrapped })
						break
					end
				end
			end
		end
	end

	return state
end
