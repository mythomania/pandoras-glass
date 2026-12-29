-- Made by lua/commands/from_manuals/typed.lua from yt-dlp.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfYtDlp = { is = "yt-dlp", words = List(String), places = List(Place) }
--: extends(OfYtDlp, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "yt-dlp", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfYtDlp })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("yt-dlp", {  }, list)
	 end
	--: is_function(command.call, { List(OfYtDlp) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfYtDlp })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfYtDlp })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfYtDlp })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfYtDlp })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfYtDlp })
	function command.update() return made({ "--update" }, {}) end
	--: is_function(command.update, {  }, { OfYtDlp })
	function command.no_update() return made({ "--no-update" }, {}) end
	--: is_function(command.no_update, {  }, { OfYtDlp })
	function command.update_to(value) return made({ "--update-to", words.text(value) }, {  }) end
	--: is_function(command.update_to, { String }, { OfYtDlp })
	function command.ignore_errors() return made({ "--ignore-errors" }, {}) end
	--: is_function(command.ignore_errors, {  }, { OfYtDlp })
	function command.no_abort_on_error() return made({ "--no-abort-on-error" }, {}) end
	--: is_function(command.no_abort_on_error, {  }, { OfYtDlp })
	function command.abort_on_error() return made({ "--abort-on-error" }, {}) end
	--: is_function(command.abort_on_error, {  }, { OfYtDlp })
	function command.list_extractors() return made({ "--list-extractors" }, {}) end
	--: is_function(command.list_extractors, {  }, { OfYtDlp })
	function command.extractor_descriptions() return made({ "--extractor-descriptions" }, {}) end
	--: is_function(command.extractor_descriptions, {  }, { OfYtDlp })
	function command.use_extractors(value) return made({ "--use-extractors", words.text(value) }, {  }) end
	--: is_function(command.use_extractors, { String }, { OfYtDlp })
	function command.default_search(value) return made({ "--default-search", words.text(value) }, {  }) end
	--: is_function(command.default_search, { String }, { OfYtDlp })
	function command.ignore_config() return made({ "--ignore-config" }, {}) end
	--: is_function(command.ignore_config, {  }, { OfYtDlp })
	function command.no_config_locations() return made({ "--no-config-locations" }, {}) end
	--: is_function(command.no_config_locations, {  }, { OfYtDlp })
	function command.config_locations(value) return made({ "--config-locations", value.path }, { value }) end
	--: is_function(command.config_locations, { Place }, { OfYtDlp })
	function command.plugin_dirs(value) return made({ "--plugin-dirs", value.path }, { value }) end
	--: is_function(command.plugin_dirs, { Place }, { OfYtDlp })
	function command.no_plugin_dirs() return made({ "--no-plugin-dirs" }, {}) end
	--: is_function(command.no_plugin_dirs, {  }, { OfYtDlp })
	function command.js_runtimes(value) return made({ "--js-runtimes", words.text(value) }, {  }) end
	--: is_function(command.js_runtimes, { String }, { OfYtDlp })
	function command.no_js_runtimes() return made({ "--no-js-runtimes" }, {}) end
	--: is_function(command.no_js_runtimes, {  }, { OfYtDlp })
	function command.remote_components(value) return made({ "--remote-components", words.text(value) }, {  }) end
	--: is_function(command.remote_components, { String }, { OfYtDlp })
	function command.no_remote_components() return made({ "--no-remote-components" }, {}) end
	--: is_function(command.no_remote_components, {  }, { OfYtDlp })
	function command.flat_playlist() return made({ "--flat-playlist" }, {}) end
	--: is_function(command.flat_playlist, {  }, { OfYtDlp })
	function command.no_flat_playlist() return made({ "--no-flat-playlist" }, {}) end
	--: is_function(command.no_flat_playlist, {  }, { OfYtDlp })
	function command.live_from_start() return made({ "--live-from-start" }, {}) end
	--: is_function(command.live_from_start, {  }, { OfYtDlp })
	function command.no_live_from_start() return made({ "--no-live-from-start" }, {}) end
	--: is_function(command.no_live_from_start, {  }, { OfYtDlp })
	function command.wait_for_video(value) return made({ "--wait-for-video", words.text(value) }, {  }) end
	--: is_function(command.wait_for_video, { String }, { OfYtDlp })
	function command.no_wait_for_video() return made({ "--no-wait-for-video" }, {}) end
	--: is_function(command.no_wait_for_video, {  }, { OfYtDlp })
	function command.mark_watched() return made({ "--mark-watched" }, {}) end
	--: is_function(command.mark_watched, {  }, { OfYtDlp })
	function command.no_mark_watched() return made({ "--no-mark-watched" }, {}) end
	--: is_function(command.no_mark_watched, {  }, { OfYtDlp })
	function command.color(value) return made({ "--color", words.text(value) }, {  }) end
	--: is_function(command.color, { String }, { OfYtDlp })
	function command.compat_options(value) return made({ "--compat-options", words.text(value) }, {  }) end
	--: is_function(command.compat_options, { String }, { OfYtDlp })
	function command.alias(value, value_2) return made({ "--alias", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.alias, { String, String }, { OfYtDlp })
	function command.preset_alias(value) return made({ "--preset-alias", words.text(value) }, {  }) end
	--: is_function(command.preset_alias, { String }, { OfYtDlp })
	function command.proxy(value) return made({ "--proxy", words.text(value) }, {  }) end
	--: is_function(command.proxy, { String }, { OfYtDlp })
	function command.socket_timeout(value) return made({ "--socket-timeout", words.text(value) }, {  }) end
	--: is_function(command.socket_timeout, { String }, { OfYtDlp })
	function command.source_address(value) return made({ "--source-address", words.text(value) }, {  }) end
	--: is_function(command.source_address, { String }, { OfYtDlp })
	function command.impersonate(value) return made({ "--impersonate", words.text(value) }, {  }) end
	--: is_function(command.impersonate, { String }, { OfYtDlp })
	function command.list_impersonate_targets() return made({ "--list-impersonate-targets" }, {}) end
	--: is_function(command.list_impersonate_targets, {  }, { OfYtDlp })
	function command.force_ipv4() return made({ "--force-ipv4" }, {}) end
	--: is_function(command.force_ipv4, {  }, { OfYtDlp })
	function command.force_ipv6() return made({ "--force-ipv6" }, {}) end
	--: is_function(command.force_ipv6, {  }, { OfYtDlp })
	function command.enable_file_urls() return made({ "--enable-file-urls" }, {}) end
	--: is_function(command.enable_file_urls, {  }, { OfYtDlp })
	function command.geo_verification_proxy(value) return made({ "--geo-verification-proxy", words.text(value) }, {  }) end
	--: is_function(command.geo_verification_proxy, { String }, { OfYtDlp })
	function command.xff(value) return made({ "--xff", words.text(value) }, {  }) end
	--: is_function(command.xff, { String }, { OfYtDlp })
	function command.playlist_items(value) return made({ "--playlist-items", words.text(value) }, {  }) end
	--: is_function(command.playlist_items, { String }, { OfYtDlp })
	function command.min_filesize(value) return made({ "--min-filesize", words.text(value) }, {  }) end
	--: is_function(command.min_filesize, { String }, { OfYtDlp })
	function command.max_filesize(value) return made({ "--max-filesize", words.text(value) }, {  }) end
	--: is_function(command.max_filesize, { String }, { OfYtDlp })
	function command.date(value) return made({ "--date", words.text(value) }, {  }) end
	--: is_function(command.date, { String }, { OfYtDlp })
	function command.datebefore(value) return made({ "--datebefore", words.text(value) }, {  }) end
	--: is_function(command.datebefore, { String }, { OfYtDlp })
	function command.dateafter(value) return made({ "--dateafter", words.text(value) }, {  }) end
	--: is_function(command.dateafter, { String }, { OfYtDlp })
	function command.match_filters(value) return made({ "--match-filters", words.text(value) }, {  }) end
	--: is_function(command.match_filters, { String }, { OfYtDlp })
	function command.no_match_filters() return made({ "--no-match-filters" }, {}) end
	--: is_function(command.no_match_filters, {  }, { OfYtDlp })
	function command.break_match_filters(value) return made({ "--break-match-filters", words.text(value) }, {  }) end
	--: is_function(command.break_match_filters, { String }, { OfYtDlp })
	function command.no_break_match_filters() return made({ "--no-break-match-filters" }, {}) end
	--: is_function(command.no_break_match_filters, {  }, { OfYtDlp })
	function command.no_playlist() return made({ "--no-playlist" }, {}) end
	--: is_function(command.no_playlist, {  }, { OfYtDlp })
	function command.yes_playlist() return made({ "--yes-playlist" }, {}) end
	--: is_function(command.yes_playlist, {  }, { OfYtDlp })
	function command.age_limit(value) return made({ "--age-limit", words.text(value) }, {  }) end
	--: is_function(command.age_limit, { String }, { OfYtDlp })
	function command.download_archive(value) return made({ "--download-archive", value.path }, { value }) end
	--: is_function(command.download_archive, { Place }, { OfYtDlp })
	function command.no_download_archive() return made({ "--no-download-archive" }, {}) end
	--: is_function(command.no_download_archive, {  }, { OfYtDlp })
	function command.max_downloads(value) return made({ "--max-downloads", words.number(value) }, {  }) end
	--: is_function(command.max_downloads, { Number }, { OfYtDlp })
	function command.break_on_existing() return made({ "--break-on-existing" }, {}) end
	--: is_function(command.break_on_existing, {  }, { OfYtDlp })
	function command.no_break_on_existing() return made({ "--no-break-on-existing" }, {}) end
	--: is_function(command.no_break_on_existing, {  }, { OfYtDlp })
	function command.break_per_input() return made({ "--break-per-input" }, {}) end
	--: is_function(command.break_per_input, {  }, { OfYtDlp })
	function command.no_break_per_input() return made({ "--no-break-per-input" }, {}) end
	--: is_function(command.no_break_per_input, {  }, { OfYtDlp })
	function command.skip_playlist_after_errors(value) return made({ "--skip-playlist-after-errors", words.number(value) }, {  }) end
	--: is_function(command.skip_playlist_after_errors, { Number }, { OfYtDlp })
	function command.concurrent_fragments(value) return made({ "--concurrent-fragments", words.number(value) }, {  }) end
	--: is_function(command.concurrent_fragments, { Number }, { OfYtDlp })
	function command.limit_rate(value) return made({ "--limit-rate", words.text(value) }, {  }) end
	--: is_function(command.limit_rate, { String }, { OfYtDlp })
	function command.throttled_rate(value) return made({ "--throttled-rate", words.text(value) }, {  }) end
	--: is_function(command.throttled_rate, { String }, { OfYtDlp })
	function command.retries(value) return made({ "--retries", words.text(value) }, {  }) end
	--: is_function(command.retries, { String }, { OfYtDlp })
	function command.file_access_retries(value) return made({ "--file-access-retries", words.text(value) }, {  }) end
	--: is_function(command.file_access_retries, { String }, { OfYtDlp })
	function command.fragment_retries(value) return made({ "--fragment-retries", words.text(value) }, {  }) end
	--: is_function(command.fragment_retries, { String }, { OfYtDlp })
	function command.retry_sleep(value) return made({ "--retry-sleep", words.text(value) }, {  }) end
	--: is_function(command.retry_sleep, { String }, { OfYtDlp })
	function command.skip_unavailable_fragments() return made({ "--skip-unavailable-fragments" }, {}) end
	--: is_function(command.skip_unavailable_fragments, {  }, { OfYtDlp })
	function command.abort_on_unavailable_fragments() return made({ "--abort-on-unavailable-fragments" }, {}) end
	--: is_function(command.abort_on_unavailable_fragments, {  }, { OfYtDlp })
	function command.keep_fragments() return made({ "--keep-fragments" }, {}) end
	--: is_function(command.keep_fragments, {  }, { OfYtDlp })
	function command.no_keep_fragments() return made({ "--no-keep-fragments" }, {}) end
	--: is_function(command.no_keep_fragments, {  }, { OfYtDlp })
	function command.buffer_size(value) return made({ "--buffer-size", words.text(value) }, {  }) end
	--: is_function(command.buffer_size, { String }, { OfYtDlp })
	function command.resize_buffer() return made({ "--resize-buffer" }, {}) end
	--: is_function(command.resize_buffer, {  }, { OfYtDlp })
	function command.no_resize_buffer() return made({ "--no-resize-buffer" }, {}) end
	--: is_function(command.no_resize_buffer, {  }, { OfYtDlp })
	function command.http_chunk_size(value) return made({ "--http-chunk-size", words.text(value) }, {  }) end
	--: is_function(command.http_chunk_size, { String }, { OfYtDlp })
	function command.playlist_random() return made({ "--playlist-random" }, {}) end
	--: is_function(command.playlist_random, {  }, { OfYtDlp })
	function command.lazy_playlist() return made({ "--lazy-playlist" }, {}) end
	--: is_function(command.lazy_playlist, {  }, { OfYtDlp })
	function command.playlist_random_(value) return made({ "--playlist-random", words.text(value) }, {  }) end
	--: is_function(command.playlist_random_, { String }, { OfYtDlp })
	function command.playlist_reverse() return made({ "--playlist-reverse" }, {}) end
	--: is_function(command.playlist_reverse, {  }, { OfYtDlp })
	function command.no_lazy_playlist() return made({ "--no-lazy-playlist" }, {}) end
	--: is_function(command.no_lazy_playlist, {  }, { OfYtDlp })
	function command.hls_use_mpegts() return made({ "--hls-use-mpegts" }, {}) end
	--: is_function(command.hls_use_mpegts, {  }, { OfYtDlp })
	function command.no_hls_use_mpegts() return made({ "--no-hls-use-mpegts" }, {}) end
	--: is_function(command.no_hls_use_mpegts, {  }, { OfYtDlp })
	function command.download_sections(value) return made({ "--download-sections", words.text(value) }, {  }) end
	--: is_function(command.download_sections, { String }, { OfYtDlp })
	function command.downloader(value) return made({ "--downloader", words.text(value) }, {  }) end
	--: is_function(command.downloader, { String }, { OfYtDlp })
	function command.downloader_(value) return made({ "--downloader", words.text(value) }, {  }) end
	--: is_function(command.downloader_, { String }, { OfYtDlp })
	function command.downloader__() return made({ "--downloader" }, {}) end
	--: is_function(command.downloader__, {  }, { OfYtDlp })
	function command.downloader_args(value) return made({ "--downloader-args", words.text(value) }, {  }) end
	--: is_function(command.downloader_args, { String }, { OfYtDlp })
	function command.batch_file(value) return made({ "--batch-file", value.path }, { value }) end
	--: is_function(command.batch_file, { Place }, { OfYtDlp })
	function command.no_batch_file() return made({ "--no-batch-file" }, {}) end
	--: is_function(command.no_batch_file, {  }, { OfYtDlp })
	function command.paths(value) return made({ "--paths", words.text(value) }, {  }) end
	--: is_function(command.paths, { String }, { OfYtDlp })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfYtDlp })
	function command.output_na_placeholder(value) return made({ "--output-na-placeholder", words.text(value) }, {  }) end
	--: is_function(command.output_na_placeholder, { String }, { OfYtDlp })
	function command.restrict_filenames() return made({ "--restrict-filenames" }, {}) end
	--: is_function(command.restrict_filenames, {  }, { OfYtDlp })
	function command.no_restrict_filenames() return made({ "--no-restrict-filenames" }, {}) end
	--: is_function(command.no_restrict_filenames, {  }, { OfYtDlp })
	function command.windows_filenames() return made({ "--windows-filenames" }, {}) end
	--: is_function(command.windows_filenames, {  }, { OfYtDlp })
	function command.no_windows_filenames() return made({ "--no-windows-filenames" }, {}) end
	--: is_function(command.no_windows_filenames, {  }, { OfYtDlp })
	function command.trim_filenames(value) return made({ "--trim-filenames", words.text(value) }, {  }) end
	--: is_function(command.trim_filenames, { String }, { OfYtDlp })
	function command.no_overwrites() return made({ "--no-overwrites" }, {}) end
	--: is_function(command.no_overwrites, {  }, { OfYtDlp })
	function command.force_overwrites() return made({ "--force-overwrites" }, {}) end
	--: is_function(command.force_overwrites, {  }, { OfYtDlp })
	function command.no_force_overwrites() return made({ "--no-force-overwrites" }, {}) end
	--: is_function(command.no_force_overwrites, {  }, { OfYtDlp })
	function command.continue() return made({ "--continue" }, {}) end
	--: is_function(command.continue, {  }, { OfYtDlp })
	function command.no_continue() return made({ "--no-continue" }, {}) end
	--: is_function(command.no_continue, {  }, { OfYtDlp })
	function command.part() return made({ "--part" }, {}) end
	--: is_function(command.part, {  }, { OfYtDlp })
	function command.no_part() return made({ "--no-part" }, {}) end
	--: is_function(command.no_part, {  }, { OfYtDlp })
	function command.mtime() return made({ "--mtime" }, {}) end
	--: is_function(command.mtime, {  }, { OfYtDlp })
	function command.no_mtime() return made({ "--no-mtime" }, {}) end
	--: is_function(command.no_mtime, {  }, { OfYtDlp })
	function command.write_description() return made({ "--write-description" }, {}) end
	--: is_function(command.write_description, {  }, { OfYtDlp })
	function command.no_write_description() return made({ "--no-write-description" }, {}) end
	--: is_function(command.no_write_description, {  }, { OfYtDlp })
	function command.write_info_json() return made({ "--write-info-json" }, {}) end
	--: is_function(command.write_info_json, {  }, { OfYtDlp })
	function command.no_write_info_json() return made({ "--no-write-info-json" }, {}) end
	--: is_function(command.no_write_info_json, {  }, { OfYtDlp })
	function command.write_playlist_metafiles() return made({ "--write-playlist-metafiles" }, {}) end
	--: is_function(command.write_playlist_metafiles, {  }, { OfYtDlp })
	function command.no_write_playlist_metafiles() return made({ "--no-write-playlist-metafiles" }, {}) end
	--: is_function(command.no_write_playlist_metafiles, {  }, { OfYtDlp })
	function command.write_info_json_() return made({ "--write-info-json" }, {}) end
	--: is_function(command.write_info_json_, {  }, { OfYtDlp })
	function command.write_description_(value) return made({ "--write-description", words.text(value) }, {  }) end
	--: is_function(command.write_description_, { String }, { OfYtDlp })
	function command.clean_info_json() return made({ "--clean-info-json" }, {}) end
	--: is_function(command.clean_info_json, {  }, { OfYtDlp })
	function command.no_clean_info_json() return made({ "--no-clean-info-json" }, {}) end
	--: is_function(command.no_clean_info_json, {  }, { OfYtDlp })
	function command.write_comments() return made({ "--write-comments" }, {}) end
	--: is_function(command.write_comments, {  }, { OfYtDlp })
	function command.no_write_comments() return made({ "--no-write-comments" }, {}) end
	--: is_function(command.no_write_comments, {  }, { OfYtDlp })
	function command.load_info_json(value) return made({ "--load-info-json", value.path }, { value }) end
	--: is_function(command.load_info_json, { Place }, { OfYtDlp })
	function command.cookies(value) return made({ "--cookies", value.path }, { value }) end
	--: is_function(command.cookies, { Place }, { OfYtDlp })
	function command.no_cookies() return made({ "--no-cookies" }, {}) end
	--: is_function(command.no_cookies, {  }, { OfYtDlp })
	function command.cookies_from_browser(value) return made({ "--cookies-from-browser", words.text(value) }, {  }) end
	--: is_function(command.cookies_from_browser, { String }, { OfYtDlp })
	function command.no_cookies_from_browser() return made({ "--no-cookies-from-browser" }, {}) end
	--: is_function(command.no_cookies_from_browser, {  }, { OfYtDlp })
	function command.cache_dir(value) return made({ "--cache-dir", value.path }, { value }) end
	--: is_function(command.cache_dir, { Place }, { OfYtDlp })
	function command.no_cache_dir() return made({ "--no-cache-dir" }, {}) end
	--: is_function(command.no_cache_dir, {  }, { OfYtDlp })
	function command.rm_cache_dir() return made({ "--rm-cache-dir" }, {}) end
	--: is_function(command.rm_cache_dir, {  }, { OfYtDlp })
	function command.write_thumbnail() return made({ "--write-thumbnail" }, {}) end
	--: is_function(command.write_thumbnail, {  }, { OfYtDlp })
	function command.no_write_thumbnail() return made({ "--no-write-thumbnail" }, {}) end
	--: is_function(command.no_write_thumbnail, {  }, { OfYtDlp })
	function command.write_all_thumbnails() return made({ "--write-all-thumbnails" }, {}) end
	--: is_function(command.write_all_thumbnails, {  }, { OfYtDlp })
	function command.list_thumbnails() return made({ "--list-thumbnails" }, {}) end
	--: is_function(command.list_thumbnails, {  }, { OfYtDlp })
	function command.write_link() return made({ "--write-link" }, {}) end
	--: is_function(command.write_link, {  }, { OfYtDlp })
	function command.write_url_link() return made({ "--write-url-link" }, {}) end
	--: is_function(command.write_url_link, {  }, { OfYtDlp })
	function command.write_webloc_link() return made({ "--write-webloc-link" }, {}) end
	--: is_function(command.write_webloc_link, {  }, { OfYtDlp })
	function command.write_desktop_link() return made({ "--write-desktop-link" }, {}) end
	--: is_function(command.write_desktop_link, {  }, { OfYtDlp })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfYtDlp })
	function command.no_quiet() return made({ "--no-quiet" }, {}) end
	--: is_function(command.no_quiet, {  }, { OfYtDlp })
	function command.no_warnings() return made({ "--no-warnings" }, {}) end
	--: is_function(command.no_warnings, {  }, { OfYtDlp })
	function command.simulate() return made({ "--simulate" }, {}) end
	--: is_function(command.simulate, {  }, { OfYtDlp })
	function command.no_simulate() return made({ "--no-simulate" }, {}) end
	--: is_function(command.no_simulate, {  }, { OfYtDlp })
	function command.ignore_no_formats_error() return made({ "--ignore-no-formats-error" }, {}) end
	--: is_function(command.ignore_no_formats_error, {  }, { OfYtDlp })
	function command.no_ignore_no_formats_error() return made({ "--no-ignore-no-formats-error" }, {}) end
	--: is_function(command.no_ignore_no_formats_error, {  }, { OfYtDlp })
	function command.skip_download() return made({ "--skip-download" }, {}) end
	--: is_function(command.skip_download, {  }, { OfYtDlp })
	function command.print(value) return made({ "--print", words.text(value) }, {  }) end
	--: is_function(command.print, { String }, { OfYtDlp })
	function command.use_postprocessor(value) return made({ "--use-postprocessor", words.text(value) }, {  }) end
	--: is_function(command.use_postprocessor, { String }, { OfYtDlp })
	function command.print_to_file(value, value_2) return made({ "--print-to-file", words.text(value), value_2.path }, { value_2 }) end
	--: is_function(command.print_to_file, { String, Place }, { OfYtDlp })
	function command.dump_json() return made({ "--dump-json" }, {}) end
	--: is_function(command.dump_json, {  }, { OfYtDlp })
	function command.dump_single_json() return made({ "--dump-single-json" }, {}) end
	--: is_function(command.dump_single_json, {  }, { OfYtDlp })
	function command.force_write_archive() return made({ "--force-write-archive" }, {}) end
	--: is_function(command.force_write_archive, {  }, { OfYtDlp })
	function command.newline() return made({ "--newline" }, {}) end
	--: is_function(command.newline, {  }, { OfYtDlp })
	function command.no_progress() return made({ "--no-progress" }, {}) end
	--: is_function(command.no_progress, {  }, { OfYtDlp })
	function command.progress() return made({ "--progress" }, {}) end
	--: is_function(command.progress, {  }, { OfYtDlp })
	function command.console_title() return made({ "--console-title" }, {}) end
	--: is_function(command.console_title, {  }, { OfYtDlp })
	function command.progress_template(value) return made({ "--progress-template", words.text(value) }, {  }) end
	--: is_function(command.progress_template, { String }, { OfYtDlp })
	function command.console_title_() return made({ "--console-title" }, {}) end
	--: is_function(command.console_title_, {  }, { OfYtDlp })
	function command.progress_template_() return made({ "--progress-template" }, {}) end
	--: is_function(command.progress_template_, {  }, { OfYtDlp })
	function command.progress_delta(value) return made({ "--progress-delta", words.text(value) }, {  }) end
	--: is_function(command.progress_delta, { String }, { OfYtDlp })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfYtDlp })
	function command.dump_pages() return made({ "--dump-pages" }, {}) end
	--: is_function(command.dump_pages, {  }, { OfYtDlp })
	function command.write_pages() return made({ "--write-pages" }, {}) end
	--: is_function(command.write_pages, {  }, { OfYtDlp })
	function command.print_traffic() return made({ "--print-traffic" }, {}) end
	--: is_function(command.print_traffic, {  }, { OfYtDlp })
	function command.encoding(value) return made({ "--encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfYtDlp })
	function command.legacy_server_connect() return made({ "--legacy-server-connect" }, {}) end
	--: is_function(command.legacy_server_connect, {  }, { OfYtDlp })
	function command.no_check_certificates() return made({ "--no-check-certificates" }, {}) end
	--: is_function(command.no_check_certificates, {  }, { OfYtDlp })
	function command.prefer_insecure() return made({ "--prefer-insecure" }, {}) end
	--: is_function(command.prefer_insecure, {  }, { OfYtDlp })
	function command.add_headers(value) return made({ "--add-headers", words.text(value) }, {  }) end
	--: is_function(command.add_headers, { String }, { OfYtDlp })
	function command.bidi_workaround() return made({ "--bidi-workaround" }, {}) end
	--: is_function(command.bidi_workaround, {  }, { OfYtDlp })
	function command.sleep_requests(value) return made({ "--sleep-requests", words.text(value) }, {  }) end
	--: is_function(command.sleep_requests, { String }, { OfYtDlp })
	function command.sleep_interval(value) return made({ "--sleep-interval", words.text(value) }, {  }) end
	--: is_function(command.sleep_interval, { String }, { OfYtDlp })
	function command.max_sleep_interval(value) return made({ "--max-sleep-interval", words.text(value) }, {  }) end
	--: is_function(command.max_sleep_interval, { String }, { OfYtDlp })
	function command.sleep_subtitles(value) return made({ "--sleep-subtitles", words.text(value) }, {  }) end
	--: is_function(command.sleep_subtitles, { String }, { OfYtDlp })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfYtDlp })
	function command.format_sort(value) return made({ "--format-sort", words.text(value) }, {  }) end
	--: is_function(command.format_sort, { String }, { OfYtDlp })
	function command.format_sort_reset() return made({ "--format-sort-reset" }, {}) end
	--: is_function(command.format_sort_reset, {  }, { OfYtDlp })
	function command.format_sort_force() return made({ "--format-sort-force" }, {}) end
	--: is_function(command.format_sort_force, {  }, { OfYtDlp })
	function command.no_format_sort_force() return made({ "--no-format-sort-force" }, {}) end
	--: is_function(command.no_format_sort_force, {  }, { OfYtDlp })
	function command.video_multistreams() return made({ "--video-multistreams" }, {}) end
	--: is_function(command.video_multistreams, {  }, { OfYtDlp })
	function command.no_video_multistreams() return made({ "--no-video-multistreams" }, {}) end
	--: is_function(command.no_video_multistreams, {  }, { OfYtDlp })
	function command.audio_multistreams() return made({ "--audio-multistreams" }, {}) end
	--: is_function(command.audio_multistreams, {  }, { OfYtDlp })
	function command.no_audio_multistreams() return made({ "--no-audio-multistreams" }, {}) end
	--: is_function(command.no_audio_multistreams, {  }, { OfYtDlp })
	function command.prefer_free_formats() return made({ "--prefer-free-formats" }, {}) end
	--: is_function(command.prefer_free_formats, {  }, { OfYtDlp })
	function command.no_prefer_free_formats() return made({ "--no-prefer-free-formats" }, {}) end
	--: is_function(command.no_prefer_free_formats, {  }, { OfYtDlp })
	function command.check_formats() return made({ "--check-formats" }, {}) end
	--: is_function(command.check_formats, {  }, { OfYtDlp })
	function command.check_all_formats() return made({ "--check-all-formats" }, {}) end
	--: is_function(command.check_all_formats, {  }, { OfYtDlp })
	function command.no_check_formats() return made({ "--no-check-formats" }, {}) end
	--: is_function(command.no_check_formats, {  }, { OfYtDlp })
	function command.list_formats() return made({ "--list-formats" }, {}) end
	--: is_function(command.list_formats, {  }, { OfYtDlp })
	function command.merge_output_format(value) return made({ "--merge-output-format", words.text(value) }, {  }) end
	--: is_function(command.merge_output_format, { String }, { OfYtDlp })
	function command.write_subs() return made({ "--write-subs" }, {}) end
	--: is_function(command.write_subs, {  }, { OfYtDlp })
	function command.no_write_subs() return made({ "--no-write-subs" }, {}) end
	--: is_function(command.no_write_subs, {  }, { OfYtDlp })
	function command.write_auto_subs() return made({ "--write-auto-subs" }, {}) end
	--: is_function(command.write_auto_subs, {  }, { OfYtDlp })
	function command.no_write_auto_subs() return made({ "--no-write-auto-subs" }, {}) end
	--: is_function(command.no_write_auto_subs, {  }, { OfYtDlp })
	function command.list_subs() return made({ "--list-subs" }, {}) end
	--: is_function(command.list_subs, {  }, { OfYtDlp })
	function command.sub_format(value) return made({ "--sub-format", words.text(value) }, {  }) end
	--: is_function(command.sub_format, { String }, { OfYtDlp })
	function command.sub_langs(value) return made({ "--sub-langs", words.text(value) }, {  }) end
	--: is_function(command.sub_langs, { String }, { OfYtDlp })
	function command.username(value) return made({ "--username", words.text(value) }, {  }) end
	--: is_function(command.username, { String }, { OfYtDlp })
	function command.password(value) return made({ "--password", words.text(value) }, {  }) end
	--: is_function(command.password, { String }, { OfYtDlp })
	function command.twofactor(value) return made({ "--twofactor", words.text(value) }, {  }) end
	--: is_function(command.twofactor, { String }, { OfYtDlp })
	function command.netrc() return made({ "--netrc" }, {}) end
	--: is_function(command.netrc, {  }, { OfYtDlp })
	function command.netrc_location(value) return made({ "--netrc-location", value.path }, { value }) end
	--: is_function(command.netrc_location, { Place }, { OfYtDlp })
	function command.netrc_cmd(value) return made({ "--netrc-cmd", words.text(value) }, {  }) end
	--: is_function(command.netrc_cmd, { String }, { OfYtDlp })
	function command.video_password(value) return made({ "--video-password", words.text(value) }, {  }) end
	--: is_function(command.video_password, { String }, { OfYtDlp })
	function command.ap_mso(value) return made({ "--ap-mso", words.text(value) }, {  }) end
	--: is_function(command.ap_mso, { String }, { OfYtDlp })
	function command.ap_username(value) return made({ "--ap-username", words.text(value) }, {  }) end
	--: is_function(command.ap_username, { String }, { OfYtDlp })
	function command.ap_password(value) return made({ "--ap-password", words.text(value) }, {  }) end
	--: is_function(command.ap_password, { String }, { OfYtDlp })
	function command.ap_list_mso() return made({ "--ap-list-mso" }, {}) end
	--: is_function(command.ap_list_mso, {  }, { OfYtDlp })
	function command.client_certificate(value) return made({ "--client-certificate", words.text(value) }, {  }) end
	--: is_function(command.client_certificate, { String }, { OfYtDlp })
	function command.client_certificate_key(value) return made({ "--client-certificate-key", words.text(value) }, {  }) end
	--: is_function(command.client_certificate_key, { String }, { OfYtDlp })
	function command.client_certificate_password(value) return made({ "--client-certificate-password", words.text(value) }, {  }) end
	--: is_function(command.client_certificate_password, { String }, { OfYtDlp })
	function command.extract_audio() return made({ "--extract-audio" }, {}) end
	--: is_function(command.extract_audio, {  }, { OfYtDlp })
	function command.audio_format(value) return made({ "--audio-format", words.text(value) }, {  }) end
	--: is_function(command.audio_format, { String }, { OfYtDlp })
	function command.audio_quality(value) return made({ "--audio-quality", words.text(value) }, {  }) end
	--: is_function(command.audio_quality, { String }, { OfYtDlp })
	function command.remux_video(value) return made({ "--remux-video", words.text(value) }, {  }) end
	--: is_function(command.remux_video, { String }, { OfYtDlp })
	function command.recode_video(value) return made({ "--recode-video", words.text(value) }, {  }) end
	--: is_function(command.recode_video, { String }, { OfYtDlp })
	function command.postprocessor_args(value) return made({ "--postprocessor-args", words.text(value) }, {  }) end
	--: is_function(command.postprocessor_args, { String }, { OfYtDlp })
	function command.keep_video() return made({ "--keep-video" }, {}) end
	--: is_function(command.keep_video, {  }, { OfYtDlp })
	function command.no_keep_video() return made({ "--no-keep-video" }, {}) end
	--: is_function(command.no_keep_video, {  }, { OfYtDlp })
	function command.post_overwrites() return made({ "--post-overwrites" }, {}) end
	--: is_function(command.post_overwrites, {  }, { OfYtDlp })
	function command.no_post_overwrites() return made({ "--no-post-overwrites" }, {}) end
	--: is_function(command.no_post_overwrites, {  }, { OfYtDlp })
	function command.embed_subs() return made({ "--embed-subs" }, {}) end
	--: is_function(command.embed_subs, {  }, { OfYtDlp })
	function command.no_embed_subs() return made({ "--no-embed-subs" }, {}) end
	--: is_function(command.no_embed_subs, {  }, { OfYtDlp })
	function command.embed_thumbnail() return made({ "--embed-thumbnail" }, {}) end
	--: is_function(command.embed_thumbnail, {  }, { OfYtDlp })
	function command.no_embed_thumbnail() return made({ "--no-embed-thumbnail" }, {}) end
	--: is_function(command.no_embed_thumbnail, {  }, { OfYtDlp })
	function command.embed_metadata() return made({ "--embed-metadata" }, {}) end
	--: is_function(command.embed_metadata, {  }, { OfYtDlp })
	function command.no_embed_chapters() return made({ "--no-embed-chapters" }, {}) end
	--: is_function(command.no_embed_chapters, {  }, { OfYtDlp })
	function command.no_embed_info_json(value) return made({ "--no-embed-info-json", words.text(value) }, {  }) end
	--: is_function(command.no_embed_info_json, { String }, { OfYtDlp })
	function command.no_embed_metadata() return made({ "--no-embed-metadata" }, {}) end
	--: is_function(command.no_embed_metadata, {  }, { OfYtDlp })
	function command.embed_chapters() return made({ "--embed-chapters" }, {}) end
	--: is_function(command.embed_chapters, {  }, { OfYtDlp })
	function command.no_embed_chapters_() return made({ "--no-embed-chapters" }, {}) end
	--: is_function(command.no_embed_chapters_, {  }, { OfYtDlp })
	function command.embed_info_json() return made({ "--embed-info-json" }, {}) end
	--: is_function(command.embed_info_json, {  }, { OfYtDlp })
	function command.no_embed_info_json_() return made({ "--no-embed-info-json" }, {}) end
	--: is_function(command.no_embed_info_json_, {  }, { OfYtDlp })
	function command.parse_metadata(value) return made({ "--parse-metadata", words.text(value) }, {  }) end
	--: is_function(command.parse_metadata, { String }, { OfYtDlp })
	function command.replace_in_metadata(value, value_2, value_3) return made({ "--replace-in-metadata", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.replace_in_metadata, { String, String, String }, { OfYtDlp })
	function command.xattrs() return made({ "--xattrs" }, {}) end
	--: is_function(command.xattrs, {  }, { OfYtDlp })
	function command.concat_playlist(value) return made({ "--concat-playlist", words.text(value) }, {  }) end
	--: is_function(command.concat_playlist, { String }, { OfYtDlp })
	function command.fixup(value) return made({ "--fixup", words.text(value) }, {  }) end
	--: is_function(command.fixup, { String }, { OfYtDlp })
	function command.ffmpeg_location(value) return made({ "--ffmpeg-location", value.path }, { value }) end
	--: is_function(command.ffmpeg_location, { Place }, { OfYtDlp })
	function command.exec(value) return made({ "--exec", words.text(value) }, {  }) end
	--: is_function(command.exec, { String }, { OfYtDlp })
	function command.no_exec() return made({ "--no-exec" }, {}) end
	--: is_function(command.no_exec, {  }, { OfYtDlp })
	function command.convert_subs(value) return made({ "--convert-subs", words.text(value) }, {  }) end
	--: is_function(command.convert_subs, { String }, { OfYtDlp })
	function command.convert_thumbnails(value) return made({ "--convert-thumbnails", words.text(value) }, {  }) end
	--: is_function(command.convert_thumbnails, { String }, { OfYtDlp })
	function command.split_chapters() return made({ "--split-chapters" }, {}) end
	--: is_function(command.split_chapters, {  }, { OfYtDlp })
	function command.no_split_chapters() return made({ "--no-split-chapters" }, {}) end
	--: is_function(command.no_split_chapters, {  }, { OfYtDlp })
	function command.remove_chapters(value) return made({ "--remove-chapters", words.text(value) }, {  }) end
	--: is_function(command.remove_chapters, { String }, { OfYtDlp })
	function command.no_remove_chapters() return made({ "--no-remove-chapters" }, {}) end
	--: is_function(command.no_remove_chapters, {  }, { OfYtDlp })
	function command.force_keyframes_at_cuts() return made({ "--force-keyframes-at-cuts" }, {}) end
	--: is_function(command.force_keyframes_at_cuts, {  }, { OfYtDlp })
	function command.no_force_keyframes_at_cuts() return made({ "--no-force-keyframes-at-cuts" }, {}) end
	--: is_function(command.no_force_keyframes_at_cuts, {  }, { OfYtDlp })
	function command.sponsorblock_mark(value) return made({ "--sponsorblock-mark", words.text(value) }, {  }) end
	--: is_function(command.sponsorblock_mark, { String }, { OfYtDlp })
	function command.sponsorblock_remove(value) return made({ "--sponsorblock-remove", words.text(value) }, {  }) end
	--: is_function(command.sponsorblock_remove, { String }, { OfYtDlp })
	function command.sponsorblock_chapter_title(value) return made({ "--sponsorblock-chapter-title", words.text(value) }, {  }) end
	--: is_function(command.sponsorblock_chapter_title, { String }, { OfYtDlp })
	function command.no_sponsorblock() return made({ "--no-sponsorblock" }, {}) end
	--: is_function(command.no_sponsorblock, {  }, { OfYtDlp })
	function command.sponsorblock_api(value) return made({ "--sponsorblock-api", words.text(value) }, {  }) end
	--: is_function(command.sponsorblock_api, { String }, { OfYtDlp })
	function command.extractor_retries(value) return made({ "--extractor-retries", words.text(value) }, {  }) end
	--: is_function(command.extractor_retries, { String }, { OfYtDlp })
	function command.allow_dynamic_mpd() return made({ "--allow-dynamic-mpd" }, {}) end
	--: is_function(command.allow_dynamic_mpd, {  }, { OfYtDlp })
	function command.ignore_dynamic_mpd() return made({ "--ignore-dynamic-mpd" }, {}) end
	--: is_function(command.ignore_dynamic_mpd, {  }, { OfYtDlp })
	function command.hls_split_discontinuity() return made({ "--hls-split-discontinuity" }, {}) end
	--: is_function(command.hls_split_discontinuity, {  }, { OfYtDlp })
	function command.no_hls_split_discontinuity() return made({ "--no-hls-split-discontinuity" }, {}) end
	--: is_function(command.no_hls_split_discontinuity, {  }, { OfYtDlp })
	function command.extractor_args(value) return made({ "--extractor-args", words.text(value) }, {  }) end
	--: is_function(command.extractor_args, { String }, { OfYtDlp })
	function command.audio_format_(value) return made({ "--audio-format", words.text(value) }, {  }) end
	--: is_function(command.audio_format_, { String }, { OfYtDlp })
	M.itself = command
end

return M
