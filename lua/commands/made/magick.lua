-- Made by lua/commands/from_manuals/typed.lua from magick.help, magick.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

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
		return { is = "magick", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfMagick })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("magick", {  }, list)
	 end
	--: is_function(command.call, { List(OfMagick) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfMagick })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfMagick })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfMagick })
	function command.adjoin() return made({ "-adjoin" }, {}) end
	--: is_function(command.adjoin, {  }, { OfMagick })
	function command.affine(value) return made({ "-affine", words.text(value) }, {  }) end
	--: is_function(command.affine, { String }, { OfMagick })
	function command.alpha(value) return made({ "-alpha", words.text(value) }, {  }) end
	--: is_function(command.alpha, { String }, { OfMagick })
	function command.antialias() return made({ "-antialias" }, {}) end
	--: is_function(command.antialias, {  }, { OfMagick })
	function command.authenticate(value) return made({ "-authenticate", words.text(value) }, {  }) end
	--: is_function(command.authenticate, { String }, { OfMagick })
	function command.attenuate(value) return made({ "-attenuate", words.text(value) }, {  }) end
	--: is_function(command.attenuate, { String }, { OfMagick })
	function command.background(value) return made({ "-background", words.text(value) }, {  }) end
	--: is_function(command.background, { String }, { OfMagick })
	function command.bias(value) return made({ "-bias", words.text(value) }, {  }) end
	--: is_function(command.bias, { String }, { OfMagick })
	function command.black_point_compensation() return made({ "-black-point-compensation" }, {}) end
	--: is_function(command.black_point_compensation, {  }, { OfMagick })
	function command.blue_primary(value) return made({ "-blue-primary", words.text(value) }, {  }) end
	--: is_function(command.blue_primary, { String }, { OfMagick })
	function command.bordercolor(value) return made({ "-bordercolor", words.text(value) }, {  }) end
	--: is_function(command.bordercolor, { String }, { OfMagick })
	function command.caption(value) return made({ "-caption", words.text(value) }, {  }) end
	--: is_function(command.caption, { String }, { OfMagick })
	function command.clip() return made({ "-clip" }, {}) end
	--: is_function(command.clip, {  }, { OfMagick })
	function command.clip_mask(value) return made({ "-clip-mask", value.path }, { value }) end
	--: is_function(command.clip_mask, { Place }, { OfMagick })
	function command.clip_path(value) return made({ "-clip-path", words.text(value) }, {  }) end
	--: is_function(command.clip_path, { String }, { OfMagick })
	function command.colorspace(value) return made({ "-colorspace", words.text(value) }, {  }) end
	--: is_function(command.colorspace, { String }, { OfMagick })
	function command.comment(value) return made({ "-comment", words.text(value) }, {  }) end
	--: is_function(command.comment, { String }, { OfMagick })
	function command.compose(value) return made({ "-compose", words.text(value) }, {  }) end
	--: is_function(command.compose, { String }, { OfMagick })
	function command.compress(value) return made({ "-compress", words.text(value) }, {  }) end
	--: is_function(command.compress, { String }, { OfMagick })
	function command.define(value) return made({ "-define", words.text(value) }, {  }) end
	--: is_function(command.define, { String }, { OfMagick })
	function command.delay(value) return made({ "-delay", words.text(value) }, {  }) end
	--: is_function(command.delay, { String }, { OfMagick })
	function command.density(value) return made({ "-density", words.text(value) }, {  }) end
	--: is_function(command.density, { String }, { OfMagick })
	function command.depth(value) return made({ "-depth", words.text(value) }, {  }) end
	--: is_function(command.depth, { String }, { OfMagick })
	function command.direction(value) return made({ "-direction", words.text(value) }, {  }) end
	--: is_function(command.direction, { String }, { OfMagick })
	function command.display(value) return made({ "-display", words.text(value) }, {  }) end
	--: is_function(command.display, { String }, { OfMagick })
	function command.dispose(value) return made({ "-dispose", words.text(value) }, {  }) end
	--: is_function(command.dispose, { String }, { OfMagick })
	function command.dither(value) return made({ "-dither", words.text(value) }, {  }) end
	--: is_function(command.dither, { String }, { OfMagick })
	function command.encoding(value) return made({ "-encoding", words.text(value) }, {  }) end
	--: is_function(command.encoding, { String }, { OfMagick })
	function command.endian(value) return made({ "-endian", words.text(value) }, {  }) end
	--: is_function(command.endian, { String }, { OfMagick })
	function command.family(value) return made({ "-family", words.text(value) }, {  }) end
	--: is_function(command.family, { String }, { OfMagick })
	function command.features(value) return made({ "-features", words.text(value) }, {  }) end
	--: is_function(command.features, { String }, { OfMagick })
	function command.fill(value) return made({ "-fill", words.text(value) }, {  }) end
	--: is_function(command.fill, { String }, { OfMagick })
	function command.filter(value) return made({ "-filter", words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfMagick })
	function command.font(value) return made({ "-font", words.text(value) }, {  }) end
	--: is_function(command.font, { String }, { OfMagick })
	function command.format(value) return made({ "-format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfMagick })
	function command.fuzz(value) return made({ "-fuzz", words.text(value) }, {  }) end
	--: is_function(command.fuzz, { String }, { OfMagick })
	function command.gravity(value) return made({ "-gravity", words.text(value) }, {  }) end
	--: is_function(command.gravity, { String }, { OfMagick })
	function command.green_primary() return made({ "-green-primary" }, {}) end
	--: is_function(command.green_primary, {  }, { OfMagick })
	function command.illuminant(value) return made({ "-illuminant", words.text(value) }, {  }) end
	--: is_function(command.illuminant, { String }, { OfMagick })
	function command.intensity(value) return made({ "-intensity", words.text(value) }, {  }) end
	--: is_function(command.intensity, { String }, { OfMagick })
	function command.intent(value) return made({ "-intent", words.text(value) }, {  }) end
	--: is_function(command.intent, { String }, { OfMagick })
	function command.interlace(value) return made({ "-interlace", words.text(value) }, {  }) end
	--: is_function(command.interlace, { String }, { OfMagick })
	function command.interline_spacing(value) return made({ "-interline-spacing", words.text(value) }, {  }) end
	--: is_function(command.interline_spacing, { String }, { OfMagick })
	function command.interpolate(value) return made({ "-interpolate", words.text(value) }, {  }) end
	--: is_function(command.interpolate, { String }, { OfMagick })
	function command.interword_spacing(value) return made({ "-interword-spacing", words.text(value) }, {  }) end
	--: is_function(command.interword_spacing, { String }, { OfMagick })
	function command.kerning(value) return made({ "-kerning", words.text(value) }, {  }) end
	--: is_function(command.kerning, { String }, { OfMagick })
	function command.label(value) return made({ "-label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfMagick })
	function command.limit(value, value_2) return made({ "-limit", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.limit, { String, String }, { OfMagick })
	function command.loop(value) return made({ "-loop", words.text(value) }, {  }) end
	--: is_function(command.loop, { String }, { OfMagick })
	function command.matte() return made({ "-matte" }, {}) end
	--: is_function(command.matte, {  }, { OfMagick })
	function command.mattecolor(value) return made({ "-mattecolor", words.text(value) }, {  }) end
	--: is_function(command.mattecolor, { String }, { OfMagick })
	function command.moments() return made({ "-moments" }, {}) end
	--: is_function(command.moments, {  }, { OfMagick })
	function command.monitor() return made({ "-monitor" }, {}) end
	--: is_function(command.monitor, {  }, { OfMagick })
	function command.orient(value) return made({ "-orient", words.text(value) }, {  }) end
	--: is_function(command.orient, { String }, { OfMagick })
	function command.page(value) return made({ "-page", words.text(value) }, {  }) end
	--: is_function(command.page, { String }, { OfMagick })
	function command.ping() return made({ "-ping" }, {}) end
	--: is_function(command.ping, {  }, { OfMagick })
	function command.pointsize(value) return made({ "-pointsize", words.text(value) }, {  }) end
	--: is_function(command.pointsize, { String }, { OfMagick })
	function command.precision(value) return made({ "-precision", words.text(value) }, {  }) end
	--: is_function(command.precision, { String }, { OfMagick })
	function command.preview(value) return made({ "-preview", words.text(value) }, {  }) end
	--: is_function(command.preview, { String }, { OfMagick })
	function command.quality(value) return made({ "-quality", words.text(value) }, {  }) end
	--: is_function(command.quality, { String }, { OfMagick })
	function command.quiet() return made({ "-quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfMagick })
	function command.read_mask(value) return made({ "-read-mask", value.path }, { value }) end
	--: is_function(command.read_mask, { Place }, { OfMagick })
	function command.red_primary(value) return made({ "-red-primary", words.text(value) }, {  }) end
	--: is_function(command.red_primary, { String }, { OfMagick })
	function command.regard_warnings() return made({ "-regard-warnings" }, {}) end
	--: is_function(command.regard_warnings, {  }, { OfMagick })
	function command.remap(value) return made({ "-remap", value.path }, { value }) end
	--: is_function(command.remap, { Place }, { OfMagick })
	function command.repage(value) return made({ "-repage", words.text(value) }, {  }) end
	--: is_function(command.repage, { String }, { OfMagick })
	function command.respect_parentheses() return made({ "-respect-parentheses" }, {}) end
	--: is_function(command.respect_parentheses, {  }, { OfMagick })
	function command.sampling_factor(value) return made({ "-sampling-factor", words.text(value) }, {  }) end
	--: is_function(command.sampling_factor, { String }, { OfMagick })
	function command.scene(value) return made({ "-scene", words.text(value) }, {  }) end
	--: is_function(command.scene, { String }, { OfMagick })
	function command.seed(value) return made({ "-seed", words.text(value) }, {  }) end
	--: is_function(command.seed, { String }, { OfMagick })
	function command.size(value) return made({ "-size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfMagick })
	function command.stretch(value) return made({ "-stretch", words.text(value) }, {  }) end
	--: is_function(command.stretch, { String }, { OfMagick })
	function command.stroke(value) return made({ "-stroke", words.text(value) }, {  }) end
	--: is_function(command.stroke, { String }, { OfMagick })
	function command.strokewidth(value) return made({ "-strokewidth", words.text(value) }, {  }) end
	--: is_function(command.strokewidth, { String }, { OfMagick })
	function command.style(value) return made({ "-style", words.text(value) }, {  }) end
	--: is_function(command.style, { String }, { OfMagick })
	function command.support(value) return made({ "-support", words.text(value) }, {  }) end
	--: is_function(command.support, { String }, { OfMagick })
	function command.synchronize() return made({ "-synchronize" }, {}) end
	--: is_function(command.synchronize, {  }, { OfMagick })
	function command.taint() return made({ "-taint" }, {}) end
	--: is_function(command.taint, {  }, { OfMagick })
	function command.texture(value) return made({ "-texture", value.path }, { value }) end
	--: is_function(command.texture, { Place }, { OfMagick })
	function command.tile_offset(value) return made({ "-tile-offset", words.text(value) }, {  }) end
	--: is_function(command.tile_offset, { String }, { OfMagick })
	function command.treedepth(value) return made({ "-treedepth", words.text(value) }, {  }) end
	--: is_function(command.treedepth, { String }, { OfMagick })
	function command.transparent_color(value) return made({ "-transparent-color", words.text(value) }, {  }) end
	--: is_function(command.transparent_color, { String }, { OfMagick })
	function command.undercolor(value) return made({ "-undercolor", words.text(value) }, {  }) end
	--: is_function(command.undercolor, { String }, { OfMagick })
	function command.units(value) return made({ "-units", words.text(value) }, {  }) end
	--: is_function(command.units, { String }, { OfMagick })
	function command.verbose() return made({ "-verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfMagick })
	function command.view() return made({ "-view" }, {}) end
	--: is_function(command.view, {  }, { OfMagick })
	function command.virtual_pixel(value) return made({ "-virtual-pixel", words.text(value) }, {  }) end
	--: is_function(command.virtual_pixel, { String }, { OfMagick })
	function command.weight(value) return made({ "-weight", words.text(value) }, {  }) end
	--: is_function(command.weight, { String }, { OfMagick })
	function command.white_point(value) return made({ "-white-point", words.text(value) }, {  }) end
	--: is_function(command.white_point, { String }, { OfMagick })
	function command.write_mask() return made({ "-write-mask" }, {}) end
	--: is_function(command.write_mask, {  }, { OfMagick })
	function command.word_break() return made({ "-word-break" }, {}) end
	--: is_function(command.word_break, {  }, { OfMagick })
	function command.adaptive_blur(value) return made({ "-adaptive-blur", words.text(value) }, {  }) end
	--: is_function(command.adaptive_blur, { String }, { OfMagick })
	function command.adaptive_resize(value) return made({ "-adaptive-resize", words.text(value) }, {  }) end
	--: is_function(command.adaptive_resize, { String }, { OfMagick })
	function command.adaptive_sharpen(value) return made({ "-adaptive-sharpen", words.text(value) }, {  }) end
	--: is_function(command.adaptive_sharpen, { String }, { OfMagick })
	function command.annotate(value, value_2) return made({ "-annotate", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.annotate, { String, String }, { OfMagick })
	function command.auto_gamma() return made({ "-auto-gamma" }, {}) end
	--: is_function(command.auto_gamma, {  }, { OfMagick })
	function command.auto_level() return made({ "-auto-level" }, {}) end
	--: is_function(command.auto_level, {  }, { OfMagick })
	function command.auto_orient() return made({ "-auto-orient" }, {}) end
	--: is_function(command.auto_orient, {  }, { OfMagick })
	function command.auto_threshold(value) return made({ "-auto-threshold", words.text(value) }, {  }) end
	--: is_function(command.auto_threshold, { String }, { OfMagick })
	function command.bench(value) return made({ "-bench", words.text(value) }, {  }) end
	--: is_function(command.bench, { String }, { OfMagick })
	function command.bilateral_blur(value) return made({ "-bilateral-blur", words.text(value) }, {  }) end
	--: is_function(command.bilateral_blur, { String }, { OfMagick })
	function command.black_threshold(value) return made({ "-black-threshold", words.text(value) }, {  }) end
	--: is_function(command.black_threshold, { String }, { OfMagick })
	function command.blue_shift(value) return made({ "-blue-shift", words.text(value) }, {  }) end
	--: is_function(command.blue_shift, { String }, { OfMagick })
	function command.blur(value) return made({ "-blur", words.text(value) }, {  }) end
	--: is_function(command.blur, { String }, { OfMagick })
	function command.border(value) return made({ "-border", words.text(value) }, {  }) end
	--: is_function(command.border, { String }, { OfMagick })
	function command.brightness_contrast(value) return made({ "-brightness-contrast", words.text(value) }, {  }) end
	--: is_function(command.brightness_contrast, { String }, { OfMagick })
	function command.canny(value) return made({ "-canny", words.text(value) }, {  }) end
	--: is_function(command.canny, { String }, { OfMagick })
	function command.cdl(value) return made({ "-cdl", value.path }, { value }) end
	--: is_function(command.cdl, { Place }, { OfMagick })
	function command.channel(value) return made({ "-channel", words.text(value) }, {  }) end
	--: is_function(command.channel, { String }, { OfMagick })
	function command.charcoal(value) return made({ "-charcoal", words.text(value) }, {  }) end
	--: is_function(command.charcoal, { String }, { OfMagick })
	function command.chop(value) return made({ "-chop", words.text(value) }, {  }) end
	--: is_function(command.chop, { String }, { OfMagick })
	function command.clahe(value) return made({ "-clahe", words.text(value) }, {  }) end
	--: is_function(command.clahe, { String }, { OfMagick })
	function command.clamp() return made({ "-clamp" }, {}) end
	--: is_function(command.clamp, {  }, { OfMagick })
	function command.colorize(value) return made({ "-colorize", words.text(value) }, {  }) end
	--: is_function(command.colorize, { String }, { OfMagick })
	function command.color_matrix() return made({ "-color-matrix" }, {}) end
	--: is_function(command.color_matrix, {  }, { OfMagick })
	function command.colors(value) return made({ "-colors", words.text(value) }, {  }) end
	--: is_function(command.colors, { String }, { OfMagick })
	function command.connected_components(value) return made({ "-connected-components", words.text(value) }, {  }) end
	--: is_function(command.connected_components, { String }, { OfMagick })
	function command.contrast() return made({ "-contrast" }, {}) end
	--: is_function(command.contrast, {  }, { OfMagick })
	function command.contrast_stretch(value) return made({ "-contrast-stretch", words.text(value) }, {  }) end
	--: is_function(command.contrast_stretch, { String }, { OfMagick })
	function command.convolve(value) return made({ "-convolve", words.text(value) }, {  }) end
	--: is_function(command.convolve, { String }, { OfMagick })
	function command.cycle(value) return made({ "-cycle", words.text(value) }, {  }) end
	--: is_function(command.cycle, { String }, { OfMagick })
	function command.decipher(value) return made({ "-decipher", value.path }, { value }) end
	--: is_function(command.decipher, { Place }, { OfMagick })
	function command.deskew(value) return made({ "-deskew", words.text(value) }, {  }) end
	--: is_function(command.deskew, { String }, { OfMagick })
	function command.despeckle() return made({ "-despeckle" }, {}) end
	--: is_function(command.despeckle, {  }, { OfMagick })
	function command.distort(value, value_2) return made({ "-distort", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.distort, { String, String }, { OfMagick })
	function command.draw(value) return made({ "-draw", words.text(value) }, {  }) end
	--: is_function(command.draw, { String }, { OfMagick })
	function command.edge(value) return made({ "-edge", words.text(value) }, {  }) end
	--: is_function(command.edge, { String }, { OfMagick })
	function command.encipher(value) return made({ "-encipher", value.path }, { value }) end
	--: is_function(command.encipher, { Place }, { OfMagick })
	function command.emboss(value) return made({ "-emboss", words.text(value) }, {  }) end
	--: is_function(command.emboss, { String }, { OfMagick })
	function command.enhance() return made({ "-enhance" }, {}) end
	--: is_function(command.enhance, {  }, { OfMagick })
	function command.equalize() return made({ "-equalize" }, {}) end
	--: is_function(command.equalize, {  }, { OfMagick })
	function command.evaluate(value, value_2) return made({ "-evaluate", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.evaluate, { String, String }, { OfMagick })
	function command.extent(value) return made({ "-extent", words.text(value) }, {  }) end
	--: is_function(command.extent, { String }, { OfMagick })
	function command.extract(value) return made({ "-extract", words.text(value) }, {  }) end
	--: is_function(command.extract, { String }, { OfMagick })
	function command.fft() return made({ "-fft" }, {}) end
	--: is_function(command.fft, {  }, { OfMagick })
	function command.flip() return made({ "-flip" }, {}) end
	--: is_function(command.flip, {  }, { OfMagick })
	function command.floodfill(value, value_2) return made({ "-floodfill", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.floodfill, { String, String }, { OfMagick })
	function command.flop() return made({ "-flop" }, {}) end
	--: is_function(command.flop, {  }, { OfMagick })
	function command.frame(value) return made({ "-frame", words.text(value) }, {  }) end
	--: is_function(command.frame, { String }, { OfMagick })
	function command.function_(value, value_2) return made({ "-function", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.function_, { String, String }, { OfMagick })
	function command.gamma(value) return made({ "-gamma", words.text(value) }, {  }) end
	--: is_function(command.gamma, { String }, { OfMagick })
	function command.gaussian_blur(value) return made({ "-gaussian-blur", words.text(value) }, {  }) end
	--: is_function(command.gaussian_blur, { String }, { OfMagick })
	function command.geometry(value) return made({ "-geometry", words.text(value) }, {  }) end
	--: is_function(command.geometry, { String }, { OfMagick })
	function command.grayscale(value) return made({ "-grayscale", words.text(value) }, {  }) end
	--: is_function(command.grayscale, { String }, { OfMagick })
	function command.hough_lines(value) return made({ "-hough-lines", words.text(value) }, {  }) end
	--: is_function(command.hough_lines, { String }, { OfMagick })
	function command.identify() return made({ "-identify" }, {}) end
	--: is_function(command.identify, {  }, { OfMagick })
	function command.ift() return made({ "-ift" }, {}) end
	--: is_function(command.ift, {  }, { OfMagick })
	function command.implode(value) return made({ "-implode", words.text(value) }, {  }) end
	--: is_function(command.implode, { String }, { OfMagick })
	function command.integral() return made({ "-integral" }, {}) end
	--: is_function(command.integral, {  }, { OfMagick })
	function command.interpolative_resize(value) return made({ "-interpolative-resize", words.text(value) }, {  }) end
	--: is_function(command.interpolative_resize, { String }, { OfMagick })
	function command.kmeans(value) return made({ "-kmeans", words.text(value) }, {  }) end
	--: is_function(command.kmeans, { String }, { OfMagick })
	function command.kuwahara(value) return made({ "-kuwahara", words.text(value) }, {  }) end
	--: is_function(command.kuwahara, { String }, { OfMagick })
	function command.lat(value) return made({ "-lat", words.text(value) }, {  }) end
	--: is_function(command.lat, { String }, { OfMagick })
	function command.level(value) return made({ "-level", words.text(value) }, {  }) end
	--: is_function(command.level, { String }, { OfMagick })
	function command.level_colors(value) return made({ "-level-colors", words.text(value) }, {  }) end
	--: is_function(command.level_colors, { String }, { OfMagick })
	function command.linear_stretch(value) return made({ "-linear-stretch", words.text(value) }, {  }) end
	--: is_function(command.linear_stretch, { String }, { OfMagick })
	function command.liquid_rescale(value) return made({ "-liquid-rescale", words.text(value) }, {  }) end
	--: is_function(command.liquid_rescale, { String }, { OfMagick })
	function command.local_contrast(value) return made({ "-local-contrast", words.text(value) }, {  }) end
	--: is_function(command.local_contrast, { String }, { OfMagick })
	function command.mean_shift() return made({ "-mean-shift" }, {}) end
	--: is_function(command.mean_shift, {  }, { OfMagick })
	function command.median(value) return made({ "-median", words.text(value) }, {  }) end
	--: is_function(command.median, { String }, { OfMagick })
	function command.mode(value) return made({ "-mode", words.text(value) }, {  }) end
	--: is_function(command.mode, { String }, { OfMagick })
	function command.modulate(value) return made({ "-modulate", words.text(value) }, {  }) end
	--: is_function(command.modulate, { String }, { OfMagick })
	function command.monochrome() return made({ "-monochrome" }, {}) end
	--: is_function(command.monochrome, {  }, { OfMagick })
	function command.morphology(value, value_2) return made({ "-morphology", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.morphology, { String, String }, { OfMagick })
	function command.motion_blur(value) return made({ "-motion-blur", words.text(value) }, {  }) end
	--: is_function(command.motion_blur, { String }, { OfMagick })
	function command.negate() return made({ "-negate" }, {}) end
	--: is_function(command.negate, {  }, { OfMagick })
	function command.noise(value) return made({ "-noise", words.text(value) }, {  }) end
	--: is_function(command.noise, { String }, { OfMagick })
	function command.normalize() return made({ "-normalize" }, {}) end
	--: is_function(command.normalize, {  }, { OfMagick })
	function command.opaque(value) return made({ "-opaque", words.text(value) }, {  }) end
	--: is_function(command.opaque, { String }, { OfMagick })
	function command.ordered_dither(value) return made({ "-ordered-dither", words.text(value) }, {  }) end
	--: is_function(command.ordered_dither, { String }, { OfMagick })
	function command.paint(value) return made({ "-paint", words.text(value) }, {  }) end
	--: is_function(command.paint, { String }, { OfMagick })
	function command.perceptible(value) return made({ "-perceptible", words.text(value) }, {  }) end
	--: is_function(command.perceptible, { String }, { OfMagick })
	function command.epsilon() return made({ "-epsilon" }, {}) end
	--: is_function(command.epsilon, {  }, { OfMagick })
	function command.polaroid(value) return made({ "-polaroid", words.text(value) }, {  }) end
	--: is_function(command.polaroid, { String }, { OfMagick })
	function command.posterize(value) return made({ "-posterize", words.text(value) }, {  }) end
	--: is_function(command.posterize, { String }, { OfMagick })
	function command.profile(value) return made({ "-profile", value.path }, { value }) end
	--: is_function(command.profile, { Place }, { OfMagick })
	function command.quantize() return made({ "-quantize" }, {}) end
	--: is_function(command.quantize, {  }, { OfMagick })
	function command.raise(value) return made({ "-raise", words.text(value) }, {  }) end
	--: is_function(command.raise, { String }, { OfMagick })
	function command.random_threshold(value) return made({ "-random-threshold", words.text(value) }, {  }) end
	--: is_function(command.random_threshold, { String }, { OfMagick })
	function command.range_threshold(value) return made({ "-range-threshold", words.text(value) }, {  }) end
	--: is_function(command.range_threshold, { String }, { OfMagick })
	function command.region(value) return made({ "-region", words.text(value) }, {  }) end
	--: is_function(command.region, { String }, { OfMagick })
	function command.render() return made({ "-render" }, {}) end
	--: is_function(command.render, {  }, { OfMagick })
	function command.resample(value) return made({ "-resample", words.text(value) }, {  }) end
	--: is_function(command.resample, { String }, { OfMagick })
	function command.reshape(value) return made({ "-reshape", words.text(value) }, {  }) end
	--: is_function(command.reshape, { String }, { OfMagick })
	function command.resize(value) return made({ "-resize", words.text(value) }, {  }) end
	--: is_function(command.resize, { String }, { OfMagick })
	function command.roll(value) return made({ "-roll", words.text(value) }, {  }) end
	--: is_function(command.roll, { String }, { OfMagick })
	function command.rotate(value) return made({ "-rotate", words.text(value) }, {  }) end
	--: is_function(command.rotate, { String }, { OfMagick })
	function command.rotational_blur(value) return made({ "-rotational-blur", words.text(value) }, {  }) end
	--: is_function(command.rotational_blur, { String }, { OfMagick })
	function command.sample(value) return made({ "-sample", words.text(value) }, {  }) end
	--: is_function(command.sample, { String }, { OfMagick })
	function command.scale(value) return made({ "-scale", words.text(value) }, {  }) end
	--: is_function(command.scale, { String }, { OfMagick })
	function command.segment(value) return made({ "-segment", words.text(value) }, {  }) end
	--: is_function(command.segment, { String }, { OfMagick })
	function command.selective_blur(value) return made({ "-selective-blur", words.text(value) }, {  }) end
	--: is_function(command.selective_blur, { String }, { OfMagick })
	function command.sepia_tone(value) return made({ "-sepia-tone", words.text(value) }, {  }) end
	--: is_function(command.sepia_tone, { String }, { OfMagick })
	function command.set(value, value_2) return made({ "-set", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.set, { String, String }, { OfMagick })
	function command.shade(value) return made({ "-shade", words.text(value) }, {  }) end
	--: is_function(command.shade, { String }, { OfMagick })
	function command.shadow(value) return made({ "-shadow", words.text(value) }, {  }) end
	--: is_function(command.shadow, { String }, { OfMagick })
	function command.sharpen(value) return made({ "-sharpen", words.text(value) }, {  }) end
	--: is_function(command.sharpen, { String }, { OfMagick })
	function command.shave(value) return made({ "-shave", words.text(value) }, {  }) end
	--: is_function(command.shave, { String }, { OfMagick })
	function command.shear(value) return made({ "-shear", words.text(value) }, {  }) end
	--: is_function(command.shear, { String }, { OfMagick })
	function command.sigmoidal_contrast(value) return made({ "-sigmoidal-contrast", words.text(value) }, {  }) end
	--: is_function(command.sigmoidal_contrast, { String }, { OfMagick })
	function command.sketch(value) return made({ "-sketch", words.text(value) }, {  }) end
	--: is_function(command.sketch, { String }, { OfMagick })
	function command.solarize(value) return made({ "-solarize", words.text(value) }, {  }) end
	--: is_function(command.solarize, { String }, { OfMagick })
	function command.sort_pixels() return made({ "-sort-pixels" }, {}) end
	--: is_function(command.sort_pixels, {  }, { OfMagick })
	function command.sparse_color(value, value_2) return made({ "-sparse-color", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.sparse_color, { String, String }, { OfMagick })
	function command.splice(value) return made({ "-splice", words.text(value) }, {  }) end
	--: is_function(command.splice, { String }, { OfMagick })
	function command.spread(value) return made({ "-spread", words.text(value) }, {  }) end
	--: is_function(command.spread, { String }, { OfMagick })
	function command.statistic(value, value_2) return made({ "-statistic", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.statistic, { String, String }, { OfMagick })
	function command.strip() return made({ "-strip" }, {}) end
	--: is_function(command.strip, {  }, { OfMagick })
	function command.swirl(value) return made({ "-swirl", words.text(value) }, {  }) end
	--: is_function(command.swirl, { String }, { OfMagick })
	function command.threshold(value) return made({ "-threshold", words.text(value) }, {  }) end
	--: is_function(command.threshold, { String }, { OfMagick })
	function command.thumbnail(value) return made({ "-thumbnail", words.text(value) }, {  }) end
	--: is_function(command.thumbnail, { String }, { OfMagick })
	function command.tile(value) return made({ "-tile", value.path }, { value }) end
	--: is_function(command.tile, { Place }, { OfMagick })
	function command.tint(value) return made({ "-tint", words.text(value) }, {  }) end
	--: is_function(command.tint, { String }, { OfMagick })
	function command.transform() return made({ "-transform" }, {}) end
	--: is_function(command.transform, {  }, { OfMagick })
	function command.transparent(value) return made({ "-transparent", words.text(value) }, {  }) end
	--: is_function(command.transparent, { String }, { OfMagick })
	function command.transpose() return made({ "-transpose" }, {}) end
	--: is_function(command.transpose, {  }, { OfMagick })
	function command.transverse() return made({ "-transverse" }, {}) end
	--: is_function(command.transverse, {  }, { OfMagick })
	function command.trim() return made({ "-trim" }, {}) end
	--: is_function(command.trim, {  }, { OfMagick })
	function command.type(value) return made({ "-type", words.text(value) }, {  }) end
	--: is_function(command.type, { String }, { OfMagick })
	function command.unique_colors() return made({ "-unique-colors" }, {}) end
	--: is_function(command.unique_colors, {  }, { OfMagick })
	function command.unsharp(value) return made({ "-unsharp", words.text(value) }, {  }) end
	--: is_function(command.unsharp, { String }, { OfMagick })
	function command.vignette(value) return made({ "-vignette", words.text(value) }, {  }) end
	--: is_function(command.vignette, { String }, { OfMagick })
	function command.wave(value) return made({ "-wave", words.text(value) }, {  }) end
	--: is_function(command.wave, { String }, { OfMagick })
	function command.wavelet_denoise(value) return made({ "-wavelet-denoise", words.text(value) }, {  }) end
	--: is_function(command.wavelet_denoise, { String }, { OfMagick })
	function command.white_balance() return made({ "-white-balance" }, {}) end
	--: is_function(command.white_balance, {  }, { OfMagick })
	function command.white_threshold(value) return made({ "-white-threshold", words.text(value) }, {  }) end
	--: is_function(command.white_threshold, { String }, { OfMagick })
	function command.channel_fx(value) return made({ "-channel-fx", words.text(value) }, {  }) end
	--: is_function(command.channel_fx, { String }, { OfMagick })
	function command.separate() return made({ "-separate" }, {}) end
	--: is_function(command.separate, {  }, { OfMagick })
	function command.append() return made({ "-append" }, {}) end
	--: is_function(command.append, {  }, { OfMagick })
	function command.clut() return made({ "-clut" }, {}) end
	--: is_function(command.clut, {  }, { OfMagick })
	function command.coalesce() return made({ "-coalesce" }, {}) end
	--: is_function(command.coalesce, {  }, { OfMagick })
	function command.combine() return made({ "-combine" }, {}) end
	--: is_function(command.combine, {  }, { OfMagick })
	function command.compare() return made({ "-compare" }, {}) end
	--: is_function(command.compare, {  }, { OfMagick })
	function command.complex(value) return made({ "-complex", words.text(value) }, {  }) end
	--: is_function(command.complex, { String }, { OfMagick })
	function command.composite() return made({ "-composite" }, {}) end
	--: is_function(command.composite, {  }, { OfMagick })
	function command.copy(value, value_2) return made({ "-copy", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.copy, { String, String }, { OfMagick })
	function command.crop(value) return made({ "-crop", words.text(value) }, {  }) end
	--: is_function(command.crop, { String }, { OfMagick })
	function command.deconstruct() return made({ "-deconstruct" }, {}) end
	--: is_function(command.deconstruct, {  }, { OfMagick })
	function command.evaluate_sequence(value) return made({ "-evaluate-sequence", words.text(value) }, {  }) end
	--: is_function(command.evaluate_sequence, { String }, { OfMagick })
	function command.flatten() return made({ "-flatten" }, {}) end
	--: is_function(command.flatten, {  }, { OfMagick })
	function command.fx(value) return made({ "-fx", words.text(value) }, {  }) end
	--: is_function(command.fx, { String }, { OfMagick })
	function command.hald_clut() return made({ "-hald-clut" }, {}) end
	--: is_function(command.hald_clut, {  }, { OfMagick })
	function command.layers(value) return made({ "-layers", words.text(value) }, {  }) end
	--: is_function(command.layers, { String }, { OfMagick })
	function command.morph(value) return made({ "-morph", words.text(value) }, {  }) end
	--: is_function(command.morph, { String }, { OfMagick })
	function command.mosaic() return made({ "-mosaic" }, {}) end
	--: is_function(command.mosaic, {  }, { OfMagick })
	function command.poly(value) return made({ "-poly", words.text(value) }, {  }) end
	--: is_function(command.poly, { String }, { OfMagick })
	function command.print(value) return made({ "-print", words.text(value) }, {  }) end
	--: is_function(command.print, { String }, { OfMagick })
	function command.process(value) return made({ "-process", words.text(value) }, {  }) end
	--: is_function(command.process, { String }, { OfMagick })
	function command.shuffle(value) return made({ "-shuffle", words.text(value) }, {  }) end
	--: is_function(command.shuffle, { String }, { OfMagick })
	function command.smush(value) return made({ "-smush", words.text(value) }, {  }) end
	--: is_function(command.smush, { String }, { OfMagick })
	function command.write(value) return made({ "-write", value.path }, { value }) end
	--: is_function(command.write, { Place }, { OfMagick })
	function command.clone(value) return made({ "-clone", words.text(value) }, {  }) end
	--: is_function(command.clone, { String }, { OfMagick })
	function command.delete(value) return made({ "-delete", words.text(value) }, {  }) end
	--: is_function(command.delete, { String }, { OfMagick })
	function command.duplicate(value) return made({ "-duplicate", words.text(value) }, {  }) end
	--: is_function(command.duplicate, { String }, { OfMagick })
	function command.insert(value) return made({ "-insert", words.text(value) }, {  }) end
	--: is_function(command.insert, { String }, { OfMagick })
	function command.reverse() return made({ "-reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfMagick })
	function command.swap(value) return made({ "-swap", words.text(value) }, {  }) end
	--: is_function(command.swap, { String }, { OfMagick })
	function command.debug(value) return made({ "-debug", words.text(value) }, {  }) end
	--: is_function(command.debug, { String }, { OfMagick })
	function command.distribute_cache(value) return made({ "-distribute-cache", words.text(value) }, {  }) end
	--: is_function(command.distribute_cache, { String }, { OfMagick })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfMagick })
	function command.list(value) return made({ "-list", words.text(value) }, {  }) end
	--: is_function(command.list, { String }, { OfMagick })
	function command.log(value) return made({ "-log", words.text(value) }, {  }) end
	--: is_function(command.log, { String }, { OfMagick })
	function command.usage() return made({ "-usage" }, {}) end
	--: is_function(command.usage, {  }, { OfMagick })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfMagick })
	function command.mask(value) return made({ "-mask", value.path }, { value }) end
	--: is_function(command.mask, { Place }, { OfMagick })
	function command.origin(value) return made({ "-origin", words.text(value) }, {  }) end
	--: is_function(command.origin, { String }, { OfMagick })
	function command.radial_blur(value) return made({ "-radial-blur", words.text(value) }, {  }) end
	--: is_function(command.radial_blur, { String }, { OfMagick })
	function command.affinity(value) return made({ "-affinity", value.path }, { value }) end
	--: is_function(command.affinity, { Place }, { OfMagick })
	M.itself = command
end

return M
