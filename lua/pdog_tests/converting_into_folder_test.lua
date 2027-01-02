-- Files that are converted when they're read, as a folder that can be copied: files.converted_file, folders.folder_from_files,
-- folders.copy_folder_concurrently, fifo_worker_pool and documents.website_files.
local create_converted_file = require("files.converted_file").create_converted_file
local create_folder_from_files = require("folders.folder_from_files").create_folder_from_files
local create_memory_file = require("files.memory_file")
local fifo_worker_pool = require("fifo_worker_pool")
local folders = require("folders.folder")
local markdown = require("documents.markdown")
local markup = require("pdog.startup.markup_parsers_and_serializers")
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local website_files = require("documents.website_files")
local website_page_html = require("documents.website_page_html")
local support = ...
local eq = support.eq
local T = {}

local function in_world(run)
	local world = neighbors.new(support)
	run(world, world.tools)
	world.close()
end
-- Counts its conversions in `counts`. Each one takes delay_ms, and fails if there is no content.
local function new_conversion(event_loop, counts, content, data_losses, delay_ms)
	return function(callback)
		local is_over = false
		counts.started, counts.running = (counts.started or 0) + 1, (counts.running or 0) + 1
		counts.most_running = math.max(counts.most_running or 0, counts.running)
		local function finish(result)
			if is_over then return end
			is_over = true
			counts.running = counts.running - 1
			callback(result)
		end
		event_loop.schedule(function() finish(content and results.success_with_data_losses(content, data_losses or {}) or results.failed("it's damaged")) end, event_loop.now_ms() + (delay_ms or 0))
		return { cancel = function() event_loop.schedule(function() finish({ discriminator = "stopped" }) end, event_loop.now_ms()) end }
	end
end
local function new_folder(event_loop, files_with_paths) return create_folder_from_files(event_loop, folders.find_name_error, files_with_paths) end
local function copy(world, source, path, how)
	return world.ask(function(callback) return folders.copy_folder_concurrently(source, { folder = world.folder(path), name = "copy" }, how, callback) end)
end

function T.reading_parts_converts_once()
	in_world(function(world, event_loop)
		local counts = {}
		local file = create_converted_file(event_loop, new_conversion(event_loop, counts, "abcdef", { { lost_item_description = "a", reason = "b" } }))
		local function part(from, count) return world.value(function(callback) return file.read_part({ from_byte = from, byte_count = count }, callback) end) end
		eq(part(0, 4) .. part(4, 4) .. part(6, 4), "abcdef")
		eq(world.value(file.list_conversion_data_losses)[1].reason, "b")
		eq(counts.started, 1)
		eq(world.value(file.read), "abcdef")
		eq(counts.started, 2, "nothing was kept")
	end)
end

function T.paths_that_cannot_be_a_folder()
	in_world(function(_, event_loop)
		local file = create_memory_file(event_loop, "")
		for _, paths in ipairs({ { "a", "a" }, { "a", "a/b" }, { "a/b", "a" }, { "../a" }, { "/a" }, { "a//b" }, { "" } }) do
			local all = {}
			for i, path in ipairs(paths) do all[i] = { path_in_folder = path, listed_file = file } end
			local folder, problem = new_folder(event_loop, all)
			assert(not folder and problem, table.concat(paths, " "))
		end
	end)
end

