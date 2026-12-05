// TC5068_gp.sv — TC5068 のデコーダ部を GreenPAK のセルで手動マッピングしたもの
//
// 汎用の ABC (abc -lut 3) では 7 セグメントのデコードに LUT が 18〜21 個かかり収まらない。
// そこで「ラッチ出力から全セグメント共有の中間信号 h0〜h3 を作り、各セグメントを
// 3LUT 1 個で出す」構成を総当たりで探索した結果をそのまま書いている（4LUT は 1 個だけ使用）。
//   LUT: 4LUT×1 + 3LUT×11 = 12 個（zero_out 込み）、ラッチ 4 個
// GP_* は gp_cells.v のセルで、gp_flow.ys の abc では最適化されずにそのまま残る。
// デコードテーブルを変えたら tools/seg7lut.py で作り直す（tools/README.md 参照）。
// TC5068.sv との等価性は tb_TC5068_gp.sv で確認する。
//
// 未実装: blanking_in（TC5068.sv 側でも未実装）。

module TC5068_gp (
    input  wire strobe_in,
    input  wire a_in,
    input  wire b_in,
    input  wire c_in,
    input  wire d_in,
    input  wire blanking_in,
    output wire zero_out,
    output wire a_out,
    output wire b_out,
    output wire c_out,
    output wire d_out,
    output wire e_out,
    output wire f_out,
    output wire g_out
);

    localparam bit STROBE_TRANSPARENT = 1'b1;
    localparam bit ZERO_ACTIVE        = 1'b1;

    logic [3:0] q;

    always_latch begin : input_latch
        if (strobe_in == STROBE_TRANSPARENT)
            q = {d_in, c_in, b_in, a_in};
    end

    // BEGIN seg7lut（tools/seg7lut.py --replace で再生成。手で編集しない）
    wire h0, h1, h2, h3, zero_raw;

    GP_2LUT #(.INIT(4'h1)) u_h0 (.IN0(q[1]), .IN1(q[2]), .OUT(h0));
    GP_3LUT #(.INIT(8'h16)) u_h1 (.IN0(q[0]), .IN1(q[1]), .IN2(q[2]), .OUT(h1));
    GP_3LUT #(.INIT(8'h6f)) u_h2 (.IN0(q[0]), .IN1(q[1]), .IN2(q[2]), .OUT(h2));
    GP_3LUT #(.INIT(8'h69)) u_h3 (.IN0(q[1]), .IN1(q[2]), .IN2(q[3]), .OUT(h3));
    GP_3LUT #(.INIT(8'h7e)) u_a_out (.IN0(q[0]), .IN1(h2), .IN2(h3), .OUT(a_out));
    GP_3LUT #(.INIT(8'h6c)) u_d_out (.IN0(h1), .IN1(h2), .IN2(h3), .OUT(d_out));
    GP_3LUT #(.INIT(8'hd6)) u_e_out (.IN0(q[0]), .IN1(h3), .IN2(d_out), .OUT(e_out));
    GP_3LUT #(.INIT(8'h4d)) u_g_out (.IN0(h0), .IN1(h2), .IN2(h3), .OUT(g_out));
    GP_3LUT #(.INIT(8'h96)) u_b_out (.IN0(q[1]), .IN1(h1), .IN2(e_out), .OUT(b_out));
    GP_3LUT #(.INIT(8'h95)) u_f_out (.IN0(h0), .IN1(d_out), .IN2(b_out), .OUT(f_out));
    GP_4LUT #(.INIT(16'h2ffb)) u_c_out (.IN0(q[0]), .IN1(q[1]), .IN2(q[2]), .IN3(q[3]), .OUT(c_out));
    GP_3LUT #(.INIT(8'h1)) u_zero_raw (.IN0(q[0]), .IN1(q[2]), .IN2(g_out), .OUT(zero_raw));
    // END seg7lut

    assign zero_out = zero_raw ^ ~ZERO_ACTIVE;

endmodule
