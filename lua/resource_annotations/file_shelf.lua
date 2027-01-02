-- A shelf in a file, whose form says what is on it. Changes leave the rest of the file as it was, whoever wrote it.
--
--   in_file(options) -> a mark.Shelf. options: { tools, folder, file_name, name, kind, form }. kind: a mark.Kind
--   Form: read(text) -> each mark: note, properties, and from_byte and to_byte: where it is; and what is there, but can't be understood. write(note, properties) -> its text, or nil and why not.
--     add(text, new) -> the text of the file with it
-- resource_annotations.json_lines and resource_annotations.netscape are forms.
local folders = require("folders.folder")
local marks = require("resource_annotations.mark")
local property = require("search.property")
local results = require("results")
local text_file = require("folders.shared_text_file")

--: Entry = { reference = String, properties = List(property.Property), from_byte = Number, to_byte = Number }
local Form = {} --: is_interface(Form)
function Form.read(shelf_file_text)
	--: is(shelf_file_text, String)
	--: returns(List(Entry), List(results.DataLoss))
end
function Form.write(entry_reference, entry_properties)
	--: is(entry_reference, String)
	--: is(entry_properties, List(property.Property))
	--: returns(Optional(String), Optional(String))
end
function Form.add(shelf_file_text, entry_text)
	--: is(shelf_file_text, String)
	--: is(entry_text, String)
	--: returns(String)
end
--: function Options(T) return { tools = results.EventLoop, folder = folders.Folder, file_name = String, name = String, kind = marks.Kind(T), form = Form } end
--: local Running = results.Operation

local function in_file(options)
	--: is(options, Options(T))
	--: returns(marks.Shelf(T))
	local tools, kind, form, file = options.tools, options.kind, options.form, text_file.open(options.folder, options.file_name)
	local make
	-- What was read last, and the marks of each thing in it.
	--: AsRead = { text = String, entries = List(Entry), losses = List(results.DataLoss), by_note = Map(String, List(Entry)) }
	local last = nil
	--: is(last, Optional(AsRead))
	local function read(text)
		--: is(text, String)
		--: returns(AsRead)
		local before = last
		if before and before.text == text then return before end
		local entries, losses = form.read(text)
		local own = { text = text, entries = entries, losses = losses, by_note = {} } --: is(own, AsRead)
		for _, one in ipairs(entries) do
			local all = own.by_note[one.reference] or {}
			all[#all + 1], own.by_note[one.reference] = one, all
		end
		last = own
		return own
	end
	-- The one that was `before`, with exactly this text.
	local function replace(before, new, told)
		--: is(before, String)
		--: is(new, String)
		--: is(told, results.ResultCallback(String))
		--: returns(Running)
		return file.edit_text(function(text)
			local entries = form.read(text)
			for _, one in ipairs(entries) do
				if text:sub(one.from_byte, one.to_byte) == before then return text:sub(1, one.from_byte - 1) .. new .. text:sub(one.to_byte + 1), nil end
			end
			return nil, "it has changed since it was loaded"
		end, told)
	end
	make = function(note, properties, text)
		--: is(note, String)
		--: is(properties, List(property.Property))
		--: is(text, String)
		--: returns(marks.Mark(T))
		local own = { properties = properties, open = function(told) return kind.find(note, told) end, change = function(new, told)
			--: is(new, List(property.Property))
			--: is(told, results.ResultCallback(marks.Mark(T)))
			local new_text, why = form.write(note, new)
			if not new_text then return results.deliver_later(tools, told, results.failed(why or "it can't be written")) end
			return replace(text, new_text, function(result) if result.discriminator == "done" then told(results.success(make(note, new, new_text))) else told(result) end end)
		end, take_out = function(told)
			--: is(told, results.ResultCallback(results.NoValue))
			return replace(text, "", function(result) if result.discriminator == "done" then told(results.success_without_value) else told(result) end end)
		end } --: is(own, marks.Mark(T))
		return own
	end
	local function list(choose, told)
		--: is(choose, Function({ AsRead }, { List(Entry) }))
		--: is(told, results.ResultCallback(results.WithDataLosses(List(marks.Mark(T)))))
		--: returns(Running)
		return file.read(function(result)
			if result.discriminator ~= "done" then return told(result) end
			local all = {}
			--: is(all, List(marks.Mark(T)))
			local own = read(result.value)
			for i, one in ipairs(choose(own)) do all[i] = make(one.reference, one.properties, result.value:sub(one.from_byte, one.to_byte)) end
			told(results.success_with_data_losses(all, own.losses))
		end)
	end
	return { name = options.name, put_on = function(new, told)
		--: is(new, marks.NewMark(T))
		--: is(told, results.ResultCallback(marks.Mark(T)))
		local properties = new.properties
		local note, no = kind.note(new.thing)
		if not note then return results.deliver_later(tools, told, results.failed(no or "it can't be noted")) end
		local text, why = form.write(note, properties)
		if not text then return results.deliver_later(tools, told, results.failed(why or "it can't be written")) end
		return file.edit_text(function(before)
			if read(before).by_note[note] then return nil, "it already exists" end
			return form.add(before, text), nil
		end, function(result) if result.discriminator == "done" then told(results.success(make(note, properties, text))) else told(result) end end)
	end, list_marks_of = function(thing, told)
		--: is(thing, T)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(marks.Mark(T)))))
		local note, why = kind.note(thing)
		if not note then return results.deliver_later(tools, told, results.failed(why or "it can't be noted")) end
		return list(function(own) return own.by_note[note] or {} end, told)
	end, find_items = function(conditions, told)
		--: is(conditions, List(property.Condition))
		--: is(told, results.ResultCallback(results.ListPage(marks.Mark(T))))
		return list(function(own)
			local fitting = {}
			--: is(fitting, List(Entry))
			for _, one in ipairs(own.entries) do if property.matches_conditions(one.properties, conditions) then fitting[#fitting + 1] = one end end
			return fitting
		end, function(result) if result.discriminator == "done" then told(results.success_with_list_page(result.value.value, nil, result.value.data_losses)) else told(result) end end)
	end }
end

return { open = in_file, Form = Form }
