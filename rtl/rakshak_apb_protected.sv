// Protected APB4 endpoint. Default VARIANT is the split-SEC candidate.
module rakshak_apb_protected #(
    parameter integer VARIANT = 2,
    localparam integer STORE_BITS = VARIANT == 0 ? 104 : VARIANT == 1 ? 291 :
                                    VARIANT == 2 ? 109 : 103
) (
    input  logic        PCLK,
    input  logic        PRESETn,
    input  logic        PSEL,
    input  logic        PENABLE,
    input  logic        PWRITE,
    input  logic [31:0] PADDR,
    input  logic [31:0] PWDATA,
    input  logic [3:0]  PSTRB,
    input  logic [2:0]  PPROT,
    output logic        PREADY,
    output logic        PSLVERR,
    output logic [31:0] PRDATA
`ifdef RAKSHAK_VERIFY
    , input logic [STORE_BITS-1:0] fault_mask
    , output logic [STORE_BITS-1:0] observed_storage
    , output logic [96:0] observed_data
    , output logic observed_scratch_write, observed_event_write, observed_repair
`endif
);
    logic [STORE_BITS-1:0] storage, decoded_input, next_storage;
    logic [96:0] current_data, next_data;
    logic detected, scratch_write, event_write;

`ifdef RAKSHAK_VERIFY
    // One cycle of observation through the injected Q state. All words
    // scrub or take their next committed value at the following edge.
    assign decoded_input = storage ^ fault_mask;
    assign observed_storage = storage;
    assign observed_data = current_data;
    assign observed_scratch_write = scratch_write;
    assign observed_event_write = event_write;
    assign observed_repair = PRESETn && detected;
`else
    assign decoded_input = storage;
`endif

    rakshak_state_code #(.VARIANT(VARIANT)) state_code (
        .encode_data(next_data), .stored_word(decoded_input),
        .encoded_word(next_storage), .decoded_data(current_data), .detected(detected)
    );

    rakshak_apb_access access_logic (
        .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PSTRB(PSTRB),
        .scratch(current_data[31:0]), .event_count(current_data[63:32]),
        .repair_count(current_data[95:64]), .repair_seen(current_data[96]),
        .PREADY(PREADY), .PSLVERR(PSLVERR), .PRDATA(PRDATA),
        .scratch_write(scratch_write), .event_write(event_write)
    );

    always_comb begin
        next_data = current_data;
        if (scratch_write) begin
            for (integer lane = 0; lane < 4; lane++) begin
                if (PSTRB[lane]) next_data[8*lane +: 8] = PWDATA[8*lane +: 8];
            end
        end
        if (event_write) next_data[63:32] = current_data[63:32] + 32'd1;
        if (detected) begin
            next_data[96] = 1'b1;
            if (current_data[95:64] != 32'hffffffff)
                next_data[95:64] = current_data[95:64] + 32'd1;
        end
    end

    generate
        if (VARIANT == 1) begin : voted_storage
            // Each replica retains its own correction enable. A replica
            // already equal to the next canonical value needs no update.
            for (genvar replica = 0; replica < 3; replica++) begin : bank
                always_ff @(posedge PCLK) begin
                    if (!PRESETn) storage[97*replica +: 97] <= '0;
                    else if (storage[97*replica +: 97] != next_storage[97*replica +: 97])
                        storage[97*replica +: 97] <= next_storage[97*replica +: 97];
                end
            end
        end else begin : coded_storage
            always_ff @(posedge PCLK) begin
                if (!PRESETn) storage <= '0;
                else storage <= next_storage;
            end
        end
    endgenerate
endmodule
