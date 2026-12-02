// Unprotected APB4 reference endpoint for the approved G2 contract.
module rakshak_apb_baseline (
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
`ifdef FORMAL
    , output logic [31:0] observed_scratch
    , output logic [31:0] observed_event_count
    , output logic        observed_scratch_write
    , output logic        observed_event_write
`endif
);
    logic [31:0] scratch, event_count;
    logic scratch_write, event_write;

    rakshak_apb_access access_logic (
        .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PSTRB(PSTRB), .scratch(scratch), .event_count(event_count),
        .repair_count(32'd0), .repair_seen(1'b0), .PREADY(PREADY),
        .PSLVERR(PSLVERR), .PRDATA(PRDATA), .scratch_write(scratch_write),
        .event_write(event_write)
    );

    always_ff @(posedge PCLK) begin
        if (!PRESETn) begin
            scratch <= 32'd0;
            event_count <= 32'd0;
        end else begin
            if (scratch_write) begin
                for (int lane = 0; lane < 4; lane++) begin
                    if (PSTRB[lane]) scratch[8*lane +: 8] <= PWDATA[8*lane +: 8];
                end
            end
            if (event_write) event_count <= event_count + 32'd1;
        end
    end

`ifdef FORMAL
    assign observed_scratch = scratch;
    assign observed_event_count = event_count;
    assign observed_scratch_write = scratch_write;
    assign observed_event_write = event_write;
`endif
endmodule
