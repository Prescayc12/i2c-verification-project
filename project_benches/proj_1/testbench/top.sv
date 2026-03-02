`timescale 1ns / 10ps

module top();

parameter int WB_ADDR_WIDTH = 2;
parameter int WB_DATA_WIDTH = 8;
parameter int NUM_I2C_BUSSES = 1;

bit  clk;
bit  rst = 1'b1;
wire cyc;
wire stb;
wire we;
tri1 ack;
wire [WB_ADDR_WIDTH-1:0] adr;
wire [WB_DATA_WIDTH-1:0] dat_wr_o;
wire [WB_DATA_WIDTH-1:0] dat_rd_i;
wire irq;
tri  [NUM_I2C_BUSSES-1:0] scl;
triand  [NUM_I2C_BUSSES-1:0] sda;

// ****************************************************************************
// Clock generator
initial begin : clk_gen
	clk = 0 ;
	forever #5 clk = ~clk; 
end

// ****************************************************************************
// Reset generator
initial begin : rst_gen
	rst = 1'b1; 
	#113 rst = 1'b0;
end 

// ****************************************************************************
// Monitor Wishbone bus and display transfers in the transcript
bit wb_monitor_enable = 1; // Used to enable and disable wb_monitoring 
initial begin : wb_monitoring
  bit [WB_ADDR_WIDTH-1:0] addr;
  bit [WB_DATA_WIDTH-1:0] data;
  bit [WB_DATA_WIDTH-1:0] prev_data;
  bit [WB_ADDR_WIDTH-1:0] prev_addr; 
  bit we;

  wait(rst == 1'b0);

  prev_data = 8'hFF; // Initialize to invalid value
  prev_addr = 2'h3;  // Initialize to invalid address
  
  forever begin
    wb_bus.master_monitor(addr, data, we);
   
    // Only print if data or address changed
    if (we || (data != prev_data) || (addr != prev_addr)) begin
      if (wb_monitor_enable) begin
        if (we)
          $display("Time: %0t | WB MONITOR | WRITE | Addr: 0x%0h | Data: 0x%0h", $time, addr, data);
        else
          $display("Time: %0t | WB MONITOR | READ  | Addr: 0x%0h | Data: 0x%0h", $time, addr, data);
      end

      prev_data = data;
      prev_addr = addr;
    end
  end
end

// ****************************************************************************
// Monitor I2C bus and display transfers in the transcript
int monitor_enable = 1;
initial begin : monitor_i2c_bus
  bit [6:0] addr;
  bit op;
  bit [7:0] data;
  string fsm_state;
  string prev_fsm_state;

  wait(rst == 1'b0);
  
  prev_fsm_state = "IDLE";

  forever begin
    i2c_bus.monitor(fsm_state, addr, op, data);

    if (monitor_enable == 0) begin
      if (fsm_state != prev_fsm_state) begin
        if (prev_fsm_state == "IDLE" && fsm_state == "SLAVE_ADDR_CAPTURE")
          $display("Time: %0t | I2C MONITOR | START detected", $time);
        else if (prev_fsm_state == "SLAVE_ADDR_CAPTURE" && fsm_state == "SEND_ACK")
          $display("Time: %0t | I2C MONITOR | Address captured: 0x%0h | Op: %s", $time, addr, (op ? "READ" : "WRITE"));
        else if (prev_fsm_state == "SEND_ACK" && fsm_state == "MEMORY_ADDR_CAPTURE")
          $display("Time: %0t | I2C MONITOR | ACK sent, expecting memory address", $time);
        else if (prev_fsm_state == "SEND_ACK" && fsm_state == "RECEIVE_DATA")
          $display("Time: %0t | I2C MONITOR | ACK sent, expecting data", $time);
        else if (prev_fsm_state == "SEND_ACK" && fsm_state == "SEND_DATA")
          $display("Time: %0t | I2C MONITOR | ACK sent, sending data", $time);
        else if (prev_fsm_state == "MEMORY_ADDR_CAPTURE" && fsm_state == "SEND_ACK")
          $display("Time: %0t | I2C MONITOR | Memory address captured: 0x%0h", $time, i2c_bus.memory_address);
        else if (prev_fsm_state == "RECEIVE_DATA" && fsm_state == "SEND_ACK")
          $display("Time: %0t | I2C MONITOR | Data byte written: 0x%0h", $time, data);
        else if (prev_fsm_state == "SEND_DATA" && fsm_state == "RECEIVE_ACK")
          $display("Time: %0t | I2C MONITOR | Data byte sent: 0x%0h", $time, data);
        else if (prev_fsm_state == "RECEIVE_ACK" && fsm_state == "SEND_DATA")
          $display("Time: %0t | I2C MONITOR | Master ACK, sending next byte", $time);
        else if (prev_fsm_state == "RECEIVE_ACK" && fsm_state == "IDLE")
          $display("Time: %0t | I2C MONITOR | Master NAK, read complete", $time);
        else if (fsm_state == "IDLE")
          $display("Time: %0t | I2C MONITOR | STOP detected", $time);
        else
          $display("Time: %0t | I2C MONITOR | Error 1 detected", $time);
      end else begin
        if (fsm_state == "SLAVE_ADDR_CAPTURE")
          $display("Time: %0t | I2C MONITOR | Address bit %0d: %0b", $time, i2c_bus.bit_count - 1, i2c_bus.slave_address[7 - (i2c_bus.bit_count - 1)]);
        else if (fsm_state == "MEMORY_ADDR_CAPTURE")
          $display("Time: %0t | I2C MONITOR | Memory address bit %0d: %0b", $time, i2c_bus.bit_count - 1, i2c_bus.memory_address[7 - (i2c_bus.bit_count - 1)]);
        else if (fsm_state == "RECEIVE_DATA")
          $display("Time: %0t | I2C MONITOR | Data bit %0d: %0b", $time, i2c_bus.bit_count - 1, data[7 - (i2c_bus.bit_count - 1)]);
        else if (fsm_state == "SEND_DATA")
          $display("Time: %0t | I2C MONITOR | Data bit %0d: %0b", $time, i2c_bus.bit_count - 1, data[7 - (i2c_bus.bit_count - 1)]);
        else if (fsm_state == "SEND_ACK")
          ; // Do nothing
        else
          $display("Time: %0t | I2C MONITOR | Error 2 detected", $time);
      end

    end else if (monitor_enable == 1) begin
      if (fsm_state != prev_fsm_state) begin
        if (prev_fsm_state == "IDLE" && fsm_state == "SLAVE_ADDR_CAPTURE")
          $display("Time: %0t | I2C MONITOR | START detected", $time);
        else if (prev_fsm_state == "SLAVE_ADDR_CAPTURE" && fsm_state == "SEND_ACK")
          $display("Time: %0t | I2C MONITOR | Slave address captured: 0x%0h | Op: %s", $time, addr, (op ? "READ" : "WRITE"));
        else if (prev_fsm_state == "MEMORY_ADDR_CAPTURE" && fsm_state == "SEND_ACK")
          $display("Time: %0t | I2C MONITOR | Memory address captured: 0x%0h | Slave: 0x%0h", $time, 8'(i2c_bus.memory_address - 1), addr);
        else if (prev_fsm_state == "RECEIVE_DATA" && fsm_state == "SEND_ACK")
          $display("Time: %0t | I2C MONITOR | I2C_BUS WRITE Transfer: Addr=0x%0h | MemAddr=0x%0h | Data=0x%0h", $time, addr, 8'(i2c_bus.memory_address - 1), data);
        else if (prev_fsm_state == "SEND_DATA" && fsm_state == "RECEIVE_ACK")
          $display("Time: %0t | I2C MONITOR | I2C_BUS READ Transfer:  Addr=0x%0h | MemAddr=0x%0h | Data=0x%0h", $time, addr, 8'(i2c_bus.memory_address - 1), data);
        else if (fsm_state == "IDLE")
          $display("Time: %0t | I2C MONITOR | STOP detected", $time);
      end

    end else if (monitor_enable == 2) begin
      if (prev_fsm_state == "RECEIVE_DATA" && fsm_state == "SEND_ACK")
        $display("Time: %0t | I2C MONITOR | I2C_BUS WRITE Transfer: Addr=0x%0h | MemAddr=0x%0h | Data=0x%0h", $time, addr, 8'(i2c_bus.memory_address - 1), data);
      else if (prev_fsm_state == "SEND_DATA" && fsm_state == "RECEIVE_ACK")
        $display("Time: %0t | I2C MONITOR | I2C_BUS READ Transfer:  Addr=0x%0h | MemAddr=0x%0h | Data=0x%0h", $time, addr, 8'(i2c_bus.memory_address - 1), data);
    end

    prev_fsm_state = fsm_state;
  end
end

// ****************************************************************************
// I2C Slave Responder

bit disable_on_return = 0; // Allows for enabling and disabling of the slave device. 

initial begin : i2c_slave_responder
  bit op;
  bit [7:0] write_data;

  wait(rst == 1'b0);

  forever begin
    i2c_bus.wait_for_i2c_transfer(disable_on_return, op, write_data);  // Wait for and respond to I2C transactions
  end
end

// ****************************************************************************
// Reusable WB task
task wb_i2c_cmd(
  input bit [7:0] cmd,
  input bit [7:0] dpr_data,
  input bit use_dpr,
  output bit [7:0] status
);
  if (use_dpr)
    wb_bus.master_write(2'h1, dpr_data);
  
  wb_bus.master_write(2'h2, cmd);
  
  do begin
    wb_bus.master_read(2'h2, status);
  end while (status[7:4] == 0);

endtask
// ****************************************************************************
// Define the flow of the simulation
initial begin : test_flow
  bit [WB_DATA_WIDTH-1:0] data;
  bit [7:0] status;

  wait(rst == 1'b0);

    // Project required tests

  monitor_enable = 1; // Set monitor to basic output
  
  // Enable core
  wb_bus.master_write(2'h0, 8'h80);

  // Set bus 0
  wb_i2c_cmd(8'b00000110, 8'h00, 1, status);

  //=========================================================================================
  // ===== TEST 1: 32 Writes (values 0-31) to address 0x00 =====
  $display("\nTime: %0t | TEST BENCH | === Beginning Test 1: 32 Writes ===", $time);

  wb_i2c_cmd(8'b00000100, 8'h00, 0, status); // Start
  wb_i2c_cmd(8'b00000001, 8'h44, 1, status); // Slave addr 0x22 write
  wb_i2c_cmd(8'b00000001, 8'h00, 1, status); // Memory address 0x00

  for (int i = 0; i < 32; i++) begin
    wb_i2c_cmd(8'b00000001, i, 1, status);
    if (status[6]) $display("Time: %0t | TEST BENCH | WARNING: NAK on write %0d", $time, i);
  end

  wb_i2c_cmd(8'b00000101, 8'h00, 0, status); // Stop

  $display("Time: %0t | TEST BENCH | === Test 1 Complete ===", $time);
  
  //=========================================================================================
  // ===== TEST 2: 32 Reads (values 100-131) from address 0x00 =====
  // Note: Could use provide_read_data task to pre-load memory, however since our slave 
  // has persistent memory from Test 1, we will read back those values instead to verify.
  $display("\nTime: %0t | TEST BENCH | === Beginning Test 2: 32 Reads ===", $time);

  wb_i2c_cmd(8'b00000100, 8'h00, 0, status); // Start
  wb_i2c_cmd(8'b00000001, 8'h45, 1, status); // Slave addr 0x22 read
  wb_i2c_cmd(8'b00000001, 8'h00, 1, status); // Memory address 0x00

  for (int i = 0; i < 31; i++) begin
    wb_i2c_cmd(8'b00000010, 8'h00, 0, status); // Read with ACK
    wb_bus.master_read(2'h1, data);
    if (data != i) $display("Time: %0t | TEST BENCH | WARNING: Read mismatch at addr 0x%0h | Expected 0x%0h | Got 0x%0h", $time, i, i, data);
  end

  wb_i2c_cmd(8'b00000011, 8'h00, 0, status); // Last read with NAK
  wb_bus.master_read(2'h1, data);
  if (data != 31) $display("Time: %0t | TEST BENCH | WARNING: Read mismatch at addr 0x1f | Expected 0x1f | Got 0x%0h", $time, data);

  wb_i2c_cmd(8'b00000101, 8'h00, 0, status); // Stop

  $display("Time: %0t | TEST BENCH | === Test 2 Complete ===", $time);

  //=========================================================================================
  $display("\nTime: %0t | TEST BENCH | === Beginning Test 3: 64 Alternating Writes and Reads ===", $time);
  $display("\nTime: %0t | TEST BENCH | I2C monitor output decreased and Wishbone monitor output disabled for this test in an effort to reduce transcript clutter, they can be re-enabled in test-flow.", $time);

  // These are signals to change monitor display outputs, set monitor_enable to 1 for slave address and memory address output
  // I highly recommend you never set it to 0 for this test, as monitor_enable 0 is highly verbose
  // Set wb_monitor_enable = 0 if you want to see wishbone monitor output; however, it does flood transcript 
  monitor_enable = 2;
  wb_monitor_enable = 0;

  // Pre-load read data (values 63 down to 0 at addresses 0x40 up to 0x7F)
  for (int i = 0; i < 64; i++)
    i2c_bus.provide_read_data(8'h40 + 8'(i), 63 - i);

  wb_i2c_cmd(8'b00000100, 8'h00, 0, status); // Start
  wb_i2c_cmd(8'b00000001, 8'h44, 1, status); // Slave addr 0x22 write

  for (int i = 0; i < 64; i++) begin
    wb_i2c_cmd(8'b00000001, i,        1, status); // Memory address
    wb_i2c_cmd(8'b00000001, 64 + i,   1, status); // Write data (64-127)
    $display("Time: %0t | TEST BENCH | DUT WRITE | Addr: 0x%0h | Data: 0x%0h", $time, i, 64 + i);   // Less verbose display statement to replace wb_monitoring outputs

    wb_i2c_cmd(8'b00000100, 8'h00, 0, status);          // Repeated start
    wb_i2c_cmd(8'b00000001, 8'h45, 1, status);          // Slave addr 0x22 read
    wb_i2c_cmd(8'b00000001, 8'h40 + 8'(i), 1, status); // Memory address
    wb_i2c_cmd(8'b00000011, 8'h00, 0, status);          // Read with NAK
    wb_bus.master_read(2'h1, data);
    $display("Time: %0t | TEST BENCH | DUT READ  | Addr: 0x%0h | Data: 0x%0h (expected 0x%0h)", $time, 8'h40 + i, data, 63 - i);  // Less verbose display statement to replace wb_monitoring 
    if (data != 63 - i) $display("Time: %0t | TEST BENCH | WARNING: Read mismatch at addr 0x%0h | Expected 0x%0h | Got 0x%0h", $time, 8'h40 + i, 63 - i, data);

    if (i < 63) begin
      wb_i2c_cmd(8'b00000100, 8'h00, 0, status); // Repeated start for next write
      wb_i2c_cmd(8'b00000001, 8'h44, 1, status); // Slave addr 0x22 write
    end
  end

  wb_i2c_cmd(8'b00000101, 8'h00, 0, status); // Stop
  $display("Time: %0t | TEST BENCH | === Test 3 Complete ===", $time);
  $display("\nTime: %0t | TEST BENCH | End of Test", $time);
  #100 $finish;
end 

// ****************************************************************************
// Instantiate the Wishbone master Bus Functional Model
wb_if       #(
      .ADDR_WIDTH(WB_ADDR_WIDTH),
      .DATA_WIDTH(WB_DATA_WIDTH)
      )
wb_bus (
  // System sigals
  .clk_i(clk),
  .rst_i(rst),
  // Master signals
  .cyc_o(cyc),
  .stb_o(stb),
  .ack_i(ack),
  .adr_o(adr),
  .we_o(we),
  // Slave signals
  .cyc_i(),
  .stb_i(),
  .ack_o(),
  .adr_i(),
  .we_i(),
  // Shred signals
  .dat_o(dat_wr_o),
  .dat_i(dat_rd_i)
  );

// ****************************************************************************
// Instantiate the DUT - I2C Multi-Bus Controller
\work.iicmb_m_wb(str) #(.g_bus_num(NUM_I2C_BUSSES)) DUT
  (
    // ------------------------------------
    // -- Wishbone signals:
    .clk_i(clk),         // in    std_logic;                            -- Clock
    .rst_i(rst),         // in    std_logic;                            -- Synchronous reset (active high)
    // -------------
    .cyc_i(cyc),         // in    std_logic;                            -- Valid bus cycle indication
    .stb_i(stb),         // in    std_logic;                            -- Slave selection
    .ack_o(ack),         //   out std_logic;                            -- Acknowledge output
    .adr_i(adr),         // in    std_logic_vector(1 downto 0);         -- Low bits of Wishbone address
    .we_i(we),           // in    std_logic;                            -- Write enable
    .dat_i(dat_wr_o),    // in    std_logic_vector(7 downto 0);         -- Data input
    .dat_o(dat_rd_i),    //   out std_logic_vector(7 downto 0);         -- Data output
    // ------------------------------------
    // ------------------------------------
    // -- Interrupt request:
    .irq(irq),           //   out std_logic;                            -- Interrupt request
    // ------------------------------------
    // ------------------------------------
    // -- I2C interfaces:
    .scl_i(scl),         // in    std_logic_vector(0 to g_bus_num - 1); -- I2C Clock inputs
    .sda_i(sda),         // in    std_logic_vector(0 to g_bus_num - 1); -- I2C Data inputs
    .scl_o(scl),         //   out std_logic_vector(0 to g_bus_num - 1); -- I2C Clock outputs
    .sda_o(sda)          //   out std_logic_vector(0 to g_bus_num - 1)  -- I2C Data outputs
    // ------------------------------------
  );

// ****************************************************************************
// Instantiate the I2C Bus Functional Model
i2c_if i2c_bus(scl[0], sda[0]); 
endmodule