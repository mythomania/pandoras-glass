-- A site for tests, in the process of the test: serve(world, answer, port) -> { port, asked: a list of the requests, close() }. port: nil for any that is free
--   answer(request) -> status, headers: { name = value }, body, how. request: { method, target, headers: small names, body }
--     how: { cut_after: so many bytes of the body, then the connection breaks off; per_ms: so many bytes each millisecond }
return function(world, answer, port)
	local own = { asked = {} }
	local listen = require("linux.listeners").create_listen_function(world.c, world.memory, world.sockets, function(message) error(message, 0) end)
	local listener = assert(listen(port or 0, function(stream)
		local text, out, is_over, sent, cut, rate, from = "", nil, false, 0, nil, nil, nil
		local function finish()
			if is_over then return end
			is_over = true
			stream:watch(nil)
			stream:close()
		end
		local function write()
			while out and not is_over do
				local last = cut or #out
				if sent >= last then return finish() end
				local upto = last
				if rate then upto = math.min(last, math.floor((world.tools.now_ms() - from) * rate) + 200) end
				local count = stream:write(out:sub(sent + 1, math.min(upto, sent + 65536)))
				if not count then return finish() end
				if count == 0 then return stream:watch(write, "write") end
				sent = sent + count
				-- Others get their turn.
				if rate then
					stream:watch(nil)
					return world.tools.schedule(write, world.tools.now_ms() + 5)
				end
			end
		end
		local function read()
			while not is_over and not out do
				local bytes = stream:read(65536)
				if not bytes then return finish() end
				if bytes == "" then return end
				text = text .. bytes
				local head, body = text:match("^(.-)\r\n\r\n(.*)$")
				local count = head and tonumber(head:lower():match("\r\ncontent%-length: *(%d+)") or 0)
				if head and #body >= count then
					local request = { headers = {}, body = body }
					request.method, request.target = head:match("^(%S+) (%S+)")
					for name, value in head:gmatch("\r\n([^:\r\n]+): *([^\r\n]*)") do request.headers[name:lower()] = value end
					own.asked[#own.asked + 1] = request
					local status, headers, content, how = answer(request)
					how = how or {}
					local lines = { ("HTTP/1.1 %d Made up"):format(status), "Connection: close", "Content-Length: " .. #content }
					for name, value in pairs(headers) do for _, each in ipairs(type(value) == "table" and value or { value }) do lines[#lines + 1] = name .. ": " .. each end end
					local top = table.concat(lines, "\r\n") .. "\r\n\r\n"
					stream:watch(nil)
					out, cut, rate, from = top .. (request.method == "HEAD" and "" or content), how.cut_after and #top + how.cut_after, how.per_ms, world.tools.now_ms()
					write()
				end
			end
		end
		stream:watch(read, "read")
		read()
	end))
	own.port, own.close = listener.port, function() listener:close() end
	world.at_close(function() own.close() end)
	return own
end
