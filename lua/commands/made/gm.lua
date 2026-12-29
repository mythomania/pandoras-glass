-- Made by lua/commands/from_manuals/typed.lua from gm.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfGm = { is = "gm", words = List(String), places = List(Place) }
--: extends(OfGm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGm })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", {  }, list)
	 end
	--: is_function(command.call, { List(OfGm) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGm })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGm })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGm })
	function command.adjoin() return made({ "-adjoin" }, {}) end
	--: is_function(command.adjoin, {  }, { OfGm })
	function command.affine(value) return made({ "-affine", words.text(value) }, {  }) end
	--: is_function(command.affine, { String }, { OfGm })
	function command.antialias() return made({ "-antialias" }, {}) end
	--: is_function(command.antialias, {  }, { OfGm })
	function command.append() return made({ "-append" }, {}) end
	--: is_function(command.append, {  }, { OfGm })
	function command.asc_cdl(value) return made({ "-asc-cdl", words.text(value) }, {  }) end
	--: is_function(command.asc_cdl, { String }, { OfGm })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGm })
	function command.auto_orient() return made({ "-auto-orient" }, {}) end
	--: is_function(command.auto_orient, {  }, { OfGm })
	function command.average() return made({ "-average" }, {}) end
	--: is_function(command.average, {  }, { OfGm })
	function command.backdrop() return made({ "-backdrop" }, {}) end
	--: is_function(command.backdrop, {  }, { OfGm })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGm })
	function command.black_threshold(value) return made({ "-black-threshold", words.text(value) }, {  }) end
	--: is_function(command.black_threshold, { String }, { OfGm })
	function command.blue_primary(value) return made({ "-blue-primary", words.text(value) }, {  }) end
	--: is_function(command.blue_primary, { String }, { OfGm })
	function command.blur(value) return made({ "-blur", words.text(value) }, {  }) end
	--: is_function(command.blur, { String }, { OfGm })
	function command.border(value) return made({ "-border", words.text(value) }, {  }) end
	--: is_function(command.border, { String }, { OfGm })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGm })
	function command.borderwidth(value) return made({ "-borderwidth", words.text(value) }, {  }) end
	--: is_function(command.borderwidth, { String }, { OfGm })
	function command.box(value) return made({ "-box", words.text(value) }, {  }) end
	--: is_function(command.box, { String }, { OfGm })
	function command.channel(value) return made({ "-channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfGm })
	function command.charcoal(value) return made({ "-charcoal", words.text(value) }, {  }) end
	--: is_function(command.charcoal, { String }, { OfGm })
	function command.chop(value) return made({ "-chop", words.text(value) }, {  }) end
	--: is_function(command.chop, { String }, { OfGm })
	function command.clip() return made({ "-clip" }, {}) end
	--: is_function(command.clip, {  }, { OfGm })
	function command.coalesce() return made({ "-coalesce" }, {}) end
	--: is_function(command.coalesce, {  }, { OfGm })
	function command.colorize(value) return made({ "-colorize", words.text(value) }, {  }) end
	--: is_function(command.colorize, { String }, { OfGm })
	function command.colormap(value) return made({ "-colormap", words.text(value) }, {  }) end
	--: is_function(command.colormap, { String }, { OfGm })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfGm })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGm })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGm })
	function command.compose(value) return made({ "-compose", words.text(value) }, {  }) end
	--: is_function(command.compose, { String }, { OfGm })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGm })
	function command.contrast() return made({ "-contrast" }, {}) end
	--: is_function(command.contrast, {  }, { OfGm })
	function command.convolve(value) return made({ "-convolve", words.text(value) }, {  }) end
	--: is_function(command.convolve, { String }, { OfGm })
	function command.create_directories() return made({ "-create-directories" }, {}) end
	--: is_function(command.create_directories, {  }, { OfGm })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGm })
	function command.cycle(value) return made({ "-cycle", words.text(value) }, {  }) end
	--: is_function(command.cycle, { String }, { OfGm })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGm })
	function command.deconstruct() return made({ "-deconstruct" }, {}) end
	--: is_function(command.deconstruct, {  }, { OfGm })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGm })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfGm })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGm })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGm })
	function command.descend() return made({ "-descend" }, {}) end
	--: is_function(command.descend, {  }, { OfGm })
	function command.despeckle() return made({ "-despeckle" }, {}) end
	--: is_function(command.despeckle, {  }, { OfGm })
	function command.displace(value) return made({ "-displace", words.text(value) }, {  }) end
	--: is_function(command.displace, { String }, { OfGm })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGm })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGm })
	function command.dissolve(value) return made({ "-dissolve", words.text(value) }, {  }) end
	--: is_function(command.dissolve, { String }, { OfGm })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGm })
	function command.draw(value) return made({ "-draw", words.text(value) }, {  }) end
	--: is_function(command.draw, { String }, { OfGm })
	function command.edge(value) return made({ "-edge", words.text(value) }, {  }) end
	--: is_function(command.edge, { String }, { OfGm })
	function command.emboss(value) return made({ "-emboss", words.text(value) }, {  }) end
	--: is_function(command.emboss, { String }, { OfGm })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGm })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGm })
	function command.enhance() return made({ "-enhance" }, {}) end
	--: is_function(command.enhance, {  }, { OfGm })
	function command.equalize() return made({ "-equalize" }, {}) end
	--: is_function(command.equalize, {  }, { OfGm })
	function command.extent(value) return made({ "-extent", words.text(value) }, {  }) end
	--: is_function(command.extent, { String }, { OfGm })
	function command.quality() return made({ "-quality" }, {}) end
	--: is_function(command.quality, {  }, { OfGm })
	function command.file(value) return made({ "-file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGm })
	function command.fill(value) return made({ "-fill", words.text(value) }, {  }) end
	--: is_function(command.fill, { String }, { OfGm })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGm })
	function command.flatten() return made({ "-flatten" }, {}) end
	--: is_function(command.flatten, {  }, { OfGm })
	function command.flip() return made({ "-flip" }, {}) end
	--: is_function(command.flip, {  }, { OfGm })
	function command.flop() return made({ "-flop" }, {}) end
	--: is_function(command.flop, {  }, { OfGm })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGm })
	function command.foreground(value) return made({ "-foreground", words.text(value) }, {  }) end
	--: is_function(command.foreground, { String }, { OfGm })
	function command.format(value) return made({ "-format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGm })
	function command.frame(value) return made({ "-frame", words.text(value) }, {  }) end
	--: is_function(command.frame, { String }, { OfGm })
	function command.fuzz(value) return made({ "-fuzz", words.text(value) }, {  }) end
	--: is_function(command.fuzz, { String }, { OfGm })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfGm })
	function command.gaussian(value) return made({ "-gaussian", words.text(value) }, {  }) end
	--: is_function(command.gaussian, { String }, { OfGm })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGm })
	function command.gravity(value) return made({ "-gravity", words.text(value) }, {  }) end
	--: is_function(command.gravity, { String }, { OfGm })
	function command.green_primary(value) return made({ "-green-primary", words.text(value) }, {  }) end
	--: is_function(command.green_primary, { String }, { OfGm })
	function command.hald_clut(value) return made({ "-hald-clut", words.text(value) }, {  }) end
	--: is_function(command.hald_clut, { String }, { OfGm })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGm })
	function command.highlight_color(value) return made({ "-highlight-color", words.text(value) }, {  }) end
	--: is_function(command.highlight_color, { String }, { OfGm })
	function command.highlight_style(value) return made({ "-highlight-style", words.text(value) }, {  }) end
	--: is_function(command.highlight_style, { String }, { OfGm })
	function command.iconGeometry(value) return made({ "-iconGeometry", words.text(value) }, {  }) end
	--: is_function(command.iconGeometry, { String }, { OfGm })
	function command.iconic() return made({ "-iconic" }, {}) end
	--: is_function(command.iconic, {  }, { OfGm })
	function command.immutable() return made({ "-immutable" }, {}) end
	--: is_function(command.immutable, {  }, { OfGm })
	function command.implode(value) return made({ "-implode", words.text(value) }, {  }) end
	--: is_function(command.implode, { String }, { OfGm })
	function command.intent(value) return made({ "-intent", words.text(value) }, {  }) end
	--: is_function(command.intent, { String }, { OfGm })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGm })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGm })
	function command.lat(value) return made({ "-lat", words.text(value) }, {  }) end
	--: is_function(command.lat, { String }, { OfGm })
	function command.level(value) return made({ "-level", words.text(value) }, {  }) end
	--: is_function(command.level, { String }, { OfGm })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGm })
	function command.linewidth() return made({ "-linewidth" }, {}) end
	--: is_function(command.linewidth, {  }, { OfGm })
	function command.list(value) return made({ "-list", words.text(value) }, {  }) end
	--: is_function(command.list, { String }, { OfGm })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGm })
	function command.loop(value) return made({ "-loop", words.text(value) }, {  }) end
	--: is_function(command.loop, { String }, { OfGm })
	function command.magnify() return made({ "-magnify" }, {}) end
	--: is_function(command.magnify, {  }, { OfGm })
	function command.map(value) return made({ "-map", value.path }, { value }) end
	--: is_function(command.map, { Place }, { OfGm })
	function command.mask(value) return made({ "-mask", value.path }, { value }) end
	--: is_function(command.mask, { Place }, { OfGm })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGm })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfGm })
	function command.maximum_error(value) return made({ "-maximum-error", words.text(value) }, {  }) end
	--: is_function(command.maximum_error, { String }, { OfGm })
	function command.median(value) return made({ "-median", words.text(value) }, {  }) end
	--: is_function(command.median, { String }, { OfGm })
	function command.metric(value) return made({ "-metric", words.text(value) }, {  }) end
	--: is_function(command.metric, { String }, { OfGm })
	function command.minify(value) return made({ "-minify", words.text(value) }, {  }) end
	--: is_function(command.minify, { String }, { OfGm })
	function command.mode(value) return made({ "-mode", words.text(value) }, {  }) end
	--: is_function(command.mode, { String }, { OfGm })
	function command.modulate(value) return made({ "-modulate", words.text(value) }, {  }) end
	--: is_function(command.modulate, { String }, { OfGm })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGm })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGm })
	function command.morph(value) return made({ "-morph", words.text(value) }, {  }) end
	--: is_function(command.morph, { String }, { OfGm })
	function command.mosaic() return made({ "-mosaic" }, {}) end
	--: is_function(command.mosaic, {  }, { OfGm })
	function command.motion_blur(value) return made({ "-motion-blur", words.text(value) }, {  }) end
	--: is_function(command.motion_blur, { String }, { OfGm })
	function command.name() return made({ "-name" }, {}) end
	--: is_function(command.name, {  }, { OfGm })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfGm })
	function command.noise(value) return made({ "-noise", words.text(value) }, {  }) end
	--: is_function(command.noise, { String }, { OfGm })
	function command.noop() return made({ "-noop" }, {}) end
	--: is_function(command.noop, {  }, { OfGm })
	function command.normalize() return made({ "-normalize" }, {}) end
	--: is_function(command.normalize, {  }, { OfGm })
	function command.opaque(value) return made({ "-opaque", words.text(value) }, {  }) end
	--: is_function(command.opaque, { String }, { OfGm })
	function command.operator(value, value_2, value_3) return made({ "-operator", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.operator, { String, String, String }, { OfGm })
	function command.ordered_dither(value, value_2) return made({ "-ordered-dither", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.ordered_dither, { String, String }, { OfGm })
	function command.output_directory(value) return made({ "-output-directory", value.path }, { value }) end
	--: is_function(command.output_directory, { Place }, { OfGm })
	function command.orient(value) return made({ "-orient", words.text(value) }, {  }) end
	--: is_function(command.orient, { String }, { OfGm })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGm })
	function command.paint(value) return made({ "-paint", words.text(value) }, {  }) end
	--: is_function(command.paint, { String }, { OfGm })
	function command.pause(value) return made({ "-pause", words.text(value) }, {  }) end
	--: is_function(command.pause, { String }, { OfGm })
	function command.pen(value) return made({ "-pen", words.text(value) }, {  }) end
	--: is_function(command.pen, { String }, { OfGm })
	function command.ping() return made({ "-ping" }, {}) end
	--: is_function(command.ping, {  }, { OfGm })
	function command.pointsize(value) return made({ "-pointsize", words.text(value) }, {  }) end
	--: is_function(command.pointsize, { String }, { OfGm })
	function command.preview(value) return made({ "-preview", words.text(value) }, {  }) end
	--: is_function(command.preview, { String }, { OfGm })
	function command.process(value) return made({ "-process", words.text(value) }, {  }) end
	--: is_function(command.process, { String }, { OfGm })
	function command.profile(value) return made({ "-profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfGm })
	function command.preserve_timestamp() return made({ "-preserve-timestamp" }, {}) end
	--: is_function(command.preserve_timestamp, {  }, { OfGm })
	function command.plus_progress() return made({ "+progress" }, {}) end
	--: is_function(command.plus_progress, {  }, { OfGm })
	function command.raise(value) return made({ "-raise", words.text(value) }, {  }) end
	--: is_function(command.raise, { String }, { OfGm })
	function command.random_threshold(value, value_2) return made({ "-random-threshold", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.random_threshold, { String, String }, { OfGm })
	function command.recolor(value) return made({ "-recolor", words.text(value) }, {  }) end
	--: is_function(command.recolor, { String }, { OfGm })
	function command.red_primary(value) return made({ "-red-primary", words.text(value) }, {  }) end
	--: is_function(command.red_primary, { String }, { OfGm })
	function command.region(value) return made({ "-region", words.text(value) }, {  }) end
	--: is_function(command.region, { String }, { OfGm })
	function command.remote() return made({ "-remote" }, {}) end
	--: is_function(command.remote, {  }, { OfGm })
	function command.render() return made({ "-render" }, {}) end
	--: is_function(command.render, {  }, { OfGm })
	function command.repage(value) return made({ "-repage", words.text(value) }, {  }) end
	--: is_function(command.repage, { String }, { OfGm })
	function command.resample(value) return made({ "-resample", words.text(value) }, {  }) end
	--: is_function(command.resample, { String }, { OfGm })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfGm })
	function command.roll(value) return made({ "-roll", words.text(value) }, {  }) end
	--: is_function(command.roll, { String }, { OfGm })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGm })
	function command.sample(value) return made({ "-sample", words.text(value) }, {  }) end
	--: is_function(command.sample, { String }, { OfGm })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGm })
	function command.scale(value) return made({ "-scale", words.text(value) }, {  }) end
	--: is_function(command.scale, { String }, { OfGm })
	function command.scene(value) return made({ "-scene", words.text(value) }, {  }) end
	--: is_function(command.scene, { String }, { OfGm })
	function command.scenes(value) return made({ "-scenes", words.text(value) }, {  }) end
	--: is_function(command.scenes, { String }, { OfGm })
	function command.screen() return made({ "-screen" }, {}) end
	--: is_function(command.screen, {  }, { OfGm })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfGm })
	function command.plus_set(value) return made({ "+set", words.text(value) }, {  }) end
	--: is_function(command.plus_set, { String }, { OfGm })
	function command.segment(value) return made({ "-segment", words.text(value) }, {  }) end
	--: is_function(command.segment, { String }, { OfGm })
	function command.shade(value) return made({ "-shade", words.text(value) }, {  }) end
	--: is_function(command.shade, { String }, { OfGm })
	function command.shadow(value) return made({ "-shadow", words.text(value) }, {  }) end
	--: is_function(command.shadow, { String }, { OfGm })
	function command.shared_memory() return made({ "-shared-memory" }, {}) end
	--: is_function(command.shared_memory, {  }, { OfGm })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfGm })
	function command.shave(value) return made({ "-shave", words.text(value) }, {  }) end
	--: is_function(command.shave, { String }, { OfGm })
	function command.shear(value) return made({ "-shear", words.text(value) }, {  }) end
	--: is_function(command.shear, { String }, { OfGm })
	function command.silent() return made({ "-silent" }, {}) end
	--: is_function(command.silent, {  }, { OfGm })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGm })
	function command.snaps(value) return made({ "-snaps", words.text(value) }, {  }) end
	--: is_function(command.snaps, { String }, { OfGm })
	function command.solarize(value) return made({ "-solarize", words.text(value) }, {  }) end
	--: is_function(command.solarize, { String }, { OfGm })
	function command.spread(value) return made({ "-spread", words.text(value) }, {  }) end
	--: is_function(command.spread, { String }, { OfGm })
	function command.stegano(value) return made({ "-stegano", words.text(value) }, {  }) end
	--: is_function(command.stegano, { String }, { OfGm })
	function command.stereo() return made({ "-stereo" }, {}) end
	--: is_function(command.stereo, {  }, { OfGm })
	function command.strip() return made({ "-strip" }, {}) end
	--: is_function(command.strip, {  }, { OfGm })
	function command.stroke(value) return made({ "-stroke", words.text(value) }, {  }) end
	--: is_function(command.stroke, { String }, { OfGm })
	function command.strokewidth(value) return made({ "-strokewidth", words.text(value) }, {  }) end
	--: is_function(command.strokewidth, { String }, { OfGm })
	function command.swirl(value) return made({ "-swirl", words.text(value) }, {  }) end
	--: is_function(command.swirl, { String }, { OfGm })
	function command.text_font(value) return made({ "-text-font", words.text(value) }, {  }) end
	--: is_function(command.text_font, { String }, { OfGm })
	function command.texture(value) return made({ "-texture", value.path }, { value }) end
	--: is_function(command.texture, { Place }, { OfGm })
	function command.threshold(value) return made({ "-threshold", words.text(value) }, {  }) end
	--: is_function(command.threshold, { String }, { OfGm })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfGm })
	function command.tile(value) return made({ "-tile", value.path }, { value }) end
	--: is_function(command.tile, { Place }, { OfGm })
	function command.title(value) return made({ "-title", words.text(value) }, {  }) end
	--: is_function(command.title, { String }, { OfGm })
	function command.transform() return made({ "-transform" }, {}) end
	--: is_function(command.transform, {  }, { OfGm })
	function command.transparent(value) return made({ "-transparent", words.text(value) }, {  }) end
	--: is_function(command.transparent, { String }, { OfGm })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGm })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGm })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGm })
	function command.update(value) return made({ "-update", words.text(value) }, {  }) end
	--: is_function(command.update, { String }, { OfGm })
	function command.units(value) return made({ "-units", words.text(value) }, {  }) end
	--: is_function(command.units, { String }, { OfGm })
	function command.unsharp(value) return made({ "-unsharp", words.text(value) }, {  }) end
	--: is_function(command.unsharp, { String }, { OfGm })
	function command.use_pixmap() return made({ "-use-pixmap" }, {}) end
	--: is_function(command.use_pixmap, {  }, { OfGm })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGm })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGm })
	function command.view(value) return made({ "-view", words.text(value) }, {  }) end
	--: is_function(command.view, { String }, { OfGm })
	function command.virtual_pixel(value) return made({ "-virtual-pixel", words.text(value) }, {  }) end
	--: is_function(command.virtual_pixel, { String }, { OfGm })
	function command.visual(value) return made({ "-visual", words.text(value) }, {  }) end
	--: is_function(command.visual, { String }, { OfGm })
	function command.watermark(value) return made({ "-watermark", words.text(value) }, {  }) end
	--: is_function(command.watermark, { String }, { OfGm })
	function command.wave(value) return made({ "-wave", words.text(value) }, {  }) end
	--: is_function(command.wave, { String }, { OfGm })
	function command.white_point(value) return made({ "-white-point", words.text(value) }, {  }) end
	--: is_function(command.white_point, { String }, { OfGm })
	function command.white_threshold(value) return made({ "-white-threshold", words.text(value) }, {  }) end
	--: is_function(command.white_threshold, { String }, { OfGm })
	function command.window(value) return made({ "-window", words.text(value) }, {  }) end
	--: is_function(command.window, { String }, { OfGm })
	function command.window_group() return made({ "-window-group" }, {}) end
	--: is_function(command.window_group, {  }, { OfGm })
	function command.write(value) return made({ "-write", value.path }, { value }) end
	--: is_function(command.write, { Place }, { OfGm })
	M.itself = command
