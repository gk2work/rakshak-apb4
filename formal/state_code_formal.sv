// Prove the codec contract symbolically, independently of the APB logic.
module state_code_formal #(
    parameter integer VARIANT = 2,
    localparam integer STORE_BITS = VARIANT == 0 ? 104 : VARIANT == 1 ? 291 :
                                    VARIANT == 2 ? 109 : 103
) (
    input logic [95:0] payload,
    input logic fault,
    input logic [$clog2(STORE_BITS)-1:0] fault_site
);
    wire [96:0] logical_state = {|payload[95:64], payload};
    wire [STORE_BITS-1:0] mask = fault ? (STORE_BITS'(1) << fault_site) : '0;
    wire [STORE_BITS-1:0] canonical;
    wire [96:0] corrected;
    wire detected;

    rakshak_state_code #(.VARIANT(VARIANT)) codec (
        .encode_data(logical_state), .stored_word(canonical ^ mask),
        .encoded_word(canonical), .decoded_data(corrected), .detected(detected)
    );

    always_comb begin
        if (fault) assume (int'(fault_site) < STORE_BITS);
        assert (detected == fault);
        assert (corrected == logical_state);
    end
endmodule
