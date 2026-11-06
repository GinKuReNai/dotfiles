#!/usr/bin/env bash
# nvim がクラッシュ/強制終了した際に残る main.shada.tmp.[a-z] を削除する。
# 26個すべて埋まると "E138: All main.shada.tmp.X files exist" で ShaDa の書き込みに失敗するため。
set -euo pipefail

shada_dir="${XDG_STATE_HOME:-$HOME/.local/state}/nvim/shada"

if [ ! -d "$shada_dir" ]; then
	echo "shada ディレクトリが見つかりません: $shada_dir"
	exit 0
fi

shopt -s nullglob
tmp_files=("$shada_dir"/main.shada.tmp.*)

if [ ${#tmp_files[@]} -eq 0 ]; then
	echo "削除対象の tmp ファイルはありません"
	exit 0
fi

rm -v "${tmp_files[@]}"
echo "${#tmp_files[@]} 件の tmp ファイルを削除しました"
