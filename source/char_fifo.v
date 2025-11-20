module char_fifo (
    // 写侧接口 (RX时钟域)
    input  wire        wr_clk,
    input  wire        wr_en,
    input  wire [7:0]  din,
    output wire        full,
    
    // 读侧接口 (TX时钟域)  
    input  wire        rd_clk,
    input  wire        rd_en,
    output wire [7:0]  dout,
    output wire        empty,
    
    // 异步复位
    input  wire        rst
);

// FIFO参数
parameter DATA_WIDTH = 8;
parameter FIFO_DEPTH = 1024;      // 1024字节深度
parameter ADDR_WIDTH = 10;       // log2(FIFO_DEPTH)

// FIFO存储器
reg [DATA_WIDTH-1:0] mem [0:FIFO_DEPTH-1];

// 写侧指针和逻辑 (wr_clk域)
reg [ADDR_WIDTH:0] wr_ptr = 0;  // 多1位用于满空判断

always @(posedge wr_clk or posedge rst) begin
    if (rst) begin
        wr_ptr <= 0;
    end else if (wr_en && !full) begin
        mem[wr_ptr[ADDR_WIDTH-1:0]] <= din;
        wr_ptr <= wr_ptr + 1;
    end
end

// 读侧指针和逻辑 (rd_clk域)
reg [ADDR_WIDTH:0] rd_ptr = 0;  // 多1位用于满空判断

always @(posedge rd_clk or posedge rst) begin
    if (rst) begin
        rd_ptr <= 0;
    end else if (rd_en && !empty) begin
        rd_ptr <= rd_ptr + 1;
    end
end

// 同步读指针到写时钟域（用于满判断）
reg [ADDR_WIDTH:0] rd_ptr_sync_wr0, rd_ptr_sync_wr1;

always @(posedge wr_clk or posedge rst) begin
    if (rst) begin
        rd_ptr_sync_wr0 <= 0;
        rd_ptr_sync_wr1 <= 0;
    end else begin
        rd_ptr_sync_wr0 <= rd_ptr;
        rd_ptr_sync_wr1 <= rd_ptr_sync_wr0;
    end
end

// 同步写指针到读时钟域（用于空判断）
reg [ADDR_WIDTH:0] wr_ptr_sync_rd0, wr_ptr_sync_rd1;

always @(posedge rd_clk or posedge rst) begin
    if (rst) begin
        wr_ptr_sync_rd0 <= 0;
        wr_ptr_sync_rd1 <= 0;
    end else begin
        wr_ptr_sync_rd0 <= wr_ptr;
        wr_ptr_sync_rd1 <= wr_ptr_sync_rd0;
    end
end

// 满空判断
// 满：写指针比读指针多一圈（最高位不同，其他位相同）
assign full = (wr_ptr[ADDR_WIDTH] != rd_ptr_sync_wr1[ADDR_WIDTH]) && 
              (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr_sync_wr1[ADDR_WIDTH-1:0]);

// 空：读写指针完全相等
assign empty = (wr_ptr_sync_rd1 == rd_ptr);

// 数据输出
assign dout = mem[rd_ptr[ADDR_WIDTH-1:0]];

endmodule