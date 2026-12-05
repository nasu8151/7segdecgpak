#!/usr/bin/env bash
# gp_flow.sh — gp_flow.ys を実行するラッパー
# 使い方:
#   verilog/gp_flow.sh <入力.v|.sv> [トップモジュール名] [出力ネットリスト]
#     トップモジュール名を省略すると、入力ファイル名（拡張子なし）を使う
#     出力を省略すると、資源チェックだけを行う
# 例（プロジェクトルートから）:
#   verilog/gp_flow.sh verilog/TC5068_gp.sv TC5068_gp build/TC5068_net.v
# 環境変数 YOSYS で yosys の実行ファイルを指定できる（既定: PATH 上の yosys）

set -euo pipefail

usage() {
    sed -n '3,8p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 1
}

[[ $# -ge 1 && $# -le 3 ]] || usage
[[ $1 == -h || $1 == --help ]] && usage

in=$1
[[ -f $in ]] || { echo "エラー: 入力ファイルがありません: $in" >&2; exit 1; }
top=${2:-$(basename "${in%.*}")}
out=${3:-}

for p in "$in" "$out"; do
    if [[ $p =~ [[:space:]\"\;] ]]; then
        echo "エラー: パスに空白・引用符・セミコロンは使えません: $p" >&2
        exit 1
    fi
done

# gp_flow.ys は gp_cells.v / gp_map.v を相対パスで読むので、このスクリプトのディレクトリで実行する。
# そのため、入出力のパスは先に絶対パスにしておく。
in_abs=$(realpath "$in")
read_opt=""
[[ $in == *.sv ]] && read_opt="-sv"

cmd="read_verilog $read_opt $in_abs; hierarchy -top $top; script gp_flow.ys"
if [[ -n $out ]]; then
    out_abs=$(realpath -m "$out")
    mkdir -p "$(dirname "$out_abs")"
    cmd+="; write_verilog -noattr $out_abs"
fi

cd "$(dirname "$(realpath "$0")")"
exec "${YOSYS:-yosys}" -p "$cmd"
