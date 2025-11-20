module clk_core (
    input  wire clk_in1,    // 100MHz输入
    output wire clk_out1,   // 100MHz输出
    output wire clk_out2,   // 100MHz输出
    input  wire reset,      // 复位
    output wire locked      // 总是锁定
);

// 因为这边实验要求的输入输出频率和相位都相同，可以直接连线！
assign clk_out1 = clk_in1;
assign clk_out2 = clk_in1; 
assign locked = ~reset;     // 复位时locked=0，否则locked=1

endmodule