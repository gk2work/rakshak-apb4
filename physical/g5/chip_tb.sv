`timescale 1ns/1ps
module chip_tb;
    reg clk = 0, reset_n = 0;
    reg [11:0] req = 0;
    reg host_drive = 0;
    reg [31:0] host_data = 0;
    wire [31:0] data;
    wire [1:0] resp;
    wire clk_pad = clk;
    wire reset_pad = reset_n;
    wire [11:0] req_pad = req;

    assign data = host_drive ? host_data : 32'bz;
    rakshak_chip dut (
        .CLK_PAD(clk_pad), .RESET_N_PAD(reset_pad), .REQ_PAD(req_pad), .DATA_PAD(data), .RESP_PAD(resp)
    );

    task automatic tick;
        #2 clk = 1;
        #2 clk = 0;
    endtask

    task automatic transfer(
        input write_request,
        input [4:0] addr,
        input [3:0] strobe,
        input [31:0] payload,
        input error,
        input [31:0] expected
    );
        host_drive = write_request;
        host_data = payload;
        req = {write_request, 1'b0, 1'b1, strobe, addr};
        #2;
        if (resp !== 2'b00 || (!write_request && data !== 32'bz))
            $fatal(1, "Unexpected pad drive during setup");
        tick();
        req[10] = 1;
        #2;
        if (resp !== {error, 1'b1} || data !== (write_request ? payload : expected))
            $fatal(1, "Incorrect completion for %h. Response=%b data=%h", addr, resp, data);
        tick();
        req = 0;
        host_drive = 0;
        #2;
        if (data !== 32'bz || resp !== 2'b00) $fatal(1, "Idle pad drive");
    endtask

    initial begin
        tick();
        reset_n = 1;
        transfer(1, 0, 4'hf, 32'h12ab34cd, 0, 0);
        transfer(1, 0, 4'h5, 32'h78c19c62, 0, 0);
        transfer(0, 0, 0, 0, 0, 32'h12c13462);
        transfer(1, 4, 4'hf, 0, 0, 0);
        transfer(1, 4, 4'hf, 0, 0, 0);
        transfer(0, 4, 0, 0, 0, 2);
        transfer(0, 8, 0, 0, 0, 0);
        transfer(0, 12, 0, 0, 0, 0);
        transfer(0, 5'h10, 0, 0, 1, 0);
        reset_n = 0;
        tick();
        reset_n = 1;
        transfer(0, 4, 0, 0, 0, 0);
        $display("PASS pad fixture: turnaround, all APB registers, errors and reset.");
        $finish;
    end
endmodule