end

--: OfGmAnimate = { is = "gm animate", words = List(String), places = List(Place) }
--: extends(OfGmAnimate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm animate", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmAnimate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "animate" }, list)
	 end
	--: is_function(command.call, { List(OfGmAnimate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmAnimate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmAnimate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmAnimate })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmAnimate })
	function command.backdrop() return made({ "-backdrop" }, {}) end
	--: is_function(command.backdrop, {  }, { OfGmAnimate })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGmAnimate })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGmAnimate })
	function command.borderwidth(value) return made({ "-borderwidth", words.text(value) }, {  }) end
	--: is_function(command.borderwidth, { String }, { OfGmAnimate })
	function command.chop(value) return made({ "-chop", words.text(value) }, {  }) end
	--: is_function(command.chop, { String }, { OfGmAnimate })
	function command.colormap(value) return made({ "-colormap", words.text(value) }, {  }) end
	--: is_function(command.colormap, { String }, { OfGmAnimate })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfGmAnimate })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmAnimate })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGmAnimate })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmAnimate })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmAnimate })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfGmAnimate })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmAnimate })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmAnimate })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmAnimate })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmAnimate })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmAnimate })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGmAnimate })
	function command.foreground(value) return made({ "-foreground", words.text(value) }, {  }) end
	--: is_function(command.foreground, { String }, { OfGmAnimate })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfGmAnimate })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmAnimate })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmAnimate })
	function command.iconGeometry(value) return made({ "-iconGeometry", words.text(value) }, {  }) end
	--: is_function(command.iconGeometry, { String }, { OfGmAnimate })
	function command.iconic() return made({ "-iconic" }, {}) end
	--: is_function(command.iconic, {  }, { OfGmAnimate })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmAnimate })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmAnimate })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmAnimate })
	function command.map(value) return made({ "-map", words.text(value) }, {  }) end
	--: is_function(command.map, { String }, { OfGmAnimate })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmAnimate })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfGmAnimate })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmAnimate })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmAnimate })
	function command.name() return made({ "-name" }, {}) end
	--: is_function(command.name, {  }, { OfGmAnimate })
	function command.noop() return made({ "-noop" }, {}) end
	--: is_function(command.noop, {  }, { OfGmAnimate })
	function command.pause(value) return made({ "-pause", words.text(value) }, {  }) end
	--: is_function(command.pause, { String }, { OfGmAnimate })
	function command.remote() return made({ "-remote" }, {}) end
	--: is_function(command.remote, {  }, { OfGmAnimate })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmAnimate })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmAnimate })
	function command.scenes(value) return made({ "-scenes", words.text(value) }, {  }) end
	--: is_function(command.scenes, { String }, { OfGmAnimate })
	function command.shared_memory() return made({ "-shared-memory" }, {}) end
	--: is_function(command.shared_memory, {  }, { OfGmAnimate })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmAnimate })
	function command.text_font(value) return made({ "-text-font", words.text(value) }, {  }) end
	--: is_function(command.text_font, { String }, { OfGmAnimate })
	function command.title(value) return made({ "-title", words.text(value) }, {  }) end
	--: is_function(command.title, { String }, { OfGmAnimate })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGmAnimate })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmAnimate })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmAnimate })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmAnimate })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmAnimate })
	function command.visual(value) return made({ "-visual", words.text(value) }, {  }) end
	--: is_function(command.visual, { String }, { OfGmAnimate })
	function command.window(value) return made({ "-window", words.text(value) }, {  }) end
	--: is_function(command.window, { String }, { OfGmAnimate })
	M.animate = command
