-- What a Windows program or library (PE: .exe, .dll, .sys and others) says about itself: machine, subsystem, the version resource in each language,
-- who signed it, what it imports and exports, its sections, whether it's .NET, its manifest, and its largest icon. From Microsoft's "PE Format"
-- (learn.microsoft.com/windows/win32/debug/pe-format), the VERSIONINFO and icon resource descriptions there, ECMA-335 II.25 for the CLR header, and
-- RFC 2315 and X.690 for the signature. Nothing of it is loaded or run, and the signature is not checked: only the names in it are read.
--
--   pe.matches(begins) -> whether a file that begins like this can be one
--   pe.read(view) -> Found, or an error with the reason as a fragment. view: executables.window's
--   Found: format: "PE32" or "PE32+". versions: one for each language of the version resource, with its strings in the file's order
--     signed_by, issuer: the common name, or else the organization, of the signing certificate's subject and issuer. is_signed: there is a signature,
--       also one that couldn't be read
--     icon: the largest icon as an .ico file with that one image, for a reader of images
--
-- A file from a stranger: every count has a limit here, as the format's own fields allow 2^32 of most things.
local bytes = require("picture.metadata.bytes")
local windows = require("executables.window")

local M = {}

--: Pair = { key = String, value = String }
--: Version = { language = String, strings = List(Pair) }
--: Section = { name = String, virtual_bytes = Number, size_bytes = Number }
--: Found = {
--:   format = String,
--:   machine = String,
--:   is_library = Boolean,
--:   subsystem = String,
--:   built_at_unix_seconds = Optional(Number),
--:   file_version = Optional(String),
--:   product_version = Optional(String),
--:   versions = List(Version),
--:   is_signed = Boolean,
--:   signed_by = Optional(String),
--:   issuer = Optional(String),
--:   imports = List(String),
--:   delayed_imports = List(String),
--:   library_name = Optional(String),
--:   export_count = Optional(Number),
--:   runtime = Optional(String),
--:   execution_level = Optional(String),
--:   manifest = Optional(String),
--:   sections = List(Section),
--:   icon = Optional(String),
--: }

local MOST_SECTIONS, MOST_LIBRARIES, MOST_ENTRIES, MOST_NODES, MOST_NAME = 2048, 4096, 4096, 2048, 512
-- Bytes.
local MOST_VERSION, MOST_MANIFEST, MOST_SIGNATURE, MOST_ICON = 2 ^ 18, 2 ^ 20, 2 ^ 20, 2 ^ 22

local MACHINES = { [0x14c] = "x86", [0x8664] = "x64", [0x1c0] = "ARM", [0x1c4] = "ARM Thumb-2", [0xaa64] = "ARM64", [0x200] = "Itanium", [0x5032] = "RISC-V 32", [0x5064] = "RISC-V 64", [0xebc] = "EFI byte code", [0x6264] = "LoongArch64" } --: is(MACHINES, Map(Number, String))
local SUBSYSTEMS = { [1] = "Native", [2] = "Windows GUI", [3] = "Windows console", [5] = "OS/2 console", [7] = "POSIX console", [9] = "Windows CE", [10] = "EFI application", [11] = "EFI boot service driver", [12] = "EFI runtime driver", [13] = "EFI ROM",
	[14] = "Xbox", [16] = "Windows boot application" } --: is(SUBSYSTEMS, Map(Number, String))
-- Language ids of version resources, the common ones.
local LANGUAGES = { ["0000"] = "Language neutral", ["0409"] = "English (United States)", ["0809"] = "English (United Kingdom)", ["0407"] = "German", ["040C"] = "French", ["0410"] = "Italian", ["0C0A"] = "Spanish", ["040A"] = "Spanish", ["0416"] = "Portuguese (Brazil)",
	["0816"] = "Portuguese (Portugal)", ["0413"] = "Dutch", ["0419"] = "Russian", ["0415"] = "Polish", ["041F"] = "Turkish", ["0411"] = "Japanese", ["0412"] = "Korean", ["0804"] = "Chinese (Simplified)", ["0404"] = "Chinese (Traditional)", ["041D"] = "Swedish",
	["0405"] = "Czech", ["0422"] = "Ukrainian" } --: is(LANGUAGES, Map(String, String))
