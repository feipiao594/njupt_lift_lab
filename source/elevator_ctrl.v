module elevator_ctrl (
    input wire clk,
    input wire rst_n,
    input wire rxEn,
    input wire [31:0] floor_req_flat,  // 8 × 4bit 合并输入
    output reg [31:0] bt_data32,
    output reg [7:0] led_floor
);

  // 参数定义
  localparam CLK_FREQ = 100_000_000;  // 100MHz
  localparam MOVE_TIME = 1;  // 每层移动1秒
  localparam STOP_TIME = 3;  // 停3秒
  localparam MOVE_COUNT = MOVE_TIME * CLK_FREQ;
  localparam STOP_COUNT = STOP_TIME * CLK_FREQ;

  // 状态定义
  localparam IDLE = 3'd0;
  localparam UP = 3'd1;
  localparam DN = 3'd2;
  localparam STOP = 3'd3;

  // 状态变量
  reg [2:0] state, prev_state;

  // 将floor_req_flat 拆成数组
  wire [3:0] floor_req[7:0];
  assign floor_req[0] = floor_req_flat[31:28];
  assign floor_req[1] = floor_req_flat[27:24];
  assign floor_req[2] = floor_req_flat[23:20];
  assign floor_req[3] = floor_req_flat[19:16];
  assign floor_req[4] = floor_req_flat[15:12];
  assign floor_req[5] = floor_req_flat[11:8];
  assign floor_req[6] = floor_req_flat[7:4];
  assign floor_req[7] = floor_req_flat[3:0];

  // 电梯运行寄存器
  reg [2:0] curr_floor;  // 当前楼层(0~7)
  reg [31:0] counter;  // 时间计数器
  // 可修改请求缓存 -> 缓存请求楼层信息可用于输出LCD
  reg [3:0] req_array[7:0];
  // 遍历变量寄存器
  reg [3:0] i;
  // 查找最高层、最低层请求寄存器
  reg [2:0] highest_req, lowest_req;
  // 停靠标志寄存器
  reg stop_here;
  // 电梯人数寄存器
  reg [3:0] people_count;
  // 空载最近请求楼层寄存器
  reg [2:0] nearest_floor;
  reg found;

  // LED显示当前楼层
  always @(*) begin
    led_floor = 8'b0;
    led_floor[curr_floor] = 1'b1;
    bt_data32 = {req_array[0], req_array[1], req_array[2], req_array[3], req_array[4],
                 req_array[5], req_array[6], req_array[7]};
  end

  always @(posedge clk) begin
    if (!rst_n) begin
      for (i = 0; i < 8; i = i + 1) req_array[i] <= 4'b0000;
    end else if (rxEn) begin
      // 同步更新请求状态
      for (i = 0; i < 8; i = i + 1) begin
        if (floor_req[i][3]) begin
          // 如果该层楼还没有有效请求，才允许写入新请求
          if (!req_array[i][3]) begin
            // 去自己楼层无效请求 → 清除
            if (floor_req[i][2:0] == i) req_array[i] <= 4'b0000;
            else begin 
                req_array[i] <= floor_req[i];
            end
            //  如果该楼层有有效请求看情况写入新请求
          end else begin
            //向上请求替换法则(上改上)
            if (req_array[i][2:0] > i && floor_req[i][2:0] > i) begin
              // 如果是正在下行直接替换上行请求
              if (state == DN || state == IDLE) req_array[i] <= floor_req[i];
              else
              // 电梯向上或停止仍在目的点下方 → 允许更新向上请求
              if (curr_floor < floor_req[i][2:0])
                req_array[i] <= floor_req[i];
              //向下请求替换法则（下改下）
            end else if (req_array[i][2:0] < i && floor_req[i][2:0] < i) begin
              // 如果是正在上行直接替换下行请求(下改下)
              if (state == UP || state == IDLE) req_array[i] <= floor_req[i];
              else
              // 电梯向下或停止仍在目的点上方 → 允许更新向下请求
              if (curr_floor > floor_req[i][2:0])
                req_array[i] <= floor_req[i];
            end
          end
        end
      end
    end
    if (!rst_n) begin
      people_count = 0;
      highest_req  = 0;
      lowest_req   = 7;
      state <= IDLE;
      prev_state = state;
      curr_floor = 0;
      counter    = 0;
      nearest_floor = 0;
    end else begin
      case (state)
        IDLE: begin
          if (|{req_array[0][3], req_array[1][3], req_array[2][3],
                 req_array[3][3], req_array[4][3], req_array[5][3],
                 req_array[6][3], req_array[7][3]}) begin
            for (i = 0; i < 8; i = i + 1) begin
              if (req_array[i][3]) begin
                if (req_array[i][2:0] > highest_req) highest_req = req_array[i][2:0];
                if (req_array[i][2:0] < lowest_req) lowest_req = req_array[i][2:0];
              end
            end
            if (req_array[0][3]) begin
              if (counter < STOP_COUNT) counter <= counter + 1;
              else begin
                counter <= 0;
                people_count = people_count + 1;
                if (highest_req > curr_floor) begin
                  prev_state = state;
                  state <= UP;
                end
              end
            end else begin
              prev_state = state;
              state <= UP;
            end
          end
        end

        UP: begin
          if (counter < MOVE_COUNT) counter <= counter + 1;
          else begin
            counter <= 0;
            stop_here = 0;
            if (curr_floor < 7) curr_floor = curr_floor + 1;
            // 非空载运行
            if (people_count > 0) begin
              // 先下
              for (i = 0; i < 8; i = i + 1) begin
                if (i < curr_floor && req_array[i][3]) begin
                  // 当前楼层是目标楼层
                  if (req_array[i][2:0] == curr_floor) begin
                    req_array[i] <= 4'b0000;  // 清除请求
                    people_count = people_count - 1;
                    stop_here = 1;
                  end
                end
              end
              // 后上 上行接客条件：请求发起楼层 == 当前楼层，且目标楼层 > 当前楼层
              if (req_array[curr_floor][3] && req_array[curr_floor][2:0] > curr_floor) begin
                people_count = people_count + 1;
                stop_here = 1;
              end
              // 空载运行
            end else begin
              // 请求发起楼层 == 当前楼层，且目标楼层 > 当前楼层直接上
              if (req_array[curr_floor][3] && req_array[curr_floor][2:0] > curr_floor) begin
                people_count = people_count + 1;
                stop_here = 1;
              end else if(req_array[curr_floor][3] && req_array[curr_floor][2:0] < curr_floor) begin
                // 向上查看是否还有其他请求
                found = 0;
                for (i = 1; i < 8; i = i + 1) begin
                  if (i > curr_floor && req_array[i][3] && !found) begin
                    found = 1'b1;
                  end
                end
                // 如果上方还有请求 → 暂不接
                if (found) begin
                  stop_here = 0;
                end  // 如果上方没有请求 → 可以接下行请求
                    else begin
                  people_count = people_count + 1;
                  stop_here = 1'b1;
                end
              end
            end
            if (stop_here) begin
              prev_state = state;
              state <= STOP;
            end
          end
        end

        DN: begin
          if (counter < MOVE_COUNT) counter <= counter + 1;
          else begin
            counter <= 0;
            stop_here = 0;
            if (curr_floor > 0) curr_floor = curr_floor - 1;
            // 非空载运行
            if (people_count > 0) begin
              // 先下
              for (i = 1; i < 8; i = i + 1) begin
                if (i > curr_floor && req_array[i][3]) begin
                  // 当前楼层是目标楼层
                  if (req_array[i][2:0] == curr_floor) begin
                    req_array[i] <= 4'b0000;  // 清除请求
                    people_count = people_count - 1;
                    stop_here = 1;
                  end
                end
              end
              // 后上 下行接客条件：请求发起楼层 == 当前楼层，且目标楼层 < 当前楼层
              if (req_array[curr_floor][3] && req_array[curr_floor][2:0] < curr_floor) begin
                people_count = people_count + 1;
                stop_here = 1;
              end
              // 空载运行 
            end else begin
              // 如果本层有请求优先处理
              if (req_array[curr_floor][3]) begin
                if (req_array[curr_floor][2:0] < curr_floor) begin
                  people_count = people_count + 1;
                  stop_here = 1;
                end else if (req_array[curr_floor][2:0] > curr_floor) begin
                  // 向下查看是否还有其他请求
                  found = 0;
                  for (i = 0; i < 8; i = i + 1) begin
                    if (i < curr_floor && !found && req_array[i][3]) begin
                      found = 1'b1;
                    end
                  end
                  // 如果下方还有请求 → 暂不接
                  if (found) begin
                    stop_here = 0;
                  end  // 如果下方没有请求 → 可以接上行请求
                      else begin
                    people_count = people_count + 1;
                    stop_here = 1'b1;
                  end
                end
              // 本层没有请求 不会进入STOP状态，那么只可能UP或者DN，UP的情况只有可能是下方都没有请求而上方有请求
              end else begin
                // 向下查看是否还有其他请求
                  found = 0;
                  for (i = 0; i < 8; i = i + 1) begin
                    if (i < curr_floor && !found && req_array[i][3]) begin
                      found = 1'b1;
                    end
                  end
                  // 如果下方没有请求 → 如果上层有请求直接转向上
                  if (!found) begin
                    for (i = 1; i < 8; i = i + 1) begin
                      if (i > curr_floor && req_array[i][3] && !found) begin
                        found = 1'b1;
                      end
                    end
                    if (found) begin
                      prev_state = state;
                      state <= UP;
                    end
                  end
              end
            end
            if (curr_floor == 0) stop_here = 1;
            if (stop_here) begin
              prev_state = state;
              state <= STOP;
            end
          end
        end

        STOP: begin
          if (counter < STOP_COUNT && prev_state != STOP) counter <= counter + 1;
          else begin
            counter <= 0;
            highest_req = 0;
            lowest_req  = 7;
            for (i = 0; i < 8; i = i + 1) begin
              if (req_array[i][3]) begin
                if (req_array[i][2:0] > highest_req) highest_req = req_array[i][2:0];
                if (req_array[i][2:0] < lowest_req) lowest_req = req_array[i][2:0];
              end
            end
            //非空载不用接客受highest_req和lowest_req引导
            if (people_count > 0) begin
              if (prev_state == DN) begin
                if (lowest_req < curr_floor) begin
                  prev_state = state;
                  state <= DN;
                end else if (highest_req > curr_floor) begin
                  prev_state = state;
                  state <= UP;
                end else begin
                  prev_state = state;
                  state <= STOP;
                end
              end else begin
                if (highest_req > curr_floor) begin
                  prev_state = state;
                  state <= UP;
                end else if (lowest_req < curr_floor) begin
                  prev_state = state;
                  state <= DN;
                end else begin
                  prev_state = state;
                  state <= STOP;
                end
              end
              //空载
            end else begin
              nearest_floor = 0;
              found = 0;
              // 先向上找最近的请求
              for (i = 0; i < 8; i = i + 1) begin
                if (i >= curr_floor && !found && req_array[i][3]) begin
                  nearest_floor = i;
                  found = 1'b1;
                end
              end
              // 如果上方没有，再向下找
              if (!found) begin
                for (i = 0; i < 8; i = i + 1) begin
                  if (i < curr_floor && !found && req_array[i][3]) begin
                    nearest_floor = i;
                    found = 1'b1;
                  end
                end
              end
              //空载且有请求则去最近的请求发出层接客
              if (found) begin
                if (nearest_floor > curr_floor) begin
                  prev_state = state;
                  state <= UP;
                end else if (nearest_floor < curr_floor) begin
                  prev_state = state;
                  state <= DN;
                end else begin
                  people_count = people_count + 1;
                  prev_state   = state;
                  state <= STOP;
                end
                //空载并且无请求自动往下返回一层
              end else if (!found && curr_floor != 0) begin
                prev_state = state;
                state <= DN;
                //空载并且无请求且位于一层则停在一层
              end else begin
                prev_state = state;
                state <= STOP;
              end
            end
          end
        end
      endcase
    end
  end

endmodule