end

--: OfGmBatch = { is = "gm batch", words = List(String), places = List(Place) }
--: extends(OfGmBatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm batch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmBatch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "batch" }, list)
	 end
	--: is_function(command.call, { List(OfGmBatch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmBatch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmBatch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmBatch })
	function command.echo(value) return made({ "-echo", value }, {  }) end
	--: is_function(command.echo, { OneOf("on", "off") }, { OfGmBatch })
	function command.escape(value) return made({ "-escape", value }, {  }) end
	--: is_function(command.escape, { OneOf("unix", "windows") }, { OfGmBatch })
	function command.fail(value) return made({ "-fail", words.text(value) }, {  }) end
	--: is_function(command.fail, { String }, { OfGmBatch })
	function command.feedback(value) return made({ "-feedback", value }, {  }) end
	--: is_function(command.feedback, { OneOf("on", "off") }, { OfGmBatch })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmBatch })
	function command.pass(value) return made({ "-pass", words.text(value) }, {  }) end
	--: is_function(command.pass, { String }, { OfGmBatch })
	function command.prompt(value) return made({ "-prompt", words.text(value) }, {  }) end
	--: is_function(command.prompt, { String }, { OfGmBatch })
	function command.stop_on_error(value) return made({ "-stop-on-error", value }, {  }) end
	--: is_function(command.stop_on_error, { OneOf("on", "off") }, { OfGmBatch })
	M.batch = command
end

--: OfGmBenchmark = { is = "gm benchmark", words = List(String), places = List(Place) }
--: extends(OfGmBenchmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm benchmark", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmBenchmark })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "benchmark" }, list)
	 end
	--: is_function(command.call, { List(OfGmBenchmark) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmBenchmark })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmBenchmark })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmBenchmark })
	function command.duration(value) return made({ "-duration", words.text(value) }, {  }) end
	--: is_function(command.duration, { String }, { OfGmBenchmark })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmBenchmark })
	function command.iterations(value) return made({ "-iterations", words.text(value) }, {  }) end
	--: is_function(command.iterations, { String }, { OfGmBenchmark })
	function command.rawcsv() return made({ "-rawcsv" }, {}) end
	--: is_function(command.rawcsv, {  }, { OfGmBenchmark })
	function command.stepthreads(value) return made({ "-stepthreads", words.text(value) }, {  }) end
	--: is_function(command.stepthreads, { String }, { OfGmBenchmark })
	M.benchmark = command
end

--: OfGmCompare = { is = "gm compare", words = List(String), places = List(Place) }
--: extends(OfGmCompare, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm compare", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmCompare })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "compare" }, list)
	 end
	--: is_function(command.call, { List(OfGmCompare) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmCompare })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmCompare })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmCompare })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmCompare })
	function command.auto_orient() return made({ "-auto-orient" }, {}) end
	--: is_function(command.auto_orient, {  }, { OfGmCompare })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmCompare })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGmCompare })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmCompare })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmCompare })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmCompare })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmCompare })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmCompare })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmCompare })
	function command.file(value) return made({ "-file", value.path }, { value }) end
	--: is_function(command.file, { Place }, { OfGmCompare })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmCompare })
	function command.highlight_color(value) return made({ "-highlight-color", words.text(value) }, {  }) end
	--: is_function(command.highlight_color, { String }, { OfGmCompare })
	function command.highlight_style(value) return made({ "-highlight-style", words.text(value) }, {  }) end
	--: is_function(command.highlight_style, { String }, { OfGmCompare })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmCompare })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmCompare })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmCompare })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmCompare })
	function command.maximum_error(value) return made({ "-maximum-error", words.text(value) }, {  }) end
	--: is_function(command.maximum_error, { String }, { OfGmCompare })
	function command.metric(value) return made({ "-metric", words.text(value) }, {  }) end
	--: is_function(command.metric, { String }, { OfGmCompare })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmCompare })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmCompare })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmCompare })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmCompare })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmCompare })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmCompare })
	M.compare = command
end

