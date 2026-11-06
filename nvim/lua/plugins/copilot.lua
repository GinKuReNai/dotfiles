return {
	"github/copilot.vim",
	-- Copilot を使う環境でのみ有効化する(使わない環境では copilot-language-server が1つあたり約1GB使うため)
	-- 有効にする環境のシェル設定に `export NVIM_ENABLE_COPILOT=1` を追加する
	cond = function()
		return vim.env.NVIM_ENABLE_COPILOT == "1"
	end,
	event = "InsertEnter",
	cmd = "Copilot",
}
