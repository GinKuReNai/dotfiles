#!/bin/bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]]; then
    echo "This setup script requires macOS." >&2
    exit 1
fi

if [[ "$(id -u)" == 0 ]]; then
    echo "Run this script as your regular macOS user." >&2
    exit 1
fi

SCRIPT_DIR=$(cd -- "$(dirname -- "$0")" && pwd -P)
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]]; then
    configuration=apple-silicon
else
    configuration=intel
fi

state_dir="$HOME/.local/state/dotfiles"
mkdir -p "$state_dir"
lock_dir="$state_dir/setup.lock"
if ! mkdir "$lock_dir" 2>/dev/null; then
    echo "別のセットアップが実行中、または中断したロックが残っています: $lock_dir" >&2
    exit 1
fi
printf '%s\n' "$$" > "$lock_dir/pid"
work_dir=""
cleanup() {
    if [[ -n "$work_dir" ]]; then rm -rf -- "$work_dir"; fi
    rm -f -- "$lock_dir/pid"
    rmdir "$lock_dir"
}
trap cleanup EXIT
work_dir=$(mktemp -d)

nix_bin=/nix/var/nix/profiles/default/bin/nix
if [[ ! -x "$nix_bin" ]]; then
    nix_bin=$(command -v nix || true)
fi
if [[ -z "$nix_bin" ]]; then
    /usr/bin/curl -fsSL https://nixos.org/nix/install -o "$work_dir/install-nix"
    /bin/bash "$work_dir/install-nix" --daemon
    nix_bin=/nix/var/nix/profiles/default/bin/nix
fi

# 認証情報や未追跡ファイルを Nix ストアに取り込まないよう、入力を限定する。
mkdir "$work_dir/flake"
cp "$SCRIPT_DIR/flake.nix" "$SCRIPT_DIR/flake.lock" "$work_dir/flake/"
flake="path:$work_dir/flake"
"$nix_bin" --extra-experimental-features 'nix-command flakes' build \
    "$flake#darwinConfigurations.$configuration.system" \
    --no-update-lock-file --out-link "$work_dir/system"
# 同じ構成でも生成物が欠けていることがあるため、配置先も比較する。
desired_system=$(readlink "$work_dir/system")
current_system=$(readlink /run/current-system 2>/dev/null || true)
system_needs_activation=false
if [[ "$current_system" != "$desired_system" || ! -L /etc/static || ! -e /run/current-system/sw/bin/darwin-rebuild ]]; then
    system_needs_activation=true
elif [[ "$(readlink /etc/static)" != "$(readlink "$desired_system/etc")" ]]; then
    system_needs_activation=true
