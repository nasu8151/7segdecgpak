module M54405_gp (
    input  wire strobe_in,
    input  wire a_in,
    input  wire b_in,
    input  wire c_in,
    input  wire d_in,
    input  wire blanking_in,
    output wire blanking_out,
    output wire a_out,
    output wire b_out,
    output wire c_out,
    output wire d_out,
    output wire e_out,
    output wire f_out,
    output wire g_out
);

    // Polarity settings
    localparam bit BLANK_ACTIVE       = 1'b0; // blanking_in level that turns all segments off
    localparam bit ZERO_ACTIVE        = 1'b0; // blanking_out level when the latched value is 0

    // BEGIN seg7lut（tools/seg7lut.py --replace で再生成。手で編集しない）
    wire h0, h1, h2, h3, zero_raw;

    GP_2LUT #(.INIT(4'h1)) u_h0 (.IN0(q[1]), .IN1(q[2]), .OUT(h0));
    GP_3LUT #(.INIT(8'h16)) u_h1 (.IN0(q[0]), .IN1(q[1]), .IN2(q[2]), .OUT(h1));
    GP_3LUT #(.INIT(8'h38)) u_h2 (.IN0(q[0]), .IN1(q[1]), .IN2(q[3]), .OUT(h2));
    GP_3LUT #(.INIT(8'h31)) u_h3 (.IN0(q[0]), .IN1(q[2]), .IN2(q[3]), .OUT(h3));
    GP_3LUT #(.INIT(8'h41)) u_b_out (.IN0(h0), .IN1(h1), .IN2(h2), .OUT(b_out));
    GP_3LUT #(.INIT(8'h16)) u_e_out (.IN0(q[1]), .IN1(h1), .IN2(b_out), .OUT(e_out));
    GP_3LUT #(.INIT(8'h81)) u_a_out (.IN0(q[1]), .IN1(h3), .IN2(b_out), .OUT(a_out));
    GP_4LUT #(.INIT(16'h8492)) u_d_out (.IN0(q[0]), .IN1(q[1]), .IN2(q[2]), .IN3(q[3]), .OUT(d_out));
    GP_3LUT #(.INIT(8'h21)) u_f_out (.IN0(h0), .IN1(b_out), .IN2(d_out), .OUT(f_out));
    GP_3LUT #(.INIT(8'h26)) u_g_out (.IN0(h0), .IN1(h2), .IN2(f_out), .OUT(g_out));
    GP_3LUT #(.INIT(8'h42)) u_c_out (.IN0(q[3]), .IN1(h3), .IN2(f_out), .OUT(c_out));
    GP_2LUT #(.INIT(4'h8)) u_zero_raw (.IN0(h3), .IN1(g_out), .OUT(zero_raw));
    // END seg7lut


    logic [3:0] q;

    assign q = {d_in, c_in, b_in, a_in};

    wire blank = (blanking_in == BLANK_ACTIVE);

    assign blanking_out = ((zero_raw & blank) ^ ~ZERO_ACTIVE);

endmodule
