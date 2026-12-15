`timescale 1ns/1ps

module tb_async_fifo;

    reg wr_clk = 0;
    reg rd_clk = 0;
    reg rst_n = 0;

    reg winc = 0;
    reg rinc = 0;
    reg [7:0] wdata = 0;

    wire wfull;
    wire rempty;
    wire [7:0] rdata;

    integer i;

    always #5 wr_clk = ~wr_clk;
    always #7 rd_clk = ~rd_clk;

    async_fifo dut (
        .wr_clk(wr_clk),
        .rd_clk(rd_clk),
        .rst_n(rst_n),
        .winc(winc),
        .wdata(wdata),
        .wfull(wfull),
        .rinc(rinc),
        .rdata(rdata),
        .rempty(rempty)
    );

    initial begin
        $dumpfile("fifo.vcd");
        $dumpvars(0, tb_async_fifo);

        #30;
        rst_n = 1;

        // Write eight bytes.
        for (i = 0; i < 8; i = i + 1) begin
            @(negedge wr_clk);
            winc = 1;
            wdata = i + 8'h40;
            @(negedge wr_clk);
            winc = 0;
        end

        // Allow pointer synchronization.
        repeat (5) @(posedge wr_clk);

        if (!wfull)
            $display("NOTE: FULL not asserted yet; check synchronization.");

        // Read eight bytes.
        for (i = 0; i < 8; i = i + 1) begin
            wait (!rempty);
            @(negedge rd_clk);
            if (rdata !== (i + 8'h40))
                $display("ERROR: expected %02x, got %02x",
                         (i + 8'h40), rdata);
            rinc = 1;
            @(negedge rd_clk);
            rinc = 0;
        end

        repeat (5) @(posedge rd_clk);

        if (rempty)
            $display("PASS: FIFO is empty after reading all entries.");
        else
            $display("ERROR: FIFO did not return to EMPTY.");

        $finish;
    end

endmodule
