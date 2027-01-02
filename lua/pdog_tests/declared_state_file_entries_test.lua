-- The entries of data files, and changes of single entries (declared_state.data_file_entries).
local data_file_entries = require("declared_state.data_file_entries")
local entry_states = require("declared_state.declared_entry_state")
local languages = require("data.languages")
local support = ...
local eq = support.eq
local T = {}

local function format_of(file_name)
	local found = assert(languages.find_format_by_file_name(file_name))
	return assert(data_file_entries.find_data_file_format(found.id, found.language))
end
local function described(file_name, text)
	local entries, lines = data_file_entries.read_data_file_entries(format_of(file_name), text), {}
	for _, entry in ipairs(entries.readable_data_file_entries) do lines[#lines + 1] = entry_states.entry_key_from_path(entry.data_file_entry_path) .. "=" .. entry_states.canonical_text_from_declared_value(entry.data_file_entry_value) end
	for _, entry in ipairs(entries.unreadable_data_file_entries) do lines[#lines + 1] = "?" .. entry_states.entry_key_from_path(entry.unreadable_entry_path) end
	return table.concat(lines, " ")
end
local function edited(file_name, text, changes)
	local entry_changes = {}
	for i, change in ipairs(changes) do entry_changes[i] = { edited_entry_path = change[1], new_entry_value = change[2] } end
	return data_file_entries.edit_data_file_entries(format_of(file_name), text, entry_changes)
end
local function integer(text) return { discriminator = "integer", decimal_integer_text = text } end

function T.reading_tells_types_apart_and_reports_what_is_in_doubt()
	eq(described("a.toml", "a = 1\nb = 1.0\nc = 'x'\nd = 2020-01-02\ne = [1, 'y']\nn = nan\nbig = 123456789012345678901\n[t.\"u/v\"]\nw = true\n[empty]\n"),
		"/a=i1; /b=n1; /c=s1:x /d=d10:2020-01-02 /e=[i1;s1:y] /big=i123456789012345678901; /t/u~1v/w=true; ?/n")
	eq(described("a.toml", "a = 1\na = 2\n"), "?")
	eq(described("a.json", '{"a": null, "b": {"c": "\\u00e9"}}'), "/b/c=s2:é ?/a")
	eq(described("a.json", ""), "")
	eq(described("a.ini", "top = 1\n[s]\nx = 1\nx = 2\ny = 3\n[s]\nz = 4\n"), "/top=s1:1 /s/y=s1:3 /s/z=s1:4 ?/s/x")
	eq(described("a.yaml", "a: &x {p: 1}\nb: *x\nc: !t 3\nd: 010\ne: hi\n"), "/e=s2:hi ?/a ?/b ?/c ?/d")
	eq(described("a.yaml", "a: 1\n---\nb: 2\n"), "?")
	eq(described("a.ini", "a = \255\n"), "?")
end

function T.edits_keep_everything_else()
	eq(edited("a.toml", "# top\nb = 'x' # why\n\na   =   1\n\n[t]\n# about c\nc = 1.50\n", { { { "a" }, integer("2") }, { { "t", "d" }, "new" } }), "# top\nb = 'x' # why\n\na   =   2\n\n[t]\n# about c\nc = 1.50\nd = \"new\"\n")
	eq(edited("a.ini", "; top\n[s]\nx=1\n; about y\ny=2\n", { { { "s", "y" }, "3" }, { { "n", "k" }, "v" } }), "; top\n[s]\nx=1\n; about y\ny=3\n\n[n]\nk=v\n")
	eq(edited("a.jsonc", '// top\n{\n  "a": 1, // one\n  "b": [1, 2],\n}\n', { { { "a" }, integer("2") }, { { "c" }, false } }), '// top\n{\n  "a": 2, // one\n  "b": [1, 2],\n  "c": false,\n}\n')
	eq(edited("a.yaml", "# top\na: 1 # one\nb:\n  c: x\n", { { { "b", "c" }, "y" }, { { "b", "d" }, 1.5 } }), "# top\na: 1 # one\nb:\n  c: y\n  d: 1.5\n")
end

function T.removing_what_was_added_gives_the_same_text()
	for file_name, text in pairs({ ["a.toml"] = "# top\na = 1\n\n[t]\nb = 2\n", ["a.json"] = '{\n  "a": 1,\n  "t": {"b": 2}\n}\n', ["a.yaml"] = "# top\na: 1\nt:\n  b: 2\n", ["a.ini"] = "; top\na = 1\n\n[t]\nb = 2\n" }) do
		local value = file_name == "a.ini" and "5" or integer("5")
		local added = assert(edited(file_name, text, { { { "t", "x" }, value }, { { "new", "y" }, value }, { { "new", "z" }, value } }))
		assert(added ~= text)
		eq(edited(file_name, added, { { { "t", "x" } }, { { "new", "y" } }, { { "new", "z" } } }), text)
	end
end

function T.a_file_that_was_empty()
	eq(described("a.json", assert(edited("a.json", "", { { { "a", "b" }, true } }))), "/a/b=true;")
	eq(described("a.toml", assert(edited("a.toml", "", { { { "a", "b" }, true }, { { "c" }, "x" } }))), "/c=s1:x /a/b=true;")
	eq(described("a.yaml", assert(edited("a.yaml", "", { { { "a", "b" }, true } }))), "/a/b=true;")
	eq(described("a.ini", assert(edited("a.ini", "", { { { "a", "b" }, "x" }, { { "c" }, "y" } }))), "/c=s1:y /a/b=s1:x")
end

function T.what_an_edit_refuses()
	local function refuses(file_name, text, changes) eq((edited(file_name, text, changes)), nil) end
	refuses("a.ini", "x = 1\n", { { { "x" }, integer("2") } })
	refuses("a.ini", "x = 1\n", { { { "x" }, "two\nlines" } })
	refuses("a.ini", "x = 1\n", { { { "a=b" }, "2" } })
	refuses("a.ini", "x = 1\nx = 2\n", { { { "x" }, "3" } })
	refuses("a.toml", "a.b = 1\n", { { { "a" }, "x" } })
	refuses("a.toml", "a = 1\n", { { { "a", "b" }, "x" } })
	refuses("a.toml", "a = \n", { { { "b" }, "x" } })
	refuses("a.json", '{"a": null}', { { { "a" }, "x" } })
	refuses("a.json", "{}", { { { "a" }, math.huge } })
	-- A value and a record trade places when both changes are made together.
	eq(described("a.toml", assert(edited("a.toml", "a.b = 1\nc = 1\n", { { { "a", "b" } }, { { "a" }, "x" } }))), "/c=i1; /a=s1:x")
end

return T
