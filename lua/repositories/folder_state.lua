-- What a version control system says of one folder and of the things directly in it, for whoever shows the folder. Nothing here changes a repository, and nothing asks
-- another computer: what is said of others' versions is as it was when somebody last fetched them.
--
--   FolderStates: one version control system.
--     label: what it's called, such as "Git"
--     read(path, heard) -> stop(), or nil if it knows at once that the folder at this absolute path is in no repository of its kind. Once: who wants it anew reads again
--       heard.place(place): where the folder stands, as soon as that is known, and again when more of it is
--       heard.items(states, all): what is known so far of the things directly in the folder, by name; it's told again with more while the folder is looked through, always
--         the same table. A thing without an entry is as in the newest version, as far as it was looked at. all: every thing in the folder is so, whatever its
--         entry says, as in a folder that is ignored as a whole
--       heard.ended(trouble): nothing more comes. trouble: why not all of it was read; nil: it was
--     What it takes may depend on what is below the folder, never on the rest of the repository: place() doesn't wait for items()
--   Status: "conflicted": both sides of a merge changed it, and nobody has decided. "changed": it isn't as in the newest version; a folder: something in it isn't, or is new.
--     "new": no version has it. "ignored": the repository is told to leave it out. Of several, a thing has the first of these
--   Place: branch: the one that the folder is on; nil: none, and `version` names the version that it's at, shortened. upstream: the branch of others that it's compared
--     with, such as "origin/main". ahead, behind: how many versions this branch has that the other hasn't, and the other way round; nil: there is nothing to compare with
--   folder_state.first(list) -> a FolderStates that asks each in turn, and takes the first that doesn't answer nil at once
--   folder_state.worse(a, b) -> the one of both that a thing with both has
local M = {}

--: Status = OneOf("conflicted", "changed", "new", "ignored")
--: Place = {
--:   branch = Optional(String),
--:   version = Optional(String),
--:   upstream = Optional(String),
--:   ahead = Optional(Number),
--:   behind = Optional(Number),
--: }
--: Heard = {
--:   place = Function({ Place }, {}),
--:   items = Function({ Map(String, Status), Optional(Status) }, {}),
--:   ended = Function({ Optional(String) }, {}),
--: }
--: FolderStates = {
--:   label = String,
--:   read = Function({ String, Heard }, { Optional(Function({}, {})) }),
--: }

local RANK = { ignored = 1, new = 2, changed = 3, conflicted = 4 } --: is(RANK, Map(String, Number))

function M.worse(a, b)
	--: is(a, Optional(Status)); is(b, Optional(Status))
	if not a then return b end
	if not b then return a end
	return (RANK[a] or 0) >= (RANK[b] or 0) and a or b
end
--: is_function(M.worse, { Optional(Status), Optional(Status) }, { Optional(Status) })

function M.first(list)
	--: is(list, List(FolderStates))
	local first = list[1]
	local own = { label = first and first.label or "", read = function(path, heard)
		for _, one in ipairs(list) do
			local stop = one.read(path, heard)
			if stop then return stop end
		end
		return nil
	end } --: is(own, FolderStates)
	return own
end
--: is_function(M.first, { List(FolderStates) }, { FolderStates })

return M
