#!/usr/bin/env bash
# gp_flow.sh — gp_flow.ys を実行するラッパー
# 使い方:
#   verilog/gp_flow.sh [-c] <入力.v|.sv> [トップモジュール名] [出力ネットリスト]
#   verilog/gp_flow.sh [-c] <入力.v|.sv> [出力ネットリスト]
#     トップモジュール名を省略すると、入力ファイルの module 宣言から推測する
#       （複数あるときは入力ファイル名と同じもの、無ければ先頭のもの）
#     出力を省略すると、入力と同じディレクトリの <入力名>_net.v に書き出す
#     2 番目の引数が .v/.sv で終わるか / を含むときは、出力ネットリストとみなす
#     -c: ネットリストを書き出さず、資源チェックだけを行う
# 例（プロジェクトルートから）:
#   verilog/gp_flow.sh verilog/TC5068_gp.sv        # → verilog/TC5068_gp_net.v
# 環境変数 YOSYS で yosys の実行ファイルを指定できる（既定: PATH 上の yosys）

set -euo pipefail

usage() {
    sed -n '3,12p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 1
}

check_only=0
while [[ $# -gt 0 && $1 == -* ]]; do
    case $1 in
        -c) check_only=1; shift ;;
        -h|--help) usage ;;
        *) echo "エラー: 不明なオプション: $1" >&2; usage ;;
    esac
done
[[ $# -ge 1 && $# -le 3 ]] || usage

in=$1
[[ -f $in ]] || { echo "エラー: 入力ファイルがありません: $in" >&2; exit 1; }
stem=$(basename "${in%.*}")

top=""
out=""
if [[ $# -eq 2 ]]; then
    if [[ $2 == *.v || $2 == *.sv || $2 == */* ]]; then out=$2; else top=$2; fi
elif [[ $# -eq 3 ]]; then
    top=$2
    out=$3
fi

if [[ -z $top ]]; then
    mapfile -t mods < <(sed -nE 's/^[[:space:]]*module[[:space:]]+([A-Za-z_][A-Za-z0-9_$]*).*/\1/p' "$in")
    if [[ ${#mods[@]} -eq 0 ]]; then
        echo "エラー: $in に module 宣言が見つかりません。トップモジュール名を指定してください" >&2
        exit 1
    fi
    top=${mods[0]}
    for m in "${mods[@]}"; do [[ $m == "$stem" ]] && top=$m; done
    [[ ${#mods[@]} -gt 1 ]] && echo "注意: module が複数あるので $top をトップにします（${mods[*]}）" >&2
fi

if [[ $check_only -eq 1 ]]; then
    [[ -n $out ]] && { echo "エラー: -c と出力ネットリストは同時に指定できません" >&2; exit 1; }
elif [[ -z $out ]]; then
    out="$(dirname "$in")/${stem}_net.v"
fi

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
    [[ $out_abs == "$in_abs" ]] && { echo "エラー: 出力が入力と同じファイルです: $out" >&2; exit 1; }
    mkdir -p "$(dirname "$out_abs")"
    cmd+="; write_verilog -noattr $out_abs"
    echo "トップ: $top  出力: $out" >&2
else
    echo "トップ: $top  （資源チェックのみ）" >&2
fi

cd "$(dirname "$(realpath "$0")")"
exec "${YOSYS:-yosys}" -p "$cmd"
