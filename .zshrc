case "$(uname)" in
  Darwin) OS='Mac' ;;
  Linux)  OS='Linux' ;;
esac

# ==========================================================
# 共通設定（OS問わず使うもの）
# ==========================================================
export LANG=ja_JP.UTF-8
export XDG_CONFIG_HOME="$HOME/.config"
export EDITOR=nvim

## Claude Code
export ANTHROPIC_BASE_URL="https://api.z.ai/api/anthropic"
export API_TIMEOUT_MS="3000000"

## GitHub Copilot CLI
export COPILOT_MODEL="claude-sonnet-4.5"

# Claude Code
export PATH="$HOME/.local/bin:$PATH"

# Neovim
# AppImage で install した場合のPATH
# https://neovim.io/doc/install/
export PATH="$PATH:/opt/nvim/"

# Alias
alias nv="nvim"
alias lg="lazygit"

# Zsh基本設定 (履歴・補完)
setopt histignorealldups sharehistory
HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history

zstyle ':completion:*' menu select=2
zstyle ':completion:*' matcher-list '' 'm:{a-z}={A-Z}' 'm:{a-zA-Z}={A-Za-z}'

# ==========================================================
# OS別設定（パスやプラグイン）
# ==========================================================
if [ "$OS" = 'Mac' ]; then
    # --- macOS専用 ---
    alias ls="ls -G -al"
    export PATH="/opt/homebrew/bin:$PATH"
    if [[ -d /nix/var/nix/profiles/default/bin ]]; then
        path=(/nix/var/nix/profiles/default/bin "${path[@]}")
    fi
    
    if [[ -r /run/current-system/sw/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
        fpath=(/run/current-system/sw/share/zsh/site-functions "${fpath[@]}")
        source /run/current-system/sw/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
        zsh_highlighting=/run/current-system/sw/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
    elif (( $+commands[brew] )); then
        brew_prefix=$(brew --prefix)
        if [[ -d "$brew_prefix/share/zsh-completions" ]]; then
            fpath=("$brew_prefix/share/zsh-completions" "${fpath[@]}")
        fi
        if [[ -r "$brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
            source "$brew_prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
        fi
        zsh_highlighting="$brew_prefix/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
        unset brew_prefix
    fi
    # プロンプトにアーキテクチャを表示
    PROMPT="%n ($(arch)):%~"$'\n'"%# "

elif [ "$OS" = 'Linux' ]; then
    # --- Linux (Ubuntu)専用 ---
    alias ls="ls --color=auto -al"
    
    # aptで入れたプラグインの読み込み
    [ -f /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ] && source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
    zsh_highlighting=/usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
    
    PROMPT="%n:%~ %# "
fi

autoload -Uz compinit && compinit

# ==========================================================
# 共通ツール (Go, Pyenv, Starship)
# ==========================================================
# Go
if command -v go &>/dev/null; then
    export PATH="$(go env GOPATH)/bin:$PATH"
fi

# GOPATH に残った旧版より、共有する Nix のツールを優先する。
if [[ "$OS" == Mac && -d /run/current-system/sw/bin ]]; then
    path=(/run/current-system/sw/bin "${path[@]}")
fi

# Pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
if command -v pyenv &>/dev/null; then
    eval "$(pyenv init - zsh)"
fi

# Homebrew の削除後も npm の個別ツールを使えるようにする。
if [[ -d "$HOME/.local/share/npm-global/bin" ]]; then
    path=("$HOME/.local/share/npm-global/bin" "${path[@]}")
fi

# NVM
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

# 認証情報は端末内に保持し、共有リポジトリへの混入を防ぐ。
if [[ -r "$HOME/.zshrc.local" ]]; then
    source "$HOME/.zshrc.local"
fi

# Starship (最後に実行)
if command -v starship &>/dev/null; then
    export STARSHIP_CONFIG="$HOME/.config/starship.toml"
    eval "$(starship init zsh)"
fi

# opencode
if [[ ! -x /run/current-system/sw/bin/opencode && -d "$HOME/.opencode/bin" ]]; then
    path=("$HOME/.opencode/bin" "${path[@]}")
fi

# 他のウィジェットの初期化後にフックを登録し、構文表示を維持する。
if [[ -n "${zsh_highlighting:-}" && -r "$zsh_highlighting" ]]; then
    source "$zsh_highlighting"
fi
unset zsh_highlighting
