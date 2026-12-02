// Shortened single-error-correcting Hamming code. Positions are one-based.
module rakshak_hamming #(
    parameter integer DATA_BITS = 32,
    parameter integer CHECK_BITS = 6,
    localparam integer CODE_BITS = DATA_BITS + CHECK_BITS
) (
    input  logic [DATA_BITS-1:0] encode_data,
    input  logic [CODE_BITS-1:0] stored_word,
    output logic [CODE_BITS-1:0] encoded_word,
    output logic [DATA_BITS-1:0] decoded_data,
    output logic                 detected
);
    function automatic logic check_position(input integer position);
        check_position = (position & (position - 1)) == 0;
    endfunction

    function automatic integer data_position(input integer index);
        integer found;
        found = 0;
        data_position = 0;
        for (integer p = 1; p <= CODE_BITS; p++) begin
            if (!check_position(p)) begin
                if (found == index) data_position = p;
                found = found + 1;
            end
        end
    endfunction

    function automatic [DATA_BITS-1:0] check_mask(input integer check);
        integer index;
        index = 0;
        check_mask = '0;
        for (integer p = 1; p <= CODE_BITS; p++) begin
            if (!check_position(p)) begin
                check_mask[index] = ((p >> check) & 1) != 0;
                index = index + 1;
            end
        end
    endfunction

    logic [DATA_BITS-1:0] stored_data;
    logic [CHECK_BITS-1:0] error_position;

    for (genvar check = 0; check < CHECK_BITS; check++) begin : parity_bit
        localparam integer POS = (1 << check) - 1;
        localparam logic [DATA_BITS-1:0] MASK = check_mask(check);
        assign encoded_word[POS] = ^(encode_data & MASK);
        assign error_position[check] = stored_word[POS] ^ (^(stored_data & MASK));
    end
    for (genvar index = 0; index < DATA_BITS; index++) begin : data_bit
        localparam integer POS = data_position(index);
        assign encoded_word[POS-1] = encode_data[index];
        assign stored_data[index] = stored_word[POS-1];
        assign decoded_data[index] = stored_data[index] ^ (error_position == CHECK_BITS'(POS));
    end
    assign detected = error_position != 0;
endmodule
