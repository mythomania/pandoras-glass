-- Made by lua/commands/from_manuals/write_lua.lua from magick.help, magick.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfMagick = { is = "magick", words = List(String), places = List(Place) }
--: extends(OfMagick, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfMagick)
		return { is = "magick", words = list, places = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfMagick))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("magick", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ words.operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfMagick)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ words.text(value) }, {})
	end
	function command.adjoin()
		--: returns(OfMagick)
		return made({ "-adjoin" }, {})
	end
	function command.affine(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-affine", words.text(value) }, {  })
	end
	function command.alpha(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-alpha", words.text(value) }, {  })
	end
	function command.antialias()
		--: returns(OfMagick)
		return made({ "-antialias" }, {})
	end
	function command.authenticate(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-authenticate", words.text(value) }, {  })
	end
	function command.attenuate(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-attenuate", words.text(value) }, {  })
	end
	function command.background(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-background", words.text(value) }, {  })
	end
	function command.bias(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-bias", words.text(value) }, {  })
	end
	function command.black_point_compensation()
		--: returns(OfMagick)
		return made({ "-black-point-compensation" }, {})
	end
	function command.blue_primary(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-blue-primary", words.text(value) }, {  })
	end
	function command.bordercolor(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-bordercolor", words.text(value) }, {  })
	end
	function command.caption(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-caption", words.text(value) }, {  })
	end
	function command.clip()
		--: returns(OfMagick)
		return made({ "-clip" }, {})
	end
	function command.clip_mask(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-clip-mask", value.path }, { value })
	end
	function command.clip_path(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-clip-path", words.text(value) }, {  })
	end
	function command.colorspace(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-colorspace", words.text(value) }, {  })
	end
	function command.comment(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-comment", words.text(value) }, {  })
	end
	function command.compose(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-compose", words.text(value) }, {  })
	end
	function command.compress(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-compress", words.text(value) }, {  })
	end
	function command.define(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-define", words.text(value) }, {  })
	end
	function command.delay(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-delay", words.text(value) }, {  })
	end
	function command.density(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-density", words.text(value) }, {  })
	end
	function command.depth(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-depth", words.text(value) }, {  })
	end
	function command.direction(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-direction", words.text(value) }, {  })
	end
	function command.display(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-display", words.text(value) }, {  })
	end
	function command.dispose(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-dispose", words.text(value) }, {  })
	end
	function command.dither(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-dither", words.text(value) }, {  })
	end
	function command.encoding(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-encoding", words.text(value) }, {  })
	end
	function command.endian(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-endian", words.text(value) }, {  })
	end
	function command.family(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-family", words.text(value) }, {  })
	end
	function command.features(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-features", words.text(value) }, {  })
	end
	function command.fill(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-fill", words.text(value) }, {  })
	end
	function command.filter(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-filter", words.text(value) }, {  })
	end
	function command.font(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-font", words.text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-format", words.text(value) }, {  })
	end
	function command.fuzz(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-fuzz", words.text(value) }, {  })
	end
	function command.gravity(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-gravity", words.text(value) }, {  })
	end
	function command.green_primary()
		--: returns(OfMagick)
		return made({ "-green-primary" }, {})
	end
	function command.illuminant(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-illuminant", words.text(value) }, {  })
	end
	function command.intensity(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-intensity", words.text(value) }, {  })
	end
	function command.intent(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-intent", words.text(value) }, {  })
	end
	function command.interlace(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-interlace", words.text(value) }, {  })
	end
	function command.interline_spacing(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-interline-spacing", words.text(value) }, {  })
	end
	function command.interpolate(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-interpolate", words.text(value) }, {  })
	end
	function command.interword_spacing(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-interword-spacing", words.text(value) }, {  })
	end
	function command.kerning(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-kerning", words.text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-label", words.text(value) }, {  })
	end
	function command.limit(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-limit", words.text(value), words.text(value_2) }, {  })
	end
	function command.loop(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-loop", words.text(value) }, {  })
	end
	function command.matte()
		--: returns(OfMagick)
		return made({ "-matte" }, {})
	end
	function command.mattecolor(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-mattecolor", words.text(value) }, {  })
	end
	function command.moments()
		--: returns(OfMagick)
		return made({ "-moments" }, {})
	end
	function command.monitor()
		--: returns(OfMagick)
		return made({ "-monitor" }, {})
	end
	function command.orient(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-orient", words.text(value) }, {  })
	end
	function command.page(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-page", words.text(value) }, {  })
	end
	function command.ping()
		--: returns(OfMagick)
		return made({ "-ping" }, {})
	end
	function command.pointsize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-pointsize", words.text(value) }, {  })
	end
	function command.precision(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-precision", words.text(value) }, {  })
	end
	function command.preview(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-preview", words.text(value) }, {  })
	end
	function command.quality(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-quality", words.text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfMagick)
		return made({ "-quiet" }, {})
	end
	function command.read_mask(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-read-mask", value.path }, { value })
	end
	function command.red_primary(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-red-primary", words.text(value) }, {  })
	end
	function command.regard_warnings()
		--: returns(OfMagick)
		return made({ "-regard-warnings" }, {})
	end
	function command.remap(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-remap", value.path }, { value })
	end
	function command.repage(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-repage", words.text(value) }, {  })
	end
	function command.respect_parentheses()
		--: returns(OfMagick)
		return made({ "-respect-parentheses" }, {})
	end
	function command.sampling_factor(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-sampling-factor", words.text(value) }, {  })
	end
	function command.scene(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-scene", words.text(value) }, {  })
	end
	function command.seed(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-seed", words.text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-size", words.text(value) }, {  })
	end
	function command.stretch(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-stretch", words.text(value) }, {  })
	end
	function command.stroke(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-stroke", words.text(value) }, {  })
	end
	function command.strokewidth(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-strokewidth", words.text(value) }, {  })
	end
	function command.style(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-style", words.text(value) }, {  })
	end
	function command.support(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-support", words.text(value) }, {  })
	end
	function command.synchronize()
		--: returns(OfMagick)
		return made({ "-synchronize" }, {})
	end
	function command.taint()
		--: returns(OfMagick)
		return made({ "-taint" }, {})
	end
	function command.texture(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-texture", value.path }, { value })
	end
	function command.tile_offset(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-tile-offset", words.text(value) }, {  })
	end
	function command.treedepth(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-treedepth", words.text(value) }, {  })
	end
	function command.transparent_color(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-transparent-color", words.text(value) }, {  })
	end
	function command.undercolor(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-undercolor", words.text(value) }, {  })
	end
	function command.units(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-units", words.text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfMagick)
		return made({ "-verbose" }, {})
	end
	function command.view()
		--: returns(OfMagick)
		return made({ "-view" }, {})
	end
	function command.virtual_pixel(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-virtual-pixel", words.text(value) }, {  })
	end
	function command.weight(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-weight", words.text(value) }, {  })
	end
	function command.white_point(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-white-point", words.text(value) }, {  })
	end
	function command.write_mask()
		--: returns(OfMagick)
		return made({ "-write-mask" }, {})
	end
	function command.word_break()
		--: returns(OfMagick)
		return made({ "-word-break" }, {})
	end
	function command.adaptive_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-adaptive-blur", words.text(value) }, {  })
	end
	function command.adaptive_resize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-adaptive-resize", words.text(value) }, {  })
	end
	function command.adaptive_sharpen(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-adaptive-sharpen", words.text(value) }, {  })
	end
	function command.annotate(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-annotate", words.text(value), words.text(value_2) }, {  })
	end
	function command.auto_gamma()
		--: returns(OfMagick)
		return made({ "-auto-gamma" }, {})
	end
	function command.auto_level()
		--: returns(OfMagick)
		return made({ "-auto-level" }, {})
	end
	function command.auto_orient()
		--: returns(OfMagick)
		return made({ "-auto-orient" }, {})
	end
	function command.auto_threshold(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-auto-threshold", words.text(value) }, {  })
	end
	function command.bench(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-bench", words.text(value) }, {  })
	end
	function command.bilateral_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-bilateral-blur", words.text(value) }, {  })
	end
	function command.black_threshold(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-black-threshold", words.text(value) }, {  })
	end
	function command.blue_shift(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-blue-shift", words.text(value) }, {  })
	end
	function command.blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-blur", words.text(value) }, {  })
	end
	function command.border(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-border", words.text(value) }, {  })
	end
	function command.brightness_contrast(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-brightness-contrast", words.text(value) }, {  })
	end
	function command.canny(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-canny", words.text(value) }, {  })
	end
	function command.cdl(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-cdl", value.path }, { value })
	end
	function command.channel(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-channel", words.text(value) }, {  })
	end
	function command.charcoal(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-charcoal", words.text(value) }, {  })
	end
	function command.chop(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-chop", words.text(value) }, {  })
	end
	function command.clahe(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-clahe", words.text(value) }, {  })
	end
	function command.clamp()
		--: returns(OfMagick)
		return made({ "-clamp" }, {})
	end
	function command.colorize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-colorize", words.text(value) }, {  })
	end
	function command.color_matrix()
		--: returns(OfMagick)
		return made({ "-color-matrix" }, {})
	end
	function command.colors(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-colors", words.text(value) }, {  })
	end
	function command.connected_components(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-connected-components", words.text(value) }, {  })
	end
	function command.contrast()
		--: returns(OfMagick)
		return made({ "-contrast" }, {})
	end
	function command.contrast_stretch(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-contrast-stretch", words.text(value) }, {  })
	end
	function command.convolve(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-convolve", words.text(value) }, {  })
	end
	function command.cycle(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-cycle", words.text(value) }, {  })
	end
	function command.decipher(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-decipher", value.path }, { value })
	end
	function command.deskew(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-deskew", words.text(value) }, {  })
	end
	function command.despeckle()
		--: returns(OfMagick)
		return made({ "-despeckle" }, {})
	end
	function command.distort(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-distort", words.text(value), words.text(value_2) }, {  })
	end
	function command.draw(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-draw", words.text(value) }, {  })
	end
	function command.edge(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-edge", words.text(value) }, {  })
	end
	function command.encipher(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-encipher", value.path }, { value })
	end
	function command.emboss(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-emboss", words.text(value) }, {  })
	end
	function command.enhance()
		--: returns(OfMagick)
		return made({ "-enhance" }, {})
	end
	function command.equalize()
		--: returns(OfMagick)
		return made({ "-equalize" }, {})
	end
	function command.evaluate(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-evaluate", words.text(value), words.text(value_2) }, {  })
	end
	function command.extent(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-extent", words.text(value) }, {  })
	end
	function command.extract(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-extract", words.text(value) }, {  })
	end
	function command.fft()
		--: returns(OfMagick)
		return made({ "-fft" }, {})
	end
	function command.flip()
		--: returns(OfMagick)
		return made({ "-flip" }, {})
	end
	function command.floodfill(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-floodfill", words.text(value), words.text(value_2) }, {  })
	end
	function command.flop()
		--: returns(OfMagick)
		return made({ "-flop" }, {})
	end
	function command.frame(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-frame", words.text(value) }, {  })
	end
	function command.function_(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-function", words.text(value), words.text(value_2) }, {  })
	end
	function command.gamma(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-gamma", words.text(value) }, {  })
	end
	function command.gaussian_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-gaussian-blur", words.text(value) }, {  })
	end
	function command.geometry(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-geometry", words.text(value) }, {  })
	end
	function command.grayscale(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-grayscale", words.text(value) }, {  })
	end
	function command.hough_lines(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-hough-lines", words.text(value) }, {  })
	end
	function command.identify()
		--: returns(OfMagick)
		return made({ "-identify" }, {})
	end
	function command.ift()
		--: returns(OfMagick)
		return made({ "-ift" }, {})
	end
	function command.implode(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-implode", words.text(value) }, {  })
	end
	function command.integral()
		--: returns(OfMagick)
		return made({ "-integral" }, {})
	end
	function command.interpolative_resize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-interpolative-resize", words.text(value) }, {  })
	end
	function command.kmeans(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-kmeans", words.text(value) }, {  })
	end
	function command.kuwahara(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-kuwahara", words.text(value) }, {  })
	end
	function command.lat(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-lat", words.text(value) }, {  })
	end
	function command.level(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-level", words.text(value) }, {  })
	end
	function command.level_colors(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-level-colors", words.text(value) }, {  })
	end
	function command.linear_stretch(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-linear-stretch", words.text(value) }, {  })
	end
	function command.liquid_rescale(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-liquid-rescale", words.text(value) }, {  })
	end
	function command.local_contrast(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-local-contrast", words.text(value) }, {  })
	end
	function command.mean_shift()
		--: returns(OfMagick)
		return made({ "-mean-shift" }, {})
	end
	function command.median(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-median", words.text(value) }, {  })
	end
	function command.mode(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-mode", words.text(value) }, {  })
	end
	function command.modulate(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-modulate", words.text(value) }, {  })
	end
	function command.monochrome()
		--: returns(OfMagick)
		return made({ "-monochrome" }, {})
	end
	function command.morphology(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-morphology", words.text(value), words.text(value_2) }, {  })
	end
	function command.motion_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-motion-blur", words.text(value) }, {  })
	end
	function command.negate()
		--: returns(OfMagick)
		return made({ "-negate" }, {})
	end
	function command.noise(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-noise", words.text(value) }, {  })
	end
	function command.normalize()
		--: returns(OfMagick)
		return made({ "-normalize" }, {})
	end
	function command.opaque(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-opaque", words.text(value) }, {  })
	end
	function command.ordered_dither(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-ordered-dither", words.text(value) }, {  })
	end
	function command.paint(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-paint", words.text(value) }, {  })
	end
	function command.perceptible(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-perceptible", words.text(value) }, {  })
	end
	function command.epsilon()
		--: returns(OfMagick)
		return made({ "-epsilon" }, {})
	end
	function command.polaroid(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-polaroid", words.text(value) }, {  })
	end
	function command.posterize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-posterize", words.text(value) }, {  })
	end
	function command.profile(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-profile", value.path }, { value })
	end
	function command.quantize()
		--: returns(OfMagick)
		return made({ "-quantize" }, {})
	end
	function command.raise(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-raise", words.text(value) }, {  })
	end
	function command.random_threshold(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-random-threshold", words.text(value) }, {  })
	end
	function command.range_threshold(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-range-threshold", words.text(value) }, {  })
	end
	function command.region(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-region", words.text(value) }, {  })
	end
	function command.render()
		--: returns(OfMagick)
		return made({ "-render" }, {})
	end
	function command.resample(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-resample", words.text(value) }, {  })
	end
	function command.reshape(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-reshape", words.text(value) }, {  })
	end
	function command.resize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-resize", words.text(value) }, {  })
	end
	function command.roll(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-roll", words.text(value) }, {  })
	end
	function command.rotate(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-rotate", words.text(value) }, {  })
	end
	function command.rotational_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-rotational-blur", words.text(value) }, {  })
	end
	function command.sample(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-sample", words.text(value) }, {  })
	end
	function command.scale(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-scale", words.text(value) }, {  })
	end
	function command.segment(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-segment", words.text(value) }, {  })
	end
	function command.selective_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-selective-blur", words.text(value) }, {  })
	end
	function command.sepia_tone(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-sepia-tone", words.text(value) }, {  })
	end
	function command.set(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-set", words.text(value), words.text(value_2) }, {  })
	end
	function command.shade(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-shade", words.text(value) }, {  })
	end
	function command.shadow(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-shadow", words.text(value) }, {  })
	end
	function command.sharpen(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-sharpen", words.text(value) }, {  })
	end
	function command.shave(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-shave", words.text(value) }, {  })
	end
	function command.shear(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-shear", words.text(value) }, {  })
	end
	function command.sigmoidal_contrast(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-sigmoidal-contrast", words.text(value) }, {  })
	end
	function command.sketch(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-sketch", words.text(value) }, {  })
	end
	function command.solarize(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-solarize", words.text(value) }, {  })
	end
	function command.sort_pixels()
		--: returns(OfMagick)
		return made({ "-sort-pixels" }, {})
	end
	function command.sparse_color(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-sparse-color", words.text(value), words.text(value_2) }, {  })
	end
	function command.splice(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-splice", words.text(value) }, {  })
	end
	function command.spread(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-spread", words.text(value) }, {  })
	end
	function command.statistic(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-statistic", words.text(value), words.text(value_2) }, {  })
	end
	function command.strip()
		--: returns(OfMagick)
		return made({ "-strip" }, {})
	end
	function command.swirl(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-swirl", words.text(value) }, {  })
	end
	function command.threshold(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-threshold", words.text(value) }, {  })
	end
	function command.thumbnail(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-thumbnail", words.text(value) }, {  })
	end
	function command.tile(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-tile", value.path }, { value })
	end
	function command.tint(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-tint", words.text(value) }, {  })
	end
	function command.transform()
		--: returns(OfMagick)
		return made({ "-transform" }, {})
	end
	function command.transparent(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-transparent", words.text(value) }, {  })
	end
	function command.transpose()
		--: returns(OfMagick)
		return made({ "-transpose" }, {})
	end
	function command.transverse()
		--: returns(OfMagick)
		return made({ "-transverse" }, {})
	end
	function command.trim()
		--: returns(OfMagick)
		return made({ "-trim" }, {})
	end
	function command.type(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-type", words.text(value) }, {  })
	end
	function command.unique_colors()
		--: returns(OfMagick)
		return made({ "-unique-colors" }, {})
	end
	function command.unsharp(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-unsharp", words.text(value) }, {  })
	end
	function command.vignette(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-vignette", words.text(value) }, {  })
	end
	function command.wave(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-wave", words.text(value) }, {  })
	end
	function command.wavelet_denoise(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-wavelet-denoise", words.text(value) }, {  })
	end
	function command.white_balance()
		--: returns(OfMagick)
		return made({ "-white-balance" }, {})
	end
	function command.white_threshold(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-white-threshold", words.text(value) }, {  })
	end
	function command.channel_fx(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-channel-fx", words.text(value) }, {  })
	end
	function command.separate()
		--: returns(OfMagick)
		return made({ "-separate" }, {})
	end
	function command.append()
		--: returns(OfMagick)
		return made({ "-append" }, {})
	end
	function command.clut()
		--: returns(OfMagick)
		return made({ "-clut" }, {})
	end
	function command.coalesce()
		--: returns(OfMagick)
		return made({ "-coalesce" }, {})
	end
	function command.combine()
		--: returns(OfMagick)
		return made({ "-combine" }, {})
	end
	function command.compare()
		--: returns(OfMagick)
		return made({ "-compare" }, {})
	end
	function command.complex(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-complex", words.text(value) }, {  })
	end
	function command.composite()
		--: returns(OfMagick)
		return made({ "-composite" }, {})
	end
	function command.copy(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfMagick)
		return made({ "-copy", words.text(value), words.text(value_2) }, {  })
	end
	function command.crop(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-crop", words.text(value) }, {  })
	end
	function command.deconstruct()
		--: returns(OfMagick)
		return made({ "-deconstruct" }, {})
	end
	function command.evaluate_sequence(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-evaluate-sequence", words.text(value) }, {  })
	end
	function command.flatten()
		--: returns(OfMagick)
		return made({ "-flatten" }, {})
	end
	function command.fx(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-fx", words.text(value) }, {  })
	end
	function command.hald_clut()
		--: returns(OfMagick)
		return made({ "-hald-clut" }, {})
	end
	function command.layers(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-layers", words.text(value) }, {  })
	end
	function command.morph(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-morph", words.text(value) }, {  })
	end
	function command.mosaic()
		--: returns(OfMagick)
		return made({ "-mosaic" }, {})
	end
	function command.poly(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-poly", words.text(value) }, {  })
	end
	function command.print(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-print", words.text(value) }, {  })
	end
	function command.process(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-process", words.text(value) }, {  })
	end
	function command.shuffle(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-shuffle", words.text(value) }, {  })
	end
	function command.smush(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-smush", words.text(value) }, {  })
	end
	function command.write(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-write", value.path }, { value })
	end
	function command.clone(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-clone", words.text(value) }, {  })
	end
	function command.delete(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-delete", words.text(value) }, {  })
	end
	function command.duplicate(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-duplicate", words.text(value) }, {  })
	end
	function command.insert(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-insert", words.text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfMagick)
		return made({ "-reverse" }, {})
	end
	function command.swap(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-swap", words.text(value) }, {  })
	end
	function command.debug(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-debug", words.text(value) }, {  })
	end
	function command.distribute_cache(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-distribute-cache", words.text(value) }, {  })
	end
	function command.help()
		--: returns(OfMagick)
		return made({ "-help" }, {})
	end
	function command.list(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-list", words.text(value) }, {  })
	end
	function command.log(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-log", words.text(value) }, {  })
	end
	function command.usage()
		--: returns(OfMagick)
		return made({ "-usage" }, {})
	end
	function command.version()
		--: returns(OfMagick)
		return made({ "-version" }, {})
	end
	function command.mask(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-mask", value.path }, { value })
	end
	function command.origin(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-origin", words.text(value) }, {  })
	end
	function command.radial_blur(value)
		--: is(value, String)
		--: returns(OfMagick)
		return made({ "-radial-blur", words.text(value) }, {  })
	end
	function command.affinity(value)
		--: is(value, Place)
		--: returns(OfMagick)
		return made({ "-affinity", value.path }, { value })
	end
	M.itself = command
end

return M
