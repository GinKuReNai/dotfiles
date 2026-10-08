return {
	"3rd/image.nvim",
	-- iTerm2 は kitty graphics protocol に非対応で画像が残留するため sixel を使う(tmux 側も sixel 対応)
	-- Ghostty / Kitty / WezTerm に移行する場合は backend = "kitty" に戻す
	build = false, -- magick_cli プロセッサを使うので luarocks は不要
	event = { "BufReadPost", "BufNewFile" },
	opts = {
		backend = "sixel",
		processor = "magick_cli",
		integrations = {
			markdown = {
				enabled = true,
				clear_in_insert_mode = false,
				download_remote_images = true,
				only_render_image_at_cursor = false,
				filetypes = { "markdown", "vimwiki" },
			},
			neorg = { enabled = false },
			html = { enabled = false },
			css = { enabled = false },
		},
		max_width_window_percentage = 100,
		max_height_window_percentage = 50,
		window_overlap_clear_enabled = true,
		window_overlap_clear_ft_ignore = { "cmp_menu", "cmp_docs", "snacks_notif", "" },
		editor_only_render_when_focused = false,
		tmux_show_only_in_active_window = true,
		hijack_file_patterns = { "*.png", "*.jpg", "*.jpeg", "*.gif", "*.webp", "*.avif" },
	},
}
