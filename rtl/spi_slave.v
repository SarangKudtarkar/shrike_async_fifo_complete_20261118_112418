module spi_slave (
    input wire sclk,
    input wire cs_n,
    input wire mosi,
    input wire rst_n,
    input wire [7:0] tx_data,
    output wire miso,
    output reg [7:0] rx_data,
    output reg rx_valid
);

    reg [7:0] rx_shift;
    reg [7:0] tx_latch;
    reg [2:0] rx_count;
    reg [2:0] tx_count;

    // Capture the response before the first SPI clock edge.
    always @(negedge cs_n or negedge rst_n) begin
        if (!rst_n)
            tx_latch <= 8'h00;
        else
            tx_latch <= tx_data;
    end

    // SPI mode 0: change the output bit on falling clock edges.
    // The master samples MISO on rising edges.
    always @(negedge sclk or posedge cs_n or negedge rst_n) begin
        if (!rst_n)
            tx_count <= 0;
        else if (cs_n)
            tx_count <= 0;
        else
            tx_count <= tx_count + 1'b1;
    end

    assign miso = tx_latch[7 - tx_count];

    // Receive MOSI on rising edges.
    always @(posedge sclk or posedge cs_n or negedge rst_n) begin
        if (!rst_n) begin
            rx_shift <= 0;
            rx_count <= 0;
            rx_data <= 0;
            rx_valid <= 0;
        end else if (cs_n) begin
            rx_shift <= 0;
            rx_count <= 0;
            rx_valid <= 0;
        end else begin
            rx_shift <= {rx_shift[6:0], mosi};

            if (rx_count == 3'd7) begin
                rx_data <= {rx_shift[6:0], mosi};
                rx_count <= 0;
                rx_valid <= 1;
            end else begin
                rx_count <= rx_count + 1'b1;
                rx_valid <= 0;
            end
        end
    end

endmodule