function T.copying_converts_several_at_once_and_reports_losses()
	in_world(function(world, event_loop)
		local counts, all, own = {}, {}, world.directory()
		for i = 1, 20 do all[i] = { path_in_folder = (i % 2 == 0 and "even/" or "") .. i, listed_file = create_converted_file(event_loop, new_conversion(event_loop, counts, "content " .. i, i == 2 and { { lost_item_description = "image data", reason = "why" } } or nil, 5)) } end
		local folder = assert(new_folder(event_loop, all))
		eq(counts.started, nil, "nothing is converted before it's read")
		local losses = world.value(function(callback) return folders.copy_folder_concurrently(folder, { folder = world.folder(own.path), name = "copy" }, { max_concurrent_file_copies = 4, should_skip_unreadable_files = false }, callback) end).data_losses
		eq(#losses, 1)
		eq(losses[1].lost_item_description, "even/2: image data")
		eq(counts.started, 20)
		eq(counts.most_running, 4)
		eq(support.files.read_file(own.path .. "/copy/even/20"), "content 20")
		eq(support.files.read_file(own.path .. "/copy/19"), "content 19")
	end)
end

function T.a_failed_conversion_stops_everything_or_is_skipped()
	in_world(function(world, event_loop)
		local function folder(counts)
			local all = {}
			for i = 1, 9 do all[i] = { path_in_folder = "file " .. i, listed_file = create_converted_file(event_loop, new_conversion(event_loop, counts, i ~= 5 and "x" or nil)) } end
			return assert(new_folder(event_loop, all))
		end
		local skipping, stopping = world.directory(), world.directory()
		local skipped = copy(world, folder({}), skipping.path, { max_concurrent_file_copies = 2, should_skip_unreadable_files = true })
		eq(skipped.discriminator, "done")
		eq(#skipped.value.data_losses, 1)
		eq(skipped.value.data_losses[1].recognized_cause, "uncopied file")
		eq(skipped.value.data_losses[1].identifying_content, "file 5")
		eq(skipped.value.data_losses[1].reason, "it's damaged")
		eq(#assert(support.files.list_directory(skipping.path .. "/copy")), 8)
		local counts = {}
		local stopped = copy(world, folder(counts), stopping.path, { max_concurrent_file_copies = 2, should_skip_unreadable_files = false })
		eq(stopped.discriminator, "failed")
		eq(stopped.error_message, "file 5: it's damaged")
		assert(counts.started < 9, "the others aren't converted any more")
		eq(counts.running, 0)
	end)
end

function T.canceling_a_copy_cancels_the_conversions()
	in_world(function(world, event_loop)
		local counts, all = {}, {}
		for i = 1, 5 do all[i] = { path_in_folder = tostring(i), listed_file = create_converted_file(event_loop, new_conversion(event_loop, counts, "x", nil, 600000)) } end
		local folder, own = assert(new_folder(event_loop, all)), world.directory()
		local result = world.ask(function(callback)
			local operation = folders.copy_folder_concurrently(folder, { folder = world.folder(own.path), name = "copy" }, { max_concurrent_file_copies = 2, should_skip_unreadable_files = true }, callback)
			local function cancel_once_running()
				if counts.started == 2 then return operation.cancel() end
				event_loop.schedule(cancel_once_running, event_loop.now_ms() + 1)
			end
			cancel_once_running()
			return operation
		end)
		eq(result.discriminator, "stopped")
		eq(counts.started, 2)
		eq(counts.running, 0)
	end)
end

-- A pool whose workers are tables. started[i] = { worker, name, finish }.
local function new_pool(event_loop, max_workers, max_units)
	local made = { started = {}, results = {}, worker_count = 0, closed_count = 0, cleaned = {} }
	made.pool = fifo_worker_pool.create_fifo_worker_pool({ pool_event_loop = event_loop, log_worker_start_failure = function(text) error(text) end, get_worker_capacity = function() return max_workers, max_units end, create_worker = function(on_worker_exit)
		made.worker_count = made.worker_count + 1
		return { exit = on_worker_exit }, nil
	end, close_worker = function() made.closed_count = made.closed_count + 1 end })
	function made.add(name, units)
		return made.pool.run_on_pooled_worker({ resource_units = units, start_on_worker = function(worker, on_result)
			made.started[#made.started + 1] = { worker = worker, name = name, finish = function() on_result(results.success(name)) end }
			return { cancel = function() on_result({ discriminator = "stopped" }) end }
		end, clean_up_after_worker_exit = function() made.cleaned[#made.cleaned + 1] = name end }, function(result) made.results[name] = result end)
	end
	return made
end
local function names_of(made)
	local names = {}
	for i, one in ipairs(made.started) do names[i] = one.name end
	return table.concat(names, " ")
end

function T.a_pool_keeps_the_order_and_its_capacity()
	in_world(function(world, event_loop)
		local made = new_pool(event_loop, 3, 10)
		made.add("a", 6)
		made.add("b", 6)
		made.add("c", 1)
		made.add("d", nil)
		local function settle() local is_over = false event_loop.schedule(function() is_over = true end, event_loop.now_ms() + 20) world.run(function() return is_over end) end
		settle()
		eq(names_of(made), "a", "c doesn't overtake b")
		made.started[1].finish()
		settle()
		eq(names_of(made), "a b c", "d runs alone")
		made.started[2].finish()
		made.started[3].finish()
		settle()
		eq(names_of(made), "a b c d")
		made.pool.close_worker_pool()
		settle()
		eq(made.results.d.discriminator, "stopped")
		eq(made.closed_count, made.worker_count)
	end)
end

function T.a_worker_that_ends_is_replaced_once_per_work()
	in_world(function(world, event_loop)
		local made = new_pool(event_loop, 1, 10)
		made.add("a", 1)
		made.add("b", 1)
		world.run(function() return #made.started == 1 end)
		made.started[1].worker.exit("crash")
		world.run(function() return #made.started == 2 end)
		eq(names_of(made), "a a")
		made.started[2].worker.exit("crash")
		world.run(function() return #made.started == 3 end)
		eq(made.results.a.error_message, "the process that does it ended: crash")
		eq(table.concat(made.cleaned, " "), "a a")
		eq(made.started[3].name, "b")
		made.started[3].finish()
		eq(made.results.b.value, "b")
		made.pool.close_worker_pool()
	end)
end

local html_serializer = require("pdog.startup.html_serializer").create_html_serializer()
local function website(world, event_loop, sources_by_path)
	local reader = { reader_for_document_format = markdown.create_reader(markup.create_markdown_parser(html_serializer, event_loop, markdown.default_syntax), event_loop), document_format = markdown.FORMAT }
	local sources = {}
	for path, content in pairs(sources_by_path) do
		local is_page = path:find("%.md$")
		sources[#sources + 1] = { source_path = path, website_path = is_page and path:gsub("%.md$", ".html") or path, website_source_file = type(content) == "table" and content or create_memory_file(event_loop, content), page_reader = is_page and reader or nil }
	end
	table.sort(sources, function(a, b) return a.source_path < b.source_path end)
	local created = world.value(function(callback)
		return website_files.create_website_files({ website_event_loop = event_loop, create_converted_file = create_converted_file, website_html_serializer = html_serializer, get_heading_name = require("pages.from_document").get_heading_name,
			find_external_url = function(path) return path == "../code.lua" and "https://example.org/code.lua" or nil end,
			render_website_page = function(page, pages, content_html)
				local links = {}
				for i, other in ipairs(pages) do links[i] = { link_url = website_files.relative_url_from_paths(page.page_website_path, other.page_website_path), link_label = other.page_title, is_link_to_this_page = other == page } end
				return website_page_html.serialize_website_page_html({ page_language_tag = "en", title_in_browser = page.page_title, search_description = page.page_description, stylesheet_urls = {}, navigation_links = links, content_html = content_html })
			end }, sources, callback)
	end)
	local out = {}
	for _, one in ipairs(created.website_files) do out[one.path_in_folder] = one.listed_file end
	return out, created.website_pages
end
local function contains(text, part) assert(text:find(part, 1, true), part .. " isn't in\n" .. text) end

function T.a_website_from_documents()
	in_world(function(world, event_loop)
		local image = create_memory_file(event_loop, "pixels")
		local all, pages = website(world, event_loop, {
			["a.md"] = "# First & foremost\n\nAbout *it*.\n\n## Part\n\n## Part\n\n[b](sub/b%20c.md#there) [code](../code.lua) [lost](gone.md) [web](https://example.org/x.md) [here](#part-1)\n\n![picture](img/p.png) ![none](none.png)\n\n> - [nested](/sub/b%20c.md)\n",
			["sub/b c.md"] = "---\ntitle: Second\n---\n\n[a](../a.md?q#part)\n", ["img/p.png"] = image })
		eq(all["img/p.png"], image)
		eq(#pages, 2)
		eq(pages[1].page_title, "First & foremost")
		eq(pages[1].page_description, "About it.")
		eq(pages[2].page_title, "Second")
		local html = world.value(all["a.html"].read)
		for _, part in ipairs({ "<title>First &amp; foremost</title>", '<meta name="description" content="About it."/>', '<a href="a.html" aria-current="page">First &amp; foremost</a>', '<a href="sub/b%20c.html">Second</a>', '"sub/b%20c.html#there"',
			'"https://example.org/code.lua"', '"https://example.org/x.md"', '"#part-1"', 'id="part-1"', 'src="img/p.png"', '<a href="sub/b%20c.html">nested</a>', "lost" }) do contains(html, part) end
		assert(not html:find("gone.md", 1, true) and not html:find("none.png", 1, true))
		local losses = world.value(all["a.html"].list_conversion_data_losses)
		eq(#losses, 2)
		eq(losses[1].identifying_content, "gone.md")
		eq(losses[2].identifying_content, "none.png")
		contains(world.value(all["sub/b c.html"].read), '"../a.html?q#part"')
	end)
end

function T.an_unreadable_document_fails_when_its_page_is_read()
	in_world(function(world, event_loop)
		local all = website(world, event_loop, { ["a.md"] = "a", ["b.md"] = create_converted_file(event_loop, new_conversion(event_loop, {}, nil)) })
		contains(world.value(all["a.html"].read), "<p>a</p>")
		eq(world.ask(all["b.html"].read).error_message, "it's damaged")
	end)
end

return T
