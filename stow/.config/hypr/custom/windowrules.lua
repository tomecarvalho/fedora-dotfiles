-- Apps that open as full-width columns, ported from the niri window rules.
for _, class in ipairs({
	"com\\.anthropic\\.Claude",
	"com\\.microsoft\\.VSCode",
	"cursor",
	"org\\.mozilla\\.firefox",
	"google-chrome",
	"spotify",
	"nvim",
	"dev\\.zed\\.Zed",
	"md\\.obsidian\\.Obsidian",
}) do
	hl.window_rule({ match = { class = "^(" .. class .. ")$" }, scrolling_width = 1.0 })
end

-- Their settings windows float instead.
hl.window_rule({ match = { class = "^(dev\\.zed\\.Zed)$", title = "^(Zed — Settings)$" }, float = true })
hl.window_rule({ match = { class = "^(md\\.obsidian\\.Obsidian)$", title = "^(Settings - .+ - Obsidian .+)$" }, float = true })
