# SPI Master–Slave Verification (SystemVerilog, UVM-Style)

## 📌 Overview
This project verifies a **12-bit SPI Master–Slave design** using a **SystemVerilog class-based, UVM-style testbench**.  
The testbench generates random 12-bit transfers, drives them through the SPI master, captures MOSI activity at the slave, and uses a scoreboard to check correctness.

---

## 📁 Structure
rtl/ → spi_master, spi_slave, top
tb/ → transaction, generator, driver, monitor, scoreboard, environment, spi_if, tb_top

---

## 🧪 Verification Flow
- **Generator:** Randomizes 12-bit input + `newd`, sends transactions to driver  
- **Driver:**  
  - Drives `newd`, loads `din`, triggers SPI frame  
  - Sends expected 12-bit value to scoreboard  
- **Monitor:**  
  - Waits for `cs = 0`, samples 12 MOSI bits on each `sclk`  
  - Sends reconstructed data to scoreboard  
- **Scoreboard:**  
  - Compares Driver-sent data vs Monitor-captured data  
  - Prints MATCH / MISMATCH  
- **Environment:** Connects components, synchronizes events (driver → scoreboard → generator), and runs the simulation

---

## ⭐ Features
- UVM-style modular verification (no UVM package required)  
- Randomized 12-bit SPI transfers  
- Full master–slave datapath verification  
- Bit-accurate MOSI sampling  
- Event-based synchronization  
- Self-checking scoreboard  

---

## 🚀 Future Improvements
- Add MISO support  
- Add multi-byte transfers  
- Add coverage & assertions (SVA)  