--: OfGmComposite = { is = "gm composite", words = List(String), places = List(Place) }
--: extends(OfGmComposite, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm composite", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmComposite })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "composite" }, list)
	 end
	--: is_function(command.call, { List(OfGmComposite) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmComposite })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmComposite })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmComposite })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmComposite })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGmComposite })
	function command.blue_primary(value) return made({ "-blue-primary", words.text(value) }, {  }) end
	--: is_function(command.blue_primary, { String }, { OfGmComposite })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfGmComposite })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmComposite })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGmComposite })
	function command.compose(value) return made({ "-compose", words.text(value) }, {  }) end
	--: is_function(command.compose, { String }, { OfGmComposite })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGmComposite })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmComposite })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmComposite })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmComposite })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmComposite })
	function command.displace(value) return made({ "-displace", words.text(value) }, {  }) end
	--: is_function(command.displace, { String }, { OfGmComposite })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmComposite })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmComposite })
	function command.dissolve(value) return made({ "-dissolve", words.text(value) }, {  }) end
	--: is_function(command.dissolve, { String }, { OfGmComposite })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmComposite })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGmComposite })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmComposite })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGmComposite })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGmComposite })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmComposite })
	function command.gravity(value) return made({ "-gravity", words.text(value) }, {  }) end
	--: is_function(command.gravity, { String }, { OfGmComposite })
	function command.green_primary(value) return made({ "-green-primary", words.text(value) }, {  }) end
	--: is_function(command.green_primary, { String }, { OfGmComposite })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmComposite })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmComposite })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGmComposite })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmComposite })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmComposite })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmComposite })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmComposite })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmComposite })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfGmComposite })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGmComposite })
	function command.profile(value) return made({ "-profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfGmComposite })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfGmComposite })
	function command.recolor(value) return made({ "-recolor", words.text(value) }, {  }) end
	--: is_function(command.recolor, { String }, { OfGmComposite })
	function command.red_primary(value) return made({ "-red-primary", words.text(value) }, {  }) end
	--: is_function(command.red_primary, { String }, { OfGmComposite })
	function command.render() return made({ "-render" }, {}) end
	--: is_function(command.render, {  }, { OfGmComposite })
	function command.repage(value) return made({ "-repage", words.text(value) }, {  }) end
	--: is_function(command.repage, { String }, { OfGmComposite })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfGmComposite })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmComposite })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmComposite })
	function command.scene(value) return made({ "-scene", words.text(value) }, {  }) end
	--: is_function(command.scene, { String }, { OfGmComposite })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfGmComposite })
	function command.plus_set(value) return made({ "+set", words.text(value) }, {  }) end
	--: is_function(command.plus_set, { String }, { OfGmComposite })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfGmComposite })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmComposite })
	function command.stegano(value) return made({ "-stegano", words.text(value) }, {  }) end
	--: is_function(command.stegano, { String }, { OfGmComposite })
	function command.stereo() return made({ "-stereo" }, {}) end
	--: is_function(command.stereo, {  }, { OfGmComposite })
	function command.strip() return made({ "-strip" }, {}) end
	--: is_function(command.strip, {  }, { OfGmComposite })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfGmComposite })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGmComposite })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmComposite })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmComposite })
	function command.units(value) return made({ "-units", words.text(value) }, {  }) end
	--: is_function(command.units, { String }, { OfGmComposite })
	function command.unsharp(value) return made({ "-unsharp", words.text(value) }, {  }) end
	--: is_function(command.unsharp, { String }, { OfGmComposite })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmComposite })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmComposite })
	function command.watermark(value) return made({ "-watermark", words.text(value) }, {  }) end
	--: is_function(command.watermark, { String }, { OfGmComposite })
	function command.white_point(value) return made({ "-white-point", words.text(value) }, {  }) end
	--: is_function(command.white_point, { String }, { OfGmComposite })
	function command.write(value) return made({ "-write", value.path }, { value }) end
	--: is_function(command.write, { Place }, { OfGmComposite })
	M.composite = command
end

--: OfGmConjure = { is = "gm conjure", words = List(String), places = List(Place) }
--: extends(OfGmConjure, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm conjure", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmConjure })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "conjure" }, list)
	 end
	--: is_function(command.call, { List(OfGmConjure) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmConjure })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmConjure })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmConjure })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmConjure })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmConjure })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmConjure })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmConjure })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmConjure })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmConjure })
	M.conjure = command
end

