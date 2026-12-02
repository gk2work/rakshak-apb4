// Shared APB completion boundary and register map.
module rakshak_apb_access (
    input  logic        PRESETn, PSEL, PENABLE, PWRITE,
    input  logic [31:0] PADDR,
    input  logic [3:0]  PSTRB,
    input  logic [31:0] scratch, event_count, repair_count,
    input  logic        repair_seen,
    output logic        PREADY, PSLVERR,
    output logic [31:0] PRDATA,
    output logic        scratch_write, event_write
);
    localparam logic [31:0] SCRATCH_ADDR = 32'h00;
    localparam logic [31:0] EVENT_ADDR   = 32'h04;
    localparam logic [31:0] STATUS_ADDR  = 32'h08;
    localparam logic [31:0] REPAIR_ADDR  = 32'h0c;

    assign PREADY = PRESETn && PSEL && PENABLE;

    always_comb begin
        PSLVERR = 1'b0;
        PRDATA = 32'd0;
        if (PREADY) begin
            case (PADDR)
                SCRATCH_ADDR: if (!PWRITE) PRDATA = scratch;
                EVENT_ADDR: begin
                    if (PWRITE) PSLVERR = PSTRB != 4'b1111;
                    else PRDATA = event_count;
                end
                STATUS_ADDR: begin
                    if (PWRITE) PSLVERR = 1'b1;
                    else PRDATA = {31'd0, repair_seen};
                end
                REPAIR_ADDR: begin
                    if (PWRITE) PSLVERR = 1'b1;
                    else PRDATA = repair_count;
                end
                default: PSLVERR = 1'b1;
            endcase
        end
    end

    assign scratch_write = PREADY && !PSLVERR && PWRITE && PADDR == SCRATCH_ADDR && |PSTRB;
    assign event_write = PREADY && !PSLVERR && PWRITE && PADDR == EVENT_ADDR;

endmodule
