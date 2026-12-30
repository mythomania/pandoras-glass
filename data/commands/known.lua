-- What no description of these programs says in a form that a program can read, looked up by hand. Everything else about a
-- command comes from its own pages and its --help (lua/commands). A program that isn't here can be called all the same.
--
--   help: how it's asked about one of its commands, if not as in `git log --help`
--   lists: how it's asked for all of its commands, if its first page has only some
--   also: commands that even that leaves out
--   says: what its help should say, by command ("" for the program itself), written as help is. It counts more than what it does say
--   writes: forms for programs that commands can write and don't list as such (find_machine_readable_outputs of commands.output_reader); command: "" for all
--   zero: what it writes a zero byte for in a format (create_record_format of commands.output_reader)
--   busy: Lua patterns of what it says when it could work later, as somebody else is using the same thing
return {
	brz = { help = "help", lists = "help commands" },
	-- Its help leaves these out: @anthropic-ai/claude-agent-sdk 0.3.358, which starts it with them, resumeSessionAt in sdk.d.ts
	claude = { says = { [""] = "Options:\n  --permission-prompt-tool <tool>  who is asked; stdio: whoever started it\n  --resume-session-at <uuid>  up to this message\n" } },
	find = { zero = "\\0" },
	-- timeline.c, find_option("format","F",1): it takes a value
	fossil = { help = "help", lists = "help -a", says = { timeline = "Options:\n  -F, --format FORMAT  Entry format\n" } },
	-- git-log(1), "PRETTY FORMATS"; lockfile.c, unable_to_lock_message
	git = { zero = "%x00", busy = { "Unable to create '.-%.lock': File exists" } },
	-- `hg help templating` and `hg help -v`: -T json is for all commands with a template. lock.py, "waiting for lock"
	hg = { writes = { { command = "", form = "json", words = { "--template", "json" }, from = "--template" } }, busy = { "waiting for lock on", "timed out waiting for lock" } },
	-- `jj help -k templates`: json(value) exists for commits and the like
	jj = { writes = { { command = "log", form = "json", words = { "--no-graph", "--template", "json(self) ++ \"\\n\"" }, from = "--template" } } },
	sl = { help = "help", lists = "help commands", also = { "init" }, writes = { { command = "", form = "json", words = { "--template", "json" }, from = "--template" } } },
	-- mkfs.fat(8). Its help has only one space between this option and what it does
	["mkfs.fat"] = { says = { [""] = "Options:\n  --offset=NUMBER  Write at a specific sector\n" } },
	-- svn_error_codes.h, SVN_ERR_WC_LOCKED
	-- src/github.com/oniony/TMSU/cli: these take a value, which its help doesn't show
	tmsu = { help = "help", lists = "help --list", says = {
		[""] = "Options:\n  -D, --database FILE  use the specified database\n  --color WHEN  colorize the output\n",
		files = "Options:\n  -p, --path PATH  list only items under PATH\n  -s, --sort ORDER  sort output\n",
		tag = "Options:\n  -t, --tags TAGS  the set of tags to apply\n  -f, --from SOURCE  copy tags from the SOURCE file\n  -w, --where QUERY  tags files matching QUERY\n",
		tags = "Options:\n  -n, --name WHEN  when to print the file/value name\n",
		untag = "Options:\n  -t, --tags TAGS  the set of tags to remove\n",
		repair = "Options:\n  -p, --path PATH  limit repair to files in database under path\n",
	} },
	svn = { help = "help", busy = { "E155004" } },
	-- The pages of its newer commands begin with one that is about "nix". These are of nix3-profile-*(1), nix3-store-*(1) and nix3-path-info(1).
	nix = { says = {
		["profile add"] = "Options:\n  --profile PATH  Profile\n",
		["profile remove"] = "Options:\n  --profile PATH  Profile\n",
		["profile upgrade"] = "Options:\n  --profile PATH  Profile\n  --all  All\n",
		["profile list"] = "Options:\n  --profile PATH  Profile\n  --json  JSON\n",
		["profile history"] = "Options:\n  --profile PATH  Profile\n",
		["profile rollback"] = "Options:\n  --profile PATH  Profile\n  --to NUMBER  Version\n",
		["store cat"] = "Options:\n  --help  Help\n",
		["store diff-closures"] = "Options:\n  --help  Help\n",
	} },
	-- nix-env(1), "Operations"
	["nix-env"] = { says = { [""] = "Options:\n  --profile PATH  Profile\n  --set PACKAGE  Set\n  --list-generations  List\n  --switch-generation NUMBER  Switch\n" } },
}
