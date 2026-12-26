-- What is in files (lua/files/formats): each format against the programs that make such files, and all of them in each other. TAR, SEVENZIP, ZSTD, ZIP_PROGRAM and UNZIP_PROGRAM say
-- where these are, and LIBARCHIVE the library. RAR's own program isn't free, so tests/archives has some small archives of libarchive's own tests (BSD-2-Clause).
local files = require("files.file")
local folders = require("folders.folder")
local insides = require("files.inside")
local neighbors = require("neighbors")
local property = require("finding.property")
local results = require("results")
local support = ...
local eq = support.eq

local M = {}

local function on_folder(f) return function()
	local world = neighbors.new(support)
	local own = world.directory()
	world.own, world.root = own, world.folder(own.path)
	function world.shell(script, ...)
		local ok, printed = support.run(60, "sh", "-c", 'cd "$1"; shift; set -e; ' .. script, "sh", own.path, ...)
		assert(ok, printed)
		return printed
	end
	function world.find(name) return world.value(function(told) return folders.find(world.root, name, told) end).file end
	function world.inside(name, file) return world.value(function(told) return world.format(name).look_inside(file, told) end) end
	function world.why(start)
		local result = world.ask(start)
		assert(result.is == "failed", result.is)
		return result.why
	end
	local ok, trouble = xpcall(function() f(world) end, support.traceback)
	local closed, why = xpcall(world.close, support.traceback)
	if not ok then error(trouble, 0) end
	if not closed then error(why, 0) end
end end

local function read(world, file) return world.value((file.file or file).read) end
local function part(world, file, from, count) return world.value(function(told) return file.read_part({ from_byte = from, count_bytes = count }, told) end) end
local function list(world, folder)
	local all = {}
	for _, one in ipairs(world.value(function(told) return results.list_all(folder.list, told) end)) do
		assert(not all[one.name], one.name .. " is there twice")
		all[one.name] = one
	end
	return all
