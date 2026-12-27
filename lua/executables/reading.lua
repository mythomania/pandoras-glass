-- What a program or library says about itself, whichever of the formats here it has: ELF (executables.elf) or PE (executables.pe: Windows .exe, .dll,
-- .sys). Only headers are read, wherever they are in the file (executables.window); nothing is loaded or run. An .msi isn't one of these: it is a
-- compound file with a database in it.
--
--   reading.new({ is_there }) -> Reading. is_there(path): whether this computer has a file at that path, for an ELF file's interpreter; nil: nobody can say
--   Reading: is_named(name): whether the name ends like one of these. matches(begins): whether a file that begins like this is one
--     show(file, name, told) -> a Running: told(done(Shown)); done(nil) for a file of another format; failed for a damaged one, with the reason as a fragment
--       Shown: json: for the view of data files: the facts first, then lists. open: the entries that are unfolded at first
--     icon(file, told) -> a Running: told(done(an .ico file with the largest icon of a PE file)), or done(nil)
--     find_by(others) -> a files.finding ReadProperties: these of files that are named as programs or have no ending, and what `others` reads of the rest
--   Found by (finding.property): format ("ELF", "PE"), architecture, executable_type, interpreter, subsystem, description, product, company, version, signed_by
--
-- The parsers are checked Lua on strings, as those for image metadata, so no locked process is used for them. The icon is decoded by the reader
-- of images, in its locked process.
local bytes = require("picture.metadata.bytes")
local days = require("times.days")
local elfs = require("executables.elf")
local entries = require("picture.metadata.entries")
local file_finding = require("files.finding")
local files = require("files.file")
local json = require("web.json")
local pes = require("executables.pe")
local property = require("finding.property")
local results = require("results")
local tensors = require("weights.tensor")
local windows = require("executables.window")

local M = {}

--: local Entry = entries.Entry
--: Shown = { json = String, open = List(String) }
--: Options = { is_there = Optional(Function({ String }, { Boolean })) }
--: Reading = {
--:   is_named = Function({ String }, { Boolean }),
--:   matches = Function({ String }, { Boolean }),
--:   show = Function({ files.File, Optional(String), results.Told(Optional(Shown)) }, { results.Running }),
--:   icon = Function({ files.File, results.Told(Optional(String)) }, { results.Running }),
--:   find_by = Function({ file_finding.ReadProperties }, { file_finding.ReadProperties }),
--: }
--: Found = { elf = Optional(elfs.Found), pe = Optional(pes.Found) }

-- Has to change when `find_by` returns something else for the same file.
local VERSION = "executables 1"
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local ENDINGS = {} --: is(ENDINGS, Set(String))
for one in ("exe dll sys ocx scr cpl efi mui drv so o ko elf"):gmatch("%S+") do ENDINGS[one] = true end
-- The strings of a version resource that come before the rest, with what they are called here.
local STRINGS = { { "FileDescription", "Description" }, { "ProductName", "Product" }, { "CompanyName", "Company" }, { "OriginalFilename", "Original file name" }, { "LegalCopyright", "Copyright" } } --: is(STRINGS, List(List(String)))

local function is_named(name)
	--: is(name, String)
	local ending = (name:match("%.([^.]+)$") or ""):lower()
	-- Libraries with a version: libc.so.6.
	return ENDINGS[ending] == true or name:find("%.so%.[%d.]+$") ~= nil
end
--: is_function(is_named, { String }, { Boolean })

local function matches(begins)
	--: is(begins, String)
	return elfs.matches(begins) or pes.matches(begins)
end
--: is_function(matches, { String }, { Boolean })

local function list_texts(texts)
	--: is(texts, List(String))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(texts) do out[i] = json.text(bytes.text(one)) end
	return "[" .. table.concat(out, ", ") .. "]"
end
--: is_function(list_texts, { List(String) }, { String })

