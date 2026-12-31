-- What web.shared_object_server has to know after a start, noted in a table, for tests without a store.
--
--   noted.new(saved) -> { records, out() -> plain data, for `saved` after a new start }
local lines = require("web.shared_object_server")

local M = {}

--: Saved = Map(String, Map(String, lines.PageState))
--: Noted = { records = lines.PageStateStore, out = Function({}, { Saved }) }

local function copy(page)
	--: is(page, lines.PageState)
	--: returns(lines.PageState)
	local answers = {}
	--: is(answers, Map(Number, String))
	for n, answer in pairs(page.change_responses) do answers[n] = answer end
	return { last_saved_change = page.last_started_change, last_started_change = page.last_started_change, last_acknowledged_change = page.last_acknowledged_change, connection_order = page.connection_order, is_change_running = false, change_responses = answers }
end

local function all_of(pages)
	--: is(pages, Map(String, lines.PageState))
	--: returns(Map(String, lines.PageState))
	local all = {}
	--: is(all, Map(String, lines.PageState))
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
		load_pages = function(device) return all_of(devices[device] or {}) end,
		record_change_start = function() end,
		save_page = function(device, id, page, ended)
			if page.is_change_running then return end
			local pages = devices[device] or {}
			--: is(pages, Map(String, lines.PageState))
			pages[id] = copy(page)
			devices[device] = pages
			ended()
		end,
		delete_pages = function(device, id)
			local pages = devices[device]
			if not id then devices[device] = nil elseif pages then pages[id] = nil end
		end,
	}
	--: is(records, lines.PageStateStore)
	return { records = records, out = function()
		local all = {}
		--: is(all, Saved)
		for device, pages in pairs(devices) do all[device] = all_of(pages) end
		return all
	end }
end

return M