--: OfGmConvert = { is = "gm convert", words = List(String), places = List(Place) }
--: extends(OfGmConvert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm convert", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmConvert })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "convert" }, list)
	 end
	--: is_function(command.call, { List(OfGmConvert) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmConvert })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmConvert })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmConvert })
	function command.adjoin() return made({ "-adjoin" }, {}) end
	--: is_function(command.adjoin, {  }, { OfGmConvert })
	function command.affine(value) return made({ "-affine", words.text(value) }, {  }) end
	--: is_function(command.affine, { String }, { OfGmConvert })
	function command.antialias() return made({ "-antialias" }, {}) end
	--: is_function(command.antialias, {  }, { OfGmConvert })
	function command.append() return made({ "-append" }, {}) end
	--: is_function(command.append, {  }, { OfGmConvert })
	function command.asc_cdl(value) return made({ "-asc-cdl", words.text(value) }, {  }) end
	--: is_function(command.asc_cdl, { String }, { OfGmConvert })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmConvert })
	function command.auto_orient() return made({ "-auto-orient" }, {}) end
	--: is_function(command.auto_orient, {  }, { OfGmConvert })
	function command.average() return made({ "-average" }, {}) end
	--: is_function(command.average, {  }, { OfGmConvert })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGmConvert })
	function command.black_threshold(value) return made({ "-black-threshold", words.text(value) }, {  }) end
	--: is_function(command.black_threshold, { String }, { OfGmConvert })
	function command.blue_primary(value) return made({ "-blue-primary", words.text(value) }, {  }) end
	--: is_function(command.blue_primary, { String }, { OfGmConvert })
	function command.blur(value) return made({ "-blur", words.text(value) }, {  }) end
	--: is_function(command.blur, { String }, { OfGmConvert })
	function command.border(value) return made({ "-border", words.text(value) }, {  }) end
	--: is_function(command.border, { String }, { OfGmConvert })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGmConvert })
	function command.box(value) return made({ "-box", words.text(value) }, {  }) end
	--: is_function(command.box, { String }, { OfGmConvert })
	function command.channel(value) return made({ "-channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfGmConvert })
	function command.charcoal(value) return made({ "-charcoal", words.text(value) }, {  }) end
	--: is_function(command.charcoal, { String }, { OfGmConvert })
	function command.chop(value) return made({ "-chop", words.text(value) }, {  }) end
	--: is_function(command.chop, { String }, { OfGmConvert })
	function command.clip() return made({ "-clip" }, {}) end
	--: is_function(command.clip, {  }, { OfGmConvert })
	function command.coalesce() return made({ "-coalesce" }, {}) end
	--: is_function(command.coalesce, {  }, { OfGmConvert })
	function command.colorize(value) return made({ "-colorize", words.text(value) }, {  }) end
	--: is_function(command.colorize, { String }, { OfGmConvert })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfGmConvert })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmConvert })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGmConvert })
	function command.compose(value) return made({ "-compose", words.text(value) }, {  }) end
	--: is_function(command.compose, { String }, { OfGmConvert })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGmConvert })
	function command.contrast() return made({ "-contrast" }, {}) end
	--: is_function(command.contrast, {  }, { OfGmConvert })
	function command.convolve(value) return made({ "-convolve", words.text(value) }, {  }) end
	--: is_function(command.convolve, { String }, { OfGmConvert })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGmConvert })
	function command.cycle(value) return made({ "-cycle", words.text(value) }, {  }) end
	--: is_function(command.cycle, { String }, { OfGmConvert })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmConvert })
	function command.deconstruct() return made({ "-deconstruct" }, {}) end
	--: is_function(command.deconstruct, {  }, { OfGmConvert })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmConvert })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfGmConvert })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmConvert })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmConvert })
	function command.despeckle() return made({ "-despeckle" }, {}) end
	--: is_function(command.despeckle, {  }, { OfGmConvert })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmConvert })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmConvert })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmConvert })
	function command.draw(value) return made({ "-draw", words.text(value) }, {  }) end
	--: is_function(command.draw, { String }, { OfGmConvert })
	function command.edge(value) return made({ "-edge", words.text(value) }, {  }) end
	--: is_function(command.edge, { String }, { OfGmConvert })
	function command.emboss(value) return made({ "-emboss", words.text(value) }, {  }) end
	--: is_function(command.emboss, { String }, { OfGmConvert })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGmConvert })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmConvert })
	function command.enhance() return made({ "-enhance" }, {}) end
	--: is_function(command.enhance, {  }, { OfGmConvert })
	function command.equalize() return made({ "-equalize" }, {}) end
	--: is_function(command.equalize, {  }, { OfGmConvert })
	function command.extent(value) return made({ "-extent", words.text(value) }, {  }) end
	--: is_function(command.extent, { String }, { OfGmConvert })
	function command.fill(value) return made({ "-fill", words.text(value) }, {  }) end
	--: is_function(command.fill, { String }, { OfGmConvert })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGmConvert })
	function command.flatten() return made({ "-flatten" }, {}) end
	--: is_function(command.flatten, {  }, { OfGmConvert })
	function command.flip() return made({ "-flip" }, {}) end
	--: is_function(command.flip, {  }, { OfGmConvert })
	function command.flop() return made({ "-flop" }, {}) end
	--: is_function(command.flop, {  }, { OfGmConvert })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGmConvert })
	function command.format(value) return made({ "-format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGmConvert })
	function command.frame(value) return made({ "-frame", words.text(value) }, {  }) end
	--: is_function(command.frame, { String }, { OfGmConvert })
	function command.fuzz(value) return made({ "-fuzz", words.text(value) }, {  }) end
	--: is_function(command.fuzz, { String }, { OfGmConvert })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfGmConvert })
	function command.gaussian(value) return made({ "-gaussian", words.text(value) }, {  }) end
	--: is_function(command.gaussian, { String }, { OfGmConvert })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmConvert })
	function command.gravity(value) return made({ "-gravity", words.text(value) }, {  }) end
	--: is_function(command.gravity, { String }, { OfGmConvert })
	function command.green_primary(value) return made({ "-green-primary", words.text(value) }, {  }) end
	--: is_function(command.green_primary, { String }, { OfGmConvert })
	function command.hald_clut(value) return made({ "-hald-clut", words.text(value) }, {  }) end
	--: is_function(command.hald_clut, { String }, { OfGmConvert })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmConvert })
	function command.implode(value) return made({ "-implode", words.text(value) }, {  }) end
	--: is_function(command.implode, { String }, { OfGmConvert })
	function command.intent(value) return made({ "-intent", words.text(value) }, {  }) end
	--: is_function(command.intent, { String }, { OfGmConvert })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmConvert })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGmConvert })
	function command.lat(value) return made({ "-lat", words.text(value) }, {  }) end
	--: is_function(command.lat, { String }, { OfGmConvert })
	function command.level(value) return made({ "-level", words.text(value) }, {  }) end
	--: is_function(command.level, { String }, { OfGmConvert })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmConvert })
	function command.list(value) return made({ "-list", words.text(value) }, {  }) end
	--: is_function(command.list, { String }, { OfGmConvert })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmConvert })
	function command.loop(value) return made({ "-loop", words.text(value) }, {  }) end
	--: is_function(command.loop, { String }, { OfGmConvert })
	function command.magnify() return made({ "-magnify" }, {}) end
	--: is_function(command.magnify, {  }, { OfGmConvert })
	function command.map(value) return made({ "-map", value.path }, { value }) end
	--: is_function(command.map, { Place }, { OfGmConvert })
	function command.mask(value) return made({ "-mask", value.path }, { value }) end
	--: is_function(command.mask, { Place }, { OfGmConvert })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmConvert })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfGmConvert })
	function command.median(value) return made({ "-median", words.text(value) }, {  }) end
	--: is_function(command.median, { String }, { OfGmConvert })
	function command.minify(value) return made({ "-minify", words.text(value) }, {  }) end
	--: is_function(command.minify, { String }, { OfGmConvert })
	function command.modulate(value) return made({ "-modulate", words.text(value) }, {  }) end
	--: is_function(command.modulate, { String }, { OfGmConvert })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmConvert })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmConvert })
	function command.morph(value) return made({ "-morph", words.text(value) }, {  }) end
	--: is_function(command.morph, { String }, { OfGmConvert })
	function command.mosaic() return made({ "-mosaic" }, {}) end
	--: is_function(command.mosaic, {  }, { OfGmConvert })
	function command.motion_blur(value) return made({ "-motion-blur", words.text(value) }, {  }) end
	--: is_function(command.motion_blur, { String }, { OfGmConvert })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfGmConvert })
	function command.noise(value) return made({ "-noise", words.text(value) }, {  }) end
	--: is_function(command.noise, { String }, { OfGmConvert })
	function command.noop() return made({ "-noop" }, {}) end
	--: is_function(command.noop, {  }, { OfGmConvert })
	function command.normalize() return made({ "-normalize" }, {}) end
	--: is_function(command.normalize, {  }, { OfGmConvert })
	function command.opaque(value) return made({ "-opaque", words.text(value) }, {  }) end
	--: is_function(command.opaque, { String }, { OfGmConvert })
	function command.operator(value, value_2, value_3) return made({ "-operator", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.operator, { String, String, String }, { OfGmConvert })
	function command.ordered_dither(value, value_2) return made({ "-ordered-dither", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.ordered_dither, { String, String }, { OfGmConvert })
	function command.orient(value) return made({ "-orient", words.text(value) }, {  }) end
	--: is_function(command.orient, { String }, { OfGmConvert })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGmConvert })
	function command.paint(value) return made({ "-paint", words.text(value) }, {  }) end
	--: is_function(command.paint, { String }, { OfGmConvert })
	function command.pen(value) return made({ "-pen", words.text(value) }, {  }) end
	--: is_function(command.pen, { String }, { OfGmConvert })
	function command.ping() return made({ "-ping" }, {}) end
	--: is_function(command.ping, {  }, { OfGmConvert })
	function command.pointsize(value) return made({ "-pointsize", words.text(value) }, {  }) end
	--: is_function(command.pointsize, { String }, { OfGmConvert })
	function command.preview(value) return made({ "-preview", words.text(value) }, {  }) end
	--: is_function(command.preview, { String }, { OfGmConvert })
	function command.process(value) return made({ "-process", words.text(value) }, {  }) end
	--: is_function(command.process, { String }, { OfGmConvert })
	function command.profile(value) return made({ "-profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfGmConvert })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfGmConvert })
	function command.raise(value) return made({ "-raise", words.text(value) }, {  }) end
	--: is_function(command.raise, { String }, { OfGmConvert })
	function command.random_threshold(value, value_2) return made({ "-random-threshold", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.random_threshold, { String, String }, { OfGmConvert })
	function command.recolor(value) return made({ "-recolor", words.text(value) }, {  }) end
	--: is_function(command.recolor, { String }, { OfGmConvert })
	function command.red_primary(value) return made({ "-red-primary", words.text(value) }, {  }) end
	--: is_function(command.red_primary, { String }, { OfGmConvert })
	function command.region(value) return made({ "-region", words.text(value) }, {  }) end
	--: is_function(command.region, { String }, { OfGmConvert })
	function command.render() return made({ "-render" }, {}) end
	--: is_function(command.render, {  }, { OfGmConvert })
	function command.repage(value) return made({ "-repage", words.text(value) }, {  }) end
	--: is_function(command.repage, { String }, { OfGmConvert })
	function command.resample(value) return made({ "-resample", words.text(value) }, {  }) end
	--: is_function(command.resample, { String }, { OfGmConvert })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfGmConvert })
	function command.roll(value) return made({ "-roll", words.text(value) }, {  }) end
	--: is_function(command.roll, { String }, { OfGmConvert })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmConvert })
	function command.sample(value) return made({ "-sample", words.text(value) }, {  }) end
	--: is_function(command.sample, { String }, { OfGmConvert })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmConvert })
	function command.scale(value) return made({ "-scale", words.text(value) }, {  }) end
	--: is_function(command.scale, { String }, { OfGmConvert })
	function command.scene(value) return made({ "-scene", words.text(value) }, {  }) end
	--: is_function(command.scene, { String }, { OfGmConvert })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfGmConvert })
	function command.plus_set(value) return made({ "+set", words.text(value) }, {  }) end
	--: is_function(command.plus_set, { String }, { OfGmConvert })
	function command.segment(value) return made({ "-segment", words.text(value) }, {  }) end
	--: is_function(command.segment, { String }, { OfGmConvert })
	function command.shade(value) return made({ "-shade", words.text(value) }, {  }) end
	--: is_function(command.shade, { String }, { OfGmConvert })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfGmConvert })
	function command.shave(value) return made({ "-shave", words.text(value) }, {  }) end
	--: is_function(command.shave, { String }, { OfGmConvert })
	function command.shear(value) return made({ "-shear", words.text(value) }, {  }) end
	--: is_function(command.shear, { String }, { OfGmConvert })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmConvert })
	function command.solarize(value) return made({ "-solarize", words.text(value) }, {  }) end
	--: is_function(command.solarize, { String }, { OfGmConvert })
	function command.spread(value) return made({ "-spread", words.text(value) }, {  }) end
	--: is_function(command.spread, { String }, { OfGmConvert })
	function command.strip() return made({ "-strip" }, {}) end
	--: is_function(command.strip, {  }, { OfGmConvert })
	function command.stroke(value) return made({ "-stroke", words.text(value) }, {  }) end
	--: is_function(command.stroke, { String }, { OfGmConvert })
	function command.strokewidth(value) return made({ "-strokewidth", words.text(value) }, {  }) end
	--: is_function(command.strokewidth, { String }, { OfGmConvert })
	function command.swirl(value) return made({ "-swirl", words.text(value) }, {  }) end
	--: is_function(command.swirl, { String }, { OfGmConvert })
	function command.texture(value) return made({ "-texture", value.path }, { value }) end
	--: is_function(command.texture, { Place }, { OfGmConvert })
	function command.threshold(value) return made({ "-threshold", words.text(value) }, {  }) end
	--: is_function(command.threshold, { String }, { OfGmConvert })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfGmConvert })
	function command.tile(value) return made({ "-tile", value.path }, { value }) end
	--: is_function(command.tile, { Place }, { OfGmConvert })
	function command.transform() return made({ "-transform" }, {}) end
	--: is_function(command.transform, {  }, { OfGmConvert })
	function command.transparent(value) return made({ "-transparent", words.text(value) }, {  }) end
	--: is_function(command.transparent, { String }, { OfGmConvert })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGmConvert })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmConvert })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmConvert })
	function command.units(value) return made({ "-units", words.text(value) }, {  }) end
	--: is_function(command.units, { String }, { OfGmConvert })
	function command.unsharp(value) return made({ "-unsharp", words.text(value) }, {  }) end
	--: is_function(command.unsharp, { String }, { OfGmConvert })
	function command.use_pixmap() return made({ "-use-pixmap" }, {}) end
	--: is_function(command.use_pixmap, {  }, { OfGmConvert })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmConvert })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmConvert })
	function command.view(value) return made({ "-view", words.text(value) }, {  }) end
	--: is_function(command.view, { String }, { OfGmConvert })
	function command.virtual_pixel(value) return made({ "-virtual-pixel", words.text(value) }, {  }) end
	--: is_function(command.virtual_pixel, { String }, { OfGmConvert })
	function command.wave(value) return made({ "-wave", words.text(value) }, {  }) end
	--: is_function(command.wave, { String }, { OfGmConvert })
	function command.white_point(value) return made({ "-white-point", words.text(value) }, {  }) end
	--: is_function(command.white_point, { String }, { OfGmConvert })
	function command.white_threshold(value) return made({ "-white-threshold", words.text(value) }, {  }) end
	--: is_function(command.white_threshold, { String }, { OfGmConvert })
	function command.write(value) return made({ "-write", value.path }, { value }) end
	--: is_function(command.write, { Place }, { OfGmConvert })
	M.convert = command
end

