-- PDF files for the rest of the program, on every system: the reader in its locked process, and its library, which may have to be downloaded first.
--
--   opening({ start, files, memory, root, wake, now_ms, platform, folder }) -> { reader, library }: a pdf.pdf Reader, and a pdf.libraries Library, or nil if there is none for this platform
local libraries = require("pdf.libraries")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local pdfs = require("pdf.pdf")
local processes = require("sandboxed_process.process")

--: Options = { start = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }), files = on_disk.FileSystem, memory = memories.Memory, root = String, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }),
--:     platform = String, folder = Optional(String) }
--: is_data_type(Options)
--: Opening = { reader = pdfs.Reader, library = Optional(libraries.Library) }

return function(o)
	--: is(o, Options)
	local library = libraries.find_library({ files = o.files, platform = o.platform, folder = o.folder })
	local opening = { library = library, reader = pdfs.reader({ start = o.start, files = o.files, memory = o.memory, root = o.root, wake = o.schedule, now_ms = o.now_ms, library = function() return library and library.path() end }) } --: is(opening, Opening)
	return opening
end
