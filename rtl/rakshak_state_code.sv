// Logical state is {repair_seen, repair_count, event_count, scratch}.
module rakshak_state_code #(
    parameter integer VARIANT = 0,
    localparam integer STORE_BITS = VARIANT == 0 ? 104 : VARIANT == 1 ? 291 :
                                    VARIANT == 2 ? 109 : 103
) (
    input  logic [96:0]           encode_data,
    input  logic [STORE_BITS-1:0] stored_word,
    output logic [STORE_BITS-1:0] encoded_word,
    output logic [96:0]           decoded_data,
    output logic                  detected
);
    generate
        if (VARIANT == 0) begin : uniform_sec
            rakshak_hamming #(.DATA_BITS(97), .CHECK_BITS(7)) code (.*);
        end else if (VARIANT == 1) begin : tmr
            wire [96:0] replica_a = stored_word[96:0];
            wire [96:0] replica_b = stored_word[193:97];
            wire [96:0] replica_c = stored_word[290:194];

            assign decoded_data = (replica_a & replica_b) | (replica_b & replica_c) |
                                  (replica_a & replica_c);
            assign detected = (replica_a != replica_b) || (replica_b != replica_c);
            assign encoded_word = {encode_data, encode_data, encode_data};
        end else if (VARIANT == 2) begin : split_sec
            logic data_error, diagnostic_error;
            logic [63:0] functional_data;
            logic [31:0] diagnostic_data;

            // Functional state and diagnostics can be decoded independently.
            rakshak_hamming #(.DATA_BITS(64), .CHECK_BITS(7)) functional_word (
                .encode_data(encode_data[63:0]), .stored_word(stored_word[70:0]),
                .encoded_word(encoded_word[70:0]), .decoded_data(functional_data),
                .detected(data_error)
            );
            rakshak_hamming #(.DATA_BITS(32), .CHECK_BITS(6)) diagnostic_word (
                .encode_data(encode_data[95:64]), .stored_word(stored_word[108:71]),
                .encoded_word(encoded_word[108:71]), .decoded_data(diagnostic_data),
                .detected(diagnostic_error)
            );
            assign decoded_data = {|diagnostic_data, diagnostic_data, functional_data};
            assign detected = data_error || diagnostic_error;
        end else begin : compact_sec
            logic [95:0] compact_data;
            rakshak_hamming #(.DATA_BITS(96), .CHECK_BITS(7)) code (
                .encode_data(encode_data[95:0]), .stored_word(stored_word),
                .encoded_word(encoded_word), .decoded_data(compact_data), .detected(detected)
            );
            assign decoded_data = {|compact_data[95:64], compact_data};
        end
    endgenerate
endmodule