end
local function names(world, folder)
	local all = {}
	for name, one in pairs(list(world, folder)) do all[#all + 1] = one.is .. " " .. name end
	table.sort(all)
	return table.concat(all, ", ")
end
local function add(world, folder, name, content) return world.value(function(told) return folder.add_file({ name = name, content = content }, told) end) end
-- Such as noise, but that packs a little, so that formats have something to do.
local function mixed(world, size) return (world.tools.random(math.ceil(size / 40)):gsub(".", function(one) return one:rep(39) .. "\n" end)):sub(1, size) end

-- Those that pack one content: who else unpacks them, and who packs. $1: the file, $2: the content
local ONE = {
	gzip = { pack = 'gzip -c "$2" > "$1"', unpack = 'gzip -dc "$1" > "$2"' }, bzip2 = { pack = '"$7" a -tbzip2 "$1.bz2" "$2"; mv "$1.bz2" "$1"', unpack = '"$7" e -tbzip2 -so "$1" > "$2"' },
	xz = { pack = '"$7" a -txz "$1.xz" "$2"; mv "$1.xz" "$1"', unpack = '"$7" e -txz -so "$1" > "$2"' }, zstd = { pack = '"$z" -q "$2" -o "$1"', unpack = '"$z" -q -dc "$1" > "$2"' },
}
for name, own in pairs(ONE) do
	M["one_content_in_" .. name] = on_folder(function(world)
		local zstd = name == "zstd" and world.need("zstd", "ZSTD")
		local function run(script) return world.shell('file=$1 plain=$2 seven=$3 zstd=$4; ' .. script:gsub('%$1', '$file'):gsub('"%$2"', '"$plain"'):gsub('"%$7"', '"$seven"'):gsub('"%$z"', '"$zstd"'), "packed", "plain", name ~= "gzip" and name ~= "zstd" and world.need("7zz", "SEVENZIP") or "", zstd or "") end
		local content = mixed(world, 3 * 2 ^ 20 + 17)
		world.own.write("plain", content)
		run(own.pack)
		local outer = world.find("packed")
		eq(#world.value(function(told) return insides.find_formats({ world.format(name), world.format("ZIP"), world.format("tar") }, outer, told) end), 1)
		local inside = world.inside(name, outer)
		eq(inside.is, "one content")
		local file = inside.file
		eq(file.size_bytes, nil)
		eq(file.unpacks_before_bytes, 0)
		eq(read(world, file) == content, true)
		-- Going on, skipping some, going back, and beyond the end.
		for _, one in ipairs({ { 0, 100 }, { 100, 1000 }, { 2000000, 70000 }, { 5, 10 }, { #content - 3, 100 }, { #content, 10 }, { #content + 5, 1 } }) do
			eq(part(world, file, one[1], one[2]) == content:sub(one[1] + 1, one[1] + one[2]), true, one[1])
		end
		-- Another content, in pieces, and as a whole.
		content = mixed(world, 5 * 2 ^ 20)
		local writing = world.value(function(told) return file.replace_in_pieces({ size_bytes = #content }, told) end)
		for at = 1, #content, 2 ^ 21 do world.value(function(told) return writing.write(content:sub(at, at + 2 ^ 21 - 1), told) end) end
		local new = world.value(writing.finish)
		eq(new.is_same_as(file), true)
		eq(read(world, new) == content, true)
		run(own.unpack)
		eq(world.own.read("plain") == content, true)
		eq(world.ask(function(told) return file.replace("x", told) end).is, "failed")
		new = world.value(function(told) return new.replace("short", told) end)
		eq(read(world, new), "short")
		run(own.unpack)
		eq(world.own.read("plain"), "short")
		-- Given up, nothing has happened.
		writing = world.value(function(told) return new.replace_in_pieces({ size_bytes = nil }, told) end)
		world.value(function(told) return writing.write("x", told) end)
		world.value(writing.give_up)
		eq(read(world, new), "short")
		new = world.value(function(told) return new.replace(content, told) end)
		-- A part of it is missing, or isn't what it was.
		local packed = world.own.read("packed")
		world.own.write("short", packed:sub(1, -20))
		eq(world.ask(world.inside(name, world.find("short")).file.read).is, "failed")
		world.own.write("other", packed:sub(1, 2 ^ 17) .. ("\85"):rep(100) .. packed:sub(2 ^ 17 + 101))
		eq(world.ask(world.inside(name, world.find("other")).file.read).is, "failed")
		world.own.write("none", "something else")
		eq(world.ask(function(told) return world.format(name).look_inside(world.find("none"), told) end).is, "failed")
	end)
end

M.what_gzip_says_of_its_content = on_folder(function(world)
	world.own.write("a name", "1")
	world.shell('touch -d @1000000000 "a name"; gzip "a name"')
	local file = world.inside("gzip", world.find("a name.gz")).file
	eq(file.changed_at_unix_seconds, 1000000000)
	eq(property.texts(world.value(file.list_properties), "name")[1], "a name")
	file = world.value(function(told) return file.replace("2", told) end)
	eq(property.texts(world.value(file.list_properties), "name")[1], "a name")
	assert(math.abs(file.changed_at_unix_seconds - world.tools.unix_time()) < 60)
end)

-- 7z, as a solid archive and as one of single files. What reads all of it needn't begin anew for each.
M.in_7z = on_folder(function(world)
	local seven = world.need("7zz", "SEVENZIP")
	local contents = {}
	world.shell("mkdir -p in/deep in/empty")
	for i = 1, 12 do
		contents["f" .. i] = mixed(world, 200000 + i)
		world.own.write("in/f" .. i, contents["f" .. i])
	end
	world.own.write("in/deep/é #1", "1")
	world.shell('chmod +x in/f1; ln -s ../f1 in/deep/link; "$1" a -snl solid.7z in; "$1" a -snl -ms=off single.7z in; "$1" a -p"made up" secret.7z in; "$1" a -p"made up" -mhe=on hidden.7z in', seven)
	for _, archive in ipairs({ "solid.7z", "single.7z" }) do
		local inside = world.inside("7z", world.find(archive))
		eq(table.concat(inside.problems, "; "), "")
		eq(names(world, inside.folder), "folder in")
		local top = list(world, inside.folder)["in"]
		eq(top.add_file, nil)
		eq(names(world, list(world, top).deep), "file é #1, link link")
		eq(list(world, list(world, top).deep).link.leads_to, "../f1")
		eq(names(world, list(world, top).empty), "")
		local all = list(world, top)
		eq(all.f1.file.is_program, true)
		eq(all.f2.file.is_program, false)
		for i = 12, 1, -1 do eq(read(world, all["f" .. i]) == contents["f" .. i], true, i) end
		-- Two at a time.
		local got = {}
		for i = 1, 4 do all["f" .. i].file.read(function(result) got[i] = result end) end
		world.run(function() return got[1] and got[2] and got[3] and got[4] end)
		for i = 1, 4 do eq(got[i].value == contents["f" .. i], true, i) end
		eq(part(world, all.f7.file, 100000, 50) == contents.f7:sub(100001, 100050), true)
		eq(all.f7.rename, nil)
		eq(all.f7.file.replace, nil)
	end
	local secret = list(world, list(world, world.inside("7z", world.find("secret.7z")).folder)["in"]).f1
	assert(world.why(secret.file.read):find("encrypted", 1, true))
	eq(world.ask(function(told) return world.format("7z").look_inside(world.find("hidden.7z"), told) end).is, "failed")
end)

M.in_rar = on_folder(function(world)
	local archives = world.folder(support.root .. "/tests/archives")
	local all = list(world, archives)
	local function look(name) return list(world, world.inside("RAR", all[name].file).folder) end
	local four = look("rar4.rar")
	eq(read(world, four["test.txt"]), "test text document\r\n")
	eq(four.testlink.leads_to, "test.txt")
	eq(four["test.txt"].file.changed_at_unix_seconds ~= nil, true)
	eq(names(world, four.testdir), "file test.txt")
	eq(names(world, four.testemptydir), "")
	local solid = look("solid.rar")
	for i = 4, 1, -1 do eq(#read(world, solid[("test%d.bin"):format(i)]), 4096) end
	local linked = look("hard_link.rar")
	eq(read(world, linked["hardlink.txt"]), read(world, linked["file.txt"]))
	eq(linked["hardlink.txt"].file.is_same_as(linked["file.txt"].file), true)
	eq(linked["hardlink.txt"].count_places, 2)
	eq(look("link.rar")["symlink.txt"].leads_to, "file.txt")
	eq(read(world, look("unicode.rar")["👋🌎.txt"]):sub(1, 5), "Hello")
	assert(world.why(look("encrypted.rar")["b.txt"].file.read):find("encrypted", 1, true))
	eq(world.ask(function(told) return world.format("RAR").look_inside(all["encrypted_names.rar"].file, told) end).is, "failed")
	-- A ZIP in it.
	eq(names(world, world.inside("ZIP", list(world, look("zip_in.rar").payload)["inner.zip"].file).folder), "file THIS_IS_INSIDE_THE_ZIP.txt")
end)

-- tar in each way that GNU tar can write it, changed here, and unpacked there again.
for _, kind in ipairs({ "gnu", "pax", "ustar", "v7" }) do
	M["tar_as_" .. kind] = on_folder(function(world)
		local tar = world.need("tar", "TAR")
		local long, large = kind == "gnu" and ("long/"):rep(30) .. "name" or kind == "pax" and ("lang/"):rep(60) .. "é" or "short", mixed(world, 300000)
		world.own.write("large", large)
		world.shell([[mkdir -p "$(dirname "$3")" in; printf long > "$3"; echo 1 > in/a; chmod 750 in/a; ln in/a in/b; ln in/a in/c; ln -s ../large in/link; touch -d @1000000000.5 large
			"$1" --format=$2 -cf made.tar in "$3" large in/link]], tar, kind, long)
		local file = world.find("made.tar")
		eq(world.value(function(told) return world.format("tar").recognize(file, told) end), true)
		local inside = world.inside("tar", file)
		local folder = inside.folder
		-- "in/link" was packed twice.
		eq(table.concat(inside.problems, "; "), "in/link occurs more than once; only the last one is shown")
		local top = list(world, folder)
		eq(top.large.file.size_bytes, #large)
		eq(top.large.file.changed_at_unix_seconds, kind == "pax" and 1000000000.5 or 1000000000)
		eq(read(world, top.large) == large, true)
		local all = list(world, top["in"])
		eq(read(world, all.c), "1\n")
		eq(all.c.count_places, 3)
		eq(all.c.file.is_same_as(all.a.file), true)
		eq(all.c.file.replace, nil)
		eq(all.c.file.is_program, true)
		eq(all.link.leads_to, "../large")
		-- The one that has the content for all of them goes.
		world.value(all.a.remove)
		world.value(function(told) return list(world, top["in"]).b.rename(("b"):rep(120), told) end)
		world.value(function(told) return top.large.rename("enormous", told) end)
		world.value(function(told) return list(world, folder)["in"].rename("inner", told) end)
		add(world, folder, "new é", "new")
		local small = list(world, list(world, folder).inner).c
		small = world.value(function(told) return small.file.set_is_program(false, told) end)
		eq(small.is_program, false)
		world.shell('rm -rf in long lang; mkdir out; cd out; "$1" -xf ../made.tar', tar)
		eq(world.shell([[cd out; ls inner | wc -l; cat inner/c inner/b*; [ inner/c -ef "$(echo inner/b*)" ] && echo same; readlink inner/link; cat "new é"; [ -x inner/c ] || echo " no program"; cmp enormous ../large]], tar, kind, long),
			"3\n1\n1\nsame\n../large\nnew no program")
		if long ~= "short" then eq(world.shell('cat "out/$1"; echo', long), "long") end
	end)
end

M.tar_with_holes = on_folder(function(world)
	world.shell('truncate -s 3M holes; echo x >> holes; for i in 1 2 3 4 5 6 7 8 9; do printf y | dd of=holes bs=1 seek=${i}00000 conv=notrunc 2>/dev/null; done; echo 1 > a; "$1" --format=gnu -S -cf made.tar holes a; "$1" --format=pax -S -cf pax.tar holes a', world.need("tar", "TAR"))
	for _, name in ipairs({ "made.tar", "pax.tar" }) do
		local all = {}
		for _, one in pairs(list(world, world.inside("tar", world.find(name)).folder)) do all[#all + 1] = one end
		local folder = world.inside("tar", world.find(name)).folder
		eq(read(world, list(world, folder).a), "1\n")
		-- pax keeps them in a folder that has GNU tar's name.
		local holes = list(world, folder).holes or list(world, list(world, folder)["GNUSparseFile.0"] or list(world, folder)["."] or folder).holes
		if holes then assert(world.why(holes.file.read):find("holes", 1, true)) end
	end
end)

M.asar_and_its_own_program = on_folder(function(world)
	local asar = world.need("asar", "ASAR")
	world.shell('mkdir -p in/deep; printf 1 > in/deep/a; printf 22 > in/b; chmod +x in/b; ln -s deep/a in/link; printf native > in/x.node; "$1" pack in made.asar --unpack "*.node"', asar)
	local folder = world.inside("asar", world.find("made.asar")).folder
	eq(names(world, folder), "file b, file x.node, folder deep, link link")
	local all = list(world, folder)
	eq(read(world, all.b), "22")
	eq(all.b.file.is_program, true)
	eq(all.link.leads_to, "deep/a")
	assert(world.why(all["x.node"].file.read):find(".unpacked", 1, true))
	eq(all.b.file.replace_in_pieces, nil)
	-- It has hashes, so what is new has some, too, as Electron wants them.
	local content = mixed(world, 5 * 2 ^ 20)
	world.value(function(told) return all.b.file.replace(content, told) end)
	add(world, list(world, folder).deep, "é", "new")
	world.value(function(told) return list(world, folder).deep.rename("inner", told) end)
	world.shell('"$1" extract made.asar out', asar)
	eq(world.own.read("out/b") == content, true)
	eq(world.own.read("out/inner/é"), "new")
	eq(world.own.read("out/inner/a"), "1")
	eq(world.own.read("out/x.node"), "native")
	-- The other program would write the same.
	local function hashes(name)
		local text, all_hashes = world.own.read(name), {}
		for one in text:gmatch('"hash":"(%x+)"') do all_hashes[#all_hashes + 1] = one end
		for one in text:gmatch('"blocks":%[(.-)%]') do all_hashes[#all_hashes + 1] = one end
		table.sort(all_hashes)
		return table.concat(all_hashes, "\n")
	end
	-- Its link leads to where the folder was.
	world.shell('ln -sfn inner/a out/link; "$1" pack out again.asar --unpack "*.node"', asar)
	eq(hashes("made.asar"), hashes("again.asar"))
end)

-- Zip64: more than 65535 files, and a size that isn't known before. The other programs have to find all of it.
M.large_zip = on_folder(function(world)
	local unzip, seven = world.need("unzip", "UNZIP_PROGRAM"), world.need("7zz", "SEVENZIP")
	world.shell('mkdir many; cd many; seq 1 66000 | xargs touch; "$1" a -tzip -mx=0 ../many.zip . > /dev/null; cd ..; rm -r many', seven)
	local folder = world.inside("ZIP", world.find("many.zip")).folder
	local writing = world.value(function(told) return folder.add_file_in_pieces({ name = "unknown", size_bytes = nil }, told) end)
	local piece = mixed(world, 2 ^ 20)
	for _ = 1, 3 do world.value(function(told) return writing.write(piece, told) end) end
	world.value(writing.finish)
	eq(world.shell('"$1" -p many.zip unknown | cmp - /dev/stdin 2>&1 | head -c 0; "$2" t many.zip | grep -c "Everything is Ok"; "$1" -Z1 many.zip | wc -l', unzip, seven), "1\n66001")
	eq(read(world, world.value(function(told) return folders.find(folder, "unknown", told) end)) == piece:rep(3), true)
end)

-- Archives in archives, all of it on S3. Each step knows nothing of the others.
M.in_each_other = on_folder(function(world)
	local tar, zstd = world.need("tar", "TAR"), world.need("zstd", "ZSTD")
	local picture = mixed(world, 2 ^ 20)
	world.own.write("picture", picture)
	world.shell([["$3" -q inner.zip picture; mkdir in; mv inner.zip in; seq 1 100000 > in/before; "$1" -cf - in/before in/inner.zip | "$2" -q > all.tar.zst; gzip -c in/before > before.gz]], tar, zstd, world.need("zip", "ZIP_PROGRAM"))
	local port, connect = world.s3()
	local outer = require("folders.s3")({ tools = world.tools, connection = connect(world.to(port)), bucket = "things", path = "" })
	local uploaded = add(world, outer, "all.tar.zst", world.own.read("all.tar.zst")).file
	local function look(file)
		local content = world.inside("zstd", file).file
		local inner = list(world, list(world, world.inside("tar", content).folder)["in"])["inner.zip"].file
		return inner, list(world, world.inside("ZIP", inner).folder).picture.file
	end
	local inner, file = look(uploaded)
	-- What it costs to begin in the middle of it adds up, and is told.
	assert(inner.unpacks_before_bytes >= 588895 and file.unpacks_before_bytes >= inner.unpacks_before_bytes)
	eq(part(world, file, 1000, 100) == picture:sub(1001, 1100), true)
	eq(read(world, file) == picture, true)
	-- Changed at the innermost, it's written at the outermost, as one change.
	local changed = world.value(function(told) return file.replace(picture:reverse(), told) end)
	eq(read(world, changed) == picture:reverse(), true)
	-- What was told before is about something that isn't there any more.
	eq(world.ask(function(told) return uploaded.read_part({ from_byte = 0, count_bytes = 1 }, told) end).is, "failed")
	eq(world.ask(function(told) return uploaded.replace("x", told) end).is, "failed")
	local now = list(world, outer)["all.tar.zst"].file
	local _, there = look(now)
	eq(read(world, there) == picture:reverse(), true)
	world.own.write("changed.tar.zst", read(world, now))
	eq(world.shell([["$2" -dc changed.tar.zst | "$1" -xOf - in/before | cmp - in/before; "$2" -dc changed.tar.zst | "$1" -xOf - in/inner.zip > inner.zip; "$3" -p inner.zip picture | wc -c]], tar, zstd, world.need("unzip", "UNZIP_PROGRAM")), "1048576")
	-- If somebody else changes the outermost, nothing in it can be changed as if it were still the same.
	world.value(function(told) return now.replace("something else", told) end)
	eq(world.ask(function(told) return there.replace("x", told) end).is, "failed")
	eq(read(world, list(world, outer)["all.tar.zst"]), "something else")
end)

-- Whoever changes something in it has changed the file, and knows its place still.
M.changed_inside_and_then_renamed = on_folder(function(world)
	world.own.write("a", "one")
	world.shell([["$1" -q all.zip a]], world.need("zip", "ZIP_PROGRAM"))
	local folder = world.folder(world.own.path)
	local placed = list(world, folder)["all.zip"]
	local first = list(world, world.inside("ZIP", placed.file).folder).a
	local second = world.value(function(told) return first.file.replace("and two", told) end)
	world.value(function(told) return second.replace("three", told) end)
	local renamed = world.value(function(told) return first.rename("b", told) end)
	eq(read(world, renamed), "three")
	local other = world.value(function(told) return placed.rename("other.zip", told) end)
	eq(names(world, world.inside("ZIP", other.file).folder), "file b")
	world.value(other.remove)
	eq(names(world, folder), "file a")
end)

-- What can't be written can still hold what could be: then that can't be changed either.
M.what_cannot_be_written_around_it = on_folder(function(world)
	world.own.write("a", "1")
	world.shell('"$1" -q in.zip a; "$2" a all.7z in.zip', world.need("zip", "ZIP_PROGRAM"), world.need("7zz", "SEVENZIP"))
	local inner = list(world, world.inside("7z", world.find("all.7z")).folder)["in.zip"].file
	local folder = world.inside("ZIP", inner).folder
	eq(folder.add_file, nil)
	eq(list(world, folder).a.file.replace, nil)
	eq(list(world, folder).a.remove, nil)
	eq(read(world, list(world, folder).a), "1")
end)

-- An archive that contains itself is one more file, and nothing looks into it by itself.
M.an_archive_in_itself = on_folder(function(world)
	-- A gzip whose content is itself (after Russ Cox, "Zip Files All The Way Down"), here only as deep as somebody goes.
	world.own.write("a", "1")
	world.shell('"$1" -q a.zip a; cp a.zip b.zip; "$1" -q b.zip a.zip; mv b.zip a.zip; "$1" -q a.zip a.zip', world.need("zip", "ZIP_PROGRAM"))
	local file, depth = world.find("a.zip"), 0
	while file do
		local inner = list(world, world.inside("ZIP", file).folder)["a.zip"]
		file, depth = inner and inner.file, depth + 1
	end
	eq(depth, 3)
end)

local function octal(number, digits) return ("%0" .. digits .. "o\0"):format(number) end
local function entry(name, kind, content, link, size)
	local head = name .. ("\0"):rep(100 - #name) .. octal(420, 7) .. octal(0, 7):rep(2) .. octal(size or #content, 11) .. octal(1e9, 11) .. (" "):rep(8) .. kind .. (link or "") .. ("\0"):rep(100 - #(link or "")) .. "ustar\00000" .. ("\0"):rep(247)
	local sum = 0
	for i = 1, #head do sum = sum + head:byte(i) end
	return head:sub(1, 148) .. ("%06o\0 "):format(sum) .. head:sub(157) .. content .. ("\0"):rep(-#content % 512)
end
local THE_END = ("\0"):rep(1024)

M.what_strangers_put_into_a_tar = on_folder(function(world)
	world.own.write("bad.tar", entry("../out", "0", "out") .. entry("/etc/x", "0", "out") .. entry("a/../../b", "0", "out") .. entry("twice", "0", "first") .. entry("twice", "0", "last") .. entry("both", "0", "file") .. entry("both/in", "0", "in")
		.. entry("up", "2", "", "../../etc") .. entry("root", "2", "", "/etc") .. entry("near", "2", "", "both/in") .. entry("lost", "1", "", "/etc/shadow") .. entry("device", "3", "") .. THE_END)
	local inside = world.inside("tar", world.find("bad.tar"))
	local folder = inside.folder
	eq(names(world, folder), "file twice, folder both, link near, link root, link up, other device, other lost")
	eq(read(world, list(world, folder).twice), "last")
	eq(#inside.problems, 6)
	-- Changing something doesn't change what can't be shown.
	local before = world.own.read("bad.tar")
	add(world, folder, "new", "1")
	eq(world.own.read("bad.tar"):sub(1, #before - 1024) == before:sub(1, -1025), true)
	-- Out on a disk nothing is outside, and what is left out is told.
	local copied = world.value(function(told) return folders.copy_folder(folder, { folder = world.root, name = "copy" }, nil, told) end)
	eq(names(world, list(world, world.root).copy), "file new, file twice, folder both, link near")
	eq(#copied.losses, 4)
	-- A size that isn't true, and one that is larger than there is.
	world.own.write("short.tar", entry("a", "0", "1", nil, 5000))
	eq(world.ask(world.inside("tar", world.find("short.tar")).folder.list).is, "done")
	eq(world.ask(list(world, world.inside("tar", world.find("short.tar")).folder).a.file.read).is, "failed")
	world.own.write("broken.tar", entry("a", "0", "1") .. "not a head" .. ("x"):rep(502))
	eq(world.ask(function(told) return world.format("tar").look_inside(world.find("broken.tar"), told) end).is, "failed")
end)

M.what_strangers_put_into_a_zip = on_folder(function(world)
	local zip = world.need("zip", "ZIP_PROGRAM")
	world.shell('mkdir in; printf 1 > in/aaaaaaaa; printf 2 > in/bbbb; printf 3 > in/cccc; "$1" -q -j bad.zip in/aaaaaaaa in/bbbb in/cccc', zip)
	local text = world.own.read("bad.zip")
	world.own.write("bad.zip", (text:gsub("aaaaaaaa", "../../aa"):gsub("cccc", "bbbb")))
	local inside = world.inside("ZIP", world.find("bad.zip"))
	eq(names(world, inside.folder), "file bbbb")
	eq(read(world, list(world, inside.folder).bbbb), "3")
	eq(#inside.problems, 2)
	world.value(list(world, inside.folder).bbbb.remove)
	eq(world.own.read("bad.zip"):find("../../aa", 1, true) ~= nil, true)
	-- It says 1 GB, or 1 byte, and is neither. And it says so little that much of nothing comes out.
	world.shell('head -c 1001 /dev/zero > zeros; "$1" -q zeros.zip zeros', zip)
	text = world.own.read("zeros.zip")
	for _, size in ipairs({ "\1\0\0\0", "\0\0\0\64" }) do
		world.own.write("lies.zip", (text:gsub("\233\3%z%z", size)))
		local file = list(world, world.inside("ZIP", world.find("lies.zip")).folder).zeros.file
		eq(world.ask(file.read).is, "failed")
		eq(world.ask(function(told) return files.read_in_pieces(file, 65536, function(_, taken) return results.later(world.tools, taken, results.nothing) end, told) end).is, "failed")
	end
	-- Two entries that have the same bytes, as in the small archives that unpack to a petabyte.
	local first, second = text:find("PK\1\2", 1, true), text:find("PK\5\6", 1, true)
	local listed = text:sub(first, second - 1)
	local ending = text:sub(second)
	world.own.write("overlap.zip", text:sub(1, first - 1) .. listed .. listed:gsub("zeros", "zeroz") .. ending:sub(1, 8) .. "\2\0\2\0" .. string.char(#listed * 2 % 256, math.floor(#listed * 2 / 256), 0, 0) .. ending:sub(17))
	eq(world.ask(function(told) return world.format("ZIP").look_inside(world.find("overlap.zip"), told) end).is, "failed")
end)

M.what_unpacks_to_a_lot = on_folder(function(world)
	-- 400 MB of zeros. Nobody gets them at once, and whoever takes them piece by piece can stop.
	world.shell('head -c 400000000 /dev/zero | gzip -1 > zeros.gz')
	local file = world.inside("gzip", world.find("zeros.gz")).file
	assert(world.why(file.read):find("too much", 1, true))
	local taken = 0
	local result = world.ask(function(told)
		local running
		running = files.read_in_pieces(file, 2 ^ 20, function(piece, took)
			taken = taken + #piece
			if taken > 5 * 2 ^ 20 then running.stop() end
			return results.later(world.tools, took, results.nothing)
		end, told)
		return running
	end)
	eq(result.is, "stopped")
	assert(taken < 8 * 2 ^ 20, taken)
end)

M.what_strangers_put_into_an_asar = on_folder(function(world)
	local function make(names_)
		local padded = names_ .. ("\0"):rep(-#names_ % 4)
		local function four(n) return string.char(n % 256, math.floor(n / 256) % 256, 0, 0) end
		return four(4) .. four(#padded + 8) .. four(#padded + 4) .. four(#names_) .. padded .. "0123456789"
	end
	world.own.write("bad.asar", make('{"files":{"..":{"files":{"x":{"size":1,"offset":"0"}}},"/etc/y":{"size":1,"offset":"0"},"far":{"size":1,"offset":"999"},"minus":{"size":1,"offset":"-5"},"a":{"size":3,"offset":"2"}}}'))
	local inside = world.inside("asar", world.find("bad.asar"))
	eq(names(world, inside.folder), "file a, file far, file minus")
	-- A folder that is only on the way to something is told by that.
	eq(#inside.problems, 3)
	local all = list(world, inside.folder)
	eq(read(world, all.a), "234")
	eq(world.ask(all.far.file.read).is, "failed")
	eq(world.ask(all.minus.file.read).is, "failed")
	world.value(function(told) return all.a.file.replace("4", told) end)
	local text = world.own.read("bad.asar")
	eq(text:find('"/etc/y"', 1, true) ~= nil and text:find('"..":{"files":{"x"', 1, true) ~= nil, true)
end)

-- The signature of a jar is about what is in it. That is told before anything is changed, also of a file in it, and of what is around that.
M.what_a_change_would_lose = on_folder(function(world)
	world.shell('mkdir META-INF; echo 1 > META-INF/MADE.RSA; echo 1 > a.class; "$1" -q signed.jar META-INF/MADE.RSA a.class; "$1" -q -0 all.zip signed.jar; "$1" -q plain.jar a.class', world.need("zip", "ZIP_PROGRAM"))
	local jar = world.inside("ZIP", world.find("signed.jar"))
	eq(jar.loses_if_changed[1].what, "its signature")
	eq(list(world, jar.folder)["a.class"].file.loses_if_changed[1].what, "its signature")
	eq(#world.inside("ZIP", world.find("plain.jar")).loses_if_changed, 0)
	local inner = list(world, world.inside("ZIP", world.find("all.zip")).folder)["signed.jar"].file
	eq(#inner.loses_if_changed, 0)
	eq(#list(world, world.inside("ZIP", inner).folder)["a.class"].file.loses_if_changed, 1)
end)

local function number(value, count)
	local all = {}
	for i = 1, count do all[i], value = string.char(value % 256), math.floor(value / 256) end
	return table.concat(all)
end
-- A program of Windows as small as it can be, with a section that has resources. signature: what it's signed with, or nil
local function windows_program(signature, appended)
	-- One type (3: icon), one name ("é1"), one language
	local function directory(is_named, id, to) return ("\0"):rep(12) .. number(is_named and 1 or 0, 2) .. number(is_named and 0 or 1, 2) .. number(id, 4) .. number(to, 4) end
	local tables = directory(false, 3, 2 ^ 31 + 24) .. directory(true, 2 ^ 31 + 88, 2 ^ 31 + 48) .. directory(false, 1031, 72) .. number(0x1000 + 96, 4) .. number(4, 4) .. ("\0"):rep(8) .. number(2, 2) .. "\233\0001\0" .. "\0\0"
	local section = tables .. "icon"
	section = section .. ("\0"):rep(512 - #section)
	local directories = {}
	for i = 1, 16 do directories[i] = ("\0"):rep(8) end
	directories[3] = number(0x1000, 4) .. number(#tables, 4)
	if signature then directories[5] = number(1024 + #appended, 4) .. number(#signature, 4) end
	local optional = number(0x20b, 2) .. ("\0"):rep(58) .. number(512, 4) .. ("\0"):rep(44) .. number(16, 4) .. table.concat(directories)
	local head = "MZ" .. ("\0"):rep(58) .. number(64, 4) .. "PE\0\0" .. number(0x8664, 2) .. number(1, 2) .. ("\0"):rep(12) .. number(#optional, 2) .. number(2, 2) .. optional .. ".rsrc\0\0\0" .. number(512, 4) .. number(0x1000, 4) .. number(512, 4) .. number(512, 4) .. ("\0"):rep(16)
	return head .. ("\0"):rep(512 - #head) .. section .. appended .. (signature or "")
end
local function find(world, inside, name, text)
	return world.value(function(told) return inside.collection.find({ words = "", conditions = { { is = "text is", name = name, text = text } } }, told) end).items
end

M.a_program_with_a_zip_behind_it = on_folder(function(world)
	world.own.write("a", "1")
	world.shell('"$1" -q in.zip a; "$2" a in.7z a; cat "$1" > linux', world.need("zip", "ZIP_PROGRAM"), world.need("7zz", "SEVENZIP"))
	local formats = {}
	for i, name in ipairs({ "ZIP", "7z", "RAR", "tar", "gzip", "asar", "Windows program", "Linux program" }) do formats[i] = world.format(name) end
	local function which(name)
		local found = {}
		for i, one in ipairs(world.value(function(told) return insides.find_formats(formats, world.find(name), told) end)) do found[i] = one.name end
		return table.concat(found, ", ")
	end
	world.own.write("setup.exe", windows_program(nil, world.own.read("in.zip")))
	eq(which("setup.exe"), "ZIP, Windows program")
	eq(read(world, list(world, world.inside("ZIP", world.find("setup.exe")).folder).a), "1")
	local program = world.inside("Windows program", world.find("setup.exe"))
	eq(#program.problems, 0)
	eq(read(world, find(world, program, "kind", "appended")[1]) == world.own.read("in.zip"), true)
	-- That one is a ZIP, too, and only that.
	eq(#world.value(function(told) return insides.find_formats(formats, find(world, program, "kind", "appended")[1], told) end), 1)
	local icon = find(world, program, "type", "icon")
	eq(#icon, 1)
	eq(read(world, icon[1]), "icon")
	local properties = world.value(icon[1].list_properties)
	eq(property.texts(properties, "name")[1], "é1")
	eq(#find(world, program, "name", ".rsrc"), 1)
	-- A change in the ZIP leaves the program before it as it was.
	add(world, world.inside("ZIP", world.find("setup.exe")).folder, "b", "2")
	eq(world.own.read("setup.exe"):sub(1, 1024) == windows_program(nil, ""), true)
	world.shell('"$1" t setup.exe', world.need("7zz", "SEVENZIP"))

	world.own.write("setup.exe", windows_program("made up", world.own.read("in.7z")))
	eq(which("setup.exe"), "7z, Windows program")
	eq(read(world, list(world, world.inside("7z", world.find("setup.exe")).folder).a), "1")
	program = world.inside("Windows program", world.find("setup.exe"))
	eq(program.loses_if_changed[1].what, "its signature")
	eq(read(world, find(world, program, "kind", "signature")[1]), "made up")

	eq(which("linux"), "Linux program")
	local linux = world.inside("Linux program", world.find("linux"))
	assert(#find(world, linux, "name", ".text") == 1 and #find(world, linux, "kind", "appended") == 0)
	world.shell("printf 'behind it' >> linux")
	eq(read(world, find(world, world.inside("Linux program", world.find("linux")), "kind", "appended")[1]), "behind it")
	eq(which("a"), "")
end)

-- Places above 4 GB: an entry with 4.25 GB of zeros, kept as it is while another comes behind it. Nobody has 4 GB for that, so what is written goes into a file with a hole.
M.a_zip_of_more_than_4_gb = on_folder(function(world)
	local seven, LARGE = world.need("7zz", "SEVENZIP"), 4.25 * 2 ^ 30
	local head = "PK\3\4" .. number(45, 2) .. number(0, 2) .. number(0, 2) .. number(0x21, 2):rep(2) .. number(0, 4) .. ("\255"):rep(8) .. number(5, 2) .. number(20, 2) .. "zeros\1\0" .. number(16, 2) .. number(LARGE, 8):rep(2)
	local listed = "PK\1\2" .. number(0x32d, 2) .. number(45, 2) .. number(0, 2) .. number(0, 2) .. number(0x21, 2):rep(2) .. number(0, 4) .. ("\255"):rep(8) .. number(5, 2) .. number(20, 2) .. ("\0"):rep(6) .. number(420 * 65536 + 0x80000000, 4) .. number(0, 4) .. "zeros\1\0" .. number(16, 2) .. number(LARGE, 8):rep(2)
	local at = #head + LARGE
	local function save(name, size, parts)
		world.shell('truncate -s "$2" "$1"', name, ("%.0f"):format(size))
		for i, one in ipairs(parts) do
			world.own.write("part" .. i, one.text)
			world.shell('dd if="$1" of="$2" bs=64K seek="$3" oflag=seek_bytes conv=notrunc 2>/dev/null', "part" .. i, name, ("%.0f"):format(one.at))
		end
	end
	local ending = listed .. "PK\6\6" .. number(44, 8) .. number(0x32d, 2) .. number(45, 2) .. number(0, 8) .. number(1, 8):rep(2) .. number(#listed, 8) .. number(at, 8) .. "PK\6\7" .. number(0, 4) .. number(at + #listed, 8) .. number(1, 4)
		.. "PK\5\6" .. ("\0"):rep(4) .. ("\255"):rep(12) .. "\0\0"
	save("large.zip", at + #ending, { { at = 0, text = head }, { at = at, text = ending } })
	local function wrapped(real)
		local outer = {}
		for key, value in pairs(real) do outer[key] = value end
		outer.replace = nil
		outer.replace_in_pieces = function(_, told)
			local size, parts, zeros = 0, {}, ("\0"):rep(4 * 2 ^ 20)
			return results.later(world.tools, told, results.done({ give_up = function(gone) return results.later(world.tools, gone, results.nothing) end, write = function(piece, wrote)
				if #piece ~= #zeros or piece ~= zeros then parts[#parts + 1] = { at = size, text = piece } end
				size = size + #piece
				return results.later(world.tools, wrote, results.nothing)
			end, finish = function(finished)
				save("written.zip", size, parts)
				world.shell("mv written.zip large.zip")
				return folders.find(world.root, "large.zip", function(found) if found.is == "done" then finished(results.done(wrapped(found.value.file))) else finished(found) end end)
			end }))
		end
		return outer
	end
	local folder = world.inside("ZIP", wrapped(world.find("large.zip"))).folder
	eq(list(world, folder).zeros.file.size_bytes, LARGE)
	add(world, folder, "small", "behind it all")
	eq(read(world, list(world, folder).small), "behind it all")
	eq(part(world, list(world, folder).zeros.file, LARGE - 2, 10), "\0\0")
	eq(world.shell('"$1" e -so large.zip small; "$1" l -ba large.zip | tr -s " " | cut -d" " -f4-', seven), "behind it all4563402752 4563402752 zeros\n13 13 small")
end)

return M
