-- Drafts that become files in a folder or go to the trash (pdog.undoable_actions_for_drafts), what they're called (pdog.draft_files),
-- and where their files are kept for Undo (pdog.drafts_set_aside).
local support = ...
local draft_actions = require("pdog.undoable_actions_for_drafts")
local draft_files_module = require("pdog.draft_files")
local drafts_set_aside_module = require("pdog.drafts_set_aside")
local eq = support.eq
local T = {}

local function create_thing(address) return { address = address, versioned_address = address, type_name = "file", name = address:match("[^/]*$"), value = {}, can = {} } end

-- Files by address in memory. The content of a file is what a window would show, and `unsaved` of `unsaved_by_address` comes on top of it.
local function create_desk(files)
	local desk = { files = files, titles = {}, unsaved_by_address = {}, shown_address = nil, is_question_open = false, set_aside_count = 0 }
	local function move_file(from, to)
		if not files[from] or files[to] then return "can't move " .. from .. " to " .. to end
		files[to], files[from] = files[from], nil
		return nil
	end
	local function content_of(address) return files[address] .. (desk.unsaved_by_address[address] or "") end
	local function saved_change(text, kind, moved)
		local is_undone = false
		local function run(is_back, on_done)
			for _, one in ipairs(moved) do
				if kind == "copy" then files[one.to] = not is_back and one.content or nil else
					local why = move_file(is_back and one.to or one.from, is_back and one.from or one.to)
					if why then return on_done(why) end
				end
			end
			is_undone = is_back
			on_done(nil)
		end
		return { text = text, is_undone = function() return is_undone end, back = function(on_undone) run(true, on_undone) end, forth = function(on_redone) run(false, on_redone) end,
			kept = function()
				desk.kept_change = saved_change(text, kind, moved)
				return { discriminator = "object", fields = { is = "test change" } }
			end, brought = function()
				local brought = {}
				for i, one in ipairs(moved) do brought[i] = { folder_at = one.to:match("^(.*)/"), name = one.to:match("[^/]*$") } end
				return brought
			end }
	end
	local function create_actions(contents)
		local function put(kind) return function(things, folder_address, on_done)
			local moved = {}
			for i, one in ipairs(things) do
				moved[i] = { from = one.address, to = folder_address .. "/" .. (kind == "copy" and one.name or one.address:match("[^/]*$")), content = contents and contents[one.address] or files[one.address] }
				if kind == "copy" then files[moved[i].to] = moved[i].content else move_file(one.address, moved[i].to) end
			end
			if desk.on_put then desk.on_put() end
			on_done(saved_change(kind, kind, moved), "")
			return { cancel = function() end }
		end end
		return { copy = put("copy"), move = function(things, folder_address, _, on_done) return put("move")(things, folder_address, on_done) end, link = put("copy"),
			remove = function(things, on_done) put("move")(things, "trash", on_done) end, again = function() return desk.kept_change end, actions_of = function() return { { id = "rename", required_parameters = { { label = "Name", name = "" } } } } end }
	end
	local actions
	actions = draft_actions.create_undoable_actions_for_drafts({
		is_draft_file = function(address) return address:sub(1, 7) == "drafts/" and files[address] ~= nil end,
		is_screenshot_draft_file = function(address) return address:match("^drafts/.*%.qoi$") ~= nil and files[address] ~= nil end,
		is_drafts_folder = function(address) return address == "drafts" end, file_key = function(address) return address end,
		create_address_in_folder = function(folder_address, name) return folder_address .. "/" .. name end,
		list_all_things = function(things, on_listed) on_listed(things) end, folder_of_large_selection = function() return nil end,
		prepare_copy_of_drafts = function(things, on_prepared)
			local contents, captured, renamed = {}, {}, {}
			for i, one in ipairs(things) do
				contents[one.address] = content_of(one.address)
				captured[one.address] = { shown_content = { shown_content_identifier = contents[one.address] }, changed_files_inside = {} }
				renamed[i] = create_thing(one.address)
				renamed[i].name = one.name:gsub("%.qoi$", ".png")
			end
			on_prepared(renamed, actions.set_copied_drafts_aside(create_actions(contents), captured))
		end,
		check_copy_contains_all_changes = function(address, content, on_checked) on_checked(content ~= nil and content.shown_content_identifier == content_of(address)) end,
		is_external_question_open = function() return desk.is_question_open end, wait_until_draft_is_stored = function(_, on_stored) on_stored(nil) end,
		show_other_file_in_windows = function(from, to, _, on_shown)
			if desk.shown_address == from then desk.shown_address = to end
			on_shown()
		end,
		set_draft_aside = function(address)
			desk.set_aside_count = desk.set_aside_count + 1
			local to = "aside" .. desk.set_aside_count .. "/" .. address:match("[^/]*$")
			local why = move_file(address, to)
			if why then return nil, why end
			desk.unsaved_by_address[to], desk.unsaved_by_address[address] = desk.unsaved_by_address[address], nil
			return to, ""
		end,
		bring_draft_back = function(from, to)
			desk.unsaved_by_address[to], desk.unsaved_by_address[from] = desk.unsaved_by_address[from], nil
			return move_file(from, to)
		end,
		create_png_draft = function(address, wanted, on_created)
			if desk.encoding_error then return on_created(nil, desk.encoding_error) end
			local to = wanted or "drafts/" .. (desk.titles[address] or "Screenshot") .. ".png"
			files[to] = "PNG of " .. files[address]
			on_created(to, "")
		end,
		delete_png_draft = function(address) files[address] = nil return nil end,
		find_screenshot_title = function(address) return desk.titles[address] or "Screenshot" end, change_screenshot_title = function(address, title) desk.titles[address] = title end,
	})
	desk.actions = actions.handle_drafts(create_actions(nil))
	function desk.list()
		local out = {}
		for address, content in pairs(files) do out[#out + 1] = address .. "=" .. content .. (desk.unsaved_by_address[address] or "") end
		table.sort(out)
		return table.concat(out, " ")
	end
	return desk
end

-- act(on_done) with actions that answer at once -> what they answered
local function done(act)
	local is_done, change, why = false, nil, nil
	act(function(one, other) is_done, change, why = true, one, other end)
	assert(is_done, "no answer")
	return change, why
end

local function check_undo_and_redo(desk, change, before, after)
	for _ = 1, 2 do
		eq(done(change.back), nil) eq(desk.list(), before, "undone")
		eq(done(change.forth), nil) eq(desk.list(), after, "redone")
	end
end

function T.a_draft_that_is_put_into_a_folder_becomes_a_file_there()
	for _, act in ipairs({ "copy", "move", "link" }) do
		local desk = create_desk({ ["drafts/shot.qoi"] = "pixels", ["src/a.txt"] = "a" })
		desk.unsaved_by_address["drafts/shot.qoi"], desk.shown_address = " cropped", "drafts/shot.qoi"
		local before, things = desk.list(), { create_thing("drafts/shot.qoi") }
		local change, why = done(function(on_done)
			if act == "move" then desk.actions.move(things, "dst", "move", on_done) else desk.actions[act](things, "dst", on_done) end
		end)
		local after = "aside1/shot.qoi=pixels cropped dst/shot.png=pixels cropped src/a.txt=a"
		eq(why, "") eq(desk.list(), after, act) eq(desk.shown_address, "dst/shot.png")
		eq(done(change.back), nil) eq(desk.list(), before, act) eq(desk.shown_address, "drafts/shot.qoi")
		eq(done(change.forth), nil) eq(desk.list(), (after:gsub("aside1", "aside2")), act) eq(desk.shown_address, "dst/shot.png")
	end
end

function T.files_that_are_moved_with_a_draft_are_moved()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels", ["src/a.txt"] = "a" })
	local before = desk.list()
	local change = done(function(on_done) desk.actions.move({ create_thing("src/a.txt"), create_thing("drafts/shot.qoi") }, "dst", "move", on_done) end)
	eq(desk.list(), "aside1/shot.qoi=pixels dst/a.txt=a dst/shot.png=pixels")
	eq(done(change.back), nil) eq(desk.list(), before)
end

function T.undo_works_after_a_restart()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels" })
	local before = desk.list()
	local change = done(function(on_done) desk.actions.copy({ create_thing("drafts/shot.qoi") }, "dst", on_done) end)
	local restored = desk.actions.again(change.kept())
	eq(done(restored.back), nil) eq(desk.list(), before)
	local undone = desk.actions.again(restored.kept())
	eq(done(undone.forth), nil) eq(desk.list(), "aside2/shot.qoi=pixels dst/shot.png=pixels")
end

function T.a_draft_stays_if_the_file_does_not_have_all_of_it()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels" })
	desk.on_put = function() desk.unsaved_by_address["drafts/shot.qoi"] = " drawn on" end
	local _, why = done(function(on_done) desk.actions.copy({ create_thing("drafts/shot.qoi") }, "dst", on_done) end)
	eq(desk.list(), "drafts/shot.qoi=pixels drawn on dst/shot.png=pixels")
	assert(why:find("also stayed unsaved", 1, true), why)
end

function T.a_draft_stays_while_another_program_waits_for_an_answer_about_it()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels" })
	desk.is_question_open = true
	done(function(on_done) desk.actions.copy({ create_thing("drafts/shot.qoi") }, "dst", on_done) end)
	eq(desk.list(), "drafts/shot.qoi=pixels dst/shot.png=pixels")
	local change, why = done(function(on_done) desk.actions.remove({ create_thing("drafts/shot.qoi") }, on_done) end)
	eq(change, nil) assert(why:find("waits for an answer", 1, true), why)
	eq(desk.list(), "drafts/shot.qoi=pixels dst/shot.png=pixels")
end

function T.a_screenshot_is_a_png_file_in_the_trash()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels", ["src/a.txt"] = "a" })
	desk.titles["drafts/shot.qoi"] = "holiday"
	local before = desk.list()
	local change, why = done(function(on_done) desk.actions.remove({ create_thing("drafts/shot.qoi"), create_thing("src/a.txt") }, on_done) end)
	eq(why, "") eq(desk.list(), "aside1/shot.qoi=pixels trash/a.txt=a trash/holiday.png=PNG of pixels")
	eq(done(change.back), nil) eq(desk.list(), before)
	eq(done(change.forth), nil) eq(desk.list(), "aside2/shot.qoi=pixels trash/a.txt=a trash/holiday.png=PNG of pixels")
end

function T.a_screenshot_that_cannot_be_encoded_is_not_put_into_the_trash()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels" })
	desk.encoding_error = "it can't be read"
	local change, why = done(function(on_done) desk.actions.remove({ create_thing("drafts/shot.qoi") }, on_done) end)
	eq(change, nil) eq(why, "Can't move “Screenshot” to the trash: it can't be read") eq(desk.list(), "drafts/shot.qoi=pixels")
end

function T.renaming_a_screenshot_changes_its_title_only()
	local desk = create_desk({ ["drafts/shot.qoi"] = "pixels" })
	local change, why
	local action = desk.actions.actions_of({ create_thing("drafts/shot.qoi") }, function(one, other) change, why = one, other end)[1]
	eq(action.required_parameters[1].get_initial_text(), "Screenshot")
	action.run({ [""] = "a/b" }, { finish = function() end }) eq(change, nil) assert(why ~= "")
	action.run({ [""] = "holiday" }, { finish = function() end })
	eq(desk.titles["drafts/shot.qoi"], "holiday") eq(desk.list(), "drafts/shot.qoi=pixels")
	eq(done(change.back), nil) eq(desk.titles["drafts/shot.qoi"], "Screenshot")
end

function T.a_screenshot_is_called_by_its_title_and_not_by_its_file_name()
	local function create(saved_state)
		return draft_files_module.create_draft_files({ drafts_folder_path = "/state/drafts", path_from_address = function(address) return address end, does_file_exist = function() return true end,
			get_persistent_key = function(address) return "key of " .. address end, find_persistent_key = function(address) return "key of " .. address end, saved_screenshot_titles = saved_state })
	end
	local draft_files, address = create(nil), "/state/drafts/Screenshot 1.qoi"
	eq(draft_files.find_shown_name(address, "Screenshot 1.qoi"), "Screenshot")
	draft_files.set_screenshot_title(address, "before/after")
	draft_files = create(draft_files.serialize_screenshot_titles())
	eq(draft_files.find_shown_name(address, "Screenshot 1.qoi"), "before/after") eq(draft_files.create_png_file_name_of_screenshot(address), "before after.png")
	draft_files.set_screenshot_title(address, "one.PNG") eq(draft_files.create_png_file_name_of_screenshot(address), "one.png")
	eq(draft_files.find_shown_name("/state/drafts/a.txt", "a.txt"), "a.txt") eq(draft_files.is_screenshot_draft_address("/state/drafts/a.txt"), false)
	eq(draft_files.find_shown_name("/home/picture.qoi", "picture.qoi"), "picture.qoi") eq(draft_files.is_draft_address("/state/drafts 2/a.qoi"), false)
	draft_files.forget_screenshot_titles(function(key) return key == "key of " .. address end)
	eq(draft_files.find_shown_name(address, ""), "Screenshot")
end

function T.a_draft_file_is_kept_until_no_step_can_bring_it_back()
	local folder, count = support.directory(), 0
	local files, folder_path = support.files, folder.path
	local set_aside = drafts_set_aside_module.create_drafts_set_aside(files, folder_path .. "/aside", function(byte_count)
		count = count + 1
		return string.char(count):rep(byte_count)
	end)
	local draft_path = folder_path .. "/shot.qoi"
	folder.write("shot.qoi", "first")
	local first_path = assert(set_aside.set_draft_file_aside(draft_path))
	eq(files.find_file_type(draft_path), nil) eq(files.read_file(first_path), "first")
	folder.write("shot.qoi", "second")
	assert(set_aside.bring_draft_file_back(first_path, draft_path), "another draft isn't replaced")
	eq(files.read_file(draft_path), "second")
	local second_path = assert(set_aside.set_draft_file_aside(draft_path))
	local unreferenced = set_aside.list_unreferenced_files("a saved step with " .. second_path)
	eq(#unreferenced, 1) eq(unreferenced[1], first_path)
	set_aside.delete_file_set_aside(first_path) eq(files.read_file(first_path), nil)
	eq(set_aside.bring_draft_file_back(second_path, draft_path), nil) eq(files.read_file(draft_path), "second")
	eq(#set_aside.list_unreferenced_files(""), 0)
end

return T
