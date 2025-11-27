`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////


//////////////////////////////
////////transaction///////////
//////////////////////////////
class transaction;
    rand bit newd;
    rand bit [11:0] din;
    bit cs;
    bit mosi;
    
    function void display(input string tag);
        $display("[%0s]: data_new=%0d | din=%0d | cs=%0d | mosi=%0d", tag, newd, din, cs, mosi);
    endfunction
    
    function transaction copy();
        copy = new();
        copy.newd = this.newd;
        copy.din = this.din;
        copy.cs = this.cs;
        copy.mosi = this.mosi;
    endfunction
endclass





//////////////////////////////
////////generator/////////// 
//////////////////////////////
class generator;
    transaction t;
    mailbox #(transaction) mbx;
    event done;                     //event to mark completion of all transcations
    event drvnext;                  //event to mark that driver has completed applying all stimulus to dut
    event sconext;                   //event to mark scoreboard completed comparison
    int count = 0;                  //number of transactions
    
    function new(mailbox #(transaction) mbx);
        this.mbx = mbx;
        t = new();
    endfunction
    
    task run();
        repeat(count) begin
            assert(t.randomize) else $error("[GEN]: Randomization failed");
            mbx.put(t.copy);
            t.display("GEN");
            @(drvnext);                 //wait for driver to finish
            @(sconext);                 //wait for scoreboard to finish
        end
        ->done;                         //all stimulus done
    endtask
endclass





//////////////////////////////
////////driver////////////////
//////////////////////////////
class driver;
    transaction t;
    mailbox #(transaction) mbx;
    mailbox #(bit [11:0]) mbxds;            //driver -> scoreboard (can be used in generator as well)
    event drvnext;
    virtual spi_interface sif;
    
    bit[11:0] din;
    
    function new(mailbox #(bit [11:0]) mbxds, mailbox #(transaction) mbx);
        this.mbx = mbx;
        this.mbxds = mbxds;
    endfunction
    
    task reset();
        sif.rst <= 1'b1;
        sif.cs <= 1'b1;
        sif.newd <= 1'b0;
        sif.din <= 1'b0;
        sif.mosi <= 1'b0;
        repeat(10)@(posedge sif.clk);
        sif.rst <= 1'b0;
        repeat(5)@(posedge sif.clk);
        $display("[DRV]: reset done");
        $display("----------------------------");
    endtask
    
    task run();
        forever begin
            mbx.get(t);
            @(posedge sif.sclk);            //use sclk
            sif.newd <= 1'b1;
            sif.din <= t.din;
            mbxds.put(t.din);              //send data to scoreboard
            @(posedge sif.sclk);
            sif.newd <= 1'b0;
            wait(sif.cs == 1'b1);
            $display("[DRV]: data sent to DAC: %0d", t.din);
            ->drvnext;
        end
    endtask  
endclass





//////////////////////////////
///////monitor///////////
//////////////////////////////
class monitor;
    transaction t;
    virtual spi_interface sif;
    mailbox #(bit [11:0]) mbxms;            //monitor -> scoreboard
    bit [11:0] srx;
 
    function new(mailbox #(bit [11:0]) mbxdms);
        this.mbxms = mbxms;
    endfunction  
    
    task run();
        forever begin
            @(posedge sif.sclk);
            wait(sif.cs == 1'b0);           //start of transaction
            @(posedge sif.sclk);
            
            for(int i=0; i<12; i++)
                begin
                    @(posedge sif.sclk);
                    srx[i] = sif.mosi;
                end
                
            wait(sif.cs == 1'b1);
            $display("[MON]: data sent = %0d", srx);
            mbxms.put(srx);
        end
    endtask 
endclass





//////////////////////////////
///////scoreboard/////////////
//////////////////////////////
class scoreboard;
  mailbox #(bit [11:0]) mbxds, mbxms;
  bit [11:0] ds; // Data from driver
  bit [11:0] ms; // Data from monitor
  event sconext;
 
  // Constructor
  function new(mailbox #(bit [11:0]) mbxds, mailbox #(bit [11:0]) mbxms);
    this.mbxds = mbxds;
    this.mbxms = mbxms;
  endfunction
 
  // Task to compare data from driver and monitor
  task run();
    forever begin
      mbxds.get(ds);
      mbxms.get(ms);
      $display("[SCO] : DRV : %0d MON : %0d", ds, ms);
 
      if (ds == ms)
        $display("[SCO] : DATA MATCHED");
      else
        $display("[SCO] : DATA MISMATCHED");
 
      $display("-----------------------------------------");
      ->sconext;
    end
  endtask
endclass





//////////////////////////////
///////environment////////////
//////////////////////////////
class environment;
 
    generator gen;
    driver drv;
    monitor mon;
    scoreboard sco;
 
    event nextgd; // gen -> drv
    event nextgs; // gen -> sco
 
    mailbox #(transaction) mbxgd; // gen - drv
    mailbox #(bit [11:0]) mbxds; // drv - mon
    mailbox #(bit [11:0]) mbxms; // mon - sco
 
    virtual spi_interface sif;
 
  // Constructor
  function new(virtual spi_interface sif);
    mbxgd = new();
    mbxms = new();
    mbxds = new();
    gen = new(mbxgd);
    drv = new(mbxds, mbxgd);
 
    mon = new(mbxms);
    sco = new(mbxds, mbxms);
 
    this.sif = sif;
    drv.sif = this.sif;
    mon.sif = this.sif;
 
    gen.sconext = nextgs;
    sco.sconext = nextgs;
 
    gen.drvnext = nextgd;
    drv.drvnext = nextgd;
  endfunction
 
  // Task to perform pre-test actions
  task pre_test();
    drv.reset();
  endtask
 
  // Task to run the test
  task test();
  fork
    gen.run();
    drv.run();
    mon.run();
    sco.run();
  join_any
  endtask
 
  // Task to perform post-test actions
  task post_test();
    wait(gen.done.triggered);
    $finish();
  endtask
 
  // Task to start the test environment
  task run();
    pre_test();
    test();
    post_test();
  endtask
endclass






//////////////////////////////
//////////tb top/////////////
//////////////////////////////
module tb;
 
  spi_interface sif();
  spi_design dut(sif.clk, sif.newd, sif.rst, sif.din, sif.sclk, sif.cs, sif.mosi);
 
  initial begin
    sif.clk <= 0;
  end
 
  always #10 sif.clk <= ~sif.clk;
 
  environment env;
 
  initial begin
    env = new(sif);
    env.gen.count = 20;
    env.run();
  end
endmodule