local function show_elf(found, is_there)
	--: is(found, elfs.Found); is(is_there, Optional(Function({ String }, { Boolean })))
	local out = {} --: is(out, List(Entry))
	entries.add(out, "Format", ("ELF %d-bit, %s-endian"):format(found.class, found.is_big_endian and "big" or "little"))
	entries.add(out, "Type", found.type)
	entries.add(out, "Machine", found.machine)
	entries.add(out, "OS ABI", found.abi)
	entries.add(out, "Linking", found.type ~= "Relocatable object" and found.type ~= "Core dump" and (found.is_dynamic and "Dynamic" or "Static") or nil)
	local interpreter = found.interpreter
	if interpreter then entries.add(out, "Interpreter", interpreter .. (is_there and not is_there(interpreter) and " (not found)" or "")) end
	entries.add(out, "SONAME", found.soname)
	if #found.needed > 0 then out[#out + 1] = entries.source("Needed libraries", list_texts(found.needed)) end
	entries.add(out, "RPATH", found.rpath)
	entries.add(out, "RUNPATH", found.runpath)
	entries.add(out, "Build ID", found.build_id)
	out[#out + 1] = entries.source("Stripped", found.is_stripped and "true" or "false")
	if found.has_debug_info then out[#out + 1] = entries.source("Debug info", "true") end
	local rows = {} --: is(rows, List(String))
	for i, one in ipairs(found.sections) do rows[i] = ('    { "Name": %s, "Type": %s, "Bytes": %.0f }'):format(json.text(bytes.text(one.name)), json.text(one.type), one.size_bytes) end
	if #rows > 0 then out[#out + 1] = entries.source("Sections", "[\n" .. table.concat(rows, ",\n") .. "\n  ]") end
	local shown = { json = entries.write(out), open = { "/0/Needed libraries" } } --: is(shown, Shown)
	return shown
end
--: is_function(show_elf, { elfs.Found, Optional(Function({ String }, { Boolean })) }, { Shown })

-- "Jul 4, 2024 18:30:05 UTC".
local function write_time(unix_seconds)
	--: is(unix_seconds, Number)
	local day, hour, minute, second = days.parts(unix_seconds)
	return ("%s %d, %d %02d:%02d:%02d UTC"):format(MONTHS[day.month] or "", day.day, day.year, hour, minute, second)
end
--: is_function(write_time, { Number }, { String })

-- The first language's string with this key.
local function string_of(found, key)
	--: is(found, pes.Found); is(key, String)
	local first = found.versions[1]
	for _, one in ipairs(first and first.strings or {}) do if one.key == key and one.value ~= "" then return one.value end end
	return nil
end
--: is_function(string_of, { pes.Found, String }, { Optional(String) })

local function show_pe(found)
	--: is(found, pes.Found)
	local out, open = {}, { "/0/Imported libraries" } --: is(out, List(Entry)); is(open, List(String))
	entries.add(out, "Format", found.format)
	entries.add(out, "Type", found.is_library and "DLL" or "Executable")
	entries.add(out, "Machine", found.machine)
	entries.add(out, "Subsystem", found.subsystem)
	local built = found.built_at_unix_seconds
	entries.add(out, "Timestamp", built and write_time(built) or nil)
	for _, one in ipairs(STRINGS) do entries.add(out, one[2] or "", string_of(found, one[1] or "")) end
	entries.add(out, "File version", found.file_version)
	entries.add(out, "Product version", found.product_version)
	entries.add(out, "Signed by", found.signed_by or found.is_signed and "Unknown signer" or nil)
	entries.add(out, "Certificate issuer", found.issuer)
	entries.add(out, ".NET runtime", found.runtime)
	entries.add(out, "Requested execution level", found.execution_level)
	if #found.versions > 0 then
		local languages = {} --: is(languages, List(Entry))
		for i, version in ipairs(found.versions) do
			local strings = {} --: is(strings, List(Entry))
			for _, one in ipairs(version.strings) do strings[#strings + 1] = entries.text(one.key, one.value) end
			languages[i] = entries.group(version.language, strings)
		end
		out[#out + 1] = entries.group("Version information", languages)
		if #languages == 1 then open[#open + 1] = "/0/Version information" end
	end
	if #found.imports > 0 then out[#out + 1] = entries.source("Imported libraries", list_texts(found.imports)) end
	if #found.delayed_imports > 0 then out[#out + 1] = entries.source("Delay-loaded libraries", list_texts(found.delayed_imports)) end
	entries.add(out, "Library name", found.library_name)
	local exported = found.export_count
	if exported then out[#out + 1] = entries.source("Exports", json.number(exported)) end
	local rows = {} --: is(rows, List(String))
	for i, one in ipairs(found.sections) do rows[i] = ('    { "Name": %s, "Virtual bytes": %.0f, "Bytes": %.0f }'):format(json.text(one.name), one.virtual_bytes, one.size_bytes) end
	if #rows > 0 then out[#out + 1] = entries.source("Sections", "[\n" .. table.concat(rows, ",\n") .. "\n  ]") end
	entries.add(out, "Manifest", found.manifest)
	local shown = { json = entries.write(out), open = open } --: is(shown, Shown)
	return shown
end
--: is_function(show_pe, { pes.Found }, { Shown })

local function list_properties(found)
	--: is(found, Found)
	local out = {} --: is(out, List(property.Property))
	local function add(name, text)
		--: is(name, String); is(text, Optional(String))
		if text and text ~= "" then out[#out + 1] = { is = "text", name = name, text = text:sub(1, 1000):gsub("[\192-\255]?[\128-\191]*$", "") } end
	end
	--: is_function(add, { String, Optional(String) }, {})
	local elf, pe = found.elf, found.pe
	if elf then
		add("format", "ELF")
		add("architecture", elf.machine)
		add("executable_type", elf.type)
		add("interpreter", elf.interpreter)
	end
	if pe then
		add("format", "PE")
		add("architecture", pe.machine)
		add("executable_type", pe.is_library and "DLL" or "Executable")
		add("subsystem", pe.subsystem)
		add("description", string_of(pe, "FileDescription"))
		add("product", string_of(pe, "ProductName"))
		add("company", string_of(pe, "CompanyName"))
		add("version", pe.file_version)
		add("signed_by", pe.signed_by)
	end
	return out
end
--: is_function(list_properties, { Found }, { List(property.Property) })

local function read(file, name, told)
	--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(Found)))
	local steps, size, is_over = results.steps(), file.size_bytes, false
	if not size then
		told(results.done(nil))
		return steps.running
	end
	local function need(at, count, give)
		--: is(at, Number); is(count, Number); is(give, Function({ String }, {}))
		if is_over then return end
		steps.now(file.read_part({ from_byte = at, count_bytes = count }, function(got)
			if got.is == "done" then return give(got.value) end
			is_over = true
			told(got)
		end))
	end
	--: is(need, tensors.Need)
	windows.run(size, need, function(view)
		local begins = view.part(0, math.min(size, 64))
		local found = nil --: is(found, Optional(Found))
		if elfs.matches(begins) then found = { elf = elfs.read(view) }
		elseif pes.matches(begins) then found = { pe = pes.read(view) }
		elseif name and is_named(name) then error("not a program", 0) end
		if not is_over then
			is_over = true
			told(results.done(found))
		end
	end, function(why)
		if is_over then return end
		is_over = true
		told(results.failed(why))
	end)
	return steps.running
end
--: is_function(read, { files.File, Optional(String), results.Told(Optional(Found)) }, { results.Running })

function M.new(o)
	--: is(o, Options)
	local function show(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(Shown)))
		return read(file, name, function(read_)
			if read_.is ~= "done" then return told(read_) end
			local found = read_.value
			local elf, pe = found and found.elf, found and found.pe
			told(results.done(elf and show_elf(elf, o.is_there) or pe and show_pe(pe) or nil))
		end)
	end
	local function icon(file, told)
		--: is(file, files.File); is(told, results.Told(Optional(String)))
		return read(file, nil, function(read_)
			if read_.is ~= "done" then return told(results.done(nil)) end
			local found = read_.value
			local pe = found and found.pe
			told(results.done(pe and pe.icon or nil))
		end)
	end
	local function find_by(others)
		--: is(others, file_finding.ReadProperties)
		local function read_properties(file, name, told)
			--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(List(property.Property))))
			-- Programs of Linux have no ending.
			if not name or not is_named(name) and name:find(".", 2, true) then return others.read(file, name, told) end
			return read(file, name, function(read_)
				-- Without them, the file can still be found by its name.
				if read_.is == "failed" then return told(results.done(nil)) end
				if read_.is ~= "done" then return told(read_) end
				local found = read_.value
				if not found then return others.read(file, name, told) end
				told(results.done(list_properties(found)))
			end)
		end
		--: is(read_properties, file_finding.ReadPropertiesOf)
		local own = { version = others.version .. ", " .. VERSION, read = read_properties } --: is(own, file_finding.ReadProperties)
		return own
	end
	local new = { is_named = is_named, matches = matches, show = show, icon = icon, find_by = find_by } --: is(new, Reading)
	return new
end
--: is_function(M.new, { Options }, { Reading })

return M
