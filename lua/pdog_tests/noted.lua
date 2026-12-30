-- What web.page_connection has to know after a start, noted in a table, for tests without a store.
--
--   noted.new(saved) -> { records, out() -> plain data, for `saved` after a new start }
local lines = require("web.page_connection")

local M = {}

--: Saved = Map(String, Map(String, lines.Page))
--: Noted = { records = lines.Records, out = Function({}, { Saved }) }

local function copy(page)
	--: is(page, lines.Page)
	--: returns(lines.Page)
	local answers = {}
	--: is(answers, Map(Number, String))
	for n, answer in pairs(page.answers) do answers[n] = answer end
	return { noted = page.last, last = page.last, known = page.known, seen = page.seen, is_open = false, answers = answers }
end

local function all_of(pages)
	--: is(pages, Map(String, lines.Page))
	--: returns(Map(String, lines.Page))
	local all = {}
	--: is(all, Map(String, lines.Page))
	for id, page in pairs(pages) do all[id] = copy(page) end
	return all
end

function M.new(saved)
	--: is(saved, Optional(Saved))
	--: returns(Noted)
	local devices = {}
	--: is(devices, Saved)
	for device, pages in pairs(saved or {}) do devices[device] = all_of(pages) end
	local records = {
		pages = function(device) return all_of(devices[device] or {}) end,
		begins = function() end,
		put = function(device, id, page, ended)
			if page.is_open then return end
			local pages = devices[device] or {}
			--: is(pages, Map(String, lines.Page))
			pages[id] = copy(page)
			devices[device] = pages
			ended()
		end,
		forget = function(device, id)
			local pages = devices[device]
			if not id then devices[device] = nil elseif pages then pages[id] = nil end
		end,
	}
	--: is(records, lines.Records)
	return { records = records, out = function()
		local all = {}
		--: is(all, Saved)
		for device, pages in pairs(devices) do all[device] = all_of(pages) end
		return all
	end }
end

return M
