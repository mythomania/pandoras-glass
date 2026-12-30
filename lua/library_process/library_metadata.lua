-- What has to be known of single libraries and that their descriptions don't say. Everything else in lua/apart works for any library, so this is
-- the place for what is added by hand, and the shorter the better. By the name of the namespace:
--
--   start: functions to call before any other, each with its values
--   fails: the library has no GError: a function that gives a number below 0, or no object, has failed, and `text` is the function that says why
return {
	-- vips_init: "This function starts up the world of VIPS", and vips_error_buffer_copy: vips/error.h
	Vips = { start = { { "Vips.init", "pdog" } }, fails = { text = "Vips.error_buffer_copy" } },
	-- wp_init registers WirePlumber's types. All of WpInitFlags but WP_INIT_SET_GLIB_LOG, which would send GLib's messages to PipeWire's log.
	Wp = { start = { { "Wp.init", 7 } } },
	Gst = { start = { { "Gst.init_check", { discriminator = "none" } } } },
}
