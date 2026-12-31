-- Made by lua/commands/from_manuals/write_lua.lua from gm.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfGm = { is = "gm", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGm, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGm)
		return { is = "gm", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGm))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGm)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ words.checked_text(value) }, {})
	end
	function command.adjoin()
		--: returns(OfGm)
		return made({ "-adjoin" }, {})
	end
	function command.affine(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-affine", words.checked_text(value) }, {  })
	end
	function command.antialias()
		--: returns(OfGm)
		return made({ "-antialias" }, {})
	end
	function command.append()
		--: returns(OfGm)
		return made({ "-append" }, {})
	end
	function command.asc_cdl(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-asc-cdl", words.checked_text(value) }, {  })
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.auto_orient()
		--: returns(OfGm)
		return made({ "-auto-orient" }, {})
	end
	function command.average()
		--: returns(OfGm)
		return made({ "-average" }, {})
	end
	function command.backdrop()
		--: returns(OfGm)
		return made({ "-backdrop" }, {})
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.black_threshold(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-black-threshold", words.checked_text(value) }, {  })
	end
	function command.blue_primary(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-blue-primary", words.checked_text(value) }, {  })
	end
	function command.blur(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-blur", words.checked_text(value) }, {  })
	end
	function command.border(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-border", words.checked_text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.borderwidth(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-borderwidth", words.checked_text(value) }, {  })
	end
	function command.box(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-box", words.checked_text(value) }, {  })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-channel", words.checked_text(value) }, {  })
	end
	function command.charcoal(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-charcoal", words.checked_text(value) }, {  })
	end
	function command.chop(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-chop", words.checked_text(value) }, {  })
	end
	function command.clip()
		--: returns(OfGm)
		return made({ "-clip" }, {})
	end
	function command.coalesce()
		--: returns(OfGm)
		return made({ "-coalesce" }, {})
	end
	function command.colorize(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-colorize", words.checked_text(value) }, {  })
	end
	function command.colormap(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-colormap", words.checked_text(value) }, {  })
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-colors", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.compose(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-compose", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.contrast()
		--: returns(OfGm)
		return made({ "-contrast" }, {})
	end
	function command.convolve(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-convolve", words.checked_text(value) }, {  })
	end
	function command.create_directories()
		--: returns(OfGm)
		return made({ "-create-directories" }, {})
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.cycle(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-cycle", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.deconstruct()
		--: returns(OfGm)
		return made({ "-deconstruct" }, {})
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-delay", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.descend()
		--: returns(OfGm)
		return made({ "-descend" }, {})
	end
	function command.despeckle()
		--: returns(OfGm)
		return made({ "-despeckle" }, {})
	end
	function command.displace(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-displace", words.checked_text(value) }, {  })
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dissolve(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-dissolve", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGm)
		return made({ "-dither" }, {})
	end
	function command.draw(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-draw", words.checked_text(value) }, {  })
	end
	function command.edge(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-edge", words.checked_text(value) }, {  })
	end
	function command.emboss(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-emboss", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-encoding", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.enhance()
		--: returns(OfGm)
		return made({ "-enhance" }, {})
	end
	function command.equalize()
		--: returns(OfGm)
		return made({ "-equalize" }, {})
	end
	function command.extent(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-extent", words.checked_text(value) }, {  })
	end
	function command.quality()
		--: returns(OfGm)
		return made({ "-quality" }, {})
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-file", value.path }, { value })
	end
	function command.fill(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-fill", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-filter", words.checked_text(value) }, {  })
	end
	function command.flatten()
		--: returns(OfGm)
		return made({ "-flatten" }, {})
	end
	function command.flip()
		--: returns(OfGm)
		return made({ "-flip" }, {})
	end
	function command.flop()
		--: returns(OfGm)
		return made({ "-flop" }, {})
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.foreground(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-foreground", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-format", words.checked_text(value) }, {  })
	end
	function command.frame(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-frame", words.checked_text(value) }, {  })
	end
	function command.fuzz(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-fuzz", words.checked_text(value) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-gamma", words.checked_text(value) }, {  })
	end
	function command.gaussian(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-gaussian", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.gravity(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-gravity", words.checked_text(value) }, {  })
	end
	function command.green_primary(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-green-primary", words.checked_text(value) }, {  })
	end
	function command.hald_clut(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-hald-clut", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGm)
		return made({ "-help" }, {})
	end
	function command.highlight_color(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-highlight-color", words.checked_text(value) }, {  })
	end
	function command.highlight_style(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-highlight-style", words.checked_text(value) }, {  })
	end
	function command.iconGeometry(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-iconGeometry", words.checked_text(value) }, {  })
	end
	function command.iconic()
		--: returns(OfGm)
		return made({ "-iconic" }, {})
	end
	function command.immutable()
		--: returns(OfGm)
		return made({ "-immutable" }, {})
	end
	function command.implode(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-implode", words.checked_text(value) }, {  })
	end
	function command.intent(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-intent", words.checked_text(value) }, {  })
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.lat(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-lat", words.checked_text(value) }, {  })
	end
	function command.level(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-level", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGm)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.linewidth()
		--: returns(OfGm)
		return made({ "-linewidth" }, {})
	end
	function command.list(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-list", words.checked_text(value) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.loop(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-loop", words.checked_text(value) }, {  })
	end
	function command.magnify()
		--: returns(OfGm)
		return made({ "-magnify" }, {})
	end
	function command.map(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-map", value.path }, { value })
	end
	function command.mask(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-mask", value.path }, { value })
	end
	function command.matte()
		--: returns(OfGm)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-mattecolor", words.checked_text(value) }, {  })
	end
	function command.maximum_error(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-maximum-error", words.checked_text(value) }, {  })
	end
	function command.median(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-median", words.checked_text(value) }, {  })
	end
	function command.metric(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-metric", words.checked_text(value) }, {  })
	end
	function command.minify(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-minify", words.checked_text(value) }, {  })
	end
	function command.mode(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-mode", words.checked_text(value) }, {  })
	end
	function command.modulate(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-modulate", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGm)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGm)
		return made({ "-monochrome" }, {})
	end
	function command.morph(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-morph", words.checked_text(value) }, {  })
	end
	function command.mosaic()
		--: returns(OfGm)
		return made({ "-mosaic" }, {})
	end
	function command.motion_blur(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-motion-blur", words.checked_text(value) }, {  })
	end
	function command.name()
		--: returns(OfGm)
		return made({ "-name" }, {})
	end
	function command.negate()
		--: returns(OfGm)
		return made({ "-negate" }, {})
	end
	function command.noise(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-noise", words.checked_text(value) }, {  })
	end
	function command.noop()
		--: returns(OfGm)
		return made({ "-noop" }, {})
	end
	function command.normalize()
		--: returns(OfGm)
		return made({ "-normalize" }, {})
	end
	function command.opaque(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-opaque", words.checked_text(value) }, {  })
	end
	function command.operator(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfGm)
		return made({ "-operator", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ordered_dither(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGm)
		return made({ "-ordered-dither", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.output_directory(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-output-directory", value.path }, { value })
	end
	function command.orient(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-orient", words.checked_text(value) }, {  })
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.paint(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-paint", words.checked_text(value) }, {  })
	end
	function command.pause(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-pause", words.checked_text(value) }, {  })
	end
	function command.pen(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-pen", words.checked_text(value) }, {  })
	end
	function command.ping()
		--: returns(OfGm)
		return made({ "-ping" }, {})
	end
	function command.pointsize(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-pointsize", words.checked_text(value) }, {  })
	end
	function command.preview(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-preview", words.checked_text(value) }, {  })
	end
	function command.process(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-process", words.checked_text(value) }, {  })
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-profile", value.path }, { value })
	end
	function command.preserve_timestamp()
		--: returns(OfGm)
		return made({ "-preserve-timestamp" }, {})
	end
	function command.plus_progress()
		--: returns(OfGm)
		return made({ "+progress" }, {})
	end
	function command.raise(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-raise", words.checked_text(value) }, {  })
	end
	function command.random_threshold(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGm)
		return made({ "-random-threshold", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.recolor(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-recolor", words.checked_text(value) }, {  })
	end
	function command.red_primary(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-red-primary", words.checked_text(value) }, {  })
	end
	function command.region(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-region", words.checked_text(value) }, {  })
	end
	function command.remote()
		--: returns(OfGm)
		return made({ "-remote" }, {})
	end
	function command.render()
		--: returns(OfGm)
		return made({ "-render" }, {})
	end
	function command.repage(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-repage", words.checked_text(value) }, {  })
	end
	function command.resample(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-resample", words.checked_text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-resize", words.checked_text(value) }, {  })
	end
	function command.roll(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-roll", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sample(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-sample", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scale(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-scale", words.checked_text(value) }, {  })
	end
	function command.scene(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-scene", words.checked_text(value) }, {  })
	end
	function command.scenes(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-scenes", words.checked_text(value) }, {  })
	end
	function command.screen()
		--: returns(OfGm)
		return made({ "-screen" }, {})
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGm)
		return made({ "-set", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.plus_set(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "+set", words.checked_text(value) }, {  })
	end
	function command.segment(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-segment", words.checked_text(value) }, {  })
	end
	function command.shade(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-shade", words.checked_text(value) }, {  })
	end
	function command.shadow(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-shadow", words.checked_text(value) }, {  })
	end
	function command.shared_memory()
		--: returns(OfGm)
		return made({ "-shared-memory" }, {})
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-sharpen", words.checked_text(value) }, {  })
	end
	function command.shave(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-shave", words.checked_text(value) }, {  })
	end
	function command.shear(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-shear", words.checked_text(value) }, {  })
	end
	function command.silent()
		--: returns(OfGm)
		return made({ "-silent" }, {})
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.snaps(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-snaps", words.checked_text(value) }, {  })
	end
	function command.solarize(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-solarize", words.checked_text(value) }, {  })
	end
	function command.spread(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-spread", words.checked_text(value) }, {  })
	end
	function command.stegano(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-stegano", words.checked_text(value) }, {  })
	end
	function command.stereo()
		--: returns(OfGm)
		return made({ "-stereo" }, {})
	end
	function command.strip()
		--: returns(OfGm)
		return made({ "-strip" }, {})
	end
	function command.stroke(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-stroke", words.checked_text(value) }, {  })
	end
	function command.strokewidth(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-strokewidth", words.checked_text(value) }, {  })
	end
	function command.swirl(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-swirl", words.checked_text(value) }, {  })
	end
	function command.text_font(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-text-font", words.checked_text(value) }, {  })
	end
	function command.texture(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-texture", value.path }, { value })
	end
	function command.threshold(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-threshold", words.checked_text(value) }, {  })
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-thumbnail", words.checked_text(value) }, {  })
	end
	function command.tile(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-tile", value.path }, { value })
	end
	function command.title(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-title", words.checked_text(value) }, {  })
	end
	function command.transform()
		--: returns(OfGm)
		return made({ "-transform" }, {})
	end
	function command.transparent(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-transparent", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGm)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.update(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-update", words.checked_text(value) }, {  })
	end
	function command.units(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-units", words.checked_text(value) }, {  })
	end
	function command.unsharp(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-unsharp", words.checked_text(value) }, {  })
	end
	function command.use_pixmap()
		--: returns(OfGm)
		return made({ "-use-pixmap" }, {})
	end
	function command.verbose()
		--: returns(OfGm)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGm)
		return made({ "-version" }, {})
	end
	function command.view(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-view", words.checked_text(value) }, {  })
	end
	function command.virtual_pixel(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-virtual-pixel", words.checked_text(value) }, {  })
	end
	function command.visual(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-visual", words.checked_text(value) }, {  })
	end
	function command.watermark(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-watermark", words.checked_text(value) }, {  })
	end
	function command.wave(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-wave", words.checked_text(value) }, {  })
	end
	function command.white_point(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-white-point", words.checked_text(value) }, {  })
	end
	function command.white_threshold(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-white-threshold", words.checked_text(value) }, {  })
	end
	function command.window(value)
		--: is(value, String)
		--: returns(OfGm)
		return made({ "-window", words.checked_text(value) }, {  })
	end
	function command.window_group()
		--: returns(OfGm)
		return made({ "-window-group" }, {})
	end
	function command.write(value)
		--: is(value, Place)
		--: returns(OfGm)
		return made({ "-write", value.path }, { value })
	end
	M.itself = command
end

--: OfGmAnimate = { is = "gm animate", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmAnimate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmAnimate)
		return { is = "gm animate", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmAnimate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "animate" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmAnimate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ words.checked_text(value) }, {})
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.backdrop()
		--: returns(OfGmAnimate)
		return made({ "-backdrop" }, {})
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.borderwidth(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-borderwidth", words.checked_text(value) }, {  })
	end
	function command.chop(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-chop", words.checked_text(value) }, {  })
	end
	function command.colormap(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-colormap", words.checked_text(value) }, {  })
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-colors", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-delay", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmAnimate)
		return made({ "-dither" }, {})
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.foreground(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-foreground", words.checked_text(value) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-gamma", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmAnimate)
		return made({ "-help" }, {})
	end
	function command.iconGeometry(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-iconGeometry", words.checked_text(value) }, {  })
	end
	function command.iconic()
		--: returns(OfGmAnimate)
		return made({ "-iconic" }, {})
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmAnimate)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.map(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-map", words.checked_text(value) }, {  })
	end
	function command.matte()
		--: returns(OfGmAnimate)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-mattecolor", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmAnimate)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmAnimate)
		return made({ "-monochrome" }, {})
	end
	function command.name()
		--: returns(OfGmAnimate)
		return made({ "-name" }, {})
	end
	function command.noop()
		--: returns(OfGmAnimate)
		return made({ "-noop" }, {})
	end
	function command.pause(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-pause", words.checked_text(value) }, {  })
	end
	function command.remote()
		--: returns(OfGmAnimate)
		return made({ "-remote" }, {})
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scenes(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-scenes", words.checked_text(value) }, {  })
	end
	function command.shared_memory()
		--: returns(OfGmAnimate)
		return made({ "-shared-memory" }, {})
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.text_font(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-text-font", words.checked_text(value) }, {  })
	end
	function command.title(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-title", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmAnimate)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmAnimate)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmAnimate)
		return made({ "-version" }, {})
	end
	function command.visual(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-visual", words.checked_text(value) }, {  })
	end
	function command.window(value)
		--: is(value, String)
		--: returns(OfGmAnimate)
		return made({ "-window", words.checked_text(value) }, {  })
	end
	M.animate = command
end

--: OfGmBatch = { is = "gm batch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmBatch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmBatch)
		return { is = "gm batch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmBatch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "batch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmBatch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmBatch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmBatch)
		return made({ words.checked_text(value) }, {})
	end
	function command.echo(value)
		--: is(value, OneOf("on", "off"))
		--: returns(OfGmBatch)
		return made({ "-echo", value }, {  })
	end
	function command.escape(value)
		--: is(value, OneOf("unix", "windows"))
		--: returns(OfGmBatch)
		return made({ "-escape", value }, {  })
	end
	function command.fail(value)
		--: is(value, String)
		--: returns(OfGmBatch)
		return made({ "-fail", words.checked_text(value) }, {  })
	end
	function command.feedback(value)
		--: is(value, OneOf("on", "off"))
		--: returns(OfGmBatch)
		return made({ "-feedback", value }, {  })
	end
	function command.help()
		--: returns(OfGmBatch)
		return made({ "-help" }, {})
	end
	function command.pass(value)
		--: is(value, String)
		--: returns(OfGmBatch)
		return made({ "-pass", words.checked_text(value) }, {  })
	end
	function command.prompt(value)
		--: is(value, String)
		--: returns(OfGmBatch)
		return made({ "-prompt", words.checked_text(value) }, {  })
	end
	function command.stop_on_error(value)
		--: is(value, OneOf("on", "off"))
		--: returns(OfGmBatch)
		return made({ "-stop-on-error", value }, {  })
	end
	M.batch = command
end

--: OfGmBenchmark = { is = "gm benchmark", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmBenchmark, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmBenchmark)
		return { is = "gm benchmark", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmBenchmark))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "benchmark" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmBenchmark)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmBenchmark)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmBenchmark)
		return made({ words.checked_text(value) }, {})
	end
	function command.duration(value)
		--: is(value, String)
		--: returns(OfGmBenchmark)
		return made({ "-duration", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmBenchmark)
		return made({ "-help" }, {})
	end
	function command.iterations(value)
		--: is(value, String)
		--: returns(OfGmBenchmark)
		return made({ "-iterations", words.checked_text(value) }, {  })
	end
	function command.rawcsv()
		--: returns(OfGmBenchmark)
		return made({ "-rawcsv" }, {})
	end
	function command.stepthreads(value)
		--: is(value, String)
		--: returns(OfGmBenchmark)
		return made({ "-stepthreads", words.checked_text(value) }, {  })
	end
	M.benchmark = command
end

--: OfGmCompare = { is = "gm compare", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmCompare, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmCompare)
		return { is = "gm compare", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmCompare))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "compare" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmCompare)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ words.checked_text(value) }, {})
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.auto_orient()
		--: returns(OfGmCompare)
		return made({ "-auto-orient" }, {})
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.file(value)
		--: is(value, Place)
		--: returns(OfGmCompare)
		return made({ "-file", value.path }, { value })
	end
	function command.help()
		--: returns(OfGmCompare)
		return made({ "-help" }, {})
	end
	function command.highlight_color(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-highlight-color", words.checked_text(value) }, {  })
	end
	function command.highlight_style(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-highlight-style", words.checked_text(value) }, {  })
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmCompare)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.matte()
		--: returns(OfGmCompare)
		return made({ "-matte" }, {})
	end
	function command.maximum_error(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-maximum-error", words.checked_text(value) }, {  })
	end
	function command.metric(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-metric", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmCompare)
		return made({ "-monitor" }, {})
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmCompare)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmCompare)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmCompare)
		return made({ "-version" }, {})
	end
	M.compare = command
end

--: OfGmComposite = { is = "gm composite", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmComposite, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmComposite)
		return { is = "gm composite", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmComposite))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "composite" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmComposite)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ words.checked_text(value) }, {})
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.blue_primary(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-blue-primary", words.checked_text(value) }, {  })
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-colors", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.compose(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-compose", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.displace(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-displace", words.checked_text(value) }, {  })
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dissolve(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-dissolve", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmComposite)
		return made({ "-dither" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-encoding", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-filter", words.checked_text(value) }, {  })
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.gravity(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-gravity", words.checked_text(value) }, {  })
	end
	function command.green_primary(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-green-primary", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmComposite)
		return made({ "-help" }, {})
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmComposite)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.matte()
		--: returns(OfGmComposite)
		return made({ "-matte" }, {})
	end
	function command.monitor()
		--: returns(OfGmComposite)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmComposite)
		return made({ "-monochrome" }, {})
	end
	function command.negate()
		--: returns(OfGmComposite)
		return made({ "-negate" }, {})
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfGmComposite)
		return made({ "-profile", value.path }, { value })
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-quality", words.checked_text(value) }, {  })
	end
	function command.recolor(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-recolor", words.checked_text(value) }, {  })
	end
	function command.red_primary(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-red-primary", words.checked_text(value) }, {  })
	end
	function command.render()
		--: returns(OfGmComposite)
		return made({ "-render" }, {})
	end
	function command.repage(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-repage", words.checked_text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-resize", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scene(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-scene", words.checked_text(value) }, {  })
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmComposite)
		return made({ "-set", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.plus_set(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "+set", words.checked_text(value) }, {  })
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-sharpen", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.stegano(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-stegano", words.checked_text(value) }, {  })
	end
	function command.stereo()
		--: returns(OfGmComposite)
		return made({ "-stereo" }, {})
	end
	function command.strip()
		--: returns(OfGmComposite)
		return made({ "-strip" }, {})
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-thumbnail", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmComposite)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.units(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-units", words.checked_text(value) }, {  })
	end
	function command.unsharp(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-unsharp", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmComposite)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmComposite)
		return made({ "-version" }, {})
	end
	function command.watermark(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-watermark", words.checked_text(value) }, {  })
	end
	function command.white_point(value)
		--: is(value, String)
		--: returns(OfGmComposite)
		return made({ "-white-point", words.checked_text(value) }, {  })
	end
	function command.write(value)
		--: is(value, Place)
		--: returns(OfGmComposite)
		return made({ "-write", value.path }, { value })
	end
	M.composite = command
end

--: OfGmConjure = { is = "gm conjure", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmConjure, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmConjure)
		return { is = "gm conjure", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmConjure))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "conjure" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmConjure)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmConjure)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmConjure)
		return made({ words.checked_text(value) }, {})
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmConjure)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmConjure)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmConjure)
		return made({ "-help" }, {})
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmConjure)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmConjure)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmConjure)
		return made({ "-version" }, {})
	end
	M.conjure = command
end

--: OfGmConvert = { is = "gm convert", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmConvert, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmConvert)
		return { is = "gm convert", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmConvert))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "convert" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmConvert)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ words.checked_text(value) }, {})
	end
	function command.adjoin()
		--: returns(OfGmConvert)
		return made({ "-adjoin" }, {})
	end
	function command.affine(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-affine", words.checked_text(value) }, {  })
	end
	function command.antialias()
		--: returns(OfGmConvert)
		return made({ "-antialias" }, {})
	end
	function command.append()
		--: returns(OfGmConvert)
		return made({ "-append" }, {})
	end
	function command.asc_cdl(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-asc-cdl", words.checked_text(value) }, {  })
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.auto_orient()
		--: returns(OfGmConvert)
		return made({ "-auto-orient" }, {})
	end
	function command.average()
		--: returns(OfGmConvert)
		return made({ "-average" }, {})
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.black_threshold(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-black-threshold", words.checked_text(value) }, {  })
	end
	function command.blue_primary(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-blue-primary", words.checked_text(value) }, {  })
	end
	function command.blur(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-blur", words.checked_text(value) }, {  })
	end
	function command.border(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-border", words.checked_text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.box(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-box", words.checked_text(value) }, {  })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-channel", words.checked_text(value) }, {  })
	end
	function command.charcoal(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-charcoal", words.checked_text(value) }, {  })
	end
	function command.chop(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-chop", words.checked_text(value) }, {  })
	end
	function command.clip()
		--: returns(OfGmConvert)
		return made({ "-clip" }, {})
	end
	function command.coalesce()
		--: returns(OfGmConvert)
		return made({ "-coalesce" }, {})
	end
	function command.colorize(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-colorize", words.checked_text(value) }, {  })
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-colors", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.compose(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-compose", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.contrast()
		--: returns(OfGmConvert)
		return made({ "-contrast" }, {})
	end
	function command.convolve(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-convolve", words.checked_text(value) }, {  })
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.cycle(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-cycle", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.deconstruct()
		--: returns(OfGmConvert)
		return made({ "-deconstruct" }, {})
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-delay", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.despeckle()
		--: returns(OfGmConvert)
		return made({ "-despeckle" }, {})
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmConvert)
		return made({ "-dither" }, {})
	end
	function command.draw(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-draw", words.checked_text(value) }, {  })
	end
	function command.edge(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-edge", words.checked_text(value) }, {  })
	end
	function command.emboss(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-emboss", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-encoding", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.enhance()
		--: returns(OfGmConvert)
		return made({ "-enhance" }, {})
	end
	function command.equalize()
		--: returns(OfGmConvert)
		return made({ "-equalize" }, {})
	end
	function command.extent(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-extent", words.checked_text(value) }, {  })
	end
	function command.fill(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-fill", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-filter", words.checked_text(value) }, {  })
	end
	function command.flatten()
		--: returns(OfGmConvert)
		return made({ "-flatten" }, {})
	end
	function command.flip()
		--: returns(OfGmConvert)
		return made({ "-flip" }, {})
	end
	function command.flop()
		--: returns(OfGmConvert)
		return made({ "-flop" }, {})
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-format", words.checked_text(value) }, {  })
	end
	function command.frame(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-frame", words.checked_text(value) }, {  })
	end
	function command.fuzz(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-fuzz", words.checked_text(value) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-gamma", words.checked_text(value) }, {  })
	end
	function command.gaussian(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-gaussian", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.gravity(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-gravity", words.checked_text(value) }, {  })
	end
	function command.green_primary(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-green-primary", words.checked_text(value) }, {  })
	end
	function command.hald_clut(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-hald-clut", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmConvert)
		return made({ "-help" }, {})
	end
	function command.implode(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-implode", words.checked_text(value) }, {  })
	end
	function command.intent(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-intent", words.checked_text(value) }, {  })
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.lat(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-lat", words.checked_text(value) }, {  })
	end
	function command.level(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-level", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmConvert)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.list(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-list", words.checked_text(value) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.loop(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-loop", words.checked_text(value) }, {  })
	end
	function command.magnify()
		--: returns(OfGmConvert)
		return made({ "-magnify" }, {})
	end
	function command.map(value)
		--: is(value, Place)
		--: returns(OfGmConvert)
		return made({ "-map", value.path }, { value })
	end
	function command.mask(value)
		--: is(value, Place)
		--: returns(OfGmConvert)
		return made({ "-mask", value.path }, { value })
	end
	function command.matte()
		--: returns(OfGmConvert)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-mattecolor", words.checked_text(value) }, {  })
	end
	function command.median(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-median", words.checked_text(value) }, {  })
	end
	function command.minify(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-minify", words.checked_text(value) }, {  })
	end
	function command.modulate(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-modulate", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmConvert)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmConvert)
		return made({ "-monochrome" }, {})
	end
	function command.morph(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-morph", words.checked_text(value) }, {  })
	end
	function command.mosaic()
		--: returns(OfGmConvert)
		return made({ "-mosaic" }, {})
	end
	function command.motion_blur(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-motion-blur", words.checked_text(value) }, {  })
	end
	function command.negate()
		--: returns(OfGmConvert)
		return made({ "-negate" }, {})
	end
	function command.noise(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-noise", words.checked_text(value) }, {  })
	end
	function command.noop()
		--: returns(OfGmConvert)
		return made({ "-noop" }, {})
	end
	function command.normalize()
		--: returns(OfGmConvert)
		return made({ "-normalize" }, {})
	end
	function command.opaque(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-opaque", words.checked_text(value) }, {  })
	end
	function command.operator(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfGmConvert)
		return made({ "-operator", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ordered_dither(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmConvert)
		return made({ "-ordered-dither", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.orient(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-orient", words.checked_text(value) }, {  })
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.paint(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-paint", words.checked_text(value) }, {  })
	end
	function command.pen(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-pen", words.checked_text(value) }, {  })
	end
	function command.ping()
		--: returns(OfGmConvert)
		return made({ "-ping" }, {})
	end
	function command.pointsize(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-pointsize", words.checked_text(value) }, {  })
	end
	function command.preview(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-preview", words.checked_text(value) }, {  })
	end
	function command.process(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-process", words.checked_text(value) }, {  })
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfGmConvert)
		return made({ "-profile", value.path }, { value })
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-quality", words.checked_text(value) }, {  })
	end
	function command.raise(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-raise", words.checked_text(value) }, {  })
	end
	function command.random_threshold(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmConvert)
		return made({ "-random-threshold", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.recolor(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-recolor", words.checked_text(value) }, {  })
	end
	function command.red_primary(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-red-primary", words.checked_text(value) }, {  })
	end
	function command.region(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-region", words.checked_text(value) }, {  })
	end
	function command.render()
		--: returns(OfGmConvert)
		return made({ "-render" }, {})
	end
	function command.repage(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-repage", words.checked_text(value) }, {  })
	end
	function command.resample(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-resample", words.checked_text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-resize", words.checked_text(value) }, {  })
	end
	function command.roll(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-roll", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sample(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-sample", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scale(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-scale", words.checked_text(value) }, {  })
	end
	function command.scene(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-scene", words.checked_text(value) }, {  })
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmConvert)
		return made({ "-set", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.plus_set(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "+set", words.checked_text(value) }, {  })
	end
	function command.segment(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-segment", words.checked_text(value) }, {  })
	end
	function command.shade(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-shade", words.checked_text(value) }, {  })
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-sharpen", words.checked_text(value) }, {  })
	end
	function command.shave(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-shave", words.checked_text(value) }, {  })
	end
	function command.shear(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-shear", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.solarize(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-solarize", words.checked_text(value) }, {  })
	end
	function command.spread(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-spread", words.checked_text(value) }, {  })
	end
	function command.strip()
		--: returns(OfGmConvert)
		return made({ "-strip" }, {})
	end
	function command.stroke(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-stroke", words.checked_text(value) }, {  })
	end
	function command.strokewidth(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-strokewidth", words.checked_text(value) }, {  })
	end
	function command.swirl(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-swirl", words.checked_text(value) }, {  })
	end
	function command.texture(value)
		--: is(value, Place)
		--: returns(OfGmConvert)
		return made({ "-texture", value.path }, { value })
	end
	function command.threshold(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-threshold", words.checked_text(value) }, {  })
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-thumbnail", words.checked_text(value) }, {  })
	end
	function command.tile(value)
		--: is(value, Place)
		--: returns(OfGmConvert)
		return made({ "-tile", value.path }, { value })
	end
	function command.transform()
		--: returns(OfGmConvert)
		return made({ "-transform" }, {})
	end
	function command.transparent(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-transparent", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmConvert)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.units(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-units", words.checked_text(value) }, {  })
	end
	function command.unsharp(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-unsharp", words.checked_text(value) }, {  })
	end
	function command.use_pixmap()
		--: returns(OfGmConvert)
		return made({ "-use-pixmap" }, {})
	end
	function command.verbose()
		--: returns(OfGmConvert)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmConvert)
		return made({ "-version" }, {})
	end
	function command.view(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-view", words.checked_text(value) }, {  })
	end
	function command.virtual_pixel(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-virtual-pixel", words.checked_text(value) }, {  })
	end
	function command.wave(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-wave", words.checked_text(value) }, {  })
	end
	function command.white_point(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-white-point", words.checked_text(value) }, {  })
	end
	function command.white_threshold(value)
		--: is(value, String)
		--: returns(OfGmConvert)
		return made({ "-white-threshold", words.checked_text(value) }, {  })
	end
	function command.write(value)
		--: is(value, Place)
		--: returns(OfGmConvert)
		return made({ "-write", value.path }, { value })
	end
	M.convert = command
end

--: OfGmDisplay = { is = "gm display", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmDisplay, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmDisplay)
		return { is = "gm display", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmDisplay))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "display" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmDisplay)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ words.checked_text(value) }, {})
	end
	function command.colors()
		--: returns(OfGmDisplay)
		return made({ "-colors" }, {})
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.backdrop()
		--: returns(OfGmDisplay)
		return made({ "-backdrop" }, {})
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.border(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-border", words.checked_text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.borderwidth(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-borderwidth", words.checked_text(value) }, {  })
	end
	function command.colormap(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-colormap", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.contrast()
		--: returns(OfGmDisplay)
		return made({ "-contrast" }, {})
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-delay", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.despeckle()
		--: returns(OfGmDisplay)
		return made({ "-despeckle" }, {})
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmDisplay)
		return made({ "-dither" }, {})
	end
	function command.edge(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-edge", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.enhance()
		--: returns(OfGmDisplay)
		return made({ "-enhance" }, {})
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-filter", words.checked_text(value) }, {  })
	end
	function command.flip()
		--: returns(OfGmDisplay)
		return made({ "-flip" }, {})
	end
	function command.flop()
		--: returns(OfGmDisplay)
		return made({ "-flop" }, {})
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.foreground(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-foreground", words.checked_text(value) }, {  })
	end
	function command.frame(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-frame", words.checked_text(value) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-gamma", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmDisplay)
		return made({ "-help" }, {})
	end
	function command.iconGeometry(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-iconGeometry", words.checked_text(value) }, {  })
	end
	function command.iconic()
		--: returns(OfGmDisplay)
		return made({ "-iconic" }, {})
	end
	function command.immutable()
		--: returns(OfGmDisplay)
		return made({ "-immutable" }, {})
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmDisplay)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.magnify(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-magnify", words.checked_text(value) }, {  })
	end
	function command.map(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-map", words.checked_text(value) }, {  })
	end
	function command.matte()
		--: returns(OfGmDisplay)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-mattecolor", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmDisplay)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmDisplay)
		return made({ "-monochrome" }, {})
	end
	function command.name()
		--: returns(OfGmDisplay)
		return made({ "-name" }, {})
	end
	function command.negate()
		--: returns(OfGmDisplay)
		return made({ "-negate" }, {})
	end
	function command.noop()
		--: returns(OfGmDisplay)
		return made({ "-noop" }, {})
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.plus_progress()
		--: returns(OfGmDisplay)
		return made({ "+progress" }, {})
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-quality", words.checked_text(value) }, {  })
	end
	function command.raise(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-raise", words.checked_text(value) }, {  })
	end
	function command.remote()
		--: returns(OfGmDisplay)
		return made({ "-remote" }, {})
	end
	function command.roll(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-roll", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sample(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-sample", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scenes(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-scenes", words.checked_text(value) }, {  })
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmDisplay)
		return made({ "-set", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.plus_set(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "+set", words.checked_text(value) }, {  })
	end
	function command.segment(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-segment", words.checked_text(value) }, {  })
	end
	function command.shared_memory()
		--: returns(OfGmDisplay)
		return made({ "-shared-memory" }, {})
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-sharpen", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.text_font(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-text-font", words.checked_text(value) }, {  })
	end
	function command.texture(value)
		--: is(value, Place)
		--: returns(OfGmDisplay)
		return made({ "-texture", value.path }, { value })
	end
	function command.title(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-title", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmDisplay)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.update(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-update", words.checked_text(value) }, {  })
	end
	function command.use_pixmap()
		--: returns(OfGmDisplay)
		return made({ "-use-pixmap" }, {})
	end
	function command.verbose()
		--: returns(OfGmDisplay)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmDisplay)
		return made({ "-version" }, {})
	end
	function command.visual(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-visual", words.checked_text(value) }, {  })
	end
	function command.window(value)
		--: is(value, String)
		--: returns(OfGmDisplay)
		return made({ "-window", words.checked_text(value) }, {  })
	end
	function command.window_group()
		--: returns(OfGmDisplay)
		return made({ "-window-group" }, {})
	end
	function command.write(value)
		--: is(value, Place)
		--: returns(OfGmDisplay)
		return made({ "-write", value.path }, { value })
	end
	function command._90()
		--: returns(OfGmDisplay)
		return made({ "-90" }, {})
	end
	function command._45()
		--: returns(OfGmDisplay)
		return made({ "-45" }, {})
	end
	function command._30()
		--: returns(OfGmDisplay)
		return made({ "-30" }, {})
	end
	M.display = command
end

--: OfGmIdentify = { is = "gm identify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmIdentify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmIdentify)
		return { is = "gm identify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmIdentify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "identify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmIdentify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ words.checked_text(value) }, {})
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-format", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmIdentify)
		return made({ "-help" }, {})
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmIdentify)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.ping()
		--: returns(OfGmIdentify)
		return made({ "-ping" }, {})
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmIdentify)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmIdentify)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmIdentify)
		return made({ "-version" }, {})
	end
	M.identify = command
end

--: OfGmImport = { is = "gm import", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmImport, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmImport)
		return { is = "gm import", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmImport))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "import" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmImport)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ words.checked_text(value) }, {})
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-colors", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-delay", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.descend()
		--: returns(OfGmImport)
		return made({ "-descend" }, {})
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmImport)
		return made({ "-dither" }, {})
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-encoding", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.frame()
		--: returns(OfGmImport)
		return made({ "-frame" }, {})
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmImport)
		return made({ "-help" }, {})
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmImport)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmImport)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmImport)
		return made({ "-monochrome" }, {})
	end
	function command.negate()
		--: returns(OfGmImport)
		return made({ "-negate" }, {})
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.pause(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-pause", words.checked_text(value) }, {  })
	end
	function command.ping()
		--: returns(OfGmImport)
		return made({ "-ping" }, {})
	end
	function command.pointsize(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-pointsize", words.checked_text(value) }, {  })
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-quality", words.checked_text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-resize", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scene(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-scene", words.checked_text(value) }, {  })
	end
	function command.screen()
		--: returns(OfGmImport)
		return made({ "-screen" }, {})
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmImport)
		return made({ "-set", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.plus_set(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "+set", words.checked_text(value) }, {  })
	end
	function command.silent()
		--: returns(OfGmImport)
		return made({ "-silent" }, {})
	end
	function command.snaps(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-snaps", words.checked_text(value) }, {  })
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-thumbnail", words.checked_text(value) }, {  })
	end
	function command.transparent(value)
		--: is(value, String)
		--: returns(OfGmImport)
		return made({ "-transparent", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmImport)
		return made({ "-trim" }, {})
	end
	function command.verbose()
		--: returns(OfGmImport)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmImport)
		return made({ "-version" }, {})
	end
	M.import = command
end

--: OfGmMogrify = { is = "gm mogrify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmMogrify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmMogrify)
		return { is = "gm mogrify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmMogrify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "mogrify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmMogrify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ words.checked_text(value) }, {})
	end
	function command.affine(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-affine", words.checked_text(value) }, {  })
	end
	function command.antialias()
		--: returns(OfGmMogrify)
		return made({ "-antialias" }, {})
	end
	function command.asc_cdl(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-asc-cdl", words.checked_text(value) }, {  })
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.auto_orient()
		--: returns(OfGmMogrify)
		return made({ "-auto-orient" }, {})
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.black_threshold(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-black-threshold", words.checked_text(value) }, {  })
	end
	function command.blue_primary(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-blue-primary", words.checked_text(value) }, {  })
	end
	function command.blur(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-blur", words.checked_text(value) }, {  })
	end
	function command.border(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-border", words.checked_text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-channel", words.checked_text(value) }, {  })
	end
	function command.charcoal(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-charcoal", words.checked_text(value) }, {  })
	end
	function command.colorize(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-colorize", words.checked_text(value) }, {  })
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-colors", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.compose(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-compose", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.contrast()
		--: returns(OfGmMogrify)
		return made({ "-contrast" }, {})
	end
	function command.convolve(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-convolve", words.checked_text(value) }, {  })
	end
	function command.create_directories()
		--: returns(OfGmMogrify)
		return made({ "-create-directories" }, {})
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.cycle(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-cycle", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-delay", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.despeckle()
		--: returns(OfGmMogrify)
		return made({ "-despeckle" }, {})
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmMogrify)
		return made({ "-dither" }, {})
	end
	function command.draw(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-draw", words.checked_text(value) }, {  })
	end
	function command.edge(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-edge", words.checked_text(value) }, {  })
	end
	function command.emboss(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-emboss", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-encoding", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.enhance()
		--: returns(OfGmMogrify)
		return made({ "-enhance" }, {})
	end
	function command.equalize()
		--: returns(OfGmMogrify)
		return made({ "-equalize" }, {})
	end
	function command.extent(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-extent", words.checked_text(value) }, {  })
	end
	function command.fill(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-fill", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-filter", words.checked_text(value) }, {  })
	end
	function command.flip()
		--: returns(OfGmMogrify)
		return made({ "-flip" }, {})
	end
	function command.flop()
		--: returns(OfGmMogrify)
		return made({ "-flop" }, {})
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-format", words.checked_text(value) }, {  })
	end
	function command.frame(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-frame", words.checked_text(value) }, {  })
	end
	function command.fuzz(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-fuzz", words.checked_text(value) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-gamma", words.checked_text(value) }, {  })
	end
	function command.gaussian(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-gaussian", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.gravity(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-gravity", words.checked_text(value) }, {  })
	end
	function command.green_primary(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-green-primary", words.checked_text(value) }, {  })
	end
	function command.hald_clut(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-hald-clut", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmMogrify)
		return made({ "-help" }, {})
	end
	function command.implode(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-implode", words.checked_text(value) }, {  })
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.lat(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-lat", words.checked_text(value) }, {  })
	end
	function command.level(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-level", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmMogrify)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.linewidth()
		--: returns(OfGmMogrify)
		return made({ "-linewidth" }, {})
	end
	function command.list(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-list", words.checked_text(value) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.loop(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-loop", words.checked_text(value) }, {  })
	end
	function command.magnify()
		--: returns(OfGmMogrify)
		return made({ "-magnify" }, {})
	end
	function command.map(value)
		--: is(value, Place)
		--: returns(OfGmMogrify)
		return made({ "-map", value.path }, { value })
	end
	function command.mask(value)
		--: is(value, Place)
		--: returns(OfGmMogrify)
		return made({ "-mask", value.path }, { value })
	end
	function command.matte()
		--: returns(OfGmMogrify)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-mattecolor", words.checked_text(value) }, {  })
	end
	function command.median(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-median", words.checked_text(value) }, {  })
	end
	function command.minify(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-minify", words.checked_text(value) }, {  })
	end
	function command.modulate(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-modulate", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmMogrify)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmMogrify)
		return made({ "-monochrome" }, {})
	end
	function command.motion_blur(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-motion-blur", words.checked_text(value) }, {  })
	end
	function command.negate()
		--: returns(OfGmMogrify)
		return made({ "-negate" }, {})
	end
	function command.noise(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-noise", words.checked_text(value) }, {  })
	end
	function command.noop()
		--: returns(OfGmMogrify)
		return made({ "-noop" }, {})
	end
	function command.normalize()
		--: returns(OfGmMogrify)
		return made({ "-normalize" }, {})
	end
	function command.opaque(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-opaque", words.checked_text(value) }, {  })
	end
	function command.operator(value, value_2, value_3)
		--: is(value, String); is(value_2, String); is(value_3, String)
		--: returns(OfGmMogrify)
		return made({ "-operator", words.checked_text(value), words.checked_text(value_2), words.checked_text(value_3) }, {  })
	end
	function command.ordered_dither(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmMogrify)
		return made({ "-ordered-dither", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.output_directory(value)
		--: is(value, Place)
		--: returns(OfGmMogrify)
		return made({ "-output-directory", value.path }, { value })
	end
	function command.orient(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-orient", words.checked_text(value) }, {  })
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.paint(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-paint", words.checked_text(value) }, {  })
	end
	function command.pen(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-pen", words.checked_text(value) }, {  })
	end
	function command.pointsize(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-pointsize", words.checked_text(value) }, {  })
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfGmMogrify)
		return made({ "-profile", value.path }, { value })
	end
	function command.preserve_timestamp()
		--: returns(OfGmMogrify)
		return made({ "-preserve-timestamp" }, {})
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-quality", words.checked_text(value) }, {  })
	end
	function command.raise(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-raise", words.checked_text(value) }, {  })
	end
	function command.random_threshold(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmMogrify)
		return made({ "-random-threshold", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.recolor(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-recolor", words.checked_text(value) }, {  })
	end
	function command.red_primary(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-red-primary", words.checked_text(value) }, {  })
	end
	function command.region(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-region", words.checked_text(value) }, {  })
	end
	function command.render()
		--: returns(OfGmMogrify)
		return made({ "-render" }, {})
	end
	function command.repage(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-repage", words.checked_text(value) }, {  })
	end
	function command.resample(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-resample", words.checked_text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-resize", words.checked_text(value) }, {  })
	end
	function command.roll(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-roll", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sample(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-sample", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scale(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-scale", words.checked_text(value) }, {  })
	end
	function command.scene(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-scene", words.checked_text(value) }, {  })
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmMogrify)
		return made({ "-set", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.plus_set(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "+set", words.checked_text(value) }, {  })
	end
	function command.segment(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-segment", words.checked_text(value) }, {  })
	end
	function command.shade(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-shade", words.checked_text(value) }, {  })
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-sharpen", words.checked_text(value) }, {  })
	end
	function command.shave(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-shave", words.checked_text(value) }, {  })
	end
	function command.shear(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-shear", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.solarize(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-solarize", words.checked_text(value) }, {  })
	end
	function command.spread(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-spread", words.checked_text(value) }, {  })
	end
	function command.strip()
		--: returns(OfGmMogrify)
		return made({ "-strip" }, {})
	end
	function command.stroke(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-stroke", words.checked_text(value) }, {  })
	end
	function command.strokewidth(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-strokewidth", words.checked_text(value) }, {  })
	end
	function command.swirl(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-swirl", words.checked_text(value) }, {  })
	end
	function command.texture(value)
		--: is(value, Place)
		--: returns(OfGmMogrify)
		return made({ "-texture", value.path }, { value })
	end
	function command.threshold(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-threshold", words.checked_text(value) }, {  })
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-thumbnail", words.checked_text(value) }, {  })
	end
	function command.tile(value)
		--: is(value, Place)
		--: returns(OfGmMogrify)
		return made({ "-tile", value.path }, { value })
	end
	function command.transform()
		--: returns(OfGmMogrify)
		return made({ "-transform" }, {})
	end
	function command.transparent(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-transparent", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmMogrify)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.units(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-units", words.checked_text(value) }, {  })
	end
	function command.unsharp(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-unsharp", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmMogrify)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmMogrify)
		return made({ "-version" }, {})
	end
	function command.view(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-view", words.checked_text(value) }, {  })
	end
	function command.virtual_pixel(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-virtual-pixel", words.checked_text(value) }, {  })
	end
	function command.wave(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-wave", words.checked_text(value) }, {  })
	end
	function command.white_point(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-white-point", words.checked_text(value) }, {  })
	end
	function command.white_threshold(value)
		--: is(value, String)
		--: returns(OfGmMogrify)
		return made({ "-white-threshold", words.checked_text(value) }, {  })
	end
	M.mogrify = command
end

--: OfGmMontage = { is = "gm montage", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmMontage, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmMontage)
		return { is = "gm montage", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmMontage))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "montage" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmMontage)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ words.checked_text(value) }, {})
	end
	function command.colors()
		--: returns(OfGmMontage)
		return made({ "-colors" }, {})
	end
	function command.adjoin()
		--: returns(OfGmMontage)
		return made({ "-adjoin" }, {})
	end
	function command.affine(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-affine", words.checked_text(value) }, {  })
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-authenticate", words.checked_text(value) }, {  })
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-background", words.checked_text(value) }, {  })
	end
	function command.blue_primary(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-blue-primary", words.checked_text(value) }, {  })
	end
	function command.blur(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-blur", words.checked_text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-bordercolor", words.checked_text(value) }, {  })
	end
	function command.borderwidth(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-borderwidth", words.checked_text(value) }, {  })
	end
	function command.chop(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-chop", words.checked_text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-colorspace", words.checked_text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-comment", words.checked_text(value) }, {  })
	end
	function command.compose(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-compose", words.checked_text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-compress", words.checked_text(value) }, {  })
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-crop", words.checked_text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-debug", words.checked_text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-define", words.checked_text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-density", words.checked_text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-depth", words.checked_text(value) }, {  })
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-display", words.checked_text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-dispose", words.checked_text(value) }, {  })
	end
	function command.dither()
		--: returns(OfGmMontage)
		return made({ "-dither" }, {})
	end
	function command.draw(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-draw", words.checked_text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-encoding", words.checked_text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-endian", words.checked_text(value) }, {  })
	end
	function command.fill(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-fill", words.checked_text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-filter", words.checked_text(value) }, {  })
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-font", words.checked_text(value) }, {  })
	end
	function command.frame(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-frame", words.checked_text(value) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-gamma", words.checked_text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-geometry", words.checked_text(value) }, {  })
	end
	function command.gravity(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-gravity", words.checked_text(value) }, {  })
	end
	function command.green_primary(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-green-primary", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfGmMontage)
		return made({ "-help" }, {})
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-interlace", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-label", words.checked_text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfGmMontage)
		return made({ "-limit", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-log", words.checked_text(value) }, {  })
	end
	function command.matte()
		--: returns(OfGmMontage)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-mattecolor", words.checked_text(value) }, {  })
	end
	function command.mode(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-mode", words.checked_text(value) }, {  })
	end
	function command.monitor()
		--: returns(OfGmMontage)
		return made({ "-monitor" }, {})
	end
	function command.monochrome()
		--: returns(OfGmMontage)
		return made({ "-monochrome" }, {})
	end
	function command.noop()
		--: returns(OfGmMontage)
		return made({ "-noop" }, {})
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-page", words.checked_text(value) }, {  })
	end
	function command.pen(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-pen", words.checked_text(value) }, {  })
	end
	function command.pointsize(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-pointsize", words.checked_text(value) }, {  })
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-quality", words.checked_text(value) }, {  })
	end
	function command.red_primary(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-red-primary", words.checked_text(value) }, {  })
	end
	function command.render()
		--: returns(OfGmMontage)
		return made({ "-render" }, {})
	end
	function command.repage(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-repage", words.checked_text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-resize", words.checked_text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-rotate", words.checked_text(value) }, {  })
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-sampling-factor", words.checked_text(value) }, {  })
	end
	function command.scenes(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-scenes", words.checked_text(value) }, {  })
	end
	function command.shadow(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-shadow", words.checked_text(value) }, {  })
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-sharpen", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-size", words.checked_text(value) }, {  })
	end
	function command.strip()
		--: returns(OfGmMontage)
		return made({ "-strip" }, {})
	end
	function command.stroke(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-stroke", words.checked_text(value) }, {  })
	end
	function command.strokewidth(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-strokewidth", words.checked_text(value) }, {  })
	end
	function command.texture(value)
		--: is(value, Place)
		--: returns(OfGmMontage)
		return made({ "-texture", value.path }, { value })
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-thumbnail", words.checked_text(value) }, {  })
	end
	function command.tile(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-tile", words.checked_text(value) }, {  })
	end
	function command.title(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-title", words.checked_text(value) }, {  })
	end
	function command.transform()
		--: returns(OfGmMontage)
		return made({ "-transform" }, {})
	end
	function command.transparent(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-transparent", words.checked_text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-treedepth", words.checked_text(value) }, {  })
	end
	function command.trim()
		--: returns(OfGmMontage)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-type", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfGmMontage)
		return made({ "-verbose" }, {})
	end
	function command.version()
		--: returns(OfGmMontage)
		return made({ "-version" }, {})
	end
	function command.white_point(value)
		--: is(value, String)
		--: returns(OfGmMontage)
		return made({ "-white-point", words.checked_text(value) }, {  })
	end
	M.montage = command
end

--: OfGmTime = { is = "gm time", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmTime, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmTime)
		return { is = "gm time", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmTime))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "time" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmTime)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmTime)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmTime)
		return made({ words.checked_text(value) }, {})
	end
	M.time = command
end

--: OfGmVersion = { is = "gm version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfGmVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfGmVersion)
		return { is = "gm version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfGmVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("gm", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfGmVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfGmVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfGmVersion)
		return made({ words.checked_text(value) }, {})
	end
	M.version = command
end

return M
