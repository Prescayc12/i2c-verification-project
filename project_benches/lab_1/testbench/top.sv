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
tri  [NUM_I2C_BUSSES-1:0] sda;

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
initial begin : wb_monitoring
	bit [WB_ADDR_WIDTH-1:0] addr;
	bit [WB_DATA_WIDTH-1:0] data;
	bit we;
	
	forever begin
		@(posedge clk); // Wait for clock edge
		wb_bus.master_monitor(addr, data, we);
		if(we)
			$display("Time: %0t | WRITE | Addr: 0x%0h | Data: 0x%0h", $time, addr, data);
		else
			$display("Time: %0t | READ | Addr: 0x%0h | Data: 0x%0h", $time, addr, data);	
	end
end		

// ****************************************************************************
// Define the flow of the simulation
initial begin : test_flow
	bit [WB_DATA_WIDTH-1:0] data;

	// Wait for reset
	wait(rst == 1'b0);

	// Example 1: Enable core
	$display("\n Example 1: Enabling Core");
	wb_bus.master_write(2'h0, 8'h80); // Write 10000000 to CSR 

	// Example 3: Write 0x78 to slave 0x22 on Bus #5
	$display("\n Example 3: Write to Slave");
	
	// Setting bus to #5
	wb_bus.master_write(2'h1, 8'h00); // Write Bus ID to DPR
	wb_bus.master_write(2'h2, 8'b00000110); // Set Bus Command 
	do wb_bus.master_read(2'h2, data); while (data[7:4] == 0); // Wait for DON bit

	// Start Condition
	wb_bus.master_write(2'h2, 8'b00000100); // Send Start Command
	do wb_bus.master_read(2'h2, data); while (data[7:4] == 0);

	// Write Slave Address
	wb_bus.master_write(2'h1, 8'h44); // Slave addr 0x22 << 1 + write bit
	wb_bus.master_write(2'h2, 8'b00000001); // Write command
	do wb_bus.master_read(2'h2, data); while (data[7:4] == 0); 

	// Write data byte
	wb_bus.master_write(2'h1, 8'h78); // Data to write
	wb_bus.master_write(2'h2, 8'b00000001); // Write command
	do wb_bus.master_read(2'h2, data); while (data[7:4] == 0);
	
	// Stop condition
	wb_bus.master_write(2'h2, 8'b00000101); // Stop Command
	do wb_bus.master_read(2'h2, data); while (data[7:4] == 0); 

	$display("\n End of Test");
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


endmodule
