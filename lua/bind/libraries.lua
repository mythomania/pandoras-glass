-- The libraries whose headers and claims ship with this: entries for library.lua. `root` is the directory of data/.
local kept = require("bind.kept")

--: local Entry = kept.Entry

return function(root)
	--: is(root, String)
	local c = root .. "data/c/"
	local list = {
		libc = { name = "libc", version = "musl 1.2.6",
			headers = { "dirent.h", "errno.h", "fcntl.h", "limits.h", "netinet/in.h", "netinet/tcp.h", "poll.h", "signal.h", "spawn.h", "stdio.h", "stdlib.h", "string.h", "sys/inotify.h", "sys/mman.h", "sys/prctl.h", "sys/resource.h",
				"sys/file.h", "sys/ioctl.h", "sys/socket.h", "sys/stat.h", "sys/statvfs.h", "sys/syscall.h", "sys/wait.h", "sys/xattr.h", "termios.h", "time.h", "unistd.h",
				"linux/filter.h", "linux/landlock.h", "linux/netlink.h", "linux/seccomp.h" },
			directories = { c .. "libc/ARCH/", c .. "libc/", c .. "linux/ARCH/", c .. "linux/" }, defines = { _GNU_SOURCE = "1" },
			claims = { c .. "claims/libc/man-pages.claims", c .. "claims/libc/syzkaller.claims", c .. "claims/libc/llvm.claims",
				c .. "claims/libc/vala.claims", c .. "claims/libc/looked-up.claims" },
			root = root, kept = c .. "kept/libc.ARCH",
			-- Those in bin/. No function of musl says its version.
			builds = { x86_64 = { d1656128169ecc566bb0afcbbcbda02c5ac8cd74 = "musl 1.2.6" },
				aarch64 = { a2407ccede8e47850e8ee6af52d0f8cc2effa2e0 = "musl 1.2.6" } } },
		harfbuzz = { name = "harfbuzz", version = "harfbuzz 15.2.0", headers = { "hb.h", "hb-ot.h" },
			directories = { c .. "harfbuzz/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/harfbuzz/comments.claims", c .. "claims/harfbuzz/looked-up.claims" },
			root = root, kept = c .. "kept/harfbuzz.ARCH", builds = {} },
		box2d = { name = "box2d", version = "box2d 3.2.0", headers = { "box2d.h" },
			directories = { c .. "box2d/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/box2d/checks.claims", c .. "claims/box2d/looked-up.claims" },
			root = root, kept = c .. "kept/box2d.ARCH",
			-- b2GetVersion gives a struct, which isn't a text to compare.
			builds = { x86_64 = { ["8c7d66a0914c8ee0"] = "box2d 3.2.0" }, aarch64 = { ["58239a2c61d76bf9"] = "box2d 3.2.0" } } },
		ffmpeg = { name = "ffmpeg", version = "ffmpeg 9.1", headers = { "libavformat/avformat.h", "libavcodec/avcodec.h", "libavutil/imgutils.h",
				"libavutil/pixdesc.h", "libavutil/channel_layout.h", "libavutil/mem.h", "libavutil/log.h", "libavutil/display.h",
				"libswscale/swscale.h", "libswresample/swresample.h", "comb.h" },
			directories = { c .. "ffmpeg/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/ffmpeg/looked-up.claims" },
			root = root, kept = c .. "kept/ffmpeg.ARCH", builds = {} },
		box3d = { name = "box3d", version = "box3d 0.1.0", headers = { "box3d.h" },
			directories = { c .. "box3d/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/box3d/checks.claims", c .. "claims/box3d/looked-up.claims" },
			root = root, kept = c .. "kept/box3d.ARCH",
			builds = { x86_64 = { ["748d4ec6986ac7cb"] = "box3d 0.1.0" }, aarch64 = { ["6ab1e8b80ec3b267"] = "box3d 0.1.0" } } },
		rows = { name = "rows", version = "rows 3", headers = { "rows.h" },
			directories = { c .. "rows/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/rows/looked-up.claims" },
			root = root, kept = c .. "kept/rows.ARCH", builds = {} },
		tls = { name = "tls", version = "tls 1", headers = { "tls.h" },
			directories = { c .. "tls/", c .. "libc/ARCH/", c .. "libc/" }, defines = {},
			claims = { c .. "claims/tls/looked-up.claims" },
			root = root, kept = c .. "kept/tls.ARCH", builds = {} },
	}
	--: is(list, Map(String, Entry))
	return list
end
