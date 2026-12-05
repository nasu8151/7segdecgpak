// gp_map.v — Yosys techmap: 汎用セル（$lut, $_DFF_*）を SLG46826 のセルに置き換える
//
// $lut の LUT パラメータは Y = LUT[A] で、A[0] が LSB。
// GP_xLUT の INIT も OUT = INIT[{..., IN1, IN0}] なので、A[i] を INi につなげば
// INIT = LUT がそのまま使える。

(* techmap_celltype = "$lut" *)
module _gp_lut (A, Y);
  parameter WIDTH = 0;
  parameter LUT = 0;
  input  [WIDTH-1:0] A;
  output Y;

  generate
    if (WIDTH == 1) begin
      // 1 入力 LUT（インバータなど）は 2LUT で作る。IN1 は 0 に固定し、
      // INIT は IN1 の値に関係なく同じ出力になるよう {LUT, LUT} にしておく
      GP_2LUT #(.INIT({LUT[1:0], LUT[1:0]})) _TECHMAP_REPLACE_ (
        .IN0(A[0]), .IN1(1'b0), .OUT(Y));
    end else if (WIDTH == 2) begin
      GP_2LUT #(.INIT(LUT[3:0])) _TECHMAP_REPLACE_ (
        .IN0(A[0]), .IN1(A[1]), .OUT(Y));
    end else if (WIDTH == 3) begin
      GP_3LUT #(.INIT(LUT[7:0])) _TECHMAP_REPLACE_ (
        .IN0(A[0]), .IN1(A[1]), .IN2(A[2]), .OUT(Y));
    end else if (WIDTH == 4) begin
      GP_4LUT #(.INIT(LUT[15:0])) _TECHMAP_REPLACE_ (
        .IN0(A[0]), .IN1(A[1]), .IN2(A[2]), .IN3(A[3]), .OUT(Y));
    end else begin
      wire _TECHMAP_FAIL_ = 1;
    end
  endgenerate
endmodule

// ---- DFF ----
// dfflegalize で下の 3 種類だけに絞ってから、このマップを適用する。
// _TECHMAP_WIREINIT_Q_ で、Q の init 属性（電源投入時の値）を INIT パラメータに移す。

(* techmap_celltype = "$_DFF_P_" *)
module _gp_dff (input D, input C, output Q);
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  GP_DFF #(.INIT(_TECHMAP_WIREINIT_Q_)) _TECHMAP_REPLACE_ (
    .D(D), .CLK(C), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1;
endmodule

(* techmap_celltype = "$_DFF_PN0_" *)
module _gp_dffr (input D, input C, input R, output Q);
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  GP_DFFR #(.INIT(_TECHMAP_WIREINIT_Q_)) _TECHMAP_REPLACE_ (
    .D(D), .CLK(C), .nRST(R), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1;
endmodule

(* techmap_celltype = "$_DFF_PN1_" *)
module _gp_dffs (input D, input C, input R, output Q);
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  GP_DFFS #(.INIT(_TECHMAP_WIREINIT_Q_)) _TECHMAP_REPLACE_ (
    .D(D), .CLK(C), .nSET(R), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1;
endmodule

// ---- ラッチ ----
// $_DLATCH_N_ は E が Low のとき透過で、GreenPAK の LATCH モードと同じ極性。
// E が High で透過のラッチ（$_DLATCH_P_）は、dfflegalize が E の前に
// インバータを入れて $_DLATCH_N_ に変換する。

(* techmap_celltype = "$_DLATCH_N_" *)
module _gp_dlatch (input E, input D, output Q);
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  GP_DLATCH #(.INIT(_TECHMAP_WIREINIT_Q_)) _TECHMAP_REPLACE_ (
    .D(D), .nCLK(E), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1;
endmodule

(* techmap_celltype = "$_DLATCH_NN0_" *)
module _gp_dlatchr (input E, input R, input D, output Q);
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  GP_DLATCHR #(.INIT(_TECHMAP_WIREINIT_Q_)) _TECHMAP_REPLACE_ (
    .D(D), .nCLK(E), .nRST(R), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1;
endmodule

(* techmap_celltype = "$_DLATCH_NN1_" *)
module _gp_dlatchs (input E, input R, input D, output Q);
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  GP_DLATCHS #(.INIT(_TECHMAP_WIREINIT_Q_)) _TECHMAP_REPLACE_ (
    .D(D), .nCLK(E), .nSET(R), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1;
endmodule
