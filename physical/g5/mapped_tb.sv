`timescale 1ns/1ps
module mapped_tb;
    reg PCLK = 0, PRESETn = 0, PSEL = 0, PENABLE = 0, PWRITE = 0;
    reg [31:0] PADDR = 0, PWDATA = 0;
    reg [3:0] PSTRB = 0;
    reg [2:0] PPROT = 0;
    wire PREADY, PSLVERR;
    wire [31:0] PRDATA;
    rakshak_bench dut (.*);

    task automatic tick;
        #10 PCLK = 1;
        #10 PCLK = 0;
    endtask

    task automatic start_access(input [31:0] addr, input wr,
                                input [31:0] payload, input [3:0] strobes);
        PSEL = 1;
        PENABLE = 0;
        PADDR = addr;
        PWRITE = wr;
        PWDATA = payload;
        PSTRB = strobes;
        #1;
        if ({PREADY, PSLVERR, PRDATA} !== 34'b0) $fatal(1, "Setup output mismatch");
        tick();
        PENABLE = 1;
        #1;
    endtask

    task automatic finish_access(input err, input [31:0] data);
        if ({PREADY, PSLVERR, PRDATA} !== {1'b1, err, data})
            $fatal(1, "Access mismatch at %h, response=%b%b %h", PADDR, PREADY, PSLVERR, PRDATA);
        tick();
        PSEL = 0;
        PENABLE = 0;
        #1;
    endtask

    task automatic read_register(input [31:0] addr, input [31:0] data);
        start_access(addr, 0, 0, 0);
        finish_access(0, data);
    endtask

    task automatic initialize_state;
        PRESETn = 0;
        tick();
        PRESETn = 1;
        start_access(0, 1, 32'hab12cd34, 4'hf);
        finish_access(0, 0);
    endtask

    // Generated from the mapped Q inventory. Each force is applied only
    // between the Setup and completing edges and released after the latter.
    `include "mapped_sites.svh"

    initial begin
        initialize_state();
        start_access(4, 1, 0, 4'hf);
        finish_access(0, 0);
        read_register(0, 32'hab12cd34);
        read_register(4, 1);
        read_register(8, 0);
        read_register(12, 0);
        for (integer site = 0; site < INJECTIONS; site++) begin
            initialize_state();
            start_access(4, 1, 0, 4'hf);
            inject(site);
            #1;
            finish_access(0, 0);
            restore(site);
            read_register(0, 32'hab12cd34);
            read_register(4, 1);
            read_register(8, 1);
            read_register(12, 1);
            read_register(12, 1);
        end
        $display("PASS mapped core functional checks and %0d single-Q injections.", INJECTIONS);
        $finish;
    end
endmodule
