-- AWS Signature Version 4: how requests to AWS, and to everything that is compatible with S3, say who sent them. Written by hand from
-- https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_sigv-create-signed-request.html, as no description of it can be read
-- by a program.
--
--   sigv4.sign(keys, unix_time) -> a Sign for net.routes. keys: { id, secret, token, region, service, host }; token: of temporary
--     ones, or nil; host: as net.http sends it. unix_time(): seconds
--   sigv4.hmac(key, text) -> HMAC-SHA-256 (RFC 2104)
local bit = require("bit")
local hash = require("web.hash")
local http = require("net.http")
local routes = require("net.routes")

local M = {}

--: Keys = { id = String, secret = String, token = Optional(String), region = String, service = String, host = String }

local BLOCK = 64

function M.hmac(key, text)
	--: is(key, String)
	--: is(text, String)
	--: returns(String)
	if #key > BLOCK then key = hash.sha256(key) end
	key = key .. ("\0"):rep(BLOCK - #key)
	local function with(number)
		--: is(number, Number)
		--: returns(String)
		return (key:gsub(".", function(one)
			--: is(one, String)
			return string.char(bit.bxor(one:byte() or 0, number))
		end))
	end
	return hash.sha256(with(0x5C) .. hash.sha256(with(0x36) .. text))
end

function M.time(seconds)
	--: is(seconds, Number)
	--: returns(String, String)
	local day, rest = math.floor(seconds / 86400), math.floor(seconds % 86400)
	-- From days to a date: http://howardhinnant.github.io/date_algorithms.html#civil_from_days
	local z = day + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local month = mp < 10 and mp + 3 or mp - 9
	local date = ("%04d%02d%02d"):format(yoe + era * 400 + (month <= 2 and 1 or 0), month, doy - math.floor((153 * mp + 2) / 5) + 1)
	return date, date .. ("T%02d%02d%02dZ"):format(math.floor(rest / 3600), math.floor(rest / 60) % 60, rest % 60)
end

function M.sign(keys, unix_time)
	--: is(keys, Keys)
	--: is(unix_time, Function({}, { Number }))
	--: returns(routes.Sign)
	return function(request, wanted)
		--: is(request, http.ClientRequest)
		--: is(wanted, List(List(String)))
		local date, moment = M.time(unix_time())
		local digest = hash.hex_from_bytes(hash.sha256(request.body))
		local added = { { "X-Amz-Date", moment }, { "X-Amz-Content-Sha256", digest } }
		--: is(added, List(http.HeaderField))
		if keys.token then added[#added + 1] = { "X-Amz-Security-Token", keys.token or "" } end
		for _, each in ipairs(wanted) do
			for _, one in ipairs(each) do
				if one == "checksum" then added[#added + 1] = { "x-amz-checksum-sha256", hash.base64_from_bytes(hash.sha256(request.body)) } end
			end
		end
		for _, header in ipairs(added) do request.headers[#request.headers + 1] = header end
		local by_name, names = { host = keys.host }, { "host" }
		--: is(by_name, Map(String, String)); is(names, List(String))
		for _, header in ipairs(request.headers) do
			local name = header[1]:lower()
			-- What a proxy may change isn't signed.
			if name ~= "accept" and name ~= "user-agent" then
				local value = header[2]:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
				local before = by_name[name]
				if not before then names[#names + 1] = name end
				by_name[name] = before and before .. "," .. value or value
			end
		end
		table.sort(names)
		local lines = {}
		--: is(lines, List(String))
		for _, name in ipairs(names) do lines[#lines + 1] = name .. ":" .. (by_name[name] or "") .. "\n" end
		local path, query = request.target:match("^([^?]*)%??(.*)$")
		local parts = {}
		--: is(parts, List(String))
		for one in (query or ""):gmatch("[^&]+") do parts[#parts + 1] = one:find("=", 1, true) and one or one .. "=" end
		table.sort(parts)
		-- Everything but S3 escapes the path once more.
		path = path or "/"
		if keys.service ~= "s3" then path = http.percent_encode(path, "/") end
		local signed = table.concat(names, ";")
		local canonical = table.concat({ request.method, path, table.concat(parts, "&"), table.concat(lines), signed, digest }, "\n")
		local scope = date .. "/" .. keys.region .. "/" .. keys.service .. "/aws4_request"
		local text = "AWS4-HMAC-SHA256\n" .. moment .. "\n" .. scope .. "\n" .. hash.hex_from_bytes(hash.sha256(canonical))
		local key = "AWS4" .. keys.secret
		for part in (date .. "/" .. keys.region .. "/" .. keys.service .. "/aws4_request"):gmatch("[^/]+") do
			--: is(part, String)
			key = M.hmac(key, part)
		end
		local authorization = { "Authorization", "AWS4-HMAC-SHA256 Credential=" .. keys.id .. "/" .. scope .. ", SignedHeaders=" .. signed .. ", Signature=" .. hash.hex_from_bytes(M.hmac(key, text)) }
		--: is(authorization, http.HeaderField)
		request.headers[#request.headers + 1] = authorization
		return request, nil
	end
end

return M