--: OfGmDisplay = { is = "gm display", words = List(String), places = List(Place) }
--: extends(OfGmDisplay, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm display", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmDisplay })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "display" }, list)
	 end
	--: is_function(command.call, { List(OfGmDisplay) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmDisplay })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmDisplay })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmDisplay })
	function command.colors() return made({ "-colors" }, {}) end
	--: is_function(command.colors, {  }, { OfGmDisplay })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmDisplay })
	function command.backdrop() return made({ "-backdrop" }, {}) end
	--: is_function(command.backdrop, {  }, { OfGmDisplay })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGmDisplay })
	function command.border(value) return made({ "-border", words.text(value) }, {  }) end
	--: is_function(command.border, { String }, { OfGmDisplay })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGmDisplay })
	function command.borderwidth(value) return made({ "-borderwidth", words.text(value) }, {  }) end
	--: is_function(command.borderwidth, { String }, { OfGmDisplay })
	function command.colormap(value) return made({ "-colormap", words.text(value) }, {  }) end
	--: is_function(command.colormap, { String }, { OfGmDisplay })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmDisplay })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGmDisplay })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGmDisplay })
	function command.contrast() return made({ "-contrast" }, {}) end
	--: is_function(command.contrast, {  }, { OfGmDisplay })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGmDisplay })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmDisplay })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmDisplay })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfGmDisplay })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmDisplay })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmDisplay })
	function command.despeckle() return made({ "-despeckle" }, {}) end
	--: is_function(command.despeckle, {  }, { OfGmDisplay })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmDisplay })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmDisplay })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmDisplay })
	function command.edge(value) return made({ "-edge", words.text(value) }, {  }) end
	--: is_function(command.edge, { String }, { OfGmDisplay })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmDisplay })
	function command.enhance() return made({ "-enhance" }, {}) end
	--: is_function(command.enhance, {  }, { OfGmDisplay })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGmDisplay })
	function command.flip() return made({ "-flip" }, {}) end
	--: is_function(command.flip, {  }, { OfGmDisplay })
	function command.flop() return made({ "-flop" }, {}) end
	--: is_function(command.flop, {  }, { OfGmDisplay })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGmDisplay })
	function command.foreground(value) return made({ "-foreground", words.text(value) }, {  }) end
	--: is_function(command.foreground, { String }, { OfGmDisplay })
	function command.frame(value) return made({ "-frame", words.text(value) }, {  }) end
	--: is_function(command.frame, { String }, { OfGmDisplay })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfGmDisplay })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmDisplay })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmDisplay })
	function command.iconGeometry(value) return made({ "-iconGeometry", words.text(value) }, {  }) end
	--: is_function(command.iconGeometry, { String }, { OfGmDisplay })
	function command.iconic() return made({ "-iconic" }, {}) end
	--: is_function(command.iconic, {  }, { OfGmDisplay })
	function command.immutable() return made({ "-immutable" }, {}) end
	--: is_function(command.immutable, {  }, { OfGmDisplay })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmDisplay })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGmDisplay })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmDisplay })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmDisplay })
	function command.magnify(value) return made({ "-magnify", words.text(value) }, {  }) end
	--: is_function(command.magnify, { String }, { OfGmDisplay })
	function command.map(value) return made({ "-map", words.text(value) }, {  }) end
	--: is_function(command.map, { String }, { OfGmDisplay })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmDisplay })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfGmDisplay })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmDisplay })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmDisplay })
	function command.name() return made({ "-name" }, {}) end
	--: is_function(command.name, {  }, { OfGmDisplay })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfGmDisplay })
	function command.noop() return made({ "-noop" }, {}) end
	--: is_function(command.noop, {  }, { OfGmDisplay })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGmDisplay })
	function command.plus_progress() return made({ "+progress" }, {}) end
	--: is_function(command.plus_progress, {  }, { OfGmDisplay })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfGmDisplay })
	function command.raise(value) return made({ "-raise", words.text(value) }, {  }) end
	--: is_function(command.raise, { String }, { OfGmDisplay })
	function command.remote() return made({ "-remote" }, {}) end
	--: is_function(command.remote, {  }, { OfGmDisplay })
	function command.roll(value) return made({ "-roll", words.text(value) }, {  }) end
	--: is_function(command.roll, { String }, { OfGmDisplay })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmDisplay })
	function command.sample(value) return made({ "-sample", words.text(value) }, {  }) end
	--: is_function(command.sample, { String }, { OfGmDisplay })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmDisplay })
	function command.scenes(value) return made({ "-scenes", words.text(value) }, {  }) end
	--: is_function(command.scenes, { String }, { OfGmDisplay })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfGmDisplay })
	function command.plus_set(value) return made({ "+set", words.text(value) }, {  }) end
	--: is_function(command.plus_set, { String }, { OfGmDisplay })
	function command.segment(value) return made({ "-segment", words.text(value) }, {  }) end
	--: is_function(command.segment, { String }, { OfGmDisplay })
	function command.shared_memory() return made({ "-shared-memory" }, {}) end
	--: is_function(command.shared_memory, {  }, { OfGmDisplay })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfGmDisplay })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmDisplay })
	function command.text_font(value) return made({ "-text-font", words.text(value) }, {  }) end
	--: is_function(command.text_font, { String }, { OfGmDisplay })
	function command.texture(value) return made({ "-texture", value.path }, { value }) end
	--: is_function(command.texture, { Place }, { OfGmDisplay })
	function command.title(value) return made({ "-title", words.text(value) }, {  }) end
	--: is_function(command.title, { String }, { OfGmDisplay })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGmDisplay })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmDisplay })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmDisplay })
	function command.update(value) return made({ "-update", words.text(value) }, {  }) end
	--: is_function(command.update, { String }, { OfGmDisplay })
	function command.use_pixmap() return made({ "-use-pixmap" }, {}) end
	--: is_function(command.use_pixmap, {  }, { OfGmDisplay })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmDisplay })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmDisplay })
	function command.visual(value) return made({ "-visual", words.text(value) }, {  }) end
	--: is_function(command.visual, { String }, { OfGmDisplay })
	function command.window(value) return made({ "-window", words.text(value) }, {  }) end
	--: is_function(command.window, { String }, { OfGmDisplay })
	function command.window_group() return made({ "-window-group" }, {}) end
	--: is_function(command.window_group, {  }, { OfGmDisplay })
	function command.write(value) return made({ "-write", value.path }, { value }) end
	--: is_function(command.write, { Place }, { OfGmDisplay })
	function command._90() return made({ "-90" }, {}) end
	--: is_function(command._90, {  }, { OfGmDisplay })
	function command._45() return made({ "-45" }, {}) end
	--: is_function(command._45, {  }, { OfGmDisplay })
	function command._30() return made({ "-30" }, {}) end
	--: is_function(command._30, {  }, { OfGmDisplay })
	M.display = command
end

--: OfGmIdentify = { is = "gm identify", words = List(String), places = List(Place) }
--: extends(OfGmIdentify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm identify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmIdentify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "identify" }, list)
	 end
	--: is_function(command.call, { List(OfGmIdentify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmIdentify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmIdentify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmIdentify })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmIdentify })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmIdentify })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmIdentify })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmIdentify })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmIdentify })
	function command.format(value) return made({ "-format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGmIdentify })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmIdentify })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmIdentify })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmIdentify })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmIdentify })
	function command.ping() return made({ "-ping" }, {}) end
	--: is_function(command.ping, {  }, { OfGmIdentify })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmIdentify })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmIdentify })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmIdentify })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmIdentify })
	M.identify = command
end

--: OfGmImport = { is = "gm import", words = List(String), places = List(Place) }
--: extends(OfGmImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm import", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmImport })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "import" }, list)
	 end
	--: is_function(command.call, { List(OfGmImport) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmImport })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmImport })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmImport })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGmImport })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfGmImport })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmImport })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGmImport })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGmImport })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmImport })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmImport })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfGmImport })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmImport })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmImport })
	function command.descend() return made({ "-descend" }, {}) end
	--: is_function(command.descend, {  }, { OfGmImport })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmImport })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmImport })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmImport })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGmImport })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmImport })
	function command.frame() return made({ "-frame" }, {}) end
	--: is_function(command.frame, {  }, { OfGmImport })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmImport })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmImport })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmImport })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGmImport })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmImport })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmImport })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmImport })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmImport })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfGmImport })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGmImport })
	function command.pause(value) return made({ "-pause", words.text(value) }, {  }) end
	--: is_function(command.pause, { String }, { OfGmImport })
	function command.ping() return made({ "-ping" }, {}) end
	--: is_function(command.ping, {  }, { OfGmImport })
	function command.pointsize(value) return made({ "-pointsize", words.text(value) }, {  }) end
	--: is_function(command.pointsize, { String }, { OfGmImport })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfGmImport })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfGmImport })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmImport })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmImport })
	function command.scene(value) return made({ "-scene", words.text(value) }, {  }) end
	--: is_function(command.scene, { String }, { OfGmImport })
	function command.screen() return made({ "-screen" }, {}) end
	--: is_function(command.screen, {  }, { OfGmImport })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfGmImport })
	function command.plus_set(value) return made({ "+set", words.text(value) }, {  }) end
	--: is_function(command.plus_set, { String }, { OfGmImport })
	function command.silent() return made({ "-silent" }, {}) end
	--: is_function(command.silent, {  }, { OfGmImport })
	function command.snaps(value) return made({ "-snaps", words.text(value) }, {  }) end
	--: is_function(command.snaps, { String }, { OfGmImport })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfGmImport })
	function command.transparent(value) return made({ "-transparent", words.text(value) }, {  }) end
	--: is_function(command.transparent, { String }, { OfGmImport })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmImport })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmImport })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmImport })
	M.import = command
end

