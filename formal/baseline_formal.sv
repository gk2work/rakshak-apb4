module baseline_formal (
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
    logic [31:0] PRDATA, observed_scratch, observed_event_count;
    logic observed_scratch_write, observed_event_write;
    rakshak_apb_baseline dut (.*);

    logic initialized = 1'b0;
    logic pending = 1'b0;
    logic write_request;
    logic [31:0] address, data;
    logic [3:0] strobes;
    logic [2:0] protection;
    logic [31:0] expected_scratch, expected_events;
    logic prior_increment = 1'b0;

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
            prior_increment <= 1'b0;
        end else begin
            pending <= setup || (pending && !PREADY);
            if (change_scratch)
                expected_scratch <= (expected_scratch & ~byte_mask(strobes)) |
                                    (data & byte_mask(strobes));
            if (increment) expected_events <= expected_events + 1;
            if (complete) prior_increment <= increment;
            else if (!setup) prior_increment <= 0;
        end

        assert (PREADY == complete);
        assert (PSLVERR == expected_error);
        assert (observed_scratch_write == change_scratch);
        assert (observed_event_write == increment);
        if (initialized) begin
            assert (observed_scratch == expected_scratch);
            assert (observed_event_count == expected_events);
        end
        if (complete && !write_request && address == 0)
            assert (PRDATA == expected_scratch);
        else if (complete && !write_request && address == 4)
            assert (PRDATA == expected_events);
        else
            assert (PRDATA == 0);

        cover (prior_increment && increment);
        cover (change_scratch && strobes == 4'b0101);
        cover (complete && expected_error && address == 32'h80000000);
        cover (initialized && !PRESETn && pending);
        cover (initialized && PRESETn && !PSEL && PENABLE);
    end
endmodule
