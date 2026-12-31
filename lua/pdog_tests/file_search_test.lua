-- Finding in the files of a folder (pdog.file_search), and changing texts that are open or not (pdog.file_texts).
local file_search = require("pdog.file_search")
local fields = require("ui.text_field")
local journals = require("pdog.journal")
local matching = require("text.find_and_replace")
local pieces = require("text.piece_tree")
local results = require("results")
local texts_at = require("pdog.file_texts")
local writtens = require("pdog.edited_texts")
local support = ...
local eq = support.eq
local T = {}

local function now() return 0 end
local RUNNING = { cancel = function() end }

-- Folders in memory. all: the content of each file, by path.
local function world(all)
	local tools = { now_ms = now, schedule = function(f) f() end }
	local own = { all = all, tools = tools }
	local function file(path)
		local was = all[path]
		return { size_bytes = #was, read = function(told) told(results.success(all[path])) return RUNNING end, read_part = function(range, told) told(results.success(all[path]:sub(range.from_byte + 1, range.from_byte + range.count_bytes))) return RUNNING end, replace = function(content, told)
			if all[path] ~= was then told(results.failed("it has changed")) else all[path] = content told(results.success(file(path))) end
			return RUNNING
		end }
	end
	function own.folder(path)
		local from = path == "/" and "/" or path .. "/"
		local function entries()
			local by_name = {}
			for one in pairs(all) do
				if one:sub(1, #from) == from then
					local name, rest = one:sub(#from + 1):match("^([^/]+)(.*)$")
					if rest == "" then by_name[name] = { discriminator = "file", name = name, file = file(one) } else
						local inner = own.folder(from .. name)
						by_name[name] = { discriminator = "folder", name = name, entity_tag = "", list = inner.list, find_entry_by_name = inner.find_entry_by_name }
					end
				end
			end
			return by_name
		end
		return { list = function(told)
			local out = {}
			for _, one in pairs(entries()) do out[#out + 1] = one end
			told(results.success_with_list_page(out, nil, {}))
			return RUNNING
		end, find_entry_by_name = function(name, told) told(results.success(entries()[name])) return RUNNING end }
	end
	return own
end

local function found(own, path, wanted, changed)
	local out, skipped = {}, nil
	local one = matching.create_matcher({ text = wanted.text or "sun", is_case_sensitive = false, is_whole_word = false, is_regular_expression = wanted.is_pattern or false })
	file_search.new({ tools = own.tools, folder = own.folder, most_bytes = 6000000 })(path, { matching = one, include = wanted.include or "", exclude = wanted.exclude or "", has_hidden = wanted.has_hidden or false, has_ignored = wanted.has_ignored or false }, changed or {}, function(all)
		for _, each in ipairs(all) do out[#out + 1] = each.name .. " " .. #each.matches end
	end, function(now_skipped) skipped = now_skipped end)
	table.sort(out)
	return table.concat(out, ", "), assert(skipped, "it hasn't ended")
end

function T.which_files()
	local own = world({ ["/r/.git/config"] = "sun", ["/r/.git/info/exclude"] = "secret\n", ["/r/.gitignore"] = "*.log\n/p/build/\n", ["/r/p/a.lua"] = "sun Sun", ["/r/p/a.log"] = "sun", ["/r/p/build/b.lua"] = "sun", ["/r/p/secret"] = "sun",
		["/r/p/in/.gitignore"] = "!keep.log\n/c.md\n", ["/r/p/in/keep.log"] = "sun", ["/r/p/in/c.md"] = "sun", ["/r/p/in/d.md"] = "moon", ["/r/p/.h"] = "sun", ["/r/p/bin"] = "sun\0" })
	local names, skipped = found(own, "/r/p", {})
	eq(names, "a.lua 2, in/keep.log 1") eq(skipped.hidden, 2) eq(skipped.ignored, 4) eq(skipped.binary, 1)
	eq(found(own, "/r/p", { has_ignored = true, has_hidden = true, exclude = "build, *.log" }), ".h 1, a.lua 2, in/c.md 1, secret 1")
	eq(found(own, "/r/p", { include = "in/, *.lua" }), "a.lua 2, in/keep.log 1")
	-- What is typed counts, and not what the file has.
	eq(found(own, "/r/p", {}, { ["/r/p/a.lua"] = "none", ["/r/p/in/d.md"] = "sun", ["/r/p/build/x"] = "sun", ["/r/q"] = "sun" }), "in/d.md 1, in/keep.log 1")
	-- Without a text that is in all matches.
	eq(found(own, "/r/p", { text = "m..n|s..$", is_pattern = true }), "a.lua 1, in/d.md 1, in/keep.log 1")
end

-- They're looked at in parts of 1 MiB.
function T.large_files()
	local rest = ("moon\n"):rep(2 ^ 20):sub(1, 2 ^ 20 - 2)
	local own = world({ ["/r/a"] = rest .. "SUN" .. rest:rep(4), ["/r/b"] = rest:rep(5), ["/r/c"] = rest:rep(5) .. "\0\0", ["/r/d"] = rest:rep(6), ["/r/e"] = "caf\233 au lait, d\233j\224 vu, tr\232s bien\n" })
	local names, skipped = found(own, "/r", {})
	eq(names, "a 1") eq(skipped.large, 1) eq(skipped.encoded, 1) eq(skipped.binary, 0)
	eq(found(own, "/r", { text = "s.n", is_pattern = true }), "a 1")
end

local function part(text, from, to, by) return { edit_parts = { { text = text, from_byte = from, to_byte = to, replacement = by } } } end

function T.open_and_closed_texts()
	local own = world({ ["/a"] = "one\r\ntwo\r\n", ["/b"] = "one", ["/t.csv"] = "one" })
	local disk = {}
	local journal = journals.new({ read = function(name) return disk[name] end, replace = function(name, bytes, done) disk[name] = bytes done(true) end, begin = function(name)
		disk[name] = ""
		return { append = function(text) disk[name] = disk[name] .. text end, call_when_written = function(done) done(true) end, close = function() end }
	end, remove = function(name) disk[name] = nil end, list = function() local out = {} for name in pairs(disk) do out[#out + 1] = name end return out end }, function() end)
	local written = writtens.new({ journal = journal, saved = nil, now_unix_seconds = now, now_ms = now, wake = function() end, changed = function() end, trouble = error })
	local open = {}
	local texts = texts_at.new({ folder = own.folder, windows = function() return open end, written = written, at_of = function(path) return path end, now_ms = now })
	local field = fields.new({ text = "one", is_multiline = true, now_ms = now }, nil)
	open["/b"] = { field = function() return field end, is_unsaved = function() return field:get_text() ~= "one" end, save = function() own.all["/b"] = field:get_text() end }
	local set = { title = "", texts = { { address = "/a", content = "one\ntwo\n" }, { address = "/b", content = "one" } }, entries = { part(1, 4, 7, "2"), part(2, 0, 3, "1") } }
	local back, why
	local function told(...) back, why = ... end
	texts.apply(set, { true, true }, told)
	eq(why, nil) eq(field:get_text(), "1") eq(pieces.get_text(written.texts("/a").text.content), "one\n2\n") eq(own.all["/a"], "one\r\ntwo\r\n") eq(texts.unsaved("/"), 2) eq(texts.changed("/")["/a"], "one\n2\n")
	-- Taken back and done again, also when the window was closed meanwhile.
	back(told) eq(why, nil) eq(field:get_text(), "one") eq(texts.unsaved("/"), 0) eq(#written.texts("/a").text.undo_stack, 2)
	open["/b"] = nil
	back(told) eq(why, nil) eq(pieces.get_text(written.texts("/b").text.content), "1") eq(texts.unsaved("/"), 2)
	-- Somebody else has changed one.
	own.all["/b"] = "other"
	local count
	texts.save("/", function(...) count, why = ... end)
	eq(count, 1) eq(own.all["/a"], "one\r\n2\r\n") eq(own.all["/b"], "other") eq(why, "“b”: Another app changed this file.") eq(texts.unsaved("/"), 1)
	-- Changed cells aren't in the text.
	local function object(all) return { discriminator = "object", fields = all } end
	written.closed("/t.csv", object({ view = object({ as = "table", draft = "x" }) }), true, true)
	texts.apply({ title = "", texts = { { address = "/t.csv", content = "one" } }, entries = { part(1, 0, 3, "2") } }, { true }, told)
	eq(back, nil) eq(why, "“t.csv” has unsaved changes in its table.")
end

return T
