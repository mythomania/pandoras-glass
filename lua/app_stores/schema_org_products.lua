-- Any web shop whose pages have structured data about its products: schema.org's Product and Offer, which most shops include so that search engines show their prices.
--
--   on_pages({ tools, web, name, search_page_address }) -> a store.Store. web: a pages.page's Web. search_page_address: a page with a search form: the first form
--     with a single text field is used
--   on_pages.offers(web, page) -> the Offers on a page that is already loaded
local amounts = require("money.amount")
local facts = require("pages.structured_data")
local pages = require("pages.page")
local results = require("results")
local stores = require("app_stores.store")

local M = {}

--: Options = { tools = results.EventLoop, web = pages.PageLoader, name = String, search_page_address = String }

local function price_of(fact)
	--: is(fact, facts.StructuredDataItem)
	--: returns(Optional(stores.Price))
	local offer = facts.find_nested_item(fact, "offers")
	if not offer then return nil end
	local currency, text = facts.find_property_text(offer, "priceCurrency"), facts.find_property_text(offer, "price") or facts.find_property_text(offer, "lowPrice")
	if not currency or not text then return nil end
	local amount = amounts.read(currency, text)
	return amount and { amount = amount, usual = nil } or nil
end

local function is_a(fact, kinds)
	--: is(fact, facts.StructuredDataItem)
	--: is(kinds, Set(String))
	--: returns(Boolean)
	for _, one in ipairs(fact.item_types) do if kinds[one] then return true end end
	return false
end
local THINGS = { Product = true, ProductGroup = true, IndividualProduct = true, Book = true, VideoGame = true, SoftwareApplication = true, Game = true }
--: is(THINGS, Set(String))

function M.offers(web, page)
	--: is(web, pages.PageLoader)
	--: is(page, pages.Page)
	--: returns(List(stores.Offer))
	local all = {}
	--: is(all, List(stores.Offer))
	local function add(fact, depth)
		--: is(fact, facts.StructuredDataItem)
		--: is(depth, Number)
		--: returns()
		if is_a(fact, THINGS) then
			local maker = facts.find_nested_item(fact, "brand") or facts.find_nested_item(fact, "manufacturer") or facts.find_nested_item(fact, "author")
			local by = maker and facts.find_property_text(maker, "name") or facts.find_property_text(fact, "brand")
			local said = facts.find_property_text(fact, "url") or ""
			-- If the structured data has a relative address, uses the link on the page that ends with it.
			local address = said:find("^https?://") and said or page.url
			for _, link in ipairs(page.links) do if said ~= "" and link.url:sub(-#said) == said then address = link.url end end
			local released = facts.find_property_text(fact, "releaseDate") or facts.find_property_text(fact, "datePublished") or ""
			local tags = {}
			--: is(tags, List(String))
			for _, one in ipairs(fact.properties) do
				if one.discriminator == "item" then continue end
				if one.name == "category" or one.name == "genre" then tags[#tags + 1] = one.text end
			end
			local own_text = facts.find_property_text(fact, "description") or ""
			all[#all + 1] = { title = facts.find_property_text(fact, "name") or "", text = own_text, makers = by and { by } or {}, price = price_of(fact), page_address = address, look = function(told)
				return web.load_page(address, function(result)
					if result.discriminator ~= "done" then return told(result) end
					told(results.success(stores.details(result.value.text, tags, released)))
				end)
			end }
			return
		end
		if depth > 4 then return end
		for _, one in ipairs(fact.properties) do
			if one.discriminator == "text" then continue end
			add(one.nested_item, depth + 1)
		end
	end
	for _, one in ipairs(page.structured_data_items) do add(one, 1) end
	return all
end

function M.store(options)
	--: is(options, Options)
	--: returns(stores.Store)
	local web = options.web
	local function part_of(page)
		--: is(page, pages.Page)
		--: returns(results.Success(results.ListPage(stores.Offer)))
		local next_link = nil
		--: is(next_link, Optional(pages.Link))
		for _, link in ipairs(page.links) do if (" " .. link.relation .. " "):find(" next ", 1, true) then next_link = link end end
		local following = next_link
		return results.success_with_list_page(M.offers(web, page), following and function(told)
			return following.load_target_page(function(result) if result.discriminator == "done" then told(part_of(result.value)) else told(result) end end)
		end or nil)
	end
	return { name = options.name, search = function(words, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(web.load_page(options.search_page_address, function(result)
			if result.discriminator ~= "done" then return told(result) end
			for _, form in ipairs(result.value.forms) do
				local field, count = nil, 0
				--: is(field, Optional(pages.PageFormField))
				for _, one in ipairs(form.fields) do if one.discriminator == "text" then field, count = one, count + 1 end end
				if field and count == 1 then
					return steps.set_current_operation(form.submit({ { field = field, values = { words } } }, function(found)
						if found.discriminator == "done" then told(part_of(found.value)) else told(found) end
					end))
				end
			end
			told(results.failed("there is nothing to search with on that page"))
		end))
		return steps.operation
	end }
end

return M