else
    # アプリ内部の symlink は保持し、ストアへの最上位リンクだけを解決する。
    for source_path in "$desired_system"/Applications/*.app; do
        [[ -e "$source_path" ]] || continue
        target_path="/Applications/Nix Apps/${source_path##*/}"
        resolved_source=$(cd "$source_path" && pwd -P)
        if [[ ! -d "$target_path" ]]; then
            system_needs_activation=true
        else
            differences=$(/usr/bin/rsync -rlcn --delete --out-format='%n' "$resolved_source/" "$target_path/")
            if [[ -n "$differences" ]]; then system_needs_activation=true; fi
        fi
    done
    source_path="$desired_system/Library/Fonts/Nix Fonts"
    target_path="/Library/Fonts/Nix Fonts"
    if [[ ! -d "$target_path" ]]; then
        system_needs_activation=true
    else
        # フォントは activation 時に symlink から実ファイルへ展開されるため、内容で比較する。
        while IFS= read -r font_file; do
            relative_path=${font_file#"$source_path/"}
            if ! /usr/bin/cmp -s "$font_file" "$target_path/$relative_path"; then
                system_needs_activation=true
            fi
        done < <(/usr/bin/find -L "$source_path" -type f)

    fi
fi
if [[ "$system_needs_activation" == true ]]; then
    /usr/bin/sudo "$work_dir/system/sw/bin/darwin-rebuild" switch --flake "$flake#$configuration"
fi

# Docker の補助サービスが通常の配置と書き込み可能なアプリを前提にするため、固定配布物から展開する。
docker_source=$(readlink "$work_dir/system/Applications/Docker.app")
docker_target=/Applications/Docker.app
docker_marker=/Applications/.dotfiles-docker-source
# マーカーだけでは削除・破損・アプリ内更新を検知できないため、実体も照合する。
docker_needs_install=true
if [[ -d "$docker_target" && -f "$docker_marker" && "$(cat "$docker_marker")" == "$docker_source" ]]; then
    differences=$(/usr/bin/rsync -rlcn --delete --out-format='%n' "$docker_source/" "$docker_target/")
    if [[ -z "$differences" ]]; then
        docker_needs_install=false
    fi
fi
if [[ "$docker_needs_install" == true ]]; then
    /usr/bin/codesign --verify --deep --strict "$docker_source"
    docker_stage=$(sudo /usr/bin/mktemp -d /Applications/.dotfiles-docker.XXXXXX)
    if ! sudo /usr/bin/ditto "$docker_source" "$docker_stage/Docker.app"; then
        echo "Docker staging failed. Existing Docker app is available." >&2
        exit 1
    fi
    sudo /bin/chmod -R u+w "$docker_stage/Docker.app"
    sudo /usr/bin/codesign --verify --deep --strict "$docker_stage/Docker.app"

    if [[ -x "$docker_target/Contents/Resources/bin/docker" ]]; then
        "$docker_target/Contents/Resources/bin/docker" desktop stop
    fi
    docker_backup=""
    if [[ -e "$docker_target" || -L "$docker_target" ]]; then
        docker_backup="$docker_stage/previous-Docker.app"
        sudo /bin/mv "$docker_target" "$docker_backup"
    fi
    if ! sudo /bin/mv "$docker_stage/Docker.app" "$docker_target"; then
        if [[ -n "$docker_backup" ]]; then
            sudo /bin/mv "$docker_backup" "$docker_target"
            /usr/bin/open "$docker_target"
        fi
        exit 1
    fi
    # 起動失敗も同じ復旧経路へ流し、途中の失敗で旧アプリを失わないようにする。
    /usr/bin/open "$docker_target" || true
    docker_ready=false
    for attempt in {1..60}; do
        if "$docker_target/Contents/Resources/bin/docker" info >/dev/null 2>&1; then
            docker_ready=true
            break
        fi
        sleep 1
    done
    if [[ "$docker_ready" != true ]]; then
        "$docker_target/Contents/Resources/bin/docker" desktop stop || true
        sudo /bin/mv "$docker_target" "$docker_stage/failed-Docker.app"
        if [[ -n "$docker_backup" ]]; then
            sudo /bin/mv "$docker_backup" "$docker_target"
            /usr/bin/open "$docker_target"
        fi
        echo "Docker did not become ready. Previous installation restored." >&2
        exit 1
    fi
    printf '%s\n' "$docker_source" > "$work_dir/docker-source"
    sudo /usr/bin/install -m 644 "$work_dir/docker-source" "$docker_marker"
    printf 'Docker deployed. Previous app retained at %s\n' "$docker_backup"
fi

# 端末側の変更を失わずに Git の定義へ収束させるため、競合は削除せず退避する。
backup_dir=""
link_config() {
    local source=$1 target=$2 staged_link
    if [[ -L "$target" && "$(readlink "$target")" == "$source" ]]; then
        return
    fi
    mkdir -p "$(dirname "$target")"
    staged_link=$(mktemp -d "$(dirname "$target")/.dotfiles-link.XXXXXX")
    ln -s "$source" "$staged_link/link"
    if [[ -e "$target" || -L "$target" ]]; then
        if [[ -z "$backup_dir" ]]; then
            mkdir -p "$HOME/.local/state/dotfiles/backups"
            backup_dir=$(mktemp -d "$HOME/.local/state/dotfiles/backups/setup.XXXXXX")
        fi
        # 同名ファイル同士の衝突を避け、元の絶対パスを退避先にも保持する。
        mkdir -p "$backup_dir$(dirname "$target")"
        mv "$target" "$backup_dir$target"
    fi
    if ! mv "$staged_link/link" "$target"; then
        if [[ -n "$backup_dir" && ( -e "$backup_dir$target" || -L "$backup_dir$target" ) ]]; then
            mv "$backup_dir$target" "$target"
        fi
        rmdir "$staged_link"
        return 1
    fi
    rmdir "$staged_link"
}

mkdir -p "$CONFIG_DIR"
for name in nvim tmux lazygit aerospace borders karabiner starship.toml; do
    link_config "$SCRIPT_DIR/$name" "$CONFIG_DIR/$name"
done
link_config "$SCRIPT_DIR/.zshrc" "${ZDOTDIR:-$HOME}/.zshrc"

if [[ -n "$backup_dir" ]]; then
    printf '既存設定の退避先: %s\n' "$backup_dir"
fi
echo "セットアップを確認しました。変更を反映するには新しい zsh を開いてください。"
