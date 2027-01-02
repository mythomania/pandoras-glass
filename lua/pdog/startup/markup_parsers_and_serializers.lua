-- Creates the parsers and serializers for Markdown and Org. The ones for Markdown support a MarkdownSyntax, such as that of a notebook.
local html = require("documents.html")
local html_serializers = require("documents.html_serializer")
local markdown = require("documents.markdown")
local markdown_interfaces = require("documents.markdown_interfaces")
local org = require("documents.org")
local org_interfaces = require("documents.org_interfaces")
local results = require("results")
local text_with_marks_serializer = require("pdog.startup.text_with_marks_serializer")

local M = {}

function M.create_markdown_serializer(html_serializer, markdown_syntax)
	--: is(html_serializer, html_serializers.HtmlSerializer); is(markdown_syntax, markdown.MarkdownSyntax)
	--: returns(markdown_interfaces.MarkdownSerializer)
	return markdown.create_markdown_serializer(text_with_marks_serializer.serialize_text_with_marks, html_serializer, markdown_syntax)
end

function M.create_markdown_parser(html_serializer, event_loop, markdown_syntax)
	--: is(html_serializer, html_serializers.HtmlSerializer); is(event_loop, results.EventLoop); is(markdown_syntax, markdown.MarkdownSyntax)
	--: returns(markdown_interfaces.MarkdownParser)
	return markdown.create_markdown_parser(M.create_markdown_serializer(html_serializer, markdown_syntax), html_serializer, html.create_html_document_syntax(html_serializer), event_loop, markdown_syntax)
end

function M.create_org_serializer()
	--: returns(org_interfaces.OrgSerializer)
	return org.create_org_serializer(text_with_marks_serializer.serialize_text_with_marks)
end

function M.create_org_parser(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(org_interfaces.OrgParser)
	return org.create_org_parser(M.create_org_serializer(), event_loop)
end

return M
