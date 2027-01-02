-- Where PDFium is. It's too large to come with the program, so it's downloaded when somebody first wants to see a PDF file and agrees: as Benoit Blanchon builds it from Google's source
-- (github.com/bblanchon/pdfium-binaries), and only exactly the one that was looked at here. It runs in a locked process (pdf.sandboxed_pdf_reader), so it gets no more than the file that it reads.
--
--   libraries.find({ files, platform, folder }) -> a Library, or nil if there is none for this platform. platform: as lua/bind has it. folder: where the person's libraries are, or nil: nowhere
--     path() -> as linux.lua and windows.lua take it, or nil as long as it isn't there. It's looked for each time
--     address, bytes: what is downloaded, and how much that is. host: for people. licenses: the folder with their texts, once it's there
--   libraries.fetch({ visitor, saving, tools, library }, told) -> a Running. Tells what path() gives then
--     visitor: a net.url_fetcher's. saving: a files.save_queue. tools: with memory
local addresses = require("net.urls")
local hash = require("web.hash")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local results = require("results")
local savings = require("files.save_queue")
local unpacked = require("files.decompressed_random_access")
local visiting = require("net.url_fetcher")
local create_inflate = require("inflate")

local M = {}

-- What is downloaded: its SHA-256 and its size in bytes. member: the library in it. size: of what is kept of that.
-- keep: only so much of it from its beginning, and the table of its sections, which is at `sections` and has `sections_size` bytes. The rest is for debuggers: half of it, which would be
-- read and be in memory in every process that uses it. nil: all of it.
--: Build = { name = String, sha256 = String, bytes = Number, member = String, file = String, size = Number, keep = Optional(Number), sections = Number, sections_size = Number }
local BUILDS = {
	["linux-x86_64"] = { name = "linux-musl-x64", sha256 = "50762998ec053a83282581db234fec6bf1eb30cbed3e728b8cf4eab607ed37ac", bytes = 7919172, member = "lib/libpdfium.so", file = "libpdfium.so",
		keep = 9108488, sections = 18584288, sections_size = 2432, size = 9110920 },
	["linux-aarch64"] = { name = "linux-musl-arm64", sha256 = "ff20b9a082d600c456ce654ff5b392517d875b56275836f424f90d482f8e65bf", bytes = 7751518, member = "lib/libpdfium.so", file = "libpdfium.so",
		keep = 8760104, sections = 18705736, sections_size = 2368, size = 8762472 },
	["windows-x86_64"] = { name = "win-x64", sha256 = "87e9e231c61305fb571cd18e2fa19f9d95a2f3604bd2214a82153da9bfaebdfa", bytes = 4169186, member = "bin/pdfium.dll", file = "pdfium.dll",
		sections = 0, sections_size = 0, size = 7876608 },
}
--: is(BUILDS, Map(String, Build))
-- With another one, data/c/pdfium, its claims and lua/bind/libraries.lua change, too.
local VERSION = "8230"
local RELEASES = "/bblanchon/pdfium-binaries/releases/download/chromium%2F" .. VERSION .. "/pdfium-"
local HOST = "github.com"
local BLOCK = 512

--: Library = { path = Function({}, { Optional(String) }), address = addresses.Url, bytes = Number, host = String, licenses = String, build = Build, folder = String }
--: Options = { files = on_disk.FileSystem, platform = String, folder = Optional(String) }
--: PdfiumDownloadDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), memory = memories.Memory }
--: is_data_type(PdfiumDownloadDependencies)
--: extends(PdfiumDownloadDependencies, results.EventLoop)
--: Fetching = { visitor = visiting.UrlFetcher, saving = savings.SaveQueue, dependencies = PdfiumDownloadDependencies, library = Library }
--: Member = { path = String, left = Number, padding = Number, parts = List(String) }

function M.find_library(o)
	--: is(o, Options)
	--: returns(Optional(Library))
	local build = BUILDS[o.platform]
	if not build or not o.folder then return nil end
	local own = build
	local folder = o.folder .. "/pdfium-" .. VERSION
	local path = folder .. "/" .. own.file
	return { build = own, folder = folder, bytes = own.bytes, host = HOST, licenses = folder .. "/licenses", address = { scheme = "https", host = HOST, port = 443, path = RELEASES .. own.name .. ".tgz" },
		path = function()
			-- What it consists of was compared before it was put there, and lua/bind looks at all of it whenever it's loaded.
			local there = o.files.stat(path)
			return there and there.size == own.size and "pdfium=" .. path or nil
		end }
end

