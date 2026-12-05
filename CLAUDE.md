# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

回答は日本語で行ってください。
一時ファイルを利用する際は、`temp/`を利用してください。

## プロジェクト概要

16進対応の7セグメントデコーダIC(DM9368, TC5068, M54405, MC14495 など)を、ルネサス GreenPAK SLG46826 で置き換えるプロジェクト。
成果物として GreenPAK デザインファイル、参考用 Verilog、専用基板の KiCad ファイル(予定)を置く。現時点では `verilog/` の参考モデルのみが存在する。

## Verilog 参考モデル

- `verilog/<品番>.sv` は置き換え対象 IC ごとの動作リファレンス(SystemVerilog)。GreenPAK 実装の仕様確認用であり、合成対象そのものではない。
- 構造: ストローブによるトランスペアレントラッチ(4bit 入力 `{d,c,b,a}`) → 16エントリの abcdefg デコードテーブル → ブランキングで全消灯、および値0検出出力 `zero_out`。
- 各信号の極性は `localparam`(`STROBE_TRANSPARENT` / `BLANK_ACTIVE` / `ZERO_ACTIVE`)で切り替える設計。現状の値はデータシート未確認(TODO)なので、変更・追加時は該当 IC のデータシートで確認すること。
- 品番ごとにセグメント形状(特に 6, 7, 9 の尾の有無や A–F の字形)が異なりうる。テーブルはデータシートに合わせる。
- デコードテーブルは packed 2次元配列 `logic [0:15][6:0]` で書いている。Icarus Verilog が unpacked 配列の `'{...}` 初期化に対応していないため。この形式を崩さないこと。

## コマンド

ツールは Icarus Verilog v12、Verilator v5、Yosys が利用可能。テストベンチはまだ無い。

```sh
# コンパイル確認(Icarus)
iverilog -g2012 -o /tmp/tc5068.vvp verilog/TC5068.sv

# Lint(Verilator)。既知の警告 ASCRANGE([0:15] の昇順レンジ、意図的)と EOFNEWLINE が出る
verilator --lint-only -Wall -Wno-ASCRANGE verilog/TC5068.sv

# テストベンチを追加した場合の実行例
iverilog -g2012 -o /tmp/tb.vvp verilog/tb_TC5068.sv verilog/TC5068.sv && vvp /tmp/tb.vvp
```
