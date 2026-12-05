module M54405 (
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

    // Packed 2-D array, index 0 = first entry
    // M54405 has active-low outputs
    logic [0:15][6:0] decoder = {
        // abcdefg
        7'b0000001, // 0
        7'b1001111, // 1
        7'b0010010, // 2
        7'b0000110, // 3
        7'b1001100, // 4
        7'b0100100, // 5
        7'b0100000, // 6 with stroke (disambiguation with b)
        7'b0001101, // 7 with first stroke
        7'b0000000, // 8
        7'b0000100, // 9 with stroke
        7'b0001000, // A
        7'b1100000, // b
        7'b0110001, // C
        7'b1000010, // d
        7'b0110000, // E
        7'b0111000  // F
    };

    logic [3:0] q;

    assign q = {d_in, c_in, b_in, a_in};

    wire blank = (blanking_in == BLANK_ACTIVE);

    assign {a_out, b_out, c_out, d_out, e_out, f_out, g_out} = decoder[q];

    assign blanking_out = ((q == 4'd0) && (blanking_in == BLANK_ACTIVE)) ? ZERO_ACTIVE : ~ZERO_ACTIVE;

endmodule
