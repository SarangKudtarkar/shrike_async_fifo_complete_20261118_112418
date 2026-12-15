module async_fifo (
    input wire wclk,
    input wire rclk,
    input wire rst_n,
    input wire w_en,
    input wire [7:0] wdata,
    input wire r_en,
    output wire [7:0] rdata,
    output reg full,
    output reg empty
);

    reg [7:0] mem [0:7];

    reg [3:0] wbin;
    reg [3:0] wgray;
    reg [3:0] rbin;
    reg [3:0] rgray;

    reg [3:0] rgray_w1, rgray_w2;
    reg [3:0] wgray_r1, wgray_r2;

    wire winc = w_en && !full;
    wire rinc = r_en && !empty;

    wire [3:0] wbin_next = wbin + winc;
    wire [3:0] rbin_next = rbin + rinc;

    wire [3:0] wgray_next = (wbin_next >> 1) ^ wbin_next;
    wire [3:0] rgray_next = (rbin_next >> 1) ^ rbin_next;

    always @(posedge wclk or negedge rst_n) begin
        if (!rst_n) begin
            rgray_w1 <= 0;
            rgray_w2 <= 0;
        end else begin
            rgray_w1 <= rgray;
            rgray_w2 <= rgray_w1;
        end
    end

    always @(posedge rclk or negedge rst_n) begin
        if (!rst_n) begin
            wgray_r1 <= 0;
            wgray_r2 <= 0;
        end else begin
            wgray_r1 <= wgray;
            wgray_r2 <= wgray_r1;
        end
    end

    always @(posedge wclk or negedge rst_n) begin
        if (!rst_n) begin
            wbin <= 0;
            wgray <= 0;
            full <= 0;
        end else begin
            if (winc) begin
                mem[wbin[2:0]] <= wdata;
                wbin <= wbin_next;
                wgray <= wgray_next;
            end

            full <= (wgray_next ==
                     {~rgray_w2[3:2], rgray_w2[1:0]});
        end
    end

    always @(posedge rclk or negedge rst_n) begin
        if (!rst_n) begin
            rbin <= 0;
            rgray <= 0;
            empty <= 1;
        end else begin
            if (rinc) begin
                rbin <= rbin_next;
                rgray <= rgray_next;
            end

            empty <= (rgray_next == wgray_r2);
        end
    end

    assign rdata = mem[rbin[2:0]];

endmodule
