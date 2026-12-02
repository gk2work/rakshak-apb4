// SG13G2 pad wrapper for the split-SEC test chip.
module rakshak_chip (
`ifdef USE_POWER_PINS
    inout wire IOVDD, IOVSS, VDD, VSS,
`endif
    input wire CLK_PAD, RESET_N_PAD,
    input wire [11:0] REQ_PAD,
    inout wire [31:0] DATA_PAD,
    output wire [1:0] RESP_PAD
);
    wire clk, reset_n;
    wire [11:0] request;
    wire [31:0] write_data, read_data;
    wire [1:0] response;
    wire drive_data = reset_n && request[9] && request[10] && !request[11];

`ifdef USE_POWER_PINS
`define RAKSHAK_PAD_POWER .iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS),
`else
`define RAKSHAK_PAD_POWER
`endif

    sg13g2_IOPadIn clk_pad (`RAKSHAK_PAD_POWER .pad(CLK_PAD), .p2c(clk));
    sg13g2_IOPadIn reset_pad (`RAKSHAK_PAD_POWER .pad(RESET_N_PAD), .p2c(reset_n));

    for (genvar index = 0; index < 12; index++) begin : requests
        if (index == 3) begin : buffered_address
            wire pad_value;
            sg13g2_IOPadIn pad (`RAKSHAK_PAD_POWER .pad(REQ_PAD[index]), .p2c(pad_value));
            sg13g2_buf_4 buffer (.A(pad_value), .X(request[index]));
        end else begin : direct
            sg13g2_IOPadIn pad (`RAKSHAK_PAD_POWER .pad(REQ_PAD[index]), .p2c(request[index]));
        end
    end
    for (genvar index = 0; index < 32; index++) begin : data
        sg13g2_IOPadInOut16mA pad (
            `RAKSHAK_PAD_POWER .pad(DATA_PAD[index]), .p2c(write_data[index]),
            .c2p(read_data[index]), .c2p_en(drive_data)
        );
    end
    for (genvar index = 0; index < 2; index++) begin : responses
        sg13g2_IOPadOut30mA pad (`RAKSHAK_PAD_POWER .pad(RESP_PAD[index]), .c2p(response[index]));
    end

`ifdef USE_POWER_PINS
    (* keep *) sg13g2_IOPadIOVdd iovdd_pad (.iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS));
    (* keep *) sg13g2_IOPadIOVss iovss_pad (.iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS));
    (* keep *) sg13g2_IOPadVdd vdd_pad (.iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS));
    (* keep *) sg13g2_IOPadVss vss_pad (.iovdd(IOVDD), .iovss(IOVSS), .vdd(VDD), .vss(VSS));
`else
    (* keep *) sg13g2_IOPadIOVdd iovdd_pad ();
    (* keep *) sg13g2_IOPadIOVss iovss_pad ();
    (* keep *) sg13g2_IOPadVdd vdd_pad ();
    (* keep *) sg13g2_IOPadVss vss_pad ();
`endif
`undef RAKSHAK_PAD_POWER

    rakshak_bench core (
        .PCLK(clk), .PRESETn(reset_n),
        .PSEL(request[9]), .PENABLE(request[10]), .PWRITE(request[11]),
        .PADDR({request[4], 27'b0, request[3:0]}), .PWDATA(write_data),
        .PSTRB(request[8:5]), .PPROT(3'b0),
        .PREADY(response[0]), .PSLVERR(response[1]), .PRDATA(read_data)
    );
endmodule
