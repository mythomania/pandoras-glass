-- Any web shop whose pages have structured data about its products: schema.org's Product and Offer, which most shops include so that search engines show their prices.
--
--   on_pages({ tools, web, name, search_page_address }) -> a store.Store. web: a pages.page's Web. search_page_address: a page with a search form: the first form
--     with a single text field is used
--   on_pages.offers(web, page) -> the Offers on a page that is already loaded
local amounts = require("money.amount")
local facts = require("pages.facts")
local pages = require("pages.page")
local results = require("results")
local stores = require("stores.store")

local M = {}

--: Options = { tools = results.Tools, web = pages.Web, name = String, search_page_address = String }

local function price_of(fact)
	--: is(fact, facts.Fact)
	local offer = facts.thing(fact, "offers")
	if not offer then return nil end
	local currency, text = facts.text(offer, "priceCurrency"), facts.text(offer, "price") or facts.text(offer, "lowPrice")
	if not currency or not text then return nil end
	local amount = amounts.read(currency, text)
	return amount and { amount = amount, usual = nil } or nil
end
--: is_function(price_of, { facts.Fact }, { Optional(stores.Price) })

local function is_a(fact, kinds)
	--: is(fact, facts.Fact)
	--: is(kinds, Set(String))
	for _, one in ipairs(fact.kinds) do if kinds[one] then return true end end
	return false
end
--: is_function(is_a, { facts.Fact, Set(String) }, { Boolean })
local THINGS = { Product = true, ProductGroup = true, IndividualProduct = true, Book = true, VideoGame = true, SoftwareApplication = true, Game = true }
--: is(THINGS, Set(String))

function M.offers(web, page)
	--: is(web, pages.Web)
	--: is(page, pages.Page)
	local all = {}
	--: is(all, List(stores.Offer))
	local function add(fact, depth)
		--: is(fact, facts.Fact)
		--: is(depth, Number)
		if is_a(fact, THINGS) then
			local maker = facts.thing(fact, "brand") or facts.thing(fact, "manufacturer") or facts.thing(fact, "author")
			local by = maker and facts.text(maker, "name") or facts.text(fact, "brand")
			local said = facts.text(fact, "url") or ""
			-- If the structured data has a relative address, uses the link on the page that ends with it.
			local address = said:find("^https?://") and said or page.address
			for _, link in ipairs(page.links) do if said ~= "" and link.address:sub(-#said) == said then address = link.address end end
			local released = facts.text(fact, "releaseDate") or facts.text(fact, "datePublished") or ""
			local tags = {}
			--: is(tags, List(String))
			for _, one in ipairs(fact.properties) do
				if one.is == "thing" then continue end
				if one.name == "category" or one.name == "genre" then tags[#tags + 1] = one.text end
			end
			local own_text = facts.text(fact, "description") or ""
			all[#all + 1] = { title = facts.text(fact, "name") or "", text = own_text, makers = by and { by } or {}, price = price_of(fact), page_address = address, look = function(told)
				return web.open(address, function(result)
					if result.is ~= "done" then return told(result) end
					told(results.done(stores.details(result.value.text, tags, released)))
				end)
			end }
			return
		end
		if depth > 4 then return end
		for _, one in ipairs(fact.properties) do
			if one.is == "text" then continue end
			add(one.thing, depth + 1)
		end
	end
	--: is_function(add, { facts.Fact, Number }, {})
	for _, one in ipairs(page.facts) do add(one, 1) end
	return all
end
--: is_function(M.offers, { pages.Web, pages.Page }, { List(stores.Offer) })

function M.store(options)
	--: is(options, Options)
	local web = options.web
	local function part_of(page)
		--: is(page, pages.Page)
		local next_link = nil
		--: is(next_link, Optional(pages.Link))
		for _, link in ipairs(page.links) do if (" " .. link.relation .. " "):find(" next ", 1, true) then next_link = link end end
		local following = next_link
		return results.part(M.offers(web, page), following and function(told)
			return following.open(function(result) if result.is == "done" then told(part_of(result.value)) else told(result) end end)
		end or nil)
	end
	--: is_function(part_of, { pages.Page }, { results.Done(results.Part(stores.Offer)) })
	return { name = options.name, search = function(words, told)
		local steps = results.steps()
		steps.now(web.open(options.search_page_address, function(result)
			if result.is ~= "done" then return told(result) end
			for _, form in ipairs(result.value.forms) do
				local field, count = nil, 0
				--: is(field, Optional(pages.Field))
				for _, one in ipairs(form.fields) do if one.is == "text" then field, count = one, count + 1 end end
				if field and count == 1 then
					return steps.now(form.send({ { field = field, values = { words } } }, function(found)
						if found.is == "done" then told(part_of(found.value)) else told(found) end
					end))
				end
			end
			told(results.failed("there is nothing to search with on that page"))
		end))
		return steps.running
	end }
end
--: is_function(M.store, { Options }, { stores.Store })

return M
