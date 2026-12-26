# CRC16 Accelerator on AXI4-Lite

A CRC16-CCITT (0x1021, init 0xFFFF) hardware accelerator in Verilog, connected to the [uBee](https://github.com/GSTL-ITU/uBee) RISC-V soft core and compared with software CRC.

**All results come from simulation (Vivado 2023.2 xsim, Artix-7, 100 MHz). Not tested on a board.**

![Block design](docs/block_design.png)

## Results (1024-byte packet)

| Method | Net cycles | Speedup vs. table |
|---|---|---|
| Software, bit by bit | 146,425 | 0.17× |
| Software, lookup table | 25,616 | 1× |
| Hardware, 1 byte per write | 16,408 | 1.6× |
| Hardware, 4 bytes per write | 4,128 | 6.2× |
| Hardware, 4 bytes, loop unrolled ×4 | **2,790** | **9.2×** |

- 97 LUTs and 75 FFs after implementation. The module meets timing at 100 MHz.
- All 70 CRC results match the Python reference.
- AXI waiting takes 46% of the cycles in the fastest method.

![Cycles](docs/cycles.png)

## Run

Standalone test, no processor needed (Icarus Verilog):

```
iverilog -g2012 -o crc.vvp rtl/crc16_axi.v tb/tb_crc16_axi.sv && vvp crc.vvp
```

Print the benchmark table from the saved Vivado log:

```
python3 sw/parse_log.py results/vivado_xsim.log sw/crc_bench_tests.txt
```

To repeat the full benchmark, add `crc16_axi` to a uBee block design at `0x60010000`, load `sw/imem.hex` and `sw/dmem.hex`, and run `tb/tb_crc_bench.sv`.

## Notes

Course project, EHB326E Embedded Systems, Istanbul Technical University. The uBee core is not included. Developed with AI assistance.
