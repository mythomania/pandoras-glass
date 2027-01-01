-- Stores: the same tests for all, each against a stand-in on this machine (lua/pdog_tests/made_up_site.lua): Steam's and itch.io's made from what is known of these (data/net/steam-store.json,
-- data/net/itch.json), and a shop with schema.org's marks. None was tried with the real one.
local amounts = require("money.amount")
local json = require("web.json")
local made_up_site = require("pdog_tests.made_up_site")
local neighbors = require("pdog_tests.neighbors")
local support = ...
local eq = support.eq

local GOODS = { { id = 11, title = "Tea Garden", text = "Grow tea", price = 1999, usual = 3999, maker = "Ann" }, { id = 12, title = "Tea Time", text = "Drink it", price = 0, maker = "Bob" }, { id = 13, title = "Coffee", text = "Another thing", price = 500, maker = "Cat" } }
local function found_for(words)
	local all = {}
	for _, one in ipairs(GOODS) do if one.title:lower():find(words:lower(), 1, true) then all[#all + 1] = one end end
	return all
end
local function asked_for(request, name)
	return ((request.target:match("[?&]" .. name .. "=([^&]*)") or ""):gsub("+", " "):gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end
local function answer_json(text) return 200, { ["Content-Type"] = "application/json" }, text end
local function connect(world, site, description, headers)
	local read = assert(require("net.openapi").service_from_document(assert(json.parse(support.read(support.root .. "/data/net/" .. description), 100))))
	return require("net.routes").connect(world.tools, world.to(site.port), read.service_description, read.routes, { base_path = "", headers = headers or {} })
end
local function reader() return require("pages.html").create_xml_tree_parser(support.read(support.root .. "/data/net/html-entities.txt")) end

local IMPLS, CHECKS = {}, {}
function IMPLS.steam(world)
	local site = made_up_site(world, function(request)
		if request.target:find("^/api/storesearch/%?") then
			local items = {}
			for i, one in ipairs(found_for(asked_for(request, "term"))) do
				items[i] = ('{"type":"app","name":"%s","id":%d,%s"tiny_image":"x","platforms":{"windows":true}}'):format(one.title, one.id, ('"price":{"currency":"%s","initial":%d,"final":%d},'):format(asked_for(request, "cc") == "JP" and "JPY" or "EUR", one.usual or one.price, one.price))
			end
			return answer_json(('{"total":%d,"items":[%s]}'):format(#items, table.concat(items, ",")))
		end
		local id = asked_for(request, "appids")
		for _, one in ipairs(GOODS) do if id == tostring(one.id) then return answer_json(('{"%s":{"success":true,"data":{"name":"%s","about_the_game":"<p>%s<br>and more","genres":[{"id":"1","description":"Garden"}],"release_date":{"coming_soon":false,"date":"2 Mar, 2026"}}}}'):format(id, one.title, one.text)) end end
		return answer_json(('{"%s":{"success":false}}'):format(id))
	end)
	local function store(country) return require("app_stores.steam")({ tools = world.tools, connection = connect(world, site, "steam-store.json"), read_html = reader(), language = "english", country = country, store_address = "https://store.example" }) end
	return { site = site, store = store("DE"), in_japan = store("JP"), page = "https://store.example/app/11/", currency = "EUR", has_sales = true }
end
function IMPLS.itch(world)
	local site = made_up_site(world, function(request)
		if request.headers.authorization ~= "made up key" then return 401, { ["Content-Type"] = "application/json" }, '{"errors":["invalid key"]}' end
		local all, page = found_for(asked_for(request, "query")), tonumber(asked_for(request, "page"))
		local one = all[page]
		return answer_json(('{"page":%d,"per_page":1,"games":[%s]}'):format(page, one and ('{"id":%d,"url":"https://%s.itch.example/%d","title":"%s","short_text":"%s","classification":"game","min_price":%d,"can_be_bought":true,"published_at":"2026-03-02T00:00:00Z","user":{"id":1,"username":"%s"}}')
			:format(one.id, one.maker:lower(), one.id, one.title, one.text, one.price, one.maker) or ""))
	end)
	return { site = site, store = require("app_stores.itch")({ tools = world.tools, connection = connect(world, site, "itch.json", { { "Authorization", "made up key" } }) }), page = "https://ann.itch.example/11", currency = "USD", says_makers = true }
end
function IMPLS.any_shop(world)
	local site = made_up_site(world, function(request)
		local page = { ["Content-Type"] = "text/html" }
		if request.target == "/" then return 200, page, '<form action="/found"><input name=q><button>Go</button></form>' end
		if request.target:find("^/found") then
			local all, at = found_for(asked_for(request, "q")), tonumber(asked_for(request, "page")) or 1
			local one = all[at]
			return 200, page, "<title>Found</title>" .. (one and ('<div itemscope itemtype="http://schema.org/Product"><a itemprop="url" href="/thing/%d"><span itemprop="name">%s</span></a><p itemprop="description">%s</p><meta itemprop="category" content="Tea things"><meta itemprop="releaseDate" content="2026"><span itemprop="brand" itemscope><i itemprop="name">%s</i></span>'
				.. '<div itemprop="offers" itemscope itemtype="http://schema.org/Offer"><b itemprop="price" content="%.2f">x</b><meta itemprop="priceCurrency" content="EUR"></div></div>'):format(one.id, one.title, one.text, one.maker, one.price / 100) or "Nothing")
				.. (all[at + 1] and ('<a rel=next href="?q=%s&page=%d">More</a>'):format(asked_for(request, "q"), at + 1) or "")
		end
		for _, one in ipairs(GOODS) do if request.target == "/thing/" .. one.id then return 200, page, "<h1>" .. one.title .. "</h1><p>" .. one.text .. "<br>and more" end end
		return 404, page, ""
	end)
	local visitor = require("net.url_fetcher").create_url_fetcher({ dependencies = world.tools, headers = {}, has_cookies = true, get_allowed_connector = function(_, _, port) return world.to(port) end })
	local web = require("pages.http_page_loader").create_page_loader({ event_loop = world.tools, url_fetcher = visitor, parse_html = reader(), max_bytes = 1e6 })
	local address = "http://127.0.0.1:" .. site.port
	return { site = site, store = require("app_stores.schema_org_products").store({ tools = world.tools, web = web, name = "A shop", search_page_address = address .. "/" }), page = address .. "/thing/11", currency = "EUR", says_makers = true }
end

local function all_of(world, store, words)
	return world.value(function(told) return require("results").list_all_ignoring_data_losses(function(told_part) return store.search(words, told_part) end, told) end)
end

function CHECKS.searching(world, own)
	local all = all_of(world, own.store, "tea")
	eq(#all, 2)
	eq(all[1].title, "Tea Garden")
	eq(all[1].page_address, own.page)
	eq(amounts.write(all[1].price.amount), "19.99 " .. own.currency)
	eq(all[1].price.usual and amounts.write(all[1].price.usual), own.has_sales and "39.99 EUR" or nil)
	eq(all[2].price.amount.units, 0)
	if own.says_makers then
		eq(all[1].makers[1], "Ann")
		eq(all[1].text, "Grow tea")
	end
	if own.in_japan then eq(amounts.write(all_of(world, own.in_japan, "coffee")[1].price.amount), "5 JPY") end
	eq(#all_of(world, own.store, "nothing"), 0)
end
function CHECKS.nobody_there(world, own)
	own.site.close()
	eq(world.ask(function(told) return own.store.search("tea", told) end).discriminator, "not now")
end

neighbors.add_watched(IMPLS, "itch", require("app_stores.store_observer").Store, "store")
local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.what_somebody_has_on_steam()
	local world = neighbors.new(support)
	local is_private = false
	local site = made_up_site(world, function(request)
		if asked_for(request, "key") ~= "made up" then return 403, {}, "Forbidden" end
		return answer_json(is_private and '{"response":{}}' or '{"response":{"game_count":1,"games":[{"appid":10,"name":"Tea","playtime_forever":90,"rtime_last_played":1772438400}]}}')
	end)
	local connection = connect(world, site, "steam-web.json")
	local steam_owned_games = require("games.steam_owned_games")
	local all = world.value(steam_owned_games(connection, "made up", "1"))
	eq(all[1].app_id, "10")
	eq(all[1].metadata.played_seconds, 5400)
	is_private = true
	eq(world.ask(steam_owned_games(connection, "made up", "1")).discriminator, "failed")
	eq(world.ask(steam_owned_games(connection, "wrong", "1")).discriminator, "failed")
	world.close()
end

return tests
