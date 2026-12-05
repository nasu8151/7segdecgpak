module TC5068 (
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

    // Polarity settings
    localparam bit STROBE_TRANSPARENT = 1'b1; // strobe level at which the latch passes the input
    localparam bit BLANK_ACTIVE       = 1'b1; // blanking_in level that turns all segments off
    localparam bit ZERO_ACTIVE        = 1'b1; // zero_out level when the latched value is 0

    // Packed 2-D array, index 0 = first entry
    logic [0:15][6:0] decoder = {
        // abcdefg
        7'b1111110, // 0
        7'b0110000, // 1
        7'b1101101, // 2
        7'b1111001, // 3
        7'b0110011, // 4
        7'b1011011, // 5
        7'b1011111, // 6 with stroke (disambiguation with b)
        7'b1110010, // 7 with first stroke (Japanese style)
        7'b1111111, // 8
        7'b1111011, // 9 with stroke
        7'b1110111, // A
        7'b0011111, // b
        7'b1001110, // C
        7'b0111101, // d
        7'b1001111, // E
        7'b1000111  // F
    };

    logic [3:0] latched;

    always_latch begin : input_latch
        if (strobe_in == STROBE_TRANSPARENT)
            latched = {d_in, c_in, b_in, a_in};
    end

    wire blank = (blanking_in == BLANK_ACTIVE);

    assign {a_out, b_out, c_out, d_out, e_out, f_out, g_out} = decoder[latched];

    assign zero_out = (latched == 4'd0) ? ZERO_ACTIVE : ~ZERO_ACTIVE;

endmodule
