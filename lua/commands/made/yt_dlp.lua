-- Made by lua/commands/from_manuals/write_lua.lua from yt-dlp.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfYtDlp = { is = "yt-dlp", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfYtDlp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfYtDlp)
		return { is = "yt-dlp", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfYtDlp))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("yt-dlp", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfYtDlp)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ words.checked_text(value) }, {})
	end
	function command.help()
		--: returns(OfYtDlp)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfYtDlp)
		return made({ "--version" }, {})
	end
	function command.update()
		--: returns(OfYtDlp)
		return made({ "--update" }, {})
	end
	function command.no_update()
		--: returns(OfYtDlp)
		return made({ "--no-update" }, {})
	end
	function command.update_to(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--update-to", words.checked_text(value) }, {  })
	end
	function command.ignore_errors()
		--: returns(OfYtDlp)
		return made({ "--ignore-errors" }, {})
	end
	function command.no_abort_on_error()
		--: returns(OfYtDlp)
		return made({ "--no-abort-on-error" }, {})
	end
	function command.abort_on_error()
		--: returns(OfYtDlp)
		return made({ "--abort-on-error" }, {})
	end
	function command.list_extractors()
		--: returns(OfYtDlp)
		return made({ "--list-extractors" }, {})
	end
	function command.extractor_descriptions()
		--: returns(OfYtDlp)
		return made({ "--extractor-descriptions" }, {})
	end
	function command.use_extractors(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--use-extractors", words.checked_text(value) }, {  })
	end
	function command.default_search(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--default-search", words.checked_text(value) }, {  })
	end
	function command.ignore_config()
		--: returns(OfYtDlp)
		return made({ "--ignore-config" }, {})
	end
	function command.no_config_locations()
		--: returns(OfYtDlp)
		return made({ "--no-config-locations" }, {})
	end
	function command.config_locations(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--config-locations", value.path }, { value })
	end
	function command.plugin_dirs(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--plugin-dirs", value.path }, { value })
	end
	function command.no_plugin_dirs()
		--: returns(OfYtDlp)
		return made({ "--no-plugin-dirs" }, {})
	end
	function command.js_runtimes(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--js-runtimes", words.checked_text(value) }, {  })
	end
	function command.no_js_runtimes()
		--: returns(OfYtDlp)
		return made({ "--no-js-runtimes" }, {})
	end
	function command.remote_components(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--remote-components", words.checked_text(value) }, {  })
	end
	function command.no_remote_components()
		--: returns(OfYtDlp)
		return made({ "--no-remote-components" }, {})
	end
	function command.flat_playlist()
		--: returns(OfYtDlp)
		return made({ "--flat-playlist" }, {})
	end
	function command.no_flat_playlist()
		--: returns(OfYtDlp)
		return made({ "--no-flat-playlist" }, {})
	end
	function command.live_from_start()
		--: returns(OfYtDlp)
		return made({ "--live-from-start" }, {})
	end
	function command.no_live_from_start()
		--: returns(OfYtDlp)
		return made({ "--no-live-from-start" }, {})
	end
	function command.wait_for_video(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--wait-for-video", words.checked_text(value) }, {  })
	end
	function command.no_wait_for_video()
		--: returns(OfYtDlp)
		return made({ "--no-wait-for-video" }, {})
	end
	function command.mark_watched()
		--: returns(OfYtDlp)
		return made({ "--mark-watched" }, {})
	end
	function command.no_mark_watched()
		--: returns(OfYtDlp)
		return made({ "--no-mark-watched" }, {})
	end
	function command.color(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--color", words.checked_text(value) }, {  })
	end
	function command.compat_options(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--compat-options", words.checked_text(value) }, {  })
	end
	function command.alias(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfYtDlp)
		return made({ "--alias", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.preset_alias(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--preset-alias", words.checked_text(value) }, {  })
	end
	function command.proxy(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--proxy", words.checked_text(value) }, {  })
	end
	function command.socket_timeout(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--socket-timeout", words.checked_text(value) }, {  })
	end
	function command.source_address(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--source-address", words.checked_text(value) }, {  })
	end
	function command.impersonate(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--impersonate", words.checked_text(value) }, {  })
	end
	function command.list_impersonate_targets()
		--: returns(OfYtDlp)
		return made({ "--list-impersonate-targets" }, {})
	end
	function command.force_ipv4()
		--: returns(OfYtDlp)
		return made({ "--force-ipv4" }, {})
	end
	function command.force_ipv6()
		--: returns(OfYtDlp)
		return made({ "--force-ipv6" }, {})
	end
	function command.enable_file_urls()
		--: returns(OfYtDlp)
		return made({ "--enable-file-urls" }, {})
	end
	function command.geo_verification_proxy(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--geo-verification-proxy", words.checked_text(value) }, {  })
	end
	function command.xff(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--xff", words.checked_text(value) }, {  })
	end
	function command.playlist_items(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--playlist-items", words.checked_text(value) }, {  })
	end
	function command.min_filesize(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--min-filesize", words.checked_text(value) }, {  })
	end
	function command.max_filesize(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--max-filesize", words.checked_text(value) }, {  })
	end
	function command.date(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--date", words.checked_text(value) }, {  })
	end
	function command.datebefore(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--datebefore", words.checked_text(value) }, {  })
	end
	function command.dateafter(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--dateafter", words.checked_text(value) }, {  })
	end
	function command.match_filters(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--match-filters", words.checked_text(value) }, {  })
	end
	function command.no_match_filters()
		--: returns(OfYtDlp)
		return made({ "--no-match-filters" }, {})
	end
	function command.break_match_filters(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--break-match-filters", words.checked_text(value) }, {  })
	end
	function command.no_break_match_filters()
		--: returns(OfYtDlp)
		return made({ "--no-break-match-filters" }, {})
	end
	function command.no_playlist()
		--: returns(OfYtDlp)
		return made({ "--no-playlist" }, {})
	end
	function command.yes_playlist()
		--: returns(OfYtDlp)
		return made({ "--yes-playlist" }, {})
	end
	function command.age_limit(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--age-limit", words.checked_text(value) }, {  })
	end
	function command.download_archive(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--download-archive", value.path }, { value })
	end
	function command.no_download_archive()
		--: returns(OfYtDlp)
		return made({ "--no-download-archive" }, {})
	end
	function command.max_downloads(value)
		--: is(value, Number)
		--: returns(OfYtDlp)
		return made({ "--max-downloads", words.text_from_number(value) }, {  })
	end
	function command.break_on_existing()
		--: returns(OfYtDlp)
		return made({ "--break-on-existing" }, {})
	end
	function command.no_break_on_existing()
		--: returns(OfYtDlp)
		return made({ "--no-break-on-existing" }, {})
	end
	function command.break_per_input()
		--: returns(OfYtDlp)
		return made({ "--break-per-input" }, {})
	end
	function command.no_break_per_input()
		--: returns(OfYtDlp)
		return made({ "--no-break-per-input" }, {})
	end
	function command.skip_playlist_after_errors(value)
		--: is(value, Number)
		--: returns(OfYtDlp)
		return made({ "--skip-playlist-after-errors", words.text_from_number(value) }, {  })
	end
	function command.concurrent_fragments(value)
		--: is(value, Number)
		--: returns(OfYtDlp)
		return made({ "--concurrent-fragments", words.text_from_number(value) }, {  })
	end
	function command.limit_rate(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--limit-rate", words.checked_text(value) }, {  })
	end
	function command.throttled_rate(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--throttled-rate", words.checked_text(value) }, {  })
	end
	function command.retries(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--retries", words.checked_text(value) }, {  })
	end
	function command.file_access_retries(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--file-access-retries", words.checked_text(value) }, {  })
	end
	function command.fragment_retries(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--fragment-retries", words.checked_text(value) }, {  })
	end
	function command.retry_sleep(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--retry-sleep", words.checked_text(value) }, {  })
	end
	function command.skip_unavailable_fragments()
		--: returns(OfYtDlp)
		return made({ "--skip-unavailable-fragments" }, {})
	end
	function command.abort_on_unavailable_fragments()
		--: returns(OfYtDlp)
		return made({ "--abort-on-unavailable-fragments" }, {})
	end
	function command.keep_fragments()
		--: returns(OfYtDlp)
		return made({ "--keep-fragments" }, {})
	end
	function command.no_keep_fragments()
		--: returns(OfYtDlp)
		return made({ "--no-keep-fragments" }, {})
	end
	function command.buffer_size(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--buffer-size", words.checked_text(value) }, {  })
	end
	function command.resize_buffer()
		--: returns(OfYtDlp)
		return made({ "--resize-buffer" }, {})
	end
	function command.no_resize_buffer()
		--: returns(OfYtDlp)
		return made({ "--no-resize-buffer" }, {})
	end
	function command.http_chunk_size(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--http-chunk-size", words.checked_text(value) }, {  })
	end
	function command.playlist_random()
		--: returns(OfYtDlp)
		return made({ "--playlist-random" }, {})
	end
	function command.lazy_playlist()
		--: returns(OfYtDlp)
		return made({ "--lazy-playlist" }, {})
	end
	function command.playlist_random_(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--playlist-random", words.checked_text(value) }, {  })
	end
	function command.playlist_reverse()
		--: returns(OfYtDlp)
		return made({ "--playlist-reverse" }, {})
	end
	function command.no_lazy_playlist()
		--: returns(OfYtDlp)
		return made({ "--no-lazy-playlist" }, {})
	end
	function command.hls_use_mpegts()
		--: returns(OfYtDlp)
		return made({ "--hls-use-mpegts" }, {})
	end
	function command.no_hls_use_mpegts()
		--: returns(OfYtDlp)
		return made({ "--no-hls-use-mpegts" }, {})
	end
	function command.download_sections(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--download-sections", words.checked_text(value) }, {  })
	end
	function command.downloader(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--downloader", words.checked_text(value) }, {  })
	end
	function command.downloader_(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--downloader", words.checked_text(value) }, {  })
	end
	function command.downloader__()
		--: returns(OfYtDlp)
		return made({ "--downloader" }, {})
	end
	function command.downloader_args(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--downloader-args", words.checked_text(value) }, {  })
	end
	function command.batch_file(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--batch-file", value.path }, { value })
	end
	function command.no_batch_file()
		--: returns(OfYtDlp)
		return made({ "--no-batch-file" }, {})
	end
	function command.paths(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--paths", words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.output_na_placeholder(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--output-na-placeholder", words.checked_text(value) }, {  })
	end
	function command.restrict_filenames()
		--: returns(OfYtDlp)
		return made({ "--restrict-filenames" }, {})
	end
	function command.no_restrict_filenames()
		--: returns(OfYtDlp)
		return made({ "--no-restrict-filenames" }, {})
	end
	function command.windows_filenames()
		--: returns(OfYtDlp)
		return made({ "--windows-filenames" }, {})
	end
	function command.no_windows_filenames()
		--: returns(OfYtDlp)
		return made({ "--no-windows-filenames" }, {})
	end
	function command.trim_filenames(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--trim-filenames", words.checked_text(value) }, {  })
	end
	function command.no_overwrites()
		--: returns(OfYtDlp)
		return made({ "--no-overwrites" }, {})
	end
	function command.force_overwrites()
		--: returns(OfYtDlp)
		return made({ "--force-overwrites" }, {})
	end
	function command.no_force_overwrites()
		--: returns(OfYtDlp)
		return made({ "--no-force-overwrites" }, {})
	end
	function command.continue()
		--: returns(OfYtDlp)
		return made({ "--continue" }, {})
	end
	function command.no_continue()
		--: returns(OfYtDlp)
		return made({ "--no-continue" }, {})
	end
	function command.part()
		--: returns(OfYtDlp)
		return made({ "--part" }, {})
	end
	function command.no_part()
		--: returns(OfYtDlp)
		return made({ "--no-part" }, {})
	end
	function command.mtime()
		--: returns(OfYtDlp)
		return made({ "--mtime" }, {})
	end
	function command.no_mtime()
		--: returns(OfYtDlp)
		return made({ "--no-mtime" }, {})
	end
	function command.write_description()
		--: returns(OfYtDlp)
		return made({ "--write-description" }, {})
	end
	function command.no_write_description()
		--: returns(OfYtDlp)
		return made({ "--no-write-description" }, {})
	end
	function command.write_info_json()
		--: returns(OfYtDlp)
		return made({ "--write-info-json" }, {})
	end
	function command.no_write_info_json()
		--: returns(OfYtDlp)
		return made({ "--no-write-info-json" }, {})
	end
	function command.write_playlist_metafiles()
		--: returns(OfYtDlp)
		return made({ "--write-playlist-metafiles" }, {})
	end
	function command.no_write_playlist_metafiles()
		--: returns(OfYtDlp)
		return made({ "--no-write-playlist-metafiles" }, {})
	end
	function command.write_info_json_()
		--: returns(OfYtDlp)
		return made({ "--write-info-json" }, {})
	end
	function command.write_description_(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--write-description", words.checked_text(value) }, {  })
	end
	function command.clean_info_json()
		--: returns(OfYtDlp)
		return made({ "--clean-info-json" }, {})
	end
	function command.no_clean_info_json()
		--: returns(OfYtDlp)
		return made({ "--no-clean-info-json" }, {})
	end
	function command.write_comments()
		--: returns(OfYtDlp)
		return made({ "--write-comments" }, {})
	end
	function command.no_write_comments()
		--: returns(OfYtDlp)
		return made({ "--no-write-comments" }, {})
	end
	function command.load_info_json(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--load-info-json", value.path }, { value })
	end
	function command.cookies(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--cookies", value.path }, { value })
	end
	function command.no_cookies()
		--: returns(OfYtDlp)
		return made({ "--no-cookies" }, {})
	end
	function command.cookies_from_browser(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--cookies-from-browser", words.checked_text(value) }, {  })
	end
	function command.no_cookies_from_browser()
		--: returns(OfYtDlp)
		return made({ "--no-cookies-from-browser" }, {})
	end
	function command.cache_dir(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--cache-dir", value.path }, { value })
	end
	function command.no_cache_dir()
		--: returns(OfYtDlp)
		return made({ "--no-cache-dir" }, {})
	end
	function command.rm_cache_dir()
		--: returns(OfYtDlp)
		return made({ "--rm-cache-dir" }, {})
	end
	function command.write_thumbnail()
		--: returns(OfYtDlp)
		return made({ "--write-thumbnail" }, {})
	end
	function command.no_write_thumbnail()
		--: returns(OfYtDlp)
		return made({ "--no-write-thumbnail" }, {})
	end
	function command.write_all_thumbnails()
		--: returns(OfYtDlp)
		return made({ "--write-all-thumbnails" }, {})
	end
	function command.list_thumbnails()
		--: returns(OfYtDlp)
		return made({ "--list-thumbnails" }, {})
	end
	function command.write_link()
		--: returns(OfYtDlp)
		return made({ "--write-link" }, {})
	end
	function command.write_url_link()
		--: returns(OfYtDlp)
		return made({ "--write-url-link" }, {})
	end
	function command.write_webloc_link()
		--: returns(OfYtDlp)
		return made({ "--write-webloc-link" }, {})
	end
	function command.write_desktop_link()
		--: returns(OfYtDlp)
		return made({ "--write-desktop-link" }, {})
	end
	function command.quiet()
		--: returns(OfYtDlp)
		return made({ "--quiet" }, {})
	end
	function command.no_quiet()
		--: returns(OfYtDlp)
		return made({ "--no-quiet" }, {})
	end
	function command.no_warnings()
		--: returns(OfYtDlp)
		return made({ "--no-warnings" }, {})
	end
	function command.simulate()
		--: returns(OfYtDlp)
		return made({ "--simulate" }, {})
	end
	function command.no_simulate()
		--: returns(OfYtDlp)
		return made({ "--no-simulate" }, {})
	end
	function command.ignore_no_formats_error()
		--: returns(OfYtDlp)
		return made({ "--ignore-no-formats-error" }, {})
	end
	function command.no_ignore_no_formats_error()
		--: returns(OfYtDlp)
		return made({ "--no-ignore-no-formats-error" }, {})
	end
	function command.skip_download()
		--: returns(OfYtDlp)
		return made({ "--skip-download" }, {})
	end
	function command.print(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--print", words.checked_text(value) }, {  })
	end
	function command.use_postprocessor(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--use-postprocessor", words.checked_text(value) }, {  })
	end
	function command.print_to_file(value, value_2)
		--: is(value, String); is(value_2, Place)
		--: returns(OfYtDlp)
		return made({ "--print-to-file", words.checked_text(value), value_2.path }, { value_2 })
	end
	function command.dump_json()
		--: returns(OfYtDlp)
		return made({ "--dump-json" }, {})
	end
	function command.dump_single_json()
		--: returns(OfYtDlp)
		return made({ "--dump-single-json" }, {})
	end
	function command.force_write_archive()
		--: returns(OfYtDlp)
		return made({ "--force-write-archive" }, {})
	end
	function command.newline()
		--: returns(OfYtDlp)
		return made({ "--newline" }, {})
	end
	function command.no_progress()
		--: returns(OfYtDlp)
		return made({ "--no-progress" }, {})
	end
	function command.progress()
		--: returns(OfYtDlp)
		return made({ "--progress" }, {})
	end
	function command.console_title()
		--: returns(OfYtDlp)
		return made({ "--console-title" }, {})
	end
	function command.progress_template(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--progress-template", words.checked_text(value) }, {  })
	end
	function command.console_title_()
		--: returns(OfYtDlp)
		return made({ "--console-title" }, {})
	end
	function command.progress_template_()
		--: returns(OfYtDlp)
		return made({ "--progress-template" }, {})
	end
	function command.progress_delta(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--progress-delta", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfYtDlp)
		return made({ "--verbose" }, {})
	end
	function command.dump_pages()
		--: returns(OfYtDlp)
		return made({ "--dump-pages" }, {})
	end
	function command.write_pages()
		--: returns(OfYtDlp)
		return made({ "--write-pages" }, {})
	end
	function command.print_traffic()
		--: returns(OfYtDlp)
		return made({ "--print-traffic" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--encoding", words.checked_text(value) }, {  })
	end
	function command.legacy_server_connect()
		--: returns(OfYtDlp)
		return made({ "--legacy-server-connect" }, {})
	end
	function command.no_check_certificates()
		--: returns(OfYtDlp)
		return made({ "--no-check-certificates" }, {})
	end
	function command.prefer_insecure()
		--: returns(OfYtDlp)
		return made({ "--prefer-insecure" }, {})
	end
	function command.add_headers(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--add-headers", words.checked_text(value) }, {  })
	end
	function command.bidi_workaround()
		--: returns(OfYtDlp)
		return made({ "--bidi-workaround" }, {})
	end
	function command.sleep_requests(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sleep-requests", words.checked_text(value) }, {  })
	end
	function command.sleep_interval(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sleep-interval", words.checked_text(value) }, {  })
	end
	function command.max_sleep_interval(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--max-sleep-interval", words.checked_text(value) }, {  })
	end
	function command.sleep_subtitles(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sleep-subtitles", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	function command.format_sort(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--format-sort", words.checked_text(value) }, {  })
	end
	function command.format_sort_reset()
		--: returns(OfYtDlp)
		return made({ "--format-sort-reset" }, {})
	end
	function command.format_sort_force()
		--: returns(OfYtDlp)
		return made({ "--format-sort-force" }, {})
	end
	function command.no_format_sort_force()
		--: returns(OfYtDlp)
		return made({ "--no-format-sort-force" }, {})
	end
	function command.video_multistreams()
		--: returns(OfYtDlp)
		return made({ "--video-multistreams" }, {})
	end
	function command.no_video_multistreams()
		--: returns(OfYtDlp)
		return made({ "--no-video-multistreams" }, {})
	end
	function command.audio_multistreams()
		--: returns(OfYtDlp)
		return made({ "--audio-multistreams" }, {})
	end
	function command.no_audio_multistreams()
		--: returns(OfYtDlp)
		return made({ "--no-audio-multistreams" }, {})
	end
	function command.prefer_free_formats()
		--: returns(OfYtDlp)
		return made({ "--prefer-free-formats" }, {})
	end
	function command.no_prefer_free_formats()
		--: returns(OfYtDlp)
		return made({ "--no-prefer-free-formats" }, {})
	end
	function command.check_formats()
		--: returns(OfYtDlp)
		return made({ "--check-formats" }, {})
	end
	function command.check_all_formats()
		--: returns(OfYtDlp)
		return made({ "--check-all-formats" }, {})
	end
	function command.no_check_formats()
		--: returns(OfYtDlp)
		return made({ "--no-check-formats" }, {})
	end
	function command.list_formats()
		--: returns(OfYtDlp)
		return made({ "--list-formats" }, {})
	end
	function command.merge_output_format(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--merge-output-format", words.checked_text(value) }, {  })
	end
	function command.write_subs()
		--: returns(OfYtDlp)
		return made({ "--write-subs" }, {})
	end
	function command.no_write_subs()
		--: returns(OfYtDlp)
		return made({ "--no-write-subs" }, {})
	end
	function command.write_auto_subs()
		--: returns(OfYtDlp)
		return made({ "--write-auto-subs" }, {})
	end
	function command.no_write_auto_subs()
		--: returns(OfYtDlp)
		return made({ "--no-write-auto-subs" }, {})
	end
	function command.list_subs()
		--: returns(OfYtDlp)
		return made({ "--list-subs" }, {})
	end
	function command.sub_format(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sub-format", words.checked_text(value) }, {  })
	end
	function command.sub_langs(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sub-langs", words.checked_text(value) }, {  })
	end
	function command.username(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--username", words.checked_text(value) }, {  })
	end
	function command.password(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--password", words.checked_text(value) }, {  })
	end
	function command.twofactor(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--twofactor", words.checked_text(value) }, {  })
	end
	function command.netrc()
		--: returns(OfYtDlp)
		return made({ "--netrc" }, {})
	end
	function command.netrc_location(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--netrc-location", value.path }, { value })
	end
	function command.netrc_cmd(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--netrc-cmd", words.checked_text(value) }, {  })
	end
	function command.video_password(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--video-password", words.checked_text(value) }, {  })
	end
	function command.ap_mso(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--ap-mso", words.checked_text(value) }, {  })
	end
	function command.ap_username(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--ap-username", words.checked_text(value) }, {  })
	end
	function command.ap_password(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--ap-password", words.checked_text(value) }, {  })
	end
	function command.ap_list_mso()
		--: returns(OfYtDlp)
		return made({ "--ap-list-mso" }, {})
	end
	function command.client_certificate(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--client-certificate", words.checked_text(value) }, {  })
	end
	function command.client_certificate_key(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--client-certificate-key", words.checked_text(value) }, {  })
	end
	function command.client_certificate_password(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--client-certificate-password", words.checked_text(value) }, {  })
	end
	function command.extract_audio()
		--: returns(OfYtDlp)
		return made({ "--extract-audio" }, {})
	end
	function command.audio_format(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--audio-format", words.checked_text(value) }, {  })
	end
	function command.audio_quality(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--audio-quality", words.checked_text(value) }, {  })
	end
	function command.remux_video(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--remux-video", words.checked_text(value) }, {  })
	end
	function command.recode_video(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--recode-video", words.checked_text(value) }, {  })
	end
	function command.postprocessor_args(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--postprocessor-args", words.checked_text(value) }, {  })
	end
	function command.keep_video()
		--: returns(OfYtDlp)
		return made({ "--keep-video" }, {})
	end
	function command.no_keep_video()
		--: returns(OfYtDlp)
		return made({ "--no-keep-video" }, {})
	end
	function command.post_overwrites()
		--: returns(OfYtDlp)
		return made({ "--post-overwrites" }, {})
	end
	function command.no_post_overwrites()
		--: returns(OfYtDlp)
		return made({ "--no-post-overwrites" }, {})
	end
	function command.embed_subs()
		--: returns(OfYtDlp)
		return made({ "--embed-subs" }, {})
	end
	function command.no_embed_subs()
		--: returns(OfYtDlp)
		return made({ "--no-embed-subs" }, {})
	end
	function command.embed_thumbnail()
		--: returns(OfYtDlp)
		return made({ "--embed-thumbnail" }, {})
	end
	function command.no_embed_thumbnail()
		--: returns(OfYtDlp)
		return made({ "--no-embed-thumbnail" }, {})
	end
	function command.embed_metadata()
		--: returns(OfYtDlp)
		return made({ "--embed-metadata" }, {})
	end
	function command.no_embed_chapters()
		--: returns(OfYtDlp)
		return made({ "--no-embed-chapters" }, {})
	end
	function command.no_embed_info_json(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--no-embed-info-json", words.checked_text(value) }, {  })
	end
	function command.no_embed_metadata()
		--: returns(OfYtDlp)
		return made({ "--no-embed-metadata" }, {})
	end
	function command.embed_chapters()
		--: returns(OfYtDlp)
		return made({ "--embed-chapters" }, {})
	end
	function command.no_embed_chapters_()
		--: returns(OfYtDlp)
		return made({ "--no-embed-chapters" }, {})
	end
	function command.embed_info_json()
		--: returns(OfYtDlp)
		return made({ "--embed-info-json" }, {})
	end
	function command.no_embed_info_json_()
		--: returns(OfYtDlp)
		return made({ "--no-embed-info-json" }, {})
	end
	function command.parse_metadata(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--parse-metadata", words.checked_text(value) }, {  })
	end
	function command.replace_in_metadata(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfYtDlp)
		return made({ "--replace-in-metadata", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.xattrs()
		--: returns(OfYtDlp)
		return made({ "--xattrs" }, {})
	end
	function command.concat_playlist(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--concat-playlist", words.checked_text(value) }, {  })
	end
	function command.fixup(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--fixup", words.checked_text(value) }, {  })
	end
	function command.ffmpeg_location(value)
		--: is(value, Place)
		--: returns(OfYtDlp)
		return made({ "--ffmpeg-location", value.path }, { value })
	end
	function command.exec(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--exec", words.checked_text(value) }, {  })
	end
	function command.no_exec()
		--: returns(OfYtDlp)
		return made({ "--no-exec" }, {})
	end
	function command.convert_subs(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--convert-subs", words.checked_text(value) }, {  })
	end
	function command.convert_thumbnails(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--convert-thumbnails", words.checked_text(value) }, {  })
	end
	function command.split_chapters()
		--: returns(OfYtDlp)
		return made({ "--split-chapters" }, {})
	end
	function command.no_split_chapters()
		--: returns(OfYtDlp)
		return made({ "--no-split-chapters" }, {})
	end
	function command.remove_chapters(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--remove-chapters", words.checked_text(value) }, {  })
	end
	function command.no_remove_chapters()
		--: returns(OfYtDlp)
		return made({ "--no-remove-chapters" }, {})
	end
	function command.force_keyframes_at_cuts()
		--: returns(OfYtDlp)
		return made({ "--force-keyframes-at-cuts" }, {})
	end
	function command.no_force_keyframes_at_cuts()
		--: returns(OfYtDlp)
		return made({ "--no-force-keyframes-at-cuts" }, {})
	end
	function command.sponsorblock_mark(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sponsorblock-mark", words.checked_text(value) }, {  })
	end
	function command.sponsorblock_remove(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sponsorblock-remove", words.checked_text(value) }, {  })
	end
	function command.sponsorblock_chapter_title(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sponsorblock-chapter-title", words.checked_text(value) }, {  })
	end
	function command.no_sponsorblock()
		--: returns(OfYtDlp)
		return made({ "--no-sponsorblock" }, {})
	end
	function command.sponsorblock_api(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--sponsorblock-api", words.checked_text(value) }, {  })
	end
	function command.extractor_retries(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--extractor-retries", words.checked_text(value) }, {  })
	end
	function command.allow_dynamic_mpd()
		--: returns(OfYtDlp)
		return made({ "--allow-dynamic-mpd" }, {})
	end
	function command.ignore_dynamic_mpd()
		--: returns(OfYtDlp)
		return made({ "--ignore-dynamic-mpd" }, {})
	end
	function command.hls_split_discontinuity()
		--: returns(OfYtDlp)
		return made({ "--hls-split-discontinuity" }, {})
	end
	function command.no_hls_split_discontinuity()
		--: returns(OfYtDlp)
		return made({ "--no-hls-split-discontinuity" }, {})
	end
	function command.extractor_args(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--extractor-args", words.checked_text(value) }, {  })
	end
	function command.audio_format_(value)
		--: is(value, String)
		--: returns(OfYtDlp)
		return made({ "--audio-format", words.checked_text(value) }, {  })
	end
	M.itself = command
end

return M
