-- The libraries whose headers and claims ship with this: entries for library.lua. `root` is the directory of data/.
local library = require("bind.library")

--: local Entry = library.Entry

return function(root)
	--: is(root, String)
	local c = root .. "data/c/"
	local list = {
		libc = { name = "libc", version = "musl 1.2.6",
			headers = { "dirent.h", "errno.h", "fcntl.h", "poll.h", "signal.h", "stdio.h", "stdlib.h", "string.h", "sys/mman.h",
				"sys/socket.h", "sys/stat.h", "sys/un.h", "time.h", "unistd.h" },
			directories = { c .. "libc/ARCH/", c .. "libc/" }, defines = { _GNU_SOURCE = "1" },
			claims = { c .. "claims/libc/man-pages.claims", c .. "claims/libc/syzkaller.claims", c .. "claims/libc/llvm.claims",
				c .. "claims/libc/vala.claims", c .. "claims/libc/looked-up.claims" } },
		harfbuzz = { name = "harfbuzz", version = "harfbuzz 15.2.0", headers = { "hb.h", "hb-ot.h" },
			directories = { c .. "harfbuzz/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/harfbuzz/comments.claims", c .. "claims/harfbuzz/looked-up.claims" } },
	}
	--: is(list, Map(String, Entry))
	return list
end
