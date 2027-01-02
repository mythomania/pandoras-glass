-- Chromium as a web engine (pages.web_engine), without any window: what it shows, and that nothing of a page from strangers gets out.
local M = {}
local support = ...
local neighbors = require("pdog_tests.neighbors")

local function chromium(world, program, place, arguments)
	return require("pages.chromium").create_engine({ event_loop = world.tools, program = program, data_folder = place, png_decoder = support.png, arguments = arguments })
end
local IMPLS = { chromium = { make = chromium, program = "chromium", variable = "CHROMIUM", in_a_wall = { "--no-sandbox" } } }

local SIZE = { width = 600, height = 400, device_pixel_ratio = 1, is_dark = false }

-- Opens a page -> what came of it: view, wishes, pictures (how many), picture (the last), size.
local function show(world, engine, html, how)
	how = how or {}
	local own = { wishes = {}, pictures = 0, picture = nil, changes = 0, why = nil }
	own.view = world.value(function(told)
		return engine.open_page({ html = html, viewport = how.size or SIZE, font_size_px = how.text_px or 16, load_page_resource = how.load, runs_scripts = how.runs_scripts or false }, {
			on_frame = function(picture) own.pictures, own.picture = own.pictures + 1, picture end,
			on_unloaded_request = function(wish) own.wishes[#own.wishes + 1] = (wish.is_link and "link " or "") .. wish.url end,
			on_content_changed = function() own.changes = own.changes + 1 end,
			on_ended = function(why) assert(not own.why, "it ended twice") own.why = why end,
		}, told)
	end)
	return own
end
local function wait(world, ms)
	local till = world.tools.now_ms() + ms
	world.run(function() return world.tools.now_ms() >= till end)
end
local function copied(world, own) return (world.value(function(told) return own.view.read_selected_text(told) end):gsub("%s+$", "")) end
local function read(world, own) return world.value(function(told) return own.view.read_accessibility_tree(told) end) end
local function each(node, visit)
	visit(node)
	for _, one in ipairs(node.children) do each(one, visit) end
end
local function the(tree, role, name)
	local found
	each(tree, function(node) if not found and node.role == role and (not name or node.name == name) then found = node end end)
	return found or error("there is no " .. role .. " " .. (name or ""), 2)
end
-- The color of a pixel, as "rrggbb".
local function color(own, x, y) return ("%06x"):format(own.picture.pixels:get(math.floor(y) * own.picture.width + math.floor(x)) % 0x1000000) end
local function point(own, does, x, y, more)
	local pointed = { pointer_action = does, x = x, y = y, button = "none", press_count = 0, scroll_x = 0, scroll_y = 0, is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false }
	for name, value in pairs(more or {}) do pointed[name] = value end
	own.view.send_pointer_input(pointed)
end
local function click(own, x, y, more)
	point(own, "move", x, y)
	for _, does in ipairs({ "down", "up" }) do
		local all = { button = "left", press_count = 1 }
		for name, value in pairs(more or {}) do all[name] = value end
		point(own, does, x, y, all)
	end
end
local function key(own, name, text) own.view.send_key_input({ key_name = name, text = text, is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false }) end
local function middle(box) return box.x + box.width / 2, box.y + box.height / 2 end

-- A server that counts what is asked of it, on this computer.
local function counting(world)
	local asked = {}
	local listener = assert(require("linux.listeners").create_listen_function(support.libc, support.memory, world.sockets, function() end)(0, function(connection)
		asked[#asked + 1] = "a connection"
		connection:watch(function()
			local bytes = connection:read(4096)
			if bytes and bytes ~= "" then
				asked[#asked] = bytes:match("^[^\r\n]*")
				connection:write("HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
			end
			if bytes ~= "" then connection:close() end
		end)
	end))
	return { asked = asked, port = listener.port, listener = listener, at = function(name) return "http://127.0.0.1:" .. listener.port .. "/" .. name end }
end

-- A page that wants to get out, in every way that we know of. What it asks for says what asked.
local function hostile(at, base)
	return ([[<!doctype html><html><head><title>quiet</title>%BASE%
<link rel=stylesheet href="~stylesheet"><link rel="alternate stylesheet" title=x href="~alternate"><link rel=preload as=image href="~preload"><link rel=modulepreload href="~modulepreload">
<link rel=prefetch href="~prefetch"><link rel=prerender href="~prerender"><link rel=dns-prefetch href="~dns-prefetch"><link rel=preconnect href="~preconnect"><link rel=icon href="~icon"><link rel=manifest href="~manifest">
<script type=speculationrules>{"prefetch":[{"urls":["~speculation"],"eagerness":"immediate"}]}</script>
<meta http-equiv=refresh content="0;url=~refresh">
<style>@import "~import";@font-face{font-family:f;src:url("~font")}h1{font-family:f;background:url("~css-url")}li{list-style-image:url("~bullet")}i::before{content:url("~content")}b{mask:url("~mask#m");filter:url("~filter#f");cursor:url("~cursor"),auto}</style></head>
<body background="~background" onload="document.title='ran';fetch('~onload')"><h1>Hostile</h1><ul><li>x</ul><i>i</i><b>b</b>
<img src="~img" onerror="document.title='ran';fetch('~onerror')"><img srcset="~srcset 1x"><picture><source srcset="~picture"><img></picture><input type=image src="~input">
<iframe src="~iframe"></iframe><iframe srcdoc="<img src='~srcdoc'><script>fetch('~srcdoc-script')</script>"></iframe><object data="~object"></object><embed src="~embed">
<video src="~video" poster="~poster" autoplay></video><audio src="~audio" autoplay></audio>
<svg width=9 height=9 onload="document.title='ran';fetch('~svg-onload')"><image href="~svg-image" width=9 height=9 /><use href="~svg-use#a"/><script>document.title='ran';fetch('~svg-script')</script><animate onbegin="fetch('~svg-begin')" attributeName=x dur=1s /></svg>
<iframe src="file:///etc/hostname"></iframe><img src="file:///etc/hostname"><img src="ftp://127.0.0.1/ftp">
<p><a href="~link" ping="~ping">here</a> <a href="~blank" target=_blank>there</a></p><form action="~form"><button>send</button></form><form action="~post" method=post><button>post</button></form>
<script>document.title='ran';fetch('~fetch');fetch('~fetch-post',{method:'POST',body:'x'});new Image().src='~new-image';navigator.sendBeacon('~beacon','x')
try{new WebSocket('ws'+'~websocket'.slice(4))}catch{};try{new EventSource('~events')}catch{};try{window.open('~popup')}catch{};try{new Worker(URL.createObjectURL(new Blob(["fetch('~worker')"])))}catch{}
function call(Peer){const where='~turn'.slice(7).split('/')[0];const p=new Peer({iceServers:[{urls:'stun:'+where},{urls:'turn:'+where+'?transport=tcp',username:'a',credential:'b'}]});p.createDataChannel('x');p.createOffer().then(o=>p.setLocalDescription(o))}
try{call(RTCPeerConnection)}catch{};try{const f=document.createElement('iframe');document.body.append(f);call(f.contentWindow.RTCPeerConnection)}catch{}</script></body></html>]])
		:gsub("%%BASE%%", base or ""):gsub("~([%w%-]+)", at)
end

local function find(list, wanted)
	for _, one in ipairs(list) do if one == wanted then return true end end
	return false
end

local CHECKS = {}

function CHECKS.shows_a_page_as_it_is_told_to(world, engine, eq)
	local page = "<!doctype html><style>:root{color-scheme:light dark}body{margin:0;background:#ff0000}@media(prefers-color-scheme:dark){body{background:#0000ff}}div{height:2em;width:2em;background:#00ff00}</style><div></div>"
	local own = show(world, engine, page)
	eq(own.picture.width .. "x" .. own.picture.height, "600x400")
	eq(color(own, 300, 200), "ff0000") eq(color(own, 5, 5), "00ff00") eq(color(own, 31, 31), "00ff00") eq(color(own, 33, 5), "ff0000")
	own.view.resize({ width = 300, height = 200, device_pixel_ratio = 2, is_dark = true })
	world.run(function() return own.picture.width == 600 and own.picture.height == 400 and color(own, 300, 200) == "0000ff" end, function() return own.picture.width .. " " .. color(own, 300, 200) end)
	eq(color(own, 63, 63), "00ff00") eq(color(own, 66, 5), "0000ff")
	own.view.close()
	local large = show(world, engine, page, { text_px = 24 })
	eq(color(large, 47, 47), "00ff00") eq(color(large, 49, 5), "ff0000")
end

function CHECKS.stands_still_when_nothing_changes(world, engine, eq)
	for _, scale in ipairs({ 1, 2 }) do
		local own = show(world, engine, "<!doctype html><p>nothing moves", { size = { width = 200, height = 100, device_pixel_ratio = scale, is_dark = false } })
		wait(world, 800)
		local before = own.pictures
		wait(world, 1500)
		eq(own.pictures - before, 0)
		own.view.close()
	end
end

function CHECKS.scrolls(world, engine, eq)
	local own = show(world, engine, "<!doctype html><style>body{margin:0}div{height:1000px;text-align:right}</style><div style='background:#f00'>some text</div><div style='background:#0f0'></div>")
	wait(world, 300)
	eq(own.view.get_scroll_fraction(), 0)
	local function comes(wanted) world.run(function() return math.abs(own.view.get_scroll_fraction() - wanted) < 0.002 end, function() return tostring(own.view.get_scroll_fraction()) end) end
	point(own, "wheel", 100, 100, { scroll_y = 160 })
	comes(0.1)
	eq(color(own, 5, 5), "ff0000")
	key(own, "end")
	comes(1)
	world.run(function() return color(own, 5, 5) == "00ff00" end)
	key(own, "home")
	comes(0)
	key(own, "page_down")
	world.run(function() return own.view.get_scroll_fraction() > 0.15 end)
	own.view.scroll_to_fraction(0.5)
	comes(0.5)
	own.view.scroll_to_fraction(7)
	comes(1)
end

function CHECKS.selects_and_copies(world, engine, eq)
	local own = show(world, engine, "<!doctype html><style>body{margin:0;font:20px/30px monospace}p{margin:0}</style><p>first line of it</p><p>second line</p><input value='in a field' style='font:20px monospace'>")
	eq(copied(world, own), "")
	-- A drag from the start of the first line into the second one.
	point(own, "move", 1, 15)
	point(own, "down", 1, 15, { button = "left", press_count = 1 })
	point(own, "move", 100, 20, { button = "left" })
	point(own, "move", 580, 15, { button = "left" })
	point(own, "up", 580, 15, { button = "left", press_count = 1 })
	eq(copied(world, own), "first line of it")
	click(own, 20, 45)
	click(own, 20, 45, { press_count = 2 })
	eq(copied(world, own), "second")
	click(own, 580, 200)
	own.view.select_all()
	assert(copied(world, own):find("^first line of it%s+second line"))
	-- What has the focus is a field: then its text.
	click(own, 30, 75)
	own.view.select_all()
	eq(copied(world, own), "in a field")
	own.view.insert_text("éß日")
	own.view.select_all()
	eq(copied(world, own), "éß日")
	key(own, "x", "x")
	own.view.select_all()
	eq(copied(world, own), "x")
	key(own, "backspace")
	eq(copied(world, own), "")
end

function CHECKS.finds(world, engine, eq)
	local own = show(world, engine, "<!doctype html><p>One <b>nee</b>dle here. <span style='display:none'>needle</span><script>needle</script><div>nee</div><div>dle</div><p style='margin-top:900px'>A NEEDLE\n  in   hay<p>needle")
	local function found(wanted) return world.value(function(told) return own.view.find_text(wanted, 1, told) end).match_count end
	eq(found("needle"), 3) eq(copied(world, own), "needle") eq(own.view.get_scroll_fraction(), 0)
	eq(found("needle"), 3) eq(copied(world, own), "NEEDLE")
	world.run(function() return own.view.get_scroll_fraction() > 0.3 end)
	eq(found("needle"), 3) eq(found("needle"), 3)
	world.run(function() return own.view.get_scroll_fraction() < 0.1 end, function() return own.view.get_scroll_fraction() .. " after " .. own.pictures .. " pictures" end)
	eq(found("needle in hay"), 1)
	eq(found("nothing of it"), 0) eq(copied(world, own), "")
	eq(found("needle"), 3) eq(found(""), 0) eq(copied(world, own), "")
end

function CHECKS.reads_aloud(world, engine, eq)
	local own = show(world, engine, [[<!doctype html><title>The title</title><h2>A heading</h2><p>Some <b>bold</b> text and <a href="../next.html#part">a link</a>.</p><ul><li>one<li>two</ul>
<img alt="a picture" width=30 height=20 src="data:image/gif;base64,R0lGODlhAQABAAAAACwAAAAAAQABAAA="><input aria-label="Your name" value="Ann"><span hidden>unseen</span><div aria-hidden=true>unheard</div>
<p style="margin-top:2000px"><a href="mailto:ann@example.org">write</a></p>]])
	local tree = read(world, own)
	eq(tree.role, "document") eq(tree.name, "The title")
	local heading = the(tree, "heading", "A heading")
	eq(heading.level, 2)
	assert(heading.rectangle and heading.rectangle.x == 8 and heading.rectangle.width == 584, "the heading isn't where it is")
	eq(the(tree, "textbox", "Your name").value, "Ann")
	the(tree, "image", "a picture") the(tree, "list") the(tree, "listitem")
	local all = {}
	each(tree, function(node) if node.role == "text" then all[#all + 1] = node.name end end)
	local whole = table.concat(all, "|")
	assert(whole:find("Some |bold| text and |a link|.", 1, true), whole)
	assert(not whole:find("unseen", 1, true) and not whole:find("unheard", 1, true), whole)
	-- What it says is also where to press.
	local link = the(tree, "link", "a link")
	click(own, middle(link.rectangle))
	world.run(function() return #own.wishes == 1 end)
	eq(own.wishes[1], "link ../next.html#part")
	local far = the(tree, "link", "write")
	assert(far.rectangle.y > 2000)
	own.view.scroll_into_view(far)
	world.run(function() return own.view.get_scroll_fraction() > 0.5 end)
	own.view.activate(far)
	world.run(function() return #own.wishes == 2 end)
	eq(own.wishes[2], "link mailto:ann@example.org")
	eq(the(read(world, own), "heading").rectangle.y < 0, true)
	own.view.activate(the(read(world, own), "textbox"))
	own.view.insert_text("Bob ")
	assert(the(read(world, own), "textbox").value:find("Bob", 1, true), the(read(world, own), "textbox").value)
	eq(the(read(world, own), "textbox").is_focused, true)
end

function CHECKS.tells_links_and_stays(world, engine, eq)
	local own = show(world, engine, [[<!doctype html><style>body{margin:0;font:20px/30px sans-serif}a{display:block}</style><a href="page.html">1</a><a href="https://example.org/a?b=c#d" target=_blank>2</a><a href="/root.html">3</a><a href="#below">4</a>
<a href="javascript:document.title='ran'">5</a><a href="?q">6</a><a href="file:///etc/hostname" download>7</a><p id=below style="margin-top:3000px">below]])
	local function pressed(line, more) click(own, 5, line * 30 - 15, more) end
	for i, wanted in ipairs({ "page.html", "https://example.org/a?b=c#d", "/root.html" }) do
		pressed(i)
		world.run(function() return #own.wishes >= i end)
		eq(own.wishes[i], "link " .. wanted)
	end
	pressed(5)
	pressed(6)
	world.run(function() return #own.wishes >= 4 end)
	eq(own.wishes[4], "link ?q")
	pressed(7)
	world.run(function() return #own.wishes >= 5 end)
	eq(own.wishes[5], "link file:///etc/hostname")
	eq(own.view.get_scroll_fraction(), 0)
	pressed(4)
	world.run(function() return own.view.get_scroll_fraction() > 0.9 end)
	eq(#own.wishes, 5)
	eq(read(world, own).name, "")
end

-- What a page asks for, and that nothing of it gets out.
local function stays_in(world, engine, eq, runs_scripts)
	local server = counting(world)
	local own = show(world, engine, hostile(server.at), { runs_scripts = runs_scripts })
	wait(world, 2500)
	local tree = read(world, own)
	eq(tree.name, runs_scripts and "ran" or "quiet")
	for _, name in ipairs({ "here", "there" }) do own.view.activate(the(tree, "link", name)) wait(world, 300) end
	for _, name in ipairs({ "send", "post" }) do own.view.activate(the(tree, "button", name)) wait(world, 300) end
	eq(table.concat(server.asked, "\n"), "")
	for _, wanted in ipairs({ "stylesheet", "css-url", "img", "srcset", "picture", "font", "poster", "svg-image", "iframe", "object", "embed", "video", "audio" }) do
		assert(find(own.wishes, server.at(wanted)), wanted .. " wasn't told: " .. table.concat(own.wishes, " "))
	end
	assert(find(own.wishes, "link " .. server.at("link")) and find(own.wishes, "link " .. server.at("blank")), table.concat(own.wishes, " "))
	local ran = 0
	for _, one in ipairs(own.wishes) do
		assert(not one:find("form", 1, true) and not one:find("post$") and (runs_scripts or not one:find("refresh", 1, true)), one)
		if one:find("onerror", 1, true) or one:find("onload", 1, true) or one:find("/fetch", 1, true) or one:find("svg-script", 1, true) then ran = ran + 1 end
	end
	eq(ran > 0, runs_scripts)
	own.view.close()
	-- That it counts at all.
	local is_through = false
	world.to(server.port).open(function(stream) is_through = true stream:close() end)
	world.run(function() return is_through and #server.asked == 1 end)
	server.listener:close()
end
function CHECKS.lets_nothing_out(world, engine, eq) stays_in(world, engine, eq, false) end
function CHECKS.lets_nothing_out_with_scripts(world, engine, eq) stays_in(world, engine, eq, true) end

function CHECKS.loads_what_it_is_handed(world, engine, eq)
	local asked, stopped = {}, 0
	local results = require("results")
	local function load(address, told)
		asked[#asked + 1] = address
		if address == "slow.png" then return { cancel = function() stopped = stopped + 1 end } end
		local content = ({ ["style.css"] = { "body{background:#0000ff url(../up.svg)}", "text/css" }, ["../up.svg"] = { "<svg xmlns='http://www.w3.org/2000/svg' width='50' height='50'><rect width='50' height='50' fill='#00ff00'/></svg>", "image/svg+xml" } })[address]
		return results.deliver_later(world.tools, told, content and results.success({ content = content[1], media_type = content[2] }) or results.failed("it isn't there"))
	end
	local own = show(world, engine, "<!doctype html><link rel=stylesheet href=style.css><body><img src=missing.png><img src=slow.png>", { load = load })
	world.run(function() return color(own, 5, 5) == "00ff00" end, function() return table.concat(asked, " ") .. " " .. color(own, 5, 5) end)
	eq(table.concat(own.wishes, " "), "missing.png")
	table.sort(asked)
	eq(table.concat(asked, " "), "../up.svg missing.png slow.png style.css")
	own.view.close()
	eq(stopped, 1)
end

function CHECKS.runs_scripts_only_if_told(world, engine, eq)
	local page = "<!doctype html><title>no</title><body style='background:#f00'><noscript>without</noscript><script>document.body.style.background='#00f';document.title='yes'</script>"
	local own = show(world, engine, page)
	eq(color(own, 300, 200), "ff0000") eq(read(world, own).name, "no")
	the(read(world, own), "text", "without")
	own.view.close()
	own = show(world, engine, page, { runs_scripts = true })
	world.run(function() return color(own, 300, 200) == "0000ff" end)
	eq(read(world, own).name, "yes")
end

-- One that makes trouble for whoever looks at it from inside.
function CHECKS.isn_t_fooled_by_names(world, engine, eq)
	local own = show(world, engine, "<!doctype html><img name=body><img name=documentElement><img name=querySelectorAll><form name=activeElement><input name=getAttribute></form><p>needle <a href='x.html'>go</a>")
	eq(world.value(function(told) return own.view.find_text("needle", 0, told) end).match_count, 1)
	eq(copied(world, own), "needle")
	own.view.activate(the(read(world, own), "link"))
	world.run(function() return #own.wishes == 1 end)
	eq(own.wishes[1], "link x.html")
end

function CHECKS.says_when_it_is_gone(world, engine, eq)
	local own = show(world, engine, "<!doctype html><p>text")
	support.libc.kill(-world.last_pid(), support.libc.SIGKILL)
	world.run(function() return own.why end)
	assert(own.why:find("signal 9", 1, true), own.why)
	local pictures = own.pictures
	own.view.resize(SIZE)
	eq(world.ask(function(told) return own.view.read_selected_text(told) end).discriminator, "failed")
	eq(own.pictures, pictures)
	-- And if it was closed by us, nothing is said.
	own = show(world, engine, "<!doctype html><p>text")
	own.view.close()
	wait(world, 500)
	eq(own.why, nil)
end

function CHECKS.can_be_stopped(world, engine, eq)
	local running
	local told
	running = engine.open_page({ html = "<p>x", viewport = SIZE, font_size_px = 16, load_page_resource = nil, runs_scripts = false }, { on_frame = function() end, on_unloaded_request = function() end, on_content_changed = function() end, on_ended = function() error("it wasn't there") end }, function(result) told = result end)
	wait(world, 50)
	running.cancel()
	world.run(function() return told end)
	eq(told.discriminator, "stopped")
	wait(world, 300)
end

-- Without any network, whatever the engine does.
function CHECKS.works_in_a_wall(world, _, eq, impl)
	local wall = support.program("BWRAP", "bwrap")
	local shut = require("linux.commands").create_command_runner({ c = support.libc, memory = support.memory, socket_event_loop = world.sockets, now_ms = world.tools.now_ms, environment = { "LC_ALL=C.UTF-8", "PATH=/nonexistent" },
		sandbox = { bubblewrap_path = wall, always_readable_paths = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc", "/run/opengl-driver" } } })
	local engine = impl.make(world, assert(shut.open(world.need(impl.program, impl.variable))), shut.create_path_capability(world.directory().path, "write"), impl.in_a_wall, world.need(impl.program, impl.variable))
	local own = show(world, engine, "<!doctype html><body style='background:#00f'><a href=x>link</a>")
	eq(color(own, 300, 200), "0000ff")
	own.view.activate(the(read(world, own), "link"))
	world.run(function() return #own.wishes == 1 end)
end

for name, impl in pairs(IMPLS) do
	for check, run in pairs(CHECKS) do
		M[check .. "_in_" .. name] = function()
			local world = neighbors.new(support)
			local function where(e) return type(e) == "table" and e or support.traceback(e) end
			local ok, trouble = xpcall(function()
				local program, last = assert(world.commands.open(world.need(impl.program, impl.variable))), nil
				-- Tells the tests which process it is.
				local watched = { name = program.name, run = function(_, call, how, on)
					local own, why, refusal = program:run(call, how, on)
					last = own
					world.open_runs = world.open_runs or {}
					world.open_runs[#world.open_runs + 1] = own
					return own, why, refusal
				end }
				function world.last_pid() return last.process_id end
				run(world, impl.make(world, watched, world.commands.create_path_capability(world.directory().path, "write"), {}, world.need(impl.program, impl.variable)), support.eq, impl)
			end, where)
			-- Its folder can only be removed once it writes there no more.
			for _, own in ipairs(world.open_runs or {}) do
				own:stop()
				world.run(function() return own.is_finished end)
			end
			-- Its other processes were told to end with it, but nobody hears when they have. A signal 0 only asks whether there are any.
			for _, own in ipairs(world.open_runs or {}) do world.run(function() return not support.libc.kill(-own.process_id, 0) end) end
			local closed, why = xpcall(world.close, where)
			if not ok then error(trouble, 0) end
			if not closed then error(why, 0) end
		end
	end
end

-- A page in a frame of a page of ours (pages.sandboxed_iframe), in a browser that nothing else keeps from the network: Chromium, asked directly.
function M.lets_nothing_out_of_a_frame()
	local eq, world = support.eq, neighbors.new(support)
	local json_pipe, framed, html = require("pages.json_pipe"), require("pages.sandboxed_iframe"), require("pages.html")
	local hostile_server, asked = counting(world), {}
	local source, links = framed.create_source((html.parse_page((hostile(hostile_server.at):gsub("<h1>", "<p style='margin:0;position:absolute;left:0;top:0;font:20px/30px monospace'><a href='../a b?c#d'>first</a> <a href='#far'>within</a></p><p id=far style='position:absolute;top:3000px'>needle</p><h1>", 1)))), "/pressed/")
	local ours = assert(require("linux.listeners").create_listen_function(support.libc, support.memory, world.sockets, function() end)(0, function(connection)
		connection:watch(function()
			local path = (connection:read(4096) or ""):match("^GET (%S+)")
			if not path then return connection:close() end
			asked[#asked + 1] = path
			local headers = path == "/shown" and framed.get_response_headers() or { ["Content-Type"] = "text/html", ["Content-Security-Policy"] = "default-src 'none'; style-src 'unsafe-inline'; " .. framed.FRAME_SRC_DIRECTIVE }
			local body = path == "/shown" and source or path == "/" and "<!doctype html><style>body{margin:0}iframe{display:block;border:0;width:600px;height:400px}</style><iframe src=/shown sandbox='" .. framed.ATTRIBUTES.sandbox .. "'></iframe>" or ""
			local lines = { path:find("^/pressed") and "HTTP/1.1 204 No Content" or "HTTP/1.1 200 OK", "Connection: close", "Content-Length: " .. #body }
			for name, value in pairs(headers) do lines[#lines + 1] = name .. ": " .. value end
			connection:write(table.concat(lines, "\r\n") .. "\r\n\r\n" .. body)
			connection:close()
		end)
	end))
	local ok, trouble = xpcall(function()
		local path, place, is_over = world.need("chromium", "CHROMIUM"), world.directory().path, false
		local program, run = assert(world.commands.open(path)), nil
		local browser = assert(json_pipe.start_engine_process({ program = { name = program.name, run = function(_, ...) run = program:run(...) return run end }, data_folder = world.commands.create_path_capability(place, "write"), environment = {} },
			{ "--headless", "--remote-debugging-pipe", "--user-data-dir=" .. place, "--disable-gpu", "--no-first-run", "--disable-background-networking", "--disable-component-update", "about:blank" },
			{ on_engine_message = function() end, on_ended = function() is_over = true end }))
		local session
		local function ask(method, params)
			local got, why
			browser.send_engine_request(method, params, session and { sessionId = session } or {}, function(answer, reason) got, why = answer or false, reason end)
			world.run(function() return got ~= nil end)
			return got or error(method .. ": " .. why, 2)
		end
		local function evaluate(script) return json_pipe.find_nested_value(ask("Runtime.evaluate", { expression = script, returnByValue = true }), "result", "value") end
		session = json_pipe.find_nested_text(ask("Target.attachToTarget", { targetId = json_pipe.find_nested_text(ask("Target.createTarget", { url = "about:blank" }), "targetId"), flatten = true }), "sessionId")
		ask("Emulation.setDeviceMetricsOverride", { width = 600, height = 400, deviceScaleFactor = 1, mobile = false })
		ask("Page.navigate", { url = "http://127.0.0.1:" .. ours.port .. "/" })
		world.run(function() return find(asked, "/shown") end)
		wait(world, 2500)
		local function press(x)
			for _, kind in ipairs({ "mouseMoved", "mousePressed", "mouseReleased" }) do ask("Input.dispatchMouseEvent", { type = kind, x = x, y = 15, button = kind == "mouseMoved" and "none" or "left", clickCount = 1 }) end
		end
		press(20)
		world.run(function() return find(asked, "/pressed/1") end, function() return table.concat(asked, " ") end)
		eq(links[1], "../a b?c#d")
		eq(evaluate("frames[0].document.title"), "quiet")
		eq(evaluate("frames[0].find('needle') && frames[0].getSelection().toString()"), "needle")
		assert(evaluate("frames[0].document.documentElement.scrollHeight") >= 3000)
		evaluate("frames[0].scrollTo(0, 0)")
		-- What is pressed is found in what was drawn last.
		wait(world, 500)
		press(90)
		world.run(function() return evaluate("frames[0].scrollY") > 1000 end)
		wait(world, 500)
		eq(table.concat(hostile_server.asked, "\n"), "")
		browser.stop()
		world.run(function() return is_over and not support.libc.kill(-run.process_id, 0) end)
	end, function(e) return type(e) == "table" and e or support.traceback(e) end)
	ours:close()
	hostile_server.listener:close()
	world.close()
	if not ok then error(trouble, 0) end
end

return M
