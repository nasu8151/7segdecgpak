// gp_cells.v — SLG46826 向けの最小セルライブラリ（合成用ブラックボックス兼シミュレーションモデル）
//
// LUT の INIT は GreenPAK Designer の真理値表と同じ並びにしている:
//   OUT = INIT[{IN3, IN2, IN1, IN0}]   （IN0 が LSB）
// GUI 上の LUT プロパティで、入力の組み合わせ（IN3..IN0 = 0000, 0001, ...）の
// 順に INIT[0], INIT[1], ... を入力すればよい。

module GP_2LUT (input IN0, input IN1, output OUT);
  parameter [3:0] INIT = 4'h0;
  assign OUT = INIT[{IN1, IN0}];
endmodule

module GP_3LUT (input IN0, input IN1, input IN2, output OUT);
  parameter [7:0] INIT = 8'h00;
  assign OUT = INIT[{IN2, IN1, IN0}];
endmodule

module GP_4LUT (input IN0, input IN1, input IN2, input IN3, output OUT);
  parameter [15:0] INIT = 16'h0000;
  assign OUT = INIT[{IN3, IN2, IN1, IN0}];
endmodule

// 立ち上がりエッジ DFF（リセット／セットなし）
module GP_DFF (input D, input CLK, output reg Q);
  parameter [0:0] INIT = 1'bx;   // 電源投入時の初期値（GUI の "Initial polarity"）
  initial Q = INIT;
  always @(posedge CLK) Q <= D;
endmodule

// 立ち上がりエッジ DFF＋非同期 nRST（Low でリセット）
module GP_DFFR (input D, input CLK, input nRST, output reg Q);
  parameter [0:0] INIT = 1'bx;
  initial Q = INIT;
  always @(posedge CLK or negedge nRST)
    if (!nRST) Q <= 1'b0;
    else       Q <= D;
endmodule

// 立ち上がりエッジ DFF＋非同期 nSET（Low でセット）
module GP_DFFS (input D, input CLK, input nSET, output reg Q);
  parameter [0:0] INIT = 1'bx;
  initial Q = INIT;
  always @(posedge CLK or negedge nSET)
    if (!nSET) Q <= 1'b1;
    else       Q <= D;
endmodule

// ---- ラッチ ----
// SLG46826 の LATCH モード: CLK が Low のとき Q = D（透過）、High のとき保持
// GUI では同じ DFF/LATCH マクロセルで "DFF or Latch Select" を LATCH にする。

module GP_DLATCH (input D, input nCLK, output reg Q);
  parameter [0:0] INIT = 1'bx;
  initial Q = INIT;
  always @(*) if (!nCLK) Q = D;
endmodule

// nRST（Low でリセット）付き
module GP_DLATCHR (input D, input nCLK, input nRST, output reg Q);
  parameter [0:0] INIT = 1'bx;
  initial Q = INIT;
  always @(*)
    if (!nRST)      Q = 1'b0;
    else if (!nCLK) Q = D;
endmodule

// nSET（Low でセット）付き
module GP_DLATCHS (input D, input nCLK, input nSET, output reg Q);
  parameter [0:0] INIT = 1'bx;
  initial Q = INIT;
  always @(*)
    if (!nSET)      Q = 1'b1;
    else if (!nCLK) Q = D;
endmodule
