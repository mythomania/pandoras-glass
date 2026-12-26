-- A shelf in a file, whose form says what is on it. Changes leave the rest of the file as it was, whoever wrote it.
--
--   in_file(options) -> a mark.Shelf. options: { tools, folder, file_name, name, kind, form }. kind: a mark.Kind
--   Form: read(text) -> each mark: note, properties, and from_byte and to_byte: where it is; and what is there, but can't be understood. write(note, properties) -> its text, or nil and why not.
--     add(text, new) -> the text of the file with it
-- marks.lines and marks.netscape are forms.
local folders = require("folders.folder")
local marks = require("marks.mark")
local property = require("finding.property")
local results = require("results")
local text_file = require("kept.text_file")

--: Entry = { note = String, properties = List(property.Property), from_byte = Number, to_byte = Number }
--: Form = { read = Function({ String }, { List(Entry), List(results.Loss) }), write = Function({ String, List(property.Property) }, { Optional(String), Optional(String) }), add = Function({ String, String }, { String }) }
--: function Options(T) return { tools = results.Tools, folder = folders.Folder, file_name = String, name = String, kind = marks.Kind(T), form = Form } end
--: local Running = results.Running

local function in_file(options)
	--: is(options, Options(T))
	local tools, kind, form, file = options.tools, options.kind, options.form, text_file.open(options.folder, options.file_name)
	local make
	-- The one that was `before`, with exactly this text.
	local function replace(before, new, told)
		--: is(before, String)
		--: is(new, String)
		--: is(told, results.Told(String))
		return file.change(function(text)
			local entries = form.read(text)
			for _, one in ipairs(entries) do
				if text:sub(one.from_byte, one.to_byte) == before then return text:sub(1, one.from_byte - 1) .. new .. text:sub(one.to_byte + 1), nil end
			end
			return nil, "it was changed since"
		end, told)
	end
	--: is_function(replace, { String, String, results.Told(String) }, { Running })
	make = function(note, properties, text)
		--: is(note, String)
		--: is(properties, List(property.Property))
		--: is(text, String)
		local own = { properties = properties, open = function(told) return kind.find(note, told) end, change = function(new, told)
			--: is(new, List(property.Property))
			--: is(told, results.Told(marks.Mark(T)))
			local new_text, why = form.write(note, new)
			if not new_text then return results.later(tools, told, results.failed(why or "it can't be written")) end
			return replace(text, new_text, function(result) if result.is == "done" then told(results.done(make(note, new, new_text))) else told(result) end end)
		end, take_out = function(told)
			--: is(told, results.Told(results.Nothing))
			return replace(text, "", function(result) if result.is == "done" then told(results.nothing) else told(result) end end)
		end } --: is(own, marks.Mark(T))
		return own
	end
	--: is_function(make, { String, List(property.Property), String }, { marks.Mark(T) })
	local function list(fits, told)
		--: is(fits, Function({ Entry }, { Boolean }))
		--: is(told, results.Told(results.WithLosses(List(marks.Mark(T)))))
		return file.read(function(result)
			if result.is ~= "done" then return told(result) end
			local all = {}
			--: is(all, List(marks.Mark(T)))
			local entries, losses = form.read(result.value)
			for _, one in ipairs(entries) do if fits(one) then all[#all + 1] = make(one.note, one.properties, result.value:sub(one.from_byte, one.to_byte)) end end
			told(results.with_losses(all, losses))
		end)
	end
	--: is_function(list, { Function({ Entry }, { Boolean }), results.Told(results.WithLosses(List(marks.Mark(T)))) }, { Running })
	return { name = options.name, put_on = function(new, told)
		--: is(new, marks.NewMark(T))
		--: is(told, results.Told(marks.Mark(T)))
		local steps, properties = results.steps(), new.properties
		steps.now(kind.note(new.thing, function(noted)
			if noted.is ~= "done" then return told(noted) end
			local note = noted.value
			local text, why = form.write(note, properties)
			if not text then return told(results.failed(why or "it can't be written")) end
			steps.now(file.change(function(before)
				local entries = form.read(before)
				for _, one in ipairs(entries) do if one.note == note then return nil, "it's there already" end end
				return form.add(before, text), nil
			end, function(result) if result.is == "done" then told(results.done(make(note, properties, text))) else told(result) end end))
		end))
		return steps.running
	end, list_marks_of = function(thing, told)
		--: is(thing, T)
		--: is(told, results.Told(results.WithLosses(List(marks.Mark(T)))))
		local steps = results.steps()
		steps.now(kind.note(thing, function(noted)
			if noted.is ~= "done" then return told(noted) end
			steps.now(list(function(one) return one.note == noted.value end, told))
		end))
		return steps.running
	end, find = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.Told(results.Part(marks.Mark(T))))
		return list(function(one) return property.fits(one.properties, conditions) == true end, function(result) if result.is == "done" then told(results.part(result.value.value, nil, result.value.losses)) else told(result) end end)
	end }
end
--: is_function(in_file, { Options(T) }, { marks.Shelf(T) })

return { open = in_file }
