-- Made by lua/commands/from_manuals/typed.lua from pandoc.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfPandoc = { is = "pandoc", words = List(String), places = List(Place) }
--: extends(OfPandoc, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "pandoc", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfPandoc })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("pandoc", {  }, list)
	 end
	--: is_function(command.call, { List(OfPandoc) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfPandoc })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfPandoc })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfPandoc })
	function command.from(value) return made({ "--from=" .. words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfPandoc })
	function command.read(value) return made({ "--read=" .. words.text(value) }, {  }) end
	--: is_function(command.read, { String }, { OfPandoc })
	function command.to(value) return made({ "--to=" .. words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfPandoc })
	function command.write(value) return made({ "--write=" .. words.text(value) }, {  }) end
	--: is_function(command.write, { String }, { OfPandoc })
	function command.output(value) return made({ "--output=" .. value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfPandoc })
	function command.data_dir(value) return made({ "--data-dir=" .. value.path }, { value }) end
	--: is_function(command.data_dir, { Place }, { OfPandoc })
	function command.defaults(value) return made({ "--defaults=" .. value.path }, { value }) end
	--: is_function(command.defaults, { Place }, { OfPandoc })
	function command.bash_completion() return made({ "--bash-completion" }, {}) end
	--: is_function(command.bash_completion, {  }, { OfPandoc })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfPandoc })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfPandoc })
	function command.fail_if_warnings(value) if value then return made({ "--fail-if-warnings=" .. value }, {  }) end return made({ "--fail-if-warnings" }, {}) end
	--: is_function(command.fail_if_warnings, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.log(value) return made({ "--log=" .. value.path }, { value }) end
	--: is_function(command.log, { Place }, { OfPandoc })
	function command.list_input_formats() return made({ "--list-input-formats" }, {}) end
	--: is_function(command.list_input_formats, {  }, { OfPandoc })
	function command.list_output_formats() return made({ "--list-output-formats" }, {}) end
	--: is_function(command.list_output_formats, {  }, { OfPandoc })
	function command.list_extensions(value) if value then return made({ "--list-extensions=" .. words.text(value) }, {  }) end return made({ "--list-extensions" }, {}) end
	--: is_function(command.list_extensions, { Optional(String) }, { OfPandoc })
	function command.list_highlight_languages() return made({ "--list-highlight-languages" }, {}) end
	--: is_function(command.list_highlight_languages, {  }, { OfPandoc })
	function command.list_highlight_styles() return made({ "--list-highlight-styles" }, {}) end
	--: is_function(command.list_highlight_styles, {  }, { OfPandoc })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfPandoc })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfPandoc })
	function command.shift_heading_level_by(value) return made({ "--shift-heading-level-by=" .. words.number(value) }, {  }) end
	--: is_function(command.shift_heading_level_by, { Number }, { OfPandoc })
	function command.base_header_level(value) return made({ "--base-header-level=" .. words.number(value) }, {  }) end
	--: is_function(command.base_header_level, { Number }, { OfPandoc })
	function command.indented_code_classes(value) return made({ "--indented-code-classes=" .. words.text(value) }, {  }) end
	--: is_function(command.indented_code_classes, { String }, { OfPandoc })
	function command.default_image_extension(value) return made({ "--default-image-extension=" .. words.text(value) }, {  }) end
	--: is_function(command.default_image_extension, { String }, { OfPandoc })
	function command.file_scope(value) if value then return made({ "--file-scope=" .. value }, {  }) end return made({ "--file-scope" }, {}) end
	--: is_function(command.file_scope, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.filter(value) return made({ "--filter=" .. words.text(value) }, {  }) end
	--: is_function(command.filter, { String }, { OfPandoc })
	function command.lua_filter(value) return made({ "--lua-filter=" .. words.text(value) }, {  }) end
	--: is_function(command.lua_filter, { String }, { OfPandoc })
	function command.metadata(value) return made({ "--metadata=" .. words.text(value) }, {  }) end
	--: is_function(command.metadata, { String }, { OfPandoc })
	function command.metadata_file(value) return made({ "--metadata-file=" .. value.path }, { value }) end
	--: is_function(command.metadata_file, { Place }, { OfPandoc })
	function command.preserve_tabs(value) if value then return made({ "--preserve-tabs=" .. value }, {  }) end return made({ "--preserve-tabs" }, {}) end
	--: is_function(command.preserve_tabs, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.tab_stop(value) return made({ "--tab-stop=" .. words.number(value) }, {  }) end
	--: is_function(command.tab_stop, { Number }, { OfPandoc })
	function command.track_changes(value) return made({ "--track-changes=" .. value }, {  }) end
	--: is_function(command.track_changes, { OneOf("accept", "reject", "all") }, { OfPandoc })
	function command.extract_media(value) return made({ "--extract-media=" .. value.path }, { value }) end
	--: is_function(command.extract_media, { Place }, { OfPandoc })
	function command.abbreviations(value) return made({ "--abbreviations=" .. value.path }, { value }) end
	--: is_function(command.abbreviations, { Place }, { OfPandoc })
	function command.trace(value) if value then return made({ "--trace=" .. value }, {  }) end return made({ "--trace" }, {}) end
	--: is_function(command.trace, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.standalone() return made({ "--standalone" }, {}) end
	--: is_function(command.standalone, {  }, { OfPandoc })
	function command.template(value) return made({ "--template=" .. words.text(value) }, {  }) end
	--: is_function(command.template, { String }, { OfPandoc })
	function command.variable(value) return made({ "--variable=" .. words.text(value) }, {  }) end
	--: is_function(command.variable, { String }, { OfPandoc })
	function command.variable_json(value) return made({ "--variable-json=" .. words.text(value) }, {  }) end
	--: is_function(command.variable_json, { String }, { OfPandoc })
	function command.sandbox(value) if value then return made({ "--sandbox=" .. value }, {  }) end return made({ "--sandbox" }, {}) end
	--: is_function(command.sandbox, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.print_default_template(value) return made({ "--print-default-template=" .. words.text(value) }, {  }) end
	--: is_function(command.print_default_template, { String }, { OfPandoc })
	function command.print_default_data_file(value) return made({ "--print-default-data-file=" .. value.path }, { value }) end
	--: is_function(command.print_default_data_file, { Place }, { OfPandoc })
	function command.eol(value) return made({ "--eol=" .. value }, {  }) end
	--: is_function(command.eol, { OneOf("crlf", "lf", "native") }, { OfPandoc })
	function command.dpi(value) return made({ "--dpi=" .. words.number(value) }, {  }) end
	--: is_function(command.dpi, { Number }, { OfPandoc })
	function command.wrap(value) return made({ "--wrap=" .. value }, {  }) end
	--: is_function(command.wrap, { OneOf("auto", "none", "preserve") }, { OfPandoc })
	function command.columns(value) return made({ "--columns=" .. words.number(value) }, {  }) end
	--: is_function(command.columns, { Number }, { OfPandoc })
	function command.toc(value) if value then return made({ "--toc=" .. value }, {  }) end return made({ "--toc" }, {}) end
	--: is_function(command.toc, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.table_of_contents(value) if value then return made({ "--table-of-contents=" .. value }, {  }) end return made({ "--table-of-contents" }, {}) end
	--: is_function(command.table_of_contents, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.toc_depth(value) return made({ "--toc-depth=" .. words.number(value) }, {  }) end
	--: is_function(command.toc_depth, { Number }, { OfPandoc })
	function command.lof(value) if value then return made({ "--lof=" .. value }, {  }) end return made({ "--lof" }, {}) end
	--: is_function(command.lof, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.list_of_figures(value) if value then return made({ "--list-of-figures=" .. value }, {  }) end return made({ "--list-of-figures" }, {}) end
	--: is_function(command.list_of_figures, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.lot(value) if value then return made({ "--lot=" .. value }, {  }) end return made({ "--lot" }, {}) end
	--: is_function(command.lot, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.list_of_tables(value) if value then return made({ "--list-of-tables=" .. value }, {  }) end return made({ "--list-of-tables" }, {}) end
	--: is_function(command.list_of_tables, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.strip_comments(value) if value then return made({ "--strip-comments=" .. value }, {  }) end return made({ "--strip-comments" }, {}) end
	--: is_function(command.strip_comments, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.no_highlight() return made({ "--no-highlight" }, {}) end
	--: is_function(command.no_highlight, {  }, { OfPandoc })
	function command.highlight_style(value) return made({ "--highlight-style=" .. words.text(value) }, {  }) end
	--: is_function(command.highlight_style, { String }, { OfPandoc })
	function command.print_highlight_style(value) return made({ "--print-highlight-style=" .. words.text(value) }, {  }) end
	--: is_function(command.print_highlight_style, { String }, { OfPandoc })
	function command.syntax_definition(value) return made({ "--syntax-definition=" .. value.path }, { value }) end
	--: is_function(command.syntax_definition, { Place }, { OfPandoc })
	function command.include_in_header(value) return made({ "--include-in-header=" .. words.text(value) }, {  }) end
	--: is_function(command.include_in_header, { String }, { OfPandoc })
	function command.include_before_body(value) return made({ "--include-before-body=" .. words.text(value) }, {  }) end
	--: is_function(command.include_before_body, { String }, { OfPandoc })
	function command.include_after_body(value) return made({ "--include-after-body=" .. words.text(value) }, {  }) end
	--: is_function(command.include_after_body, { String }, { OfPandoc })
	function command.resource_path(value) return made({ "--resource-path=" .. words.text(value) }, {  }) end
	--: is_function(command.resource_path, { String }, { OfPandoc })
	function command.request_header(value) return made({ "--request-header=" .. words.text(value) }, {  }) end
	--: is_function(command.request_header, { String }, { OfPandoc })
	function command.no_check_certificate(value) if value then return made({ "--no-check-certificate=" .. value }, {  }) end return made({ "--no-check-certificate" }, {}) end
	--: is_function(command.no_check_certificate, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.self_contained(value) if value then return made({ "--self-contained=" .. value }, {  }) end return made({ "--self-contained" }, {}) end
	--: is_function(command.self_contained, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.embed_resources(value) if value then return made({ "--embed-resources=" .. value }, {  }) end return made({ "--embed-resources" }, {}) end
	--: is_function(command.embed_resources, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.link_images(value) if value then return made({ "--link-images=" .. value }, {  }) end return made({ "--link-images" }, {}) end
	--: is_function(command.link_images, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.html_q_tags(value) if value then return made({ "--html-q-tags=" .. value }, {  }) end return made({ "--html-q-tags" }, {}) end
	--: is_function(command.html_q_tags, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.ascii(value) if value then return made({ "--ascii=" .. value }, {  }) end return made({ "--ascii" }, {}) end
	--: is_function(command.ascii, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.reference_links(value) if value then return made({ "--reference-links=" .. value }, {  }) end return made({ "--reference-links" }, {}) end
	--: is_function(command.reference_links, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.reference_location(value) return made({ "--reference-location=" .. value }, {  }) end
	--: is_function(command.reference_location, { OneOf("block", "section", "document") }, { OfPandoc })
	function command.figure_caption_position(value) return made({ "--figure-caption-position=" .. value }, {  }) end
	--: is_function(command.figure_caption_position, { OneOf("above", "below") }, { OfPandoc })
	function command.table_caption_position(value) return made({ "--table-caption-position=" .. value }, {  }) end
	--: is_function(command.table_caption_position, { OneOf("above", "below") }, { OfPandoc })
	function command.markdown_headings(value) return made({ "--markdown-headings=" .. value }, {  }) end
	--: is_function(command.markdown_headings, { OneOf("setext", "atx") }, { OfPandoc })
	function command.list_tables(value) if value then return made({ "--list-tables=" .. value }, {  }) end return made({ "--list-tables" }, {}) end
	--: is_function(command.list_tables, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.top_level_division(value) return made({ "--top-level-division=" .. value }, {  }) end
	--: is_function(command.top_level_division, { OneOf("default", "section", "chapter", "part") }, { OfPandoc })
	function command.number_sections(value) if value then return made({ "--number-sections=" .. value }, {  }) end return made({ "--number-sections" }, {}) end
	--: is_function(command.number_sections, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.number_offset(value) return made({ "--number-offset=" .. words.text(value) }, {  }) end
	--: is_function(command.number_offset, { String }, { OfPandoc })
	function command.listings(value) if value then return made({ "--listings=" .. value }, {  }) end return made({ "--listings" }, {}) end
	--: is_function(command.listings, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.incremental(value) if value then return made({ "--incremental=" .. value }, {  }) end return made({ "--incremental" }, {}) end
	--: is_function(command.incremental, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.slide_level(value) return made({ "--slide-level=" .. words.number(value) }, {  }) end
	--: is_function(command.slide_level, { Number }, { OfPandoc })
	function command.section_divs(value) if value then return made({ "--section-divs=" .. value }, {  }) end return made({ "--section-divs" }, {}) end
	--: is_function(command.section_divs, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.email_obfuscation(value) return made({ "--email-obfuscation=" .. value }, {  }) end
	--: is_function(command.email_obfuscation, { OneOf("none", "javascript", "references") }, { OfPandoc })
	function command.id_prefix(value) return made({ "--id-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.id_prefix, { String }, { OfPandoc })
	function command.title_prefix(value) return made({ "--title-prefix=" .. words.text(value) }, {  }) end
	--: is_function(command.title_prefix, { String }, { OfPandoc })
	function command.css(value) return made({ "--css=" .. words.text(value) }, {  }) end
	--: is_function(command.css, { String }, { OfPandoc })
	function command.reference_doc(value) return made({ "--reference-doc=" .. words.text(value) }, {  }) end
	--: is_function(command.reference_doc, { String }, { OfPandoc })
	function command.split_level(value) return made({ "--split-level=" .. words.number(value) }, {  }) end
	--: is_function(command.split_level, { Number }, { OfPandoc })
	function command.chunk_template(value) return made({ "--chunk-template=" .. words.text(value) }, {  }) end
	--: is_function(command.chunk_template, { String }, { OfPandoc })
	function command.epub_chapter_level(value) return made({ "--epub-chapter-level=" .. words.number(value) }, {  }) end
	--: is_function(command.epub_chapter_level, { Number }, { OfPandoc })
	function command.epub_cover_image(value) return made({ "--epub-cover-image=" .. value.path }, { value }) end
	--: is_function(command.epub_cover_image, { Place }, { OfPandoc })
	function command.epub_title_page(value) return made({ "--epub-title-page=" .. value }, {  }) end
	--: is_function(command.epub_title_page, { OneOf("true", "false") }, { OfPandoc })
	function command.epub_metadata(value) return made({ "--epub-metadata=" .. value.path }, { value }) end
	--: is_function(command.epub_metadata, { Place }, { OfPandoc })
	function command.epub_embed_font(value) return made({ "--epub-embed-font=" .. value.path }, { value }) end
	--: is_function(command.epub_embed_font, { Place }, { OfPandoc })
	function command.epub_subdirectory(value) return made({ "--epub-subdirectory=" .. value.path }, { value }) end
	--: is_function(command.epub_subdirectory, { Place }, { OfPandoc })
	function command.ipynb_output(value) return made({ "--ipynb-output=" .. value }, {  }) end
	--: is_function(command.ipynb_output, { OneOf("all", "none", "best") }, { OfPandoc })
	function command.pdf_engine(value) return made({ "--pdf-engine=" .. words.text(value) }, {  }) end
	--: is_function(command.pdf_engine, { String }, { OfPandoc })
	function command.pdf_engine_opt(value) return made({ "--pdf-engine-opt=" .. words.text(value) }, {  }) end
	--: is_function(command.pdf_engine_opt, { String }, { OfPandoc })
	function command.citeproc() return made({ "--citeproc" }, {}) end
	--: is_function(command.citeproc, {  }, { OfPandoc })
	function command.bibliography(value) return made({ "--bibliography=" .. value.path }, { value }) end
	--: is_function(command.bibliography, { Place }, { OfPandoc })
	function command.csl(value) return made({ "--csl=" .. value.path }, { value }) end
	--: is_function(command.csl, { Place }, { OfPandoc })
	function command.citation_abbreviations(value) return made({ "--citation-abbreviations=" .. value.path }, { value }) end
	--: is_function(command.citation_abbreviations, { Place }, { OfPandoc })
	function command.natbib() return made({ "--natbib" }, {}) end
	--: is_function(command.natbib, {  }, { OfPandoc })
	function command.biblatex() return made({ "--biblatex" }, {}) end
	--: is_function(command.biblatex, {  }, { OfPandoc })
	function command.mathjax(value) if value then return made({ "--mathjax=" .. words.text(value) }, {  }) end return made({ "--mathjax" }, {}) end
	--: is_function(command.mathjax, { Optional(String) }, { OfPandoc })
	function command.mathml() return made({ "--mathml" }, {}) end
	--: is_function(command.mathml, {  }, { OfPandoc })
	function command.webtex(value) if value then return made({ "--webtex=" .. words.text(value) }, {  }) end return made({ "--webtex" }, {}) end
	--: is_function(command.webtex, { Optional(String) }, { OfPandoc })
	function command.katex(value) if value then return made({ "--katex=" .. words.text(value) }, {  }) end return made({ "--katex" }, {}) end
	--: is_function(command.katex, { Optional(String) }, { OfPandoc })
	function command.gladtex() return made({ "--gladtex" }, {}) end
	--: is_function(command.gladtex, {  }, { OfPandoc })
	function command.dump_args(value) if value then return made({ "--dump-args=" .. value }, {  }) end return made({ "--dump-args" }, {}) end
	--: is_function(command.dump_args, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.ignore_args(value) if value then return made({ "--ignore-args=" .. value }, {  }) end return made({ "--ignore-args" }, {}) end
	--: is_function(command.ignore_args, { Optional(OneOf("true", "false")) }, { OfPandoc })
	function command.shift_heading_level_by_() return made({ "--shift-heading-level-by" }, {}) end
	--: is_function(command.shift_heading_level_by_, {  }, { OfPandoc })
	M.itself = command
end

return M
