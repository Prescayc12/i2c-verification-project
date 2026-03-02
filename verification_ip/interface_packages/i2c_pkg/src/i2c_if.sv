interface i2c_if (
  inout triand scl,
  inout triand sda
);

  // SDA driver control
  logic sda_out = 1'b0;
  logic sda_oe = 1'b0;
  
  // Drive sda when enabled
  assign sda = sda_oe ? sda_out : 1'bz;

  // Slave FSM state type
  typedef enum {
    IDLE,
    SLAVE_ADDR_CAPTURE,
    MEMORY_ADDR_CAPTURE,
    RECEIVE_DATA,
    SEND_DATA,
    SEND_ACK,
    RECEIVE_ACK
  } state_t;

  // Variable List 
  // These are outside of the initial block so that the task can access them 
  
  state_t state = IDLE;        // FSM State
  state_t prev_state = IDLE;   // Previous FSM state 
  byte slave_address;   // Slave Address 
  byte memory_address;  // Memory Address for use within slave 
  int bit_count = 0;           // Multi Use bit count variable, use for capturing data, addresses, ACK timing, etc
  byte slave_memory [0:255];   // Actual Slave memory
  bit slave_ack_enable = 0;    // Used by wait_for_i2c_transfer to enable or disable the slave 

  // The following are used to minimize data transfer size between testbench and interface for validation 

  byte dut_written_data;       // Data written to the slave by the DUT
  byte dut_read_data;          // Data read from the slave by the DUT
 
  // FSM runs continuously
  initial begin : i2c_slave_fsm
    static bit prev_scl = 1'b1;                // Previous scl value
    static bit prev_sda = 1'b1;                // Previous sda value
    static bit start_seen = 0;                 // Flag to check if start occurs before stop is detected
    
    forever begin // Loop slave fsm function 
      @(scl, sda);
      
      // Always check for stop signal regardless of what state we are in 
      if (start_seen && sda == 1'b1 && scl == 1'b1 && prev_sda == 1'b0) begin
        start_seen = 0;
        state = IDLE;
      end

      case (state)
        
        // IDLE just checks for a start or repeated start signal and always goes to slave address capture
        IDLE: begin

          if (prev_sda == 1'b1 && sda == 1'b0 && scl == 1'b1) begin
            bit_count = 0;
            start_seen = 1;
            prev_state = IDLE; 
            state = SLAVE_ADDR_CAPTURE;
          end
        end
        
        // For this project slave address capture is mostly just procedural since we don't have multiple slaves, in a future implementation, you could theoretically simulate different
        // Slave behaviors depending on what slave address is sent 
        SLAVE_ADDR_CAPTURE: begin

          if (prev_scl == 1'b0 && scl == 1'b1) begin
            slave_address[7 - bit_count] = sda;
            bit_count++;
    
            if (bit_count == 8) begin
              bit_count = 0;
              prev_state = SLAVE_ADDR_CAPTURE;
              state = SEND_ACK;
            end
          end
        end
        
        // This is to capture the position in memory we are going to read or write from, I used the behavior defined in example 4 & 5, that the slave acts as an i2c memory device. 
        MEMORY_ADDR_CAPTURE: begin

          if (prev_sda == 1'b1 && sda == 1'b0 && scl == 1'b1) begin
            bit_count = 0;
            prev_state = MEMORY_ADDR_CAPTURE;
            state = SLAVE_ADDR_CAPTURE;

          end else if (prev_scl == 1'b0 && scl == 1'b1) begin
            memory_address[7 - bit_count] = sda;
            bit_count++;
    
            if (bit_count == 8) begin
              bit_count = 0;
              prev_state = MEMORY_ADDR_CAPTURE;
              state = SEND_ACK;
            end
          end
        end
        
        // This just simply captures the data and copys it to the slaves internal memory 
        RECEIVE_DATA: begin

          if (prev_sda == 1'b1 && sda == 1'b0 && scl == 1'b1) begin
            bit_count = 0;
            prev_state = RECEIVE_DATA;
            state = SLAVE_ADDR_CAPTURE;

          end else if (prev_scl == 1'b0 && scl == 1'b1) begin
            dut_written_data[7 - bit_count] = sda;
            bit_count++;

            if (bit_count == 8) begin
              slave_memory[memory_address] = dut_written_data;
              memory_address++;
              bit_count = 0;
              prev_state = RECEIVE_DATA;
              state = SEND_ACK;
            end
          end
        end
        
        // This sends data to the DUT on scl positive edges by driving sda on scl negative edges, the timing here is a little weird, I just inspected the waveform to figure out
        // when to start driving data and when to stop. sda_oe actually gets set to 0 in recieve_ack because the dut is one cycle behind on capturing data 
        SEND_DATA: begin

          if (prev_sda == 1'b1 && sda == 1'b0 && scl == 1'b1) begin
            bit_count = 0;
            sda_oe = 1'b0;
            prev_state = SEND_DATA;
            state = SLAVE_ADDR_CAPTURE;
          
          end else if ((prev_scl == 1'b1 && scl == 1'b0) || (bit_count == 10 && scl == 1'b0)) begin
            if (bit_count == 10) bit_count = 0; 
            if (bit_count == 0) begin
              dut_read_data = slave_memory[memory_address];
            end
 
            sda_out = dut_read_data[7 - bit_count];
            sda_oe = 1'b1;
            bit_count++;

            if (bit_count == 8) begin
              memory_address++;
              //sda_oe = 1'b0;
              bit_count = 0;
              prev_state = SEND_DATA;
              state = RECEIVE_ACK;
            end
          end
        end
        
        // This sends an acknowledgement after slave address capture, memory address capture, or a write, also uses a case statement to help determine what the next state is
        // Sort of a crossroads in the state machine 
        SEND_ACK: begin
          if (bit_count == 0 && prev_scl == 1'b1 && scl == 1'b0) begin
            if (slave_ack_enable) begin
              sda_out = 1'b0;
              sda_oe = 1'b1; 
            end
            bit_count = 1;
 
          end else if (bit_count == 1 && prev_scl == 1'b0 && scl == 1'b1) begin
            // ACK being sampled by master
            bit_count = 2;
   
          end else if (bit_count == 2 && prev_scl == 1'b1 && scl == 1'b0) begin
            sda_oe = 1'b0;
            bit_count = 0;
 
            //$display("Time: %0t | SEND_ACK | bit_count=%0d | prev_state=%s | state=%s", $time, bit_count, prev_state.name(), state.name());
            case (prev_state)
              SLAVE_ADDR_CAPTURE: state = MEMORY_ADDR_CAPTURE;
              MEMORY_ADDR_CAPTURE: begin
                if (slave_address[0] == 1'b0)
                  state = RECEIVE_DATA;
                else begin
                  bit_count = 10;
                  state = SEND_DATA;
                end
              end
              RECEIVE_DATA: state = RECEIVE_DATA;
            endcase
            prev_state = SEND_ACK;
          end
        end
        
        // This is for receving an ack after writing data, timing here is also a little odd, I just made sure to check the wave form and have it sync up with what I saw there
        // rather than trying to reason out the timing based on the spec, sda_oe also gets set to 0 here to have it set slightly later so that DUT can properly capture all sent data
        // From the previous state. 
        RECEIVE_ACK: begin
          if (prev_scl == 1'b1 && scl == 1'b0) begin
            sda_oe = 1'b0;
          end else if (prev_scl == 1'b0 && scl == 1'b1) begin
            if (bit_count == 0) begin
              bit_count = 1;
            end else begin
              // $display("Time: %0t | RECEIVE_ACK | sda=%b", $time, sda);
              bit_count = 0;
              if (sda == 1'b0) begin
                prev_state = RECEIVE_ACK;
                state = SEND_DATA;
              end else begin
                prev_state = RECEIVE_ACK;
                state = IDLE;
              end
            end
          end
        end
        
      endcase
 
      // Update previous values
      prev_scl = scl;
      prev_sda = sda;
      
      // Update current_state string for monitor
    end
  end

  //******************************************************************
  // Task: wait_for_i2c_transfer
  // Waits for a complete I2C transaction and returns the data
  // I decided to keep most of the logic for the slave outside of this task
  // because otherwise I ran into issues where when this task returned the slave couldn't respond to commands, creating race conditions
  // To keep the useability of this task as a slave enable though, I used the disable_on_return bit as a toggle to tell the interface
  // Whether or not to send ACKs, which from the DUT pov, essentially acts like enabling or disabling the slave. 
  // This task also returns after every single read or write transaction and could be used for data validation without the monitor if you wanted to avoid too much transcript writing
  //******************************************************************
  task wait_for_i2c_transfer(
    input bit disable_on_return,
    output bit [7:0] op,
    output bit [7:0] data
  );
    if (!slave_ack_enable) slave_ack_enable = 1;

    wait(state == SEND_ACK || state == RECEIVE_ACK);
  
    op = slave_address[0];

    if (op == 1'b0)
      data = dut_written_data;
    else
      data = dut_read_data;

    if (disable_on_return) slave_ack_enable = 0;

    wait(state != SEND_ACK && state != RECEIVE_ACK);

  endtask

  //******************************************************************
  // Task: monitor
  // Returns on state changes or bit updates for real-time monitoring
  // This task returns on state changes and bit updates to send back as much data about what is happening between the DUT and the "slave" as possible
  // Another approach here could be to simply send back sda and scl, but I thought it would be better to simply tie this into the fsm function, and send back the fsm state
  // to make interpolation of what's occuring easier 
  //******************************************************************
  task monitor(
    output string fsm_state,
    output bit [6:0] addr,
    output bit op,
    output bit [7:0] data
  );
    state_t prev_fsm_state;
    int prev_bit_count;

    prev_fsm_state = state;
    prev_bit_count = bit_count;
 
    wait(state != prev_fsm_state || bit_count != prev_bit_count);

    fsm_state = state.name();
    addr = slave_address[7:1];
    op = slave_address[0];
    if (op == 1'b0)
      data = dut_written_data;
    else
      data = dut_read_data;

  endtask

  //******************************************************************
  // Task: provide_read_data
  // Pre-loads memory with data for read operations
  //******************************************************************
  task provide_read_data(
    input bit [7:0] address,
    input bit [7:0] data
  );
    slave_memory[address] = data;
  endtask

endinterface