--: OfGmMogrify = { is = "gm mogrify", words = List(String), places = List(Place) }
--: extends(OfGmMogrify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm mogrify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmMogrify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "mogrify" }, list)
	 end
	--: is_function(command.call, { List(OfGmMogrify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmMogrify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmMogrify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmMogrify })
	function command.affine(value) return made({ "-affine", words.text(value) }, {  }) end
	--: is_function(command.affine, { String }, { OfGmMogrify })
	function command.antialias() return made({ "-antialias" }, {}) end
	--: is_function(command.antialias, {  }, { OfGmMogrify })
	function command.asc_cdl(value) return made({ "-asc-cdl", words.text(value) }, {  }) end
	--: is_function(command.asc_cdl, { String }, { OfGmMogrify })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmMogrify })
	function command.auto_orient() return made({ "-auto-orient" }, {}) end
	--: is_function(command.auto_orient, {  }, { OfGmMogrify })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGmMogrify })
	function command.black_threshold(value) return made({ "-black-threshold", words.text(value) }, {  }) end
	--: is_function(command.black_threshold, { String }, { OfGmMogrify })
	function command.blue_primary(value) return made({ "-blue-primary", words.text(value) }, {  }) end
	--: is_function(command.blue_primary, { String }, { OfGmMogrify })
	function command.blur(value) return made({ "-blur", words.text(value) }, {  }) end
	--: is_function(command.blur, { String }, { OfGmMogrify })
	function command.border(value) return made({ "-border", words.text(value) }, {  }) end
	--: is_function(command.border, { String }, { OfGmMogrify })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGmMogrify })
	function command.channel(value) return made({ "-channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfGmMogrify })
	function command.charcoal(value) return made({ "-charcoal", words.text(value) }, {  }) end
	--: is_function(command.charcoal, { String }, { OfGmMogrify })
	function command.colorize(value) return made({ "-colorize", words.text(value) }, {  }) end
	--: is_function(command.colorize, { String }, { OfGmMogrify })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfGmMogrify })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmMogrify })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGmMogrify })
	function command.compose(value) return made({ "-compose", words.text(value) }, {  }) end
	--: is_function(command.compose, { String }, { OfGmMogrify })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGmMogrify })
	function command.contrast() return made({ "-contrast" }, {}) end
	--: is_function(command.contrast, {  }, { OfGmMogrify })
	function command.convolve(value) return made({ "-convolve", words.text(value) }, {  }) end
	--: is_function(command.convolve, { String }, { OfGmMogrify })
	function command.create_directories() return made({ "-create-directories" }, {}) end
	--: is_function(command.create_directories, {  }, { OfGmMogrify })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGmMogrify })
	function command.cycle(value) return made({ "-cycle", words.text(value) }, {  }) end
	--: is_function(command.cycle, { String }, { OfGmMogrify })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmMogrify })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmMogrify })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfGmMogrify })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmMogrify })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmMogrify })
	function command.despeckle() return made({ "-despeckle" }, {}) end
	--: is_function(command.despeckle, {  }, { OfGmMogrify })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmMogrify })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmMogrify })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmMogrify })
	function command.draw(value) return made({ "-draw", words.text(value) }, {  }) end
	--: is_function(command.draw, { String }, { OfGmMogrify })
	function command.edge(value) return made({ "-edge", words.text(value) }, {  }) end
	--: is_function(command.edge, { String }, { OfGmMogrify })
	function command.emboss(value) return made({ "-emboss", words.text(value) }, {  }) end
	--: is_function(command.emboss, { String }, { OfGmMogrify })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGmMogrify })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmMogrify })
	function command.enhance() return made({ "-enhance" }, {}) end
	--: is_function(command.enhance, {  }, { OfGmMogrify })
	function command.equalize() return made({ "-equalize" }, {}) end
	--: is_function(command.equalize, {  }, { OfGmMogrify })
	function command.extent(value) return made({ "-extent", words.text(value) }, {  }) end
	--: is_function(command.extent, { String }, { OfGmMogrify })
	function command.fill(value) return made({ "-fill", words.text(value) }, {  }) end
	--: is_function(command.fill, { String }, { OfGmMogrify })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGmMogrify })
	function command.flip() return made({ "-flip" }, {}) end
	--: is_function(command.flip, {  }, { OfGmMogrify })
	function command.flop() return made({ "-flop" }, {}) end
	--: is_function(command.flop, {  }, { OfGmMogrify })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGmMogrify })
	function command.format(value) return made({ "-format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfGmMogrify })
	function command.frame(value) return made({ "-frame", words.text(value) }, {  }) end
	--: is_function(command.frame, { String }, { OfGmMogrify })
	function command.fuzz(value) return made({ "-fuzz", words.text(value) }, {  }) end
	--: is_function(command.fuzz, { String }, { OfGmMogrify })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfGmMogrify })
	function command.gaussian(value) return made({ "-gaussian", words.text(value) }, {  }) end
	--: is_function(command.gaussian, { String }, { OfGmMogrify })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmMogrify })
	function command.gravity(value) return made({ "-gravity", words.text(value) }, {  }) end
	--: is_function(command.gravity, { String }, { OfGmMogrify })
	function command.green_primary(value) return made({ "-green-primary", words.text(value) }, {  }) end
	--: is_function(command.green_primary, { String }, { OfGmMogrify })
	function command.hald_clut(value) return made({ "-hald-clut", words.text(value) }, {  }) end
	--: is_function(command.hald_clut, { String }, { OfGmMogrify })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmMogrify })
	function command.implode(value) return made({ "-implode", words.text(value) }, {  }) end
	--: is_function(command.implode, { String }, { OfGmMogrify })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmMogrify })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGmMogrify })
	function command.lat(value) return made({ "-lat", words.text(value) }, {  }) end
	--: is_function(command.lat, { String }, { OfGmMogrify })
	function command.level(value) return made({ "-level", words.text(value) }, {  }) end
	--: is_function(command.level, { String }, { OfGmMogrify })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmMogrify })
	function command.linewidth() return made({ "-linewidth" }, {}) end
	--: is_function(command.linewidth, {  }, { OfGmMogrify })
	function command.list(value) return made({ "-list", words.text(value) }, {  }) end
	--: is_function(command.list, { String }, { OfGmMogrify })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmMogrify })
	function command.loop(value) return made({ "-loop", words.text(value) }, {  }) end
	--: is_function(command.loop, { String }, { OfGmMogrify })
	function command.magnify() return made({ "-magnify" }, {}) end
	--: is_function(command.magnify, {  }, { OfGmMogrify })
	function command.map(value) return made({ "-map", value.path }, { value }) end
	--: is_function(command.map, { Place }, { OfGmMogrify })
	function command.mask(value) return made({ "-mask", value.path }, { value }) end
	--: is_function(command.mask, { Place }, { OfGmMogrify })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmMogrify })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfGmMogrify })
	function command.median(value) return made({ "-median", words.text(value) }, {  }) end
	--: is_function(command.median, { String }, { OfGmMogrify })
	function command.minify(value) return made({ "-minify", words.text(value) }, {  }) end
	--: is_function(command.minify, { String }, { OfGmMogrify })
	function command.modulate(value) return made({ "-modulate", words.text(value) }, {  }) end
	--: is_function(command.modulate, { String }, { OfGmMogrify })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmMogrify })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmMogrify })
	function command.motion_blur(value) return made({ "-motion-blur", words.text(value) }, {  }) end
	--: is_function(command.motion_blur, { String }, { OfGmMogrify })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfGmMogrify })
	function command.noise(value) return made({ "-noise", words.text(value) }, {  }) end
	--: is_function(command.noise, { String }, { OfGmMogrify })
	function command.noop() return made({ "-noop" }, {}) end
	--: is_function(command.noop, {  }, { OfGmMogrify })
	function command.normalize() return made({ "-normalize" }, {}) end
	--: is_function(command.normalize, {  }, { OfGmMogrify })
	function command.opaque(value) return made({ "-opaque", words.text(value) }, {  }) end
	--: is_function(command.opaque, { String }, { OfGmMogrify })
	function command.operator(value, value_2, value_3) return made({ "-operator", words.text(value), words.text(value_2), words.text(value_3) }, {  }) end
	--: is_function(command.operator, { String, String, String }, { OfGmMogrify })
	function command.ordered_dither(value, value_2) return made({ "-ordered-dither", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.ordered_dither, { String, String }, { OfGmMogrify })
	function command.output_directory(value) return made({ "-output-directory", value.path }, { value }) end
	--: is_function(command.output_directory, { Place }, { OfGmMogrify })
	function command.orient(value) return made({ "-orient", words.text(value) }, {  }) end
	--: is_function(command.orient, { String }, { OfGmMogrify })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGmMogrify })
	function command.paint(value) return made({ "-paint", words.text(value) }, {  }) end
	--: is_function(command.paint, { String }, { OfGmMogrify })
	function command.pen(value) return made({ "-pen", words.text(value) }, {  }) end
	--: is_function(command.pen, { String }, { OfGmMogrify })
	function command.pointsize(value) return made({ "-pointsize", words.text(value) }, {  }) end
	--: is_function(command.pointsize, { String }, { OfGmMogrify })
	function command.profile(value) return made({ "-profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfGmMogrify })
	function command.preserve_timestamp() return made({ "-preserve-timestamp" }, {}) end
	--: is_function(command.preserve_timestamp, {  }, { OfGmMogrify })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfGmMogrify })
	function command.raise(value) return made({ "-raise", words.text(value) }, {  }) end
	--: is_function(command.raise, { String }, { OfGmMogrify })
	function command.random_threshold(value, value_2) return made({ "-random-threshold", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.random_threshold, { String, String }, { OfGmMogrify })
	function command.recolor(value) return made({ "-recolor", words.text(value) }, {  }) end
	--: is_function(command.recolor, { String }, { OfGmMogrify })
	function command.red_primary(value) return made({ "-red-primary", words.text(value) }, {  }) end
	--: is_function(command.red_primary, { String }, { OfGmMogrify })
	function command.region(value) return made({ "-region", words.text(value) }, {  }) end
	--: is_function(command.region, { String }, { OfGmMogrify })
	function command.render() return made({ "-render" }, {}) end
	--: is_function(command.render, {  }, { OfGmMogrify })
	function command.repage(value) return made({ "-repage", words.text(value) }, {  }) end
	--: is_function(command.repage, { String }, { OfGmMogrify })
	function command.resample(value) return made({ "-resample", words.text(value) }, {  }) end
	--: is_function(command.resample, { String }, { OfGmMogrify })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfGmMogrify })
	function command.roll(value) return made({ "-roll", words.text(value) }, {  }) end
	--: is_function(command.roll, { String }, { OfGmMogrify })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmMogrify })
	function command.sample(value) return made({ "-sample", words.text(value) }, {  }) end
	--: is_function(command.sample, { String }, { OfGmMogrify })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmMogrify })
	function command.scale(value) return made({ "-scale", words.text(value) }, {  }) end
	--: is_function(command.scale, { String }, { OfGmMogrify })
	function command.scene(value) return made({ "-scene", words.text(value) }, {  }) end
	--: is_function(command.scene, { String }, { OfGmMogrify })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfGmMogrify })
	function command.plus_set(value) return made({ "+set", words.text(value) }, {  }) end
	--: is_function(command.plus_set, { String }, { OfGmMogrify })
	function command.segment(value) return made({ "-segment", words.text(value) }, {  }) end
	--: is_function(command.segment, { String }, { OfGmMogrify })
	function command.shade(value) return made({ "-shade", words.text(value) }, {  }) end
	--: is_function(command.shade, { String }, { OfGmMogrify })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfGmMogrify })
	function command.shave(value) return made({ "-shave", words.text(value) }, {  }) end
	--: is_function(command.shave, { String }, { OfGmMogrify })
	function command.shear(value) return made({ "-shear", words.text(value) }, {  }) end
	--: is_function(command.shear, { String }, { OfGmMogrify })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmMogrify })
	function command.solarize(value) return made({ "-solarize", words.text(value) }, {  }) end
	--: is_function(command.solarize, { String }, { OfGmMogrify })
	function command.spread(value) return made({ "-spread", words.text(value) }, {  }) end
	--: is_function(command.spread, { String }, { OfGmMogrify })
	function command.strip() return made({ "-strip" }, {}) end
	--: is_function(command.strip, {  }, { OfGmMogrify })
	function command.stroke(value) return made({ "-stroke", words.text(value) }, {  }) end
	--: is_function(command.stroke, { String }, { OfGmMogrify })
	function command.strokewidth(value) return made({ "-strokewidth", words.text(value) }, {  }) end
	--: is_function(command.strokewidth, { String }, { OfGmMogrify })
	function command.swirl(value) return made({ "-swirl", words.text(value) }, {  }) end
	--: is_function(command.swirl, { String }, { OfGmMogrify })
	function command.texture(value) return made({ "-texture", value.path }, { value }) end
	--: is_function(command.texture, { Place }, { OfGmMogrify })
	function command.threshold(value) return made({ "-threshold", words.text(value) }, {  }) end
	--: is_function(command.threshold, { String }, { OfGmMogrify })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfGmMogrify })
	function command.tile(value) return made({ "-tile", value.path }, { value }) end
	--: is_function(command.tile, { Place }, { OfGmMogrify })
	function command.transform() return made({ "-transform" }, {}) end
	--: is_function(command.transform, {  }, { OfGmMogrify })
	function command.transparent(value) return made({ "-transparent", words.text(value) }, {  }) end
	--: is_function(command.transparent, { String }, { OfGmMogrify })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGmMogrify })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmMogrify })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmMogrify })
	function command.units(value) return made({ "-units", words.text(value) }, {  }) end
	--: is_function(command.units, { String }, { OfGmMogrify })
	function command.unsharp(value) return made({ "-unsharp", words.text(value) }, {  }) end
	--: is_function(command.unsharp, { String }, { OfGmMogrify })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmMogrify })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmMogrify })
	function command.view(value) return made({ "-view", words.text(value) }, {  }) end
	--: is_function(command.view, { String }, { OfGmMogrify })
	function command.virtual_pixel(value) return made({ "-virtual-pixel", words.text(value) }, {  }) end
	--: is_function(command.virtual_pixel, { String }, { OfGmMogrify })
	function command.wave(value) return made({ "-wave", words.text(value) }, {  }) end
	--: is_function(command.wave, { String }, { OfGmMogrify })
	function command.white_point(value) return made({ "-white-point", words.text(value) }, {  }) end
	--: is_function(command.white_point, { String }, { OfGmMogrify })
	function command.white_threshold(value) return made({ "-white-threshold", words.text(value) }, {  }) end
	--: is_function(command.white_threshold, { String }, { OfGmMogrify })
	M.mogrify = command