local RT_ICON, RT_GROUP_ICON, RT_VERSION, RT_MANIFEST = 3, 14, 16, 24
local HIGH = 2 ^ 31

function M.matches(begins)
	--: is(begins, String)
	return begins:sub(1, 2) == "MZ" and #begins >= 64
end
--: is_function(M.matches, { String }, { Boolean })

-- DER (X.690): the tag, where its content begins and ends (the place after it), counted from 1. An error if it isn't all in `s` before `stop`.
local function read_element(s, at, stop)
	--: is(s, String); is(at, Number); is(stop, Number)
	local tag, first = s:byte(at), s:byte(at + 1)
	if not tag or not first or at + 2 > stop then return error("a damaged signature", 0) end
	local from, length = at + 2, first
	if first >= 128 then
		local count = first - 128
		if count < 1 or count > 4 then error("a damaged signature", 0) end
		length = 0
		for i = 1, count do length = length * 256 + (s:byte(at + 1 + i) or 0) end
		from = at + 2 + count
	end
	if from + length > stop then error("a damaged signature", 0) end
	return tag, from, from + length
end
--: is_function(read_element, { String, Number, Number }, { Number, Number, Number })

-- The elements between two places, at most MOST_NODES of them.
--: Element = { tag = Number, from = Number, to = Number, at = Number }
local function list_elements(s, from, to)
	--: is(s, String); is(from, Number); is(to, Number)
	local out, at = {}, from --: is(out, List(Element))
	while at < to and #out < MOST_NODES do
		local tag, begins, ends = read_element(s, at, to)
		out[#out + 1] = { tag = tag, from = begins, to = ends, at = at }
		at = ends
	end
	return out
end
--: is_function(list_elements, { String, Number, Number }, { List(Element) })

-- Of an X.501 Name: the common name (2.5.4.3), or else the organization (2.5.4.10).
local function name_in(s, name)
	--: is(s, String); is(name, Element)
	local common, organization = nil, nil --: is(common, Optional(String)); is(organization, Optional(String))
	for _, set in ipairs(list_elements(s, name.from, name.to)) do
		for _, pair in ipairs(list_elements(s, set.from, set.to)) do
			local parts = list_elements(s, pair.from, pair.to)
			local id, value = parts[1], parts[2]
			if not id or not value or id.tag ~= 6 then continue end
			local oid, text = s:sub(id.from, id.to - 1), s:sub(value.from, value.to - 1)
			-- A BMPString is UTF-16, big-endian.
			if value.tag == 0x1E then text = bytes.utf16(text, false) else text = bytes.text(text) end
			if oid == "\85\4\3" then common = text elseif oid == "\85\4\10" then organization = text end
		end
	end
	return common or organization
end
--: is_function(name_in, { String, Element }, { Optional(String) })

-- Of a PKCS #7 SignedData: the names of the certificate that the first signer names, and of its issuer.
local function read_signer(s)
	--: is(s, String)
	-- Zeros can follow it, up to a multiple of 8 bytes.
	local _, outer_from, outer_to = read_element(s, 1, #s + 1)
	local content = list_elements(s, outer_from, outer_to)[2]
	local signed = content and list_elements(s, content.from, content.to)[1]
	if not signed then return nil, nil end
	local certificates, signers = nil, nil --: is(certificates, Optional(Element)); is(signers, Optional(Element))
	for i, one in ipairs(list_elements(s, signed.from, signed.to)) do
		if one.tag == 0xA0 and i > 3 then certificates = one end
		if one.tag == 0x31 and i > 3 then signers = one end
	end
	local signer = signers and list_elements(s, signers.from, signers.to)[1]
	local named = signer and list_elements(s, signer.from, signer.to)[2]
	local wanted = named and list_elements(s, named.from, named.to) or {}
	local issuer, serial = wanted[1], wanted[2]
	if not certificates or not issuer or not serial then return nil, nil end
	for _, certificate in ipairs(list_elements(s, certificates.from, certificates.to)) do
		local body = list_elements(s, certificate.from, certificate.to)[1]
		local fields = body and list_elements(s, body.from, body.to) or {}
		-- The version comes first, unless it is 1.
		local skip = fields[1] and fields[1].tag == 0xA0 and 1 or 0
		local own_serial, own_issuer, subject = fields[1 + skip], fields[3 + skip], fields[5 + skip]
		if own_serial and own_issuer and subject and s:sub(own_serial.from, own_serial.to - 1) == s:sub(serial.from, serial.to - 1) and s:sub(own_issuer.from, own_issuer.to - 1) == s:sub(issuer.from, issuer.to - 1) then
			return name_in(s, subject), name_in(s, own_issuer)
		end
	end
	return nil, name_in(s, issuer)
end
--: is_function(read_signer, { String }, { Optional(String), Optional(String) })

-- The strings of a VS_VERSIONINFO, by language, and the two versions of its fixed part.
local function read_version(s, found)
	--: is(s, String); is(found, Found)
	local count = 0
	local function u16(at)
		--: is(at, Number)
		return (s:byte(at) or 0) + (s:byte(at + 1) or 0) * 256
	end
	--: is_function(u16, { Number }, { Number })
	-- A node: its length, the length of its value, whether that is text, its key as UTF-16 up to a zero, then value and children, each at a multiple of 4.
	local function walk(at, stop, depth, strings)
		--: is(at, Number); is(stop, Number); is(depth, Number); is(strings, Optional(List(Pair)))
		while at + 6 <= stop do
			count = count + 1
			local length, value_length, is_text = u16(at), u16(at + 2), u16(at + 4) == 1
			if length < 6 or count > MOST_NODES then return end
			local ends, key_ends = math.min(stop, at + length), at + 6
			while key_ends + 1 < ends and u16(key_ends) ~= 0 do key_ends = key_ends + 2 end
			local key = bytes.utf16(s:sub(at + 6, key_ends - 1), true)
			local value_at = at + math.ceil((key_ends + 2 - at) / 4) * 4
			local value_ends = math.min(ends, value_at + value_length * (is_text and 2 or 1))
			if depth == 0 and value_length >= 52 and s:sub(value_at, value_at + 3) == "\189\4\239\254" then
				local function dotted(from)
					--: is(from, Number)
					return ("%d.%d.%d.%d"):format(u16(from + 2), u16(from), u16(from + 6), u16(from + 4))
				end
				--: is_function(dotted, { Number }, { String })
				found.file_version, found.product_version = dotted(value_at + 8), dotted(value_at + 16)
			end
			if strings and depth == 3 then
				local value = bytes.utf16(s:sub(value_at, value_ends - 1), true):gsub("%z+$", "")
				strings[#strings + 1] = { key = key, value = value }
			elseif depth == 2 and strings == nil and #key == 8 then
				local own = {} --: is(own, List(Pair))
				local language = LANGUAGES[key:sub(1, 4):upper()] or "Language 0x" .. key:sub(1, 4)
				found.versions[#found.versions + 1] = { language = language, strings = own }
				walk(value_at, ends, depth + 1, own)
			elseif depth == 0 or depth == 1 and key == "StringFileInfo" then
				walk(depth == 0 and math.ceil((value_ends - 1) / 4) * 4 + 1 or value_at, ends, depth + 1, nil)
			end
			at = at + math.ceil(length / 4) * 4
		end
	end
	--: is_function(walk, { Number, Number, Number, Optional(List(Pair)) }, {})
	walk(1, #s + 1, 0, nil)
end
--: is_function(read_version, { String, Found }, {})

function M.read(view)
	--: is(view, windows.View)
	local function u16(at) return view.number(at, 2, false) end
	--: is_function(u16, { Number }, { Number })
	local function u32(at) return view.number(at, 4, false) end
	--: is_function(u32, { Number }, { Number })
	if view.size < 64 or view.part(0, 2) ~= "MZ" then error("not a Windows program", 0) end
	local coff = u32(0x3C) + 4
	if coff + 20 > view.size or view.part(coff - 4, 4) ~= "PE\0\0" then error("not a Windows program", 0) end
	local machine, section_count, built_at, optional_size, flags = u16(coff), u16(coff + 2), u32(coff + 4), u16(coff + 16), u16(coff + 18)
	local optional = coff + 20
	local magic = optional_size >= 2 and u16(optional) or 0
	if magic ~= 0x10b and magic ~= 0x20b then error("not a Windows program", 0) end
	local is_plus = magic == 0x20b
	local found = { format = is_plus and "PE32+" or "PE32", machine = MACHINES[machine] or ("machine 0x%x"):format(machine), is_library = math.floor(flags / 0x2000) % 2 == 1, subsystem = "", versions = {}, is_signed = false, imports = {},
		delayed_imports = {}, sections = {} } --: is(found, Found)
	local subsystem = u16(optional + 68)
	found.subsystem = SUBSYSTEMS[subsystem] or ("subsystem %d"):format(subsystem)
	-- Builds that are made to come out the same each time write a checksum there instead of a time.
	if built_at > 631152000 and built_at < 4102444800 then found.built_at_unix_seconds = built_at end
	local directories = optional + (is_plus and 112 or 96)
	local directory_count = math.min(16, u32(directories - 4), math.floor((optional + optional_size - directories) / 8))
	local function directory(i)
		--: is(i, Number)
		if i >= directory_count then return 0, 0 end
		return u32(directories + i * 8), u32(directories + i * 8 + 4)
	end
	--: is_function(directory, { Number }, { Number, Number })

	if section_count > MOST_SECTIONS then error(("more than %d sections"):format(MOST_SECTIONS), 0) end
	--: Mapped = { address = Number, size = Number, at = Number, raw = Number }
	local mapped = {} --: is(mapped, List(Mapped))
	for i = 0, section_count - 1 do
		local at = optional + optional_size + i * 40
		local virtual, address, raw, raw_at = u32(at + 8), u32(at + 12), u32(at + 16), u32(at + 20)
		found.sections[i + 1] = { name = bytes.text(view.part(at, 8):match("^[^%z]*") or ""), virtual_bytes = virtual, size_bytes = raw }
		mapped[i + 1] = { address = address, size = math.max(virtual, raw), at = raw_at, raw = raw }
	end
	-- Where the file has what is at an address relative to the image's base, and how much of it at most; nil: nowhere.
	local function place_of(address)
		--: is(address, Number)
		for _, one in ipairs(mapped) do
			local within = address - one.address
			if within >= 0 and within < one.size and within < one.raw then return one.at + within, one.raw - within end
		end
		return nil, 0
	end
	--: is_function(place_of, { Number }, { Optional(Number), Number })
	local function text_at(address)
		--: is(address, Number)
		local at, left = place_of(address)
		return at and bytes.text(view.text(at, math.min(left, MOST_NAME))) or nil
	end
	--: is_function(text_at, { Number }, { Optional(String) })

	-- Import descriptors of 20 bytes with the name fourth, delay-load descriptors of 32 with the name second; a descriptor of zeros ends them.
	local function list_libraries(index, size, name_at, out)
		--: is(index, Number); is(size, Number); is(name_at, Number); is(out, List(String))
		local at, left = place_of((directory(index)))
		for i = 0, at and math.min(MOST_LIBRARIES, math.floor(left / size)) - 1 or -1 do
			local own = (at or 0) + i * size
			if view.part(own, size) == ("\0"):rep(size) then break end
			local name = text_at(u32(own + name_at))
			if name then out[#out + 1] = name end
		end
	end
	--: is_function(list_libraries, { Number, Number, Number, List(String) }, {})
	list_libraries(1, 20, 12, found.imports)
	list_libraries(13, 32, 4, found.delayed_imports)

	local exports, exports_left = place_of((directory(0)))
	if exports and exports_left >= 40 then found.library_name, found.export_count = text_at(u32(exports + 12)), u32(exports + 20) end

	-- The CLR header: its size, the runtime's version, then where the metadata is, which begins with "BSJB" and has the version's text at 16.
	local clr, clr_left = place_of((directory(14)))
	if clr and clr_left >= 16 then
		found.runtime = ("%d.%d"):format(u16(clr + 4), u16(clr + 6))
		local metadata, metadata_left = place_of(u32(clr + 8))
		if metadata and metadata_left >= 20 and view.part(metadata, 4) == "BSJB" then found.runtime = bytes.text(view.text(metadata + 16, math.min(u32(metadata + 12), 64, metadata_left - 16))) end
	end

	-- The security directory is a place in the file, not an address: a length, a revision and a type (2: PKCS #7), then the signature.
	local signature_at, signature_size = directory(4)
	if signature_at > 0 and signature_size > 8 then
		found.is_signed = true
		local length = u32(signature_at)
		if u16(signature_at + 6) == 2 and length > 8 and length <= math.min(signature_size, MOST_SIGNATURE) then
			local der = view.part(signature_at + 8, length - 8)
			-- A signature that can't be read still says that there is one.
			attempt(function()
				found.signed_by, found.issuer = read_signer(der)
				return true
			end)
		end
	end

	-- Resources: directories of entries with an id or a name and a place, which is another directory (types, then names, then languages) or the data.
	local resources, resources_left = place_of((directory(2)))
	--: Entry = { id = Optional(Number), at = Number, is_directory = Boolean }
	local function list_entries(at)
		--: is(at, Number)
		local out = {} --: is(out, List(Entry))
		local base = resources or 0
		if at + 16 > resources_left then return out end
		for i = 0, math.min(MOST_ENTRIES, u16(base + at + 12) + u16(base + at + 14)) - 1 do
			local own = at + 16 + i * 8
			if own + 8 > resources_left then break end
			local id, place = u32(base + own), u32(base + own + 4)
			out[#out + 1] = { id = id < HIGH and id or nil, at = place % HIGH, is_directory = place >= HIGH }
		end
		return out
	end
	--: is_function(list_entries, { Number }, { List(Entry) })
	-- The data of an entry of the last level, at most so many bytes; nil if it's larger or not in the file.
	local function data_of(entry, most)
		--: is(entry, Entry); is(most, Number)
		if entry.is_directory or entry.at + 16 > resources_left then return nil end
		local at, left = place_of(u32((resources or 0) + entry.at))
		local size = u32((resources or 0) + entry.at + 4)
		if not at or size > left or size > most then return nil end
		return view.part(at, size)
	end
	--: is_function(data_of, { Entry, Number }, { Optional(String) })
	-- The data of a type, in each language of each name, as (name's id, data).
	local function each_of(type_, most, take)
		--: is(type_, Number); is(most, Number); is(take, Function({ Optional(Number), String }, {}))
		for _, kind in ipairs(resources and list_entries(0) or {}) do
			if kind.id ~= type_ or not kind.is_directory then continue end
			for _, name in ipairs(list_entries(kind.at)) do
				for _, language in ipairs(name.is_directory and list_entries(name.at) or {}) do
					local data = data_of(language, most)
					if data then take(name.id, data) end
				end
			end
		end
	end
	--: is_function(each_of, { Number, Number, Function({ Optional(Number), String }, {}) }, {})
	each_of(RT_VERSION, MOST_VERSION, function(_, data) if #found.versions == 0 then read_version(data, found) end end)
	each_of(RT_MANIFEST, MOST_MANIFEST, function(_, data)
		if found.manifest then return end
		-- Lines end as in Windows there.
		found.manifest = bytes.text(data):gsub("\r\n", "\n")
		found.execution_level = data:match("requestedExecutionLevel[^>]-level%s*=%s*[\"']([%w]+)[\"']")
	end)
	-- A group of icons: 6 bytes, then 14 for each image: width and height (0: 256), colors, a reserved byte, planes, bits per pixel, its size, and the
	-- id of the icon resource that has it. An .ico file has the same with the image's place instead of the id.
	local best, best_rank, best_id = nil, -1, nil --: is(best, Optional(String)); is(best_id, Optional(Number))
	each_of(RT_GROUP_ICON, 2 ^ 16, function(_, data)
		if best then return end
		for i = 0, math.min(256, (data:byte(5) or 0) + (data:byte(6) or 0) * 256) - 1 do
			local entry = data:sub(7 + i * 14, 20 + i * 14)
			if #entry < 14 then break end
			local width, bits = entry:byte(1) or 0, (entry:byte(7) or 0) + (entry:byte(8) or 0) * 256
			local rank = (width == 0 and 256 or width) * 64 + math.min(bits, 63)
			if rank > best_rank then best, best_rank, best_id = entry:sub(1, 12), rank, (entry:byte(13) or 0) + (entry:byte(14) or 0) * 256 end
		end
	end)
	local head = best
	if head then
		each_of(RT_ICON, MOST_ICON, function(id, data)
			if id == best_id and not found.icon then found.icon = "\0\0\1\0\1\0" .. head .. "\22\0\0\0" .. data end
		end)
	end
	return found
end
--: is_function(M.read, { windows.View }, { Found })

return M
