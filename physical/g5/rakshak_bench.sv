// Common synthesis and timing boundary for the G5 APB comparators.
module rakshak_bench #(
    parameter integer DESIGN = 3
) (
    input wire PCLK, PRESETn, PSEL, PENABLE, PWRITE,
    input wire [31:0] PADDR, PWDATA,
    input wire [3:0] PSTRB,
    input wire [2:0] PPROT,
    output wire PREADY, PSLVERR,
    output wire [31:0] PRDATA
);
    if (DESIGN == 0) begin : baseline
        rakshak_apb_baseline endpoint (.*);
    end else begin : protected_endpoint
        rakshak_apb_protected #(.VARIANT(DESIGN - 1)) endpoint (.*);
    end
endmodule