end

--: OfGmMontage = { is = "gm montage", words = List(String), places = List(Place) }
--: extends(OfGmMontage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm montage", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmMontage })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "montage" }, list)
	 end
	--: is_function(command.call, { List(OfGmMontage) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmMontage })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmMontage })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmMontage })
	function command.colors() return made({ "-colors" }, {}) end
	--: is_function(command.colors, {  }, { OfGmMontage })
	function command.adjoin() return made({ "-adjoin" }, {}) end
	--: is_function(command.adjoin, {  }, { OfGmMontage })
	function command.affine(value) return made({ "-affine", words.text(value) }, {  }) end
	--: is_function(command.affine, { String }, { OfGmMontage })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfGmMontage })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfGmMontage })
	function command.blue_primary(value) return made({ "-blue-primary", words.text(value) }, {  }) end
	--: is_function(command.blue_primary, { String }, { OfGmMontage })
	function command.blur(value) return made({ "-blur", words.text(value) }, {  }) end
	--: is_function(command.blur, { String }, { OfGmMontage })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfGmMontage })
	function command.borderwidth(value) return made({ "-borderwidth", words.text(value) }, {  }) end
	--: is_function(command.borderwidth, { String }, { OfGmMontage })
	function command.chop(value) return made({ "-chop", words.text(value) }, {  }) end
	--: is_function(command.chop, { String }, { OfGmMontage })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfGmMontage })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfGmMontage })
	function command.compose(value) return made({ "-compose", words.text(value) }, {  }) end
	--: is_function(command.compose, { String }, { OfGmMontage })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfGmMontage })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfGmMontage })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfGmMontage })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfGmMontage })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfGmMontage })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfGmMontage })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfGmMontage })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfGmMontage })
	function command.dither() return made({ "-dither" }, {}) end
	--: is_function(command.dither, {  }, { OfGmMontage })
	function command.draw(value) return made({ "-draw", words.text(value) }, {  }) end
	--: is_function(command.draw, { String }, { OfGmMontage })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfGmMontage })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfGmMontage })
	function command.fill(value) return made({ "-fill", words.text(value) }, {  }) end
	--: is_function(command.fill, { String }, { OfGmMontage })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfGmMontage })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfGmMontage })
	function command.frame(value) return made({ "-frame", words.text(value) }, {  }) end
	--: is_function(command.frame, { String }, { OfGmMontage })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfGmMontage })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfGmMontage })
	function command.gravity(value) return made({ "-gravity", words.text(value) }, {  }) end
	--: is_function(command.gravity, { String }, { OfGmMontage })
	function command.green_primary(value) return made({ "-green-primary", words.text(value) }, {  }) end
	--: is_function(command.green_primary, { String }, { OfGmMontage })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfGmMontage })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfGmMontage })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfGmMontage })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfGmMontage })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfGmMontage })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfGmMontage })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfGmMontage })
	function command.mode(value) return made({ "-mode", words.text(value) }, {  }) end
	--: is_function(command.mode, { String }, { OfGmMontage })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfGmMontage })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfGmMontage })
	function command.noop() return made({ "-noop" }, {}) end
	--: is_function(command.noop, {  }, { OfGmMontage })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfGmMontage })
	function command.pen(value) return made({ "-pen", words.text(value) }, {  }) end
	--: is_function(command.pen, { String }, { OfGmMontage })
	function command.pointsize(value) return made({ "-pointsize", words.text(value) }, {  }) end
	--: is_function(command.pointsize, { String }, { OfGmMontage })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfGmMontage })
	function command.red_primary(value) return made({ "-red-primary", words.text(value) }, {  }) end
	--: is_function(command.red_primary, { String }, { OfGmMontage })
	function command.render() return made({ "-render" }, {}) end
	--: is_function(command.render, {  }, { OfGmMontage })
	function command.repage(value) return made({ "-repage", words.text(value) }, {  }) end
	--: is_function(command.repage, { String }, { OfGmMontage })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfGmMontage })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfGmMontage })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfGmMontage })
	function command.scenes(value) return made({ "-scenes", words.text(value) }, {  }) end
	--: is_function(command.scenes, { String }, { OfGmMontage })
	function command.shadow(value) return made({ "-shadow", words.text(value) }, {  }) end
	--: is_function(command.shadow, { String }, { OfGmMontage })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfGmMontage })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfGmMontage })
	function command.strip() return made({ "-strip" }, {}) end
	--: is_function(command.strip, {  }, { OfGmMontage })
	function command.stroke(value) return made({ "-stroke", words.text(value) }, {  }) end
	--: is_function(command.stroke, { String }, { OfGmMontage })
	function command.strokewidth(value) return made({ "-strokewidth", words.text(value) }, {  }) end
	--: is_function(command.strokewidth, { String }, { OfGmMontage })
	function command.texture(value) return made({ "-texture", value.path }, { value }) end
	--: is_function(command.texture, { Place }, { OfGmMontage })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfGmMontage })
	function command.tile(value) return made({ "-tile", words.text(value) }, {  }) end
	--: is_function(command.tile, { String }, { OfGmMontage })
	function command.title(value) return made({ "-title", words.text(value) }, {  }) end
	--: is_function(command.title, { String }, { OfGmMontage })
	function command.transform() return made({ "-transform" }, {}) end
	--: is_function(command.transform, {  }, { OfGmMontage })
	function command.transparent(value) return made({ "-transparent", words.text(value) }, {  }) end
	--: is_function(command.transparent, { String }, { OfGmMontage })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfGmMontage })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfGmMontage })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfGmMontage })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfGmMontage })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfGmMontage })
	function command.white_point(value) return made({ "-white-point", words.text(value) }, {  }) end
	--: is_function(command.white_point, { String }, { OfGmMontage })
	M.montage = command
end

--: OfGmTime = { is = "gm time", words = List(String), places = List(Place) }
--: extends(OfGmTime, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm time", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmTime })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "time" }, list)
	 end
	--: is_function(command.call, { List(OfGmTime) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmTime })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmTime })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmTime })
	M.time = command
end

--: OfGmVersion = { is = "gm version", words = List(String), places = List(Place) }
--: extends(OfGmVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "gm version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfGmVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("gm", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfGmVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfGmVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfGmVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfGmVersion })
	M.version = command
end

return M
