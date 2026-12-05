// TC5068.sv（参照）と TC5068_gp.sv（手動マッピング）の比較
`timescale 1ns/1ps
module tb_TC5068_gp;
    logic strobe, blank;
    logic [3:0] d;
    wire [6:0] ref_seg, dut_seg;
    wire dut_zero;
    int errors = 0;

    TC5068 u_ref (.strobe_in(strobe), .a_in(d[0]), .b_in(d[1]), .c_in(d[2]), .d_in(d[3]),
                  .blanking_in(blank), .zero_out(),
                  .a_out(ref_seg[6]), .b_out(ref_seg[5]), .c_out(ref_seg[4]), .d_out(ref_seg[3]),
                  .e_out(ref_seg[2]), .f_out(ref_seg[1]), .g_out(ref_seg[0]));
    TC5068_gp u_dut (.strobe_in(strobe), .a_in(d[0]), .b_in(d[1]), .c_in(d[2]), .d_in(d[3]),
                  .blanking_in(blank), .zero_out(dut_zero),
                  .a_out(dut_seg[6]), .b_out(dut_seg[5]), .c_out(dut_seg[4]), .d_out(dut_seg[3]),
                  .e_out(dut_seg[2]), .f_out(dut_seg[1]), .g_out(dut_seg[0]));

    task automatic check(input [3:0] exp_val);
        #1;
        if (ref_seg !== dut_seg || dut_zero !== (exp_val == 0)) begin
            $display("NG: value=%h ref=%b dut=%b zero=%b", exp_val, ref_seg, dut_seg, dut_zero);
            errors++;
        end
    endtask

    initial begin
        blank = 0;
        // 透過状態で全値
        strobe = 1;
        for (int i = 0; i < 16; i++) begin d = i; check(i); end
        // 保持状態: 入力を変えても出力が変わらない
        for (int i = 0; i < 16; i++) begin
            strobe = 1; d = i; #1; strobe = 0;
            for (int j = 0; j < 16; j++) begin d = j; check(i); end
        end
        if (errors == 0) $display("PASS");
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule
