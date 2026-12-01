# Mac セットアップの設計と運用

[README に戻る](../README.md)

## 管理するもの

[flake.nix](../flake.nix) に共通パッケージを定義し、[flake.lock](../flake.lock) で Nix の入力リビジョンを固定します。[mac_setup.sh](../mac_setup.sh) は Apple Silicon と Intel を判別し、該当する nix-darwin 構成をビルドします。Intel 向けは構成評価まで確認しており、実機での一通りのセットアップは未検証です。Codex CLI はアーキテクチャごとに定義が異なるため、2台を比較するときにバージョンを確認します。

Nix がない場合は公式のマルチユーザーインストーラーを実行します。Nix デーモンはそのインストーラーで管理します。

| 対象 | 管理方法 |
| --- | --- |
| CLI・zsh プラグイン・Hack Nerd Font | flake の共通構成 |
| AeroSpace・ChatGPT | Nix アプリとして配置 |
| Codex CLI・OpenCode CLI | flake のパッケージ |
| Docker Desktop | Nix の固定配布物から通常のアプリ配置へ展開 |
| zsh・Neovim・tmux・lazygit・AeroSpace・JankyBorders・Karabiner・Starship の設定 | リポジトリへのシンボリックリンク |
| Clipy・iTerm2・Karabiner-Elements・Visual Studio Code | 必要な端末で任意に導入 |

Nix に取り込むリポジトリの入力は flake の2ファイルに限定します。これにより、他のローカルファイルや未追跡ファイルがビルド入力へ混入することを防ぎます。

## 再実行と補修

同じコマンドを繰り返して、定義した状態に揃えます。

1. Nix のビルド結果を取得します。同じ入力はキャッシュを再利用します。
2. 適用済みシステムとアプリ・フォントの配置を比較し、変更や欠損があれば再適用します。
3. Docker の配布元と配置内容を比較し、差があれば展開します。
4. 不足している設定リンクを作成し、競合するファイルや別のリンクは退避して置き換えます。

再実行でも確認処理は行います。アプリの内容比較には時間がかかることがあります。GUI アプリ内の設定、macOS の権限、個別に入れた npm ツールや GPG 鍵は端末ごとに管理します。

既存設定の退避先は `~/.local/state/dotfiles/backups/setup.*/` です。元の絶対パスを退避先の下に保持します。

同時実行は `~/.local/state/dotfiles/setup.lock` で防ぎます。強制終了後に残った場合は、その中の `pid` に記録されたプロセスが終了していることを確認してからロックを取り除きます。

設定リンクの新規作成・再実行・競合退避・壊れたリンクの補修を一時領域で確認済みです。この Mac では変更のない再実行が管理者認証と Docker 再起動を省略して完了しました。空の Mac での一通りの実行は未検証です。

## Docker Desktop

Docker の補助サービスが通常の配置と書き込み可能なアプリを前提にするため、Nix の配布物を `/Applications/Docker.app` に展開します。

配布物の署名を検証してから準備用ディレクトリへコピーし、既存アプリを退避して切り替えます。起動後は Docker エンジンに接続できるか確認し、起動に失敗した場合は旧アプリを復元します。更新・補修時は Docker Desktop が停止・再起動します。

- 旧アプリは `/Applications/.dotfiles-docker.*/previous-Docker.app` に保持します。
- 導入元の記録は `/Applications/.dotfiles-docker-source` に保存します。
- マーカーに加えて配置内容も比較するため、アプリの削除・破損・アプリ内更新も再展開の対象になります。

2台目へ移すコンテナデータやボリュームがあれば、別途バックアップと復元が必要です。[Docker 公式の手順](https://docs.docker.com/desktop/settings-and-maintenance/backup-and-restore/)

## 初回の GUI 設定

| アプリ | 確認すること |
| --- | --- |
| AeroSpace / JankyBorders | AeroSpace のアクセシビリティ権限、ログイン時の起動、ウィンドウ枠の表示 |
| ChatGPT | `/Applications/Nix Apps/ChatGPT.app` から起動し、ログインと既存の作業を確認 |
| Docker Desktop | 初回起動の案内に従い、`docker version`、`docker ps -a`、`docker volume ls` で確認 |
| Karabiner-Elements | macOS の権限と拡張機能を有効にし、EventViewer でキーマップを確認 |
| iTerm2 | 必要に応じて [設定の取り込み](../iterm/README.md) を行い、Hack Nerd Font を選択 |

Karabiner-Elements の権限設定は公式手順に従います。[インストール手順](https://karabiner-elements.pqrs.org/docs/getting-started/installation/)

## 任意の Homebrew アプリ

[Brewfile.gui](../Brewfile.gui) に追加アプリを記載しています。Homebrew を導入済みの端末で必要に応じて実行します。

```sh
brew bundle install --file=Brewfile.gui --no-upgrade
```

既に手動で管理しているアプリがある場合は、該当項目を除いたコピーを使います。Homebrew のアプリバージョンは `flake.lock` の固定対象外です。[Homebrew Bundle](https://docs.brew.sh/Brew-Bundle-and-Brewfile)

[.Brewfile](../.Brewfile) は移行前の一覧です。2026-12-01 にこの Mac のインストール済み formula と cask の登録はともに0件になりました。Docker と ChatGPT の旧 cask 記録は `~/.local/state/dotfiles/homebrew-records/` に退避しています。

## 端末ごとの設定

- Git の GPG 実行ファイルは `/run/current-system/sw/bin/gpg` を使います。`~/.gnupg/gpg-agent.conf` の `pinentry-program` は `/run/current-system/sw/bin/pinentry-mac` を指定します。既存鍵の有効期限も確認してください。
- npm のグローバルツールは `npm install --global --prefix "$HOME/.local/share/npm-global" パッケージ名@バージョン` で導入できます。`.zshrc` がその実行パスを追加します。これらは Nix の同期対象に含まれません。
- Google Cloud SDK はユーザー設定を引き継ぎます。NextDNS をサービス運用する端末では、サービスの起動元と設定を確認します。
- 認証情報や秘密鍵は端末ごとに用意します。シェルの認証情報は Git 管理外の `~/.zshrc.local` に記載できます。

## 2台の Mac を揃える手順

1. 1台目で動作確認した構成と `flake.lock` を Git に保存します。
2. 2台目で現状を棚卸ししてから、同じコミットでセットアップします。
3. 2台目にだけある必要なツールを共通構成へ追加し、変更を Git に取り込みます。
4. 両方に最終コミットを適用し、主要コマンドの実行パス・バージョン・GUI の設定を照合します。

GUI の権限、ログイン、端末固有データはそれぞれの Mac で確認します。
