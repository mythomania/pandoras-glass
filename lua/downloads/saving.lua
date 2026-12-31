-- Something on the web, straight into a file. For what should go on after a pause, there is downloads.download.
--
--   saving(tools, visitor, address, place, told) -> a Running with progress. address: an addresses' Address. place: a folder.NewPlace. tells the FileEntry
-- What comes faster than the folder takes it is held until then.
local addresses = require("net.urls")
local folders = require("folders.folder")
local results = require("results")
local visiting = require("net.url_fetcher")

return function(tools, visitor, address, place, told)
	--: is(tools, results.EventLoop)
	--: is(visitor, visiting.UrlFetcher)
	--: is(address, addresses.Url)
	--: is(place, folders.EntryDestination)
	--: is(told, results.ResultCallback(folders.FileEntry))
	local waiting, count, total, status, ended, writing, is_over, is_writing, hearing = {}, 0, nil, "", false, nil, false, false, {}
	--: is(waiting, List(String)); is(total, Optional(Number)); is(writing, Optional(folders.NewFileWriter)); is(hearing, List(Function({ results.Progress }, {})))
	local running = nil
	--: is(running, Optional(results.Operation))
	local function fail(result)
		--: is(result, results.ErrorResult)
		--: returns()
		if is_over then return end
		is_over = true
		local own, asking = writing, running
		if asking then asking.cancel() end
		if own then own.cancel(function() told(result) end) else tools.schedule(function() told(result) end, tools.now_ms()) end
	end
	local function go_on()
		--: returns()
		if is_over or is_writing or #waiting == 0 and not ended then return end
		local own = writing
		if not own then
			local in_pieces = place.folder.add_file_in_chunks
			if in_pieces then
				is_writing = true
				in_pieces({ name = place.name, size_bytes = total }, function(begun)
					is_writing = false
					if begun.discriminator ~= "done" then return fail(begun) end
					writing = begun.value
					if is_over then return begun.value.cancel(function() end) end
					go_on()
				end)
			elseif ended then
				local add_file = place.folder.add_file
				if not add_file then return fail(results.failed("nothing can be added there")) end
				is_over = true
				add_file({ name = place.name, content = table.concat(waiting) }, told)
			end
			return
		end
		is_writing = true
		local piece = table.concat(waiting)
		waiting = {}
		if piece == "" then
			is_over = true
			own.finish(function(result)
				if result.discriminator ~= "done" then return own.cancel(function() told(result) end) end
				told(result)
			end)
			return
		end
		own.write(piece, function(result)
			is_writing = false
			if result.discriminator ~= "done" then return fail(result) end
			go_on()
		end)
	end
	running = visitor.request_url({ method = "GET", url = address, headers = {}, body = "" }, { on_response_head = function(_, head)
		if head.status < 200 or head.status > 299 then status = ("%d %s"):format(head.status, head.reason) end
		total = tonumber(head.headers["content-length"] or "")
	end, on_response_bytes = function(bytes)
		if status ~= "" or is_over then return end
		count = count + #bytes
		waiting[#waiting + 1] = bytes
		for _, hear in ipairs(hearing) do hear({ completed_count = count, total_count = total, unit = "bytes" }) end
		go_on()
	end, on_ended = function(trouble)
		if trouble then return fail(trouble) end
		if status ~= "" then return fail(results.failed(status)) end
		ended = true
		go_on()
	end })
	local own = { cancel = function() fail({ discriminator = "stopped" }) end, subscribe_to_progress = function(hear) hearing[#hearing + 1] = hear end } --: is(own, results.Operation)
	return own
end
