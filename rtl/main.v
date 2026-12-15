(* top_module = "main" *)
module main (
    input wire clk,
    input wire SPI_SCLK,
    input wire SPI_SS,
    input wire SPI_MOSI,
    output wire SPI_MISO,
    output wire SPI_MISO_en,
    output wire LED,
    output wire LED_en,
    output wire clk_en
);

    // Startup reset.
    reg [5:0] startup_count = 0;
    reg rst_n = 0;

    always @(posedge clk) begin
        if (!rst_n) begin
            if (startup_count == 6'd31)
                rst_n <= 1'b1;
            else
                startup_count <= startup_count + 1'b1;
        end
    end

    // SPI receive interface.
    wire [7:0] rx_data;
    wire rx_valid;
    wire spi_miso;

    reg [7:0] response_data;

    spi_slave spi_unit (
        .sclk(SPI_SCLK),
        .cs_n(SPI_SS),
        .mosi(SPI_MOSI),
        .rst_n(rst_n),
        .tx_data(response_data),
        .miso(spi_miso),
        .rx_data(rx_data),
        .rx_valid(rx_valid)
    );

    assign SPI_MISO = spi_miso;
    assign SPI_MISO_en = 1'b1;

    // FIFO write-side controller, in the SPI clock domain.
    reg write_pending;
    reg write_valid;
    reg [7:0] write_data;

    // Request toggle crosses from SPI clock domain to FPGA clock domain.
    reg request_toggle;
    reg request_kind;

    always @(negedge SPI_SCLK or negedge rst_n) begin
        if (!rst_n) begin
            write_pending <= 0;
            write_valid <= 0;
            write_data <= 0;
            request_toggle <= 0;
            request_kind <= 0;
        end else begin
            write_valid <= 0;

            if (rx_valid) begin
                if (write_pending) begin
                    write_data <= rx_data;
                    write_valid <= 1;
                    write_pending <= 0;
                end else begin
                    case (rx_data)
                        8'h01: begin
                            write_pending <= 1;
                        end

                        8'h02: begin
                            request_kind <= 0;
                            request_toggle <= ~request_toggle;
                        end

                        8'h03: begin
                            request_kind <= 1;
                            request_toggle <= ~request_toggle;
                        end

                        default: begin
                            write_pending <= 0;
                        end
                    endcase
                end
            end
        end
    end

    // Asynchronous FIFO.
    wire [7:0] fifo_rdata;
    wire fifo_full;
    wire fifo_empty;
    reg fifo_r_en;

    async_fifo fifo_unit (
        .wclk(SPI_SCLK),
        .rclk(clk),
        .rst_n(rst_n),
        .w_en(write_valid),
        .wdata(write_data),
        .r_en(fifo_r_en),
        .rdata(fifo_rdata),
        .full(fifo_full),
        .empty(fifo_empty)
    );

    // Synchronize the request toggle and request type.
    reg request_sync1, request_sync2;
    reg kind_sync1, kind_sync2;
    reg request_seen;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            request_sync1 <= 0;
            request_sync2 <= 0;
            kind_sync1 <= 0;
            kind_sync2 <= 0;
            request_seen <= 0;
            response_data <= 0;
            fifo_r_en <= 0;
        end else begin
            request_sync1 <= request_toggle;
            request_sync2 <= request_sync1;

            kind_sync1 <= request_kind;
            kind_sync2 <= kind_sync1;

            fifo_r_en <= 0;

            if (request_sync2 != request_seen) begin
                request_seen <= request_sync2;

                if (kind_sync2) begin
                    // Status: bit 0 = empty, bit 1 = full.
                    response_data <= {6'b000000, fifo_full, fifo_empty};
                end else begin
                    // Capture the current FIFO head before advancing it.
                    if (!fifo_empty) begin
                        response_data <= fifo_rdata;
                        fifo_r_en <= 1;
                    end else begin
                        response_data <= 8'h00;
                    end
                end
            end
        end
    end

    assign LED = !fifo_empty;
    assign LED_en = 1'b1;
    assign clk_en = 1'b1;

endmodule