local function eight(number)
	--: is(number, Number)
	--: returns(String)
	local out = {} --: is(out, List(String))
	for i = 1, 8 do out[i], number = string.char(number % 256), math.floor(number / 256) end
	return table.concat(out)
end

-- The library as it's kept.
function M.shortened(build, content)
	--: is(build, Build); is(content, String)
	--: returns(String)
	local keep = build.keep
	if not keep then return content end
	-- In the header of ELF64, e_shoff has the 8 bytes from 40 on.
	return content:sub(1, 40) .. eight(keep) .. content:sub(49, keep) .. content:sub(build.sections + 1, build.sections + build.sections_size)
end

-- take(bytes): the next ones of a tar archive (POSIX ustar). wanted(path): whether file(path, content) is to be called for this one.
local function untar(wanted, file)
	--: is(wanted, Function({ String }, { Boolean })); is(file, Function({ String, String }, {}))
	--: returns(Function({ String }, {}))
	local rest, member = "", nil --: is(member, Optional(Member))
	return function(bytes)
		--: is(bytes, String)
		local at = 1
		while at <= #bytes do
			local now = member
			if now and now.left > 0 then
				local piece = bytes:sub(at, at + now.left - 1)
				now.left, at = now.left - #piece, at + #piece
				if wanted(now.path) then now.parts[#now.parts + 1] = piece end
			elseif now and now.padding > 0 then
				local count = math.min(now.padding, #bytes - at + 1)
				now.padding, at = now.padding - count, at + count
			else
				local piece = bytes:sub(at, at + BLOCK - #rest - 1)
				rest, at = rest .. piece, at + #piece
				if #rest == BLOCK then
					local size = tonumber(rest:sub(125, 135):match("^[0-7]+") or "0", 8) or 0
					local new = { path = rest:match("^[^%z]*") or "", left = size, padding = -size % BLOCK, parts = {} } --: is(new, Member)
					member, rest = new, ""
				end
			end
			local after = member
			if after and after.left == 0 and after.padding == 0 then
				if wanted(after.path) then file(after.path, table.concat(after.parts)) end
				member = nil
			end
		end
	end
end

function M.fetch(o, told)
	--: is(o, Fetching); is(told, results.ResultCallback(String))
	--: returns(results.Operation)
	local library, steps = o.library, results.create_operation_sequence()
	local build = library.build
	steps.set_current_operation(o.visitor.fetch(library.address, build.bytes, function(got)
		if got.discriminator ~= "done" then return told(got) end
		local content, sum = got.value.content, hash.create_sha256_digest()
		local found, texts = nil, {} --: is(found, Optional(String)); is(texts, List({ path = String, content = String }))
		local function save()
			--: returns()
			local whole = found
			if not whole or #whole ~= build.size then return told(results.failed("The download is incomplete.")) end
			local index = 0
			-- The library comes last, as with it everything is there.
			local function next_one()
				--: returns()
				index = index + 1
				if steps.is_canceled() then return told({ discriminator = "stopped" }) end
				local text, path = texts[index], library.folder .. "/" .. build.file
				o.saving.replace(text and library.folder .. "/" .. text.path or path, text and text.content or whole, function(ok, why)
					if not ok then return told(results.failed("Can't save PDFium: " .. (why or ""))) end
					if text then return next_one() end
					told(results.success("pdfium=" .. path))
				end)
			end
			next_one()
		end
		local function unpack_()
			--: returns()
			if hash.hex_from_bytes(sum.finish()) ~= build.sha256 then return told(results.failed("The PDFium download has the wrong checksum.")) end
			local decoder = create_inflate(o.dependencies.memory).create_decoder()
			local take = untar(function(path) return path == build.member or path:find("^licenses/[%w_.-]+$") ~= nil or path == "LICENSE" end, function(path, one)
				if path == build.member then found = M.shortened(build, one) else texts[#texts + 1] = { path = path == "LICENSE" and "licenses/pdfium-binaries.txt" or path, content = one } end
			end)
			unpacked.process_in_steps(o.dependencies, steps, content, function(piece)
				local ok, why = decoder:push(piece, take)
				return not ok and (why or "it's damaged") or nil
			end, function(why)
				if steps.is_canceled() then return told({ discriminator = "stopped" }) end
				if why then return told(results.failed("Can't unpack the download: " .. why)) end
				save()
			end)
		end
		unpacked.process_in_steps(o.dependencies, steps, content, function(piece)
			sum.add_bytes(piece)
			return nil
		end, function()
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			unpack_()
		end)
	end))
	return steps.operation
end

return M
