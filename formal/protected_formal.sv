module protected_formal #(
    parameter integer VARIANT = 2,
    parameter integer INJECT = 1,
    localparam integer STORE_BITS = VARIANT == 0 ? 104 : VARIANT == 1 ? 291 :
                                    VARIANT == 2 ? 109 : 103
) (
    input logic inject,
    input logic [$clog2(STORE_BITS)-1:0] fault_site,
    input logic        PCLK,
    input logic        PRESETn,
    input logic        PSEL,
    input logic        PENABLE,
    input logic        PWRITE,
    input logic [31:0] PADDR,
    input logic [31:0] PWDATA,
    input logic [3:0]  PSTRB,
    input logic [2:0]  PPROT
);
    logic PREADY, PSLVERR;
    logic [31:0] PRDATA;
    logic [96:0] observed_data;
    logic [STORE_BITS-1:0] observed_storage, canonical_storage;
    wire fault = PRESETn && inject && INJECT != 0;
    wire [STORE_BITS-1:0] fault_mask = fault ? (STORE_BITS'(1) << fault_site) : '0;
    logic observed_repair;
    logic observed_scratch_write, observed_event_write;
    rakshak_apb_protected #(.VARIANT(VARIANT)) dut (.*);

    logic initialized = 1'b0;
    logic pending = 1'b0;
    logic write_request;
    logic [31:0] address, data;
    logic [3:0] strobes;
    logic [2:0] protection;
    logic [31:0] expected_scratch, expected_events;
    logic [31:0] expected_repairs;
    logic prior_fault = 1'b0;
    logic prior_increment = 1'b0;
    logic prior_reset = 1'b0;
    wire [96:0] expected_state = {|expected_repairs, expected_repairs,
                                  expected_events, expected_scratch};

    rakshak_state_code #(.VARIANT(VARIANT)) canonical_encoder (
        .encode_data(expected_state), .stored_word({STORE_BITS{1'b0}}),
        .encoded_word(canonical_storage), .decoded_data(), .detected()
    );

    function automatic [31:0] byte_mask(input logic [3:0] mask);
        byte_mask = {{8{mask[3]}}, {8{mask[2]}}, {8{mask[1]}}, {8{mask[0]}}};
    endfunction

    wire setup = PRESETn && PSEL && !PENABLE;
    wire complete = PRESETn && pending;
    wire read_only = address == 8 || address == 12;
    wire legal_read = address == 0 || address == 4 || read_only;
    wire legal_write = address == 0 || (address == 4 && strobes == 15);
    wire expected_error = complete && !(write_request ? legal_write : legal_read);
    wire change_scratch = complete && write_request && address == 0 && strobes != 0;
    wire increment = complete && write_request && address == 4 && strobes == 15;

    always @(posedge PCLK) begin
        if (!initialized) assume (!PRESETn);
        initialized <= 1'b1;
        prior_fault <= fault;
        prior_reset <= !PRESETn;
        if (fault) assume (int'(fault_site) < STORE_BITS);

        // Requester contract. Unselected PENABLE, invalid addresses, write
        // masks and reset arrival are free. A host holds a stalled transfer.
        if (PRESETn) begin
            assume ((PSEL && PENABLE) == pending);
            if (PSEL && !PWRITE) assume (PSTRB == 0);
            if (pending) begin
                assume (PADDR == address && PWRITE == write_request && PPROT == protection);
                if (write_request) begin
                    assume (PSTRB == strobes);
                    assume (((PWDATA ^ data) & byte_mask(strobes)) == 0);
                end
            end
        end

        if (setup) begin
            address <= PADDR;
            data <= PWDATA;
            write_request <= PWRITE;
            strobes <= PSTRB;
            protection <= PPROT;
        end

        if (!PRESETn) begin
            pending <= 1'b0;
            expected_scratch <= 0;
            expected_events <= 0;
            expected_repairs <= 0;
            prior_increment <= 1'b0;
        end else begin
            pending <= setup || (pending && !PREADY);
            if (change_scratch)
                expected_scratch <= (expected_scratch & ~byte_mask(strobes)) |
                                    (data & byte_mask(strobes));
            if (increment) expected_events <= expected_events + 1;
            if (fault && expected_repairs != 32'hffffffff)
                expected_repairs <= expected_repairs + 1;
            if (complete) prior_increment <= increment;
            else if (!setup) prior_increment <= 0;
        end

        assert (PREADY == complete);
        assert (PSLVERR == expected_error);
        assert (observed_scratch_write == change_scratch);
        assert (observed_event_write == increment);
        if (initialized) begin
            assert (observed_storage == canonical_storage);
            assert (observed_data == expected_state);
            assert (observed_repair == fault);
        end
        if (complete && !write_request && address == 0)
            assert (PRDATA == expected_scratch);
        else if (complete && !write_request && address == 4)
            assert (PRDATA == expected_events);
        else if (complete && !write_request && address == 8)
            assert (PRDATA == {31'b0, |expected_repairs});
        else if (complete && !write_request && address == 12)
            assert (PRDATA == expected_repairs);
        else
            assert (PRDATA == 0);

        cover (prior_increment && increment);
        if (INJECT != 0) begin
            cover (prior_reset && fault && !PSEL);
            cover (setup && fault);
            cover (increment && fault);
            cover (complete && !write_request && address == 12 && fault);
            cover (prior_fault && fault);
            cover (expected_error && fault);
        end
        cover (change_scratch && strobes == 4'b0101);
        cover (complete && expected_error && address == 32'h80000000);
        cover (initialized && !PRESETn && pending);
        cover (initialized && PRESETn && !PSEL && PENABLE);
    end
endmodule
