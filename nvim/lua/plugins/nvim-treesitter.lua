return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
	config = function()
		local treesitter = require("nvim-treesitter")
		treesitter.setup()

		vim.treesitter.language.register("json", "jsonc")
		vim.treesitter.language.register("tsx", "typescriptreact")
		vim.treesitter.language.register("javascript", "javascriptreact")
		vim.treesitter.language.register("bash", "sh")

		local parsers = {
			"c",
			"lua",
			"vim",
			"vimdoc",
			"query",
			"markdown",
			"markdown_inline",
			"mermaid",
			"python",
			"go",
			"javascript",
			"tsx",
			"html",
			"css",
			"nginx",
			"dockerfile",
			"typescript",
			"php",
			"json",
			"json5",
		}

		local available = {}
		for _, lang in ipairs(treesitter.get_available()) do
			available[lang] = true
		end

		local function enable(buf, lang)
			if not vim.api.nvim_buf_is_valid(buf) then
				return
			end
			if vim.treesitter.language.get_lang(vim.bo[buf].filetype) ~= lang then
				return
			end
			-- パーサー未導入・インストール失敗時は従来のハイライトを残す。
			if not pcall(vim.treesitter.language.add, lang) then
				return
			end
			vim.treesitter.start(buf, lang)
			if vim.treesitter.query.get(lang, "indents") then
				vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
			end
		end

		local group = vim.api.nvim_create_augroup("TreesitterSetup", { clear = true })
		vim.api.nvim_create_autocmd("FileType", {
			group = group,
			callback = function(event)
				local lang = vim.treesitter.language.get_lang(event.match)
				if not lang or not available[lang] then
					return
				end
				enable(event.buf, lang)
				-- 旧 auto_install と同様、対応する言語を開いたら導入する。
				treesitter.install({ lang }):await(function(err)
					if not err then
						vim.schedule(function()
							enable(event.buf, lang)
						end)
					end
				end)
			end,
		})

		-- 初回導入後、すでに開いているバッファにも適用する。
		treesitter.install(parsers):await(function(err)
			if not err then
				vim.schedule(function()
					for _, buf in ipairs(vim.api.nvim_list_bufs()) do
						local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
						if lang and available[lang] then
							enable(buf, lang)
						end
					end
				end)
			end
		end)
	end,
}
