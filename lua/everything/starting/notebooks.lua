-- The folders that the person named as notebooks, by path. Nothing looks for notebooks by itself.
--
--   notebooks({ sys, settings, has_index }) -> folders() -> a list of { path, name, kind, days }; has(path); set(path, is_one) -> nil, or why it isn't saved; has_texts(path): whether what is written in it can be searched
return function(o)
	local sys, settings = o.sys, o.settings
	-- journal_…: of a graph of Logseq, how it calls the pages of days (everything.note_files), read from its settings when the folder is named.
	-- format: "obsidian" for Markdown files, which is what one without it is, "logseq" or "org". It's found out when the folder is named, and the person can correct it there.
	local NOTEBOOK_KINDS = { obsidian = true, logseq = true, org = true }
	local function notebook_folders()
		local own, out = settings.fields().notebooks, {}
		for path, one in pairs(type(own) == "table" and own.is == "object" and own.fields or {}) do
			local f = type(one) == "table" and one.is == "object" and one.fields or {}
			local title, file, folder = f.journal_title_format, f.journal_file_name_format, f.journal_folder
			out[#out + 1] = { path = path, name = path:match("([^/]+)/*$") or path, kind = NOTEBOOK_KINDS[f.format] and f.format or "obsidian",
				days = type(title) == "string" and type(file) == "string" and type(folder) == "string" and { title = title, file = file, folder = folder } or nil }
		end
		table.sort(out, function(a, b) return a.path < b.path end)
		return out
	end
	-- A graph of Logseq has its settings in "logseq"; files of Org are told by their names, if no Markdown is beside them.
	local function notebook_kind(path)
		if sys.files.kind(path .. "/logseq/config.edn") or sys.files.kind(path .. "/logseq/pages-metadata.edn") then return "logseq" end
		local has_org, has_markdown = false, false
		for _, one in ipairs(sys.files.list(path) or {}) do
			local name = one.name
			if name:lower():match("%.org$") then has_org = true elseif name:lower():match("%.md$") then has_markdown = true end
		end
		return has_org and not has_markdown and "org" or "obsidian"
	end
	return { folders = notebook_folders, has = function(path)
		for _, one in ipairs(notebook_folders()) do if one.path == path then return true end end
		return false
	end, set = function(path, is_one)
		local fields
		if is_one then
			fields = { format = notebook_kind(path) }
			if fields.format == "logseq" then
				local said = require("notes.logseq").settings(sys.files.read_file(path .. "/logseq/config.edn") or "")
				fields.journal_title_format, fields.journal_file_name_format, fields.journal_folder = said.title_format, said.file_format, said.journals
			end
		end
		return settings.set({ "notebooks", path }, fields and { is = "object", fields = fields })
	end, has_texts = function(path) return o.has_index(path) end }
end
