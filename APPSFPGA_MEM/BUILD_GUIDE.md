# DMD FPGA Synthesis Guide

## Overview

This document describes how to synthesize the DMD FPGA design for Xilinx Virtex-5 LX50 using ISE 14.7 in WSL2.

## Prerequisites

- Windows 11 with WSL2 Ubuntu installed
- Xilinx account (for ISE download)
- ~10GB disk space

## Installation

### Step 1: Download ISE 14.7

1. Go to: https://www.xilinx.com/support/download/index.html/content/xilinx/en/downloadNav/vivado-design-tools/archive-ise.html
2. Select **ISE Design Suite 14.7**
3. Download the **Linux** version: `Xilinx_ISE_DS_Lin_14.7_1015_1.tar`
4. Save to: `C:\Users\wlsgu\Downloads\`

### Step 2: Install ISE in WSL2

Open PowerShell and run:

```powershell
wsl -d Ubuntu
```

Then in WSL:

```bash
cd "/mnt/c/Users/wlsgu/project/Git repos/hs_dmd/APPSFPGA_MEM"
./install_ise.sh /mnt/c/Users/wlsgu/Downloads/Xilinx_ISE_DS_Lin_14.7_1015_1.tar
```

Installation takes 15-30 minutes.

### Step 3: Generate License

1. Go to: https://www.xilinx.com/getlicense
2. Generate a **ISE WebPACK** license (free)
3. Download the license file (.lic)
4. Copy to WSL: 
   ```bash
   cp /mnt/c/Users/wlsgu/Downloads/Xilinx.lic ~/.Xilinx/
   ```

5. Set license environment:
   ```bash
   echo 'export XILINXD_LICENSE_FILE=~/.Xilinx/Xilinx.lic' >> ~/.bashrc
   ```

## Usage

### From Windows (Recommended)

Double-click `build_fpga.bat` or run in CMD:

```cmd
build_fpga.bat full
```

### From WSL

```bash
# Source ISE environment
source /opt/Xilinx/14.7/ISE_DS/settings64.sh

# Run build
cd "/mnt/c/Users/wlsgu/project/Git repos/hs_dmd/APPSFPGA_MEM"
./build_fpga.sh full
```

### Build Modes

| Mode | Command | Description |
|------|---------|-------------|
| Full | `./build_fpga.sh full` | Complete synthesis flow |
| Synth Only | `./build_fpga.sh synth` | XST synthesis only |
| Clean | `./build_fpga.sh clean` | Remove build artifacts |

## Build Flow

```
VHDL/Verilog Sources
        ↓
    [XST] Synthesis → appsfpga.ngc
        ↓
[NGDBuild] Translate → appsfpga.ngd
        ↓
     [MAP] Mapping → appsfpga_map.ncd
        ↓
     [PAR] Place & Route → appsfpga.ncd
        ↓
   [TRCE] Timing Analysis → appsfpga.twr
        ↓
  [BITGEN] Bitstream → appsfpga.bit
```

## Output Files

| File | Description |
|------|-------------|
| `appsfpga.bit` | FPGA bitstream (program to device) |
| `appsfpga.twr` | Timing analysis report |
| `appsfpga.syr` | Synthesis report |

## Troubleshooting

### "ISE environment not found"

```bash
source /opt/Xilinx/14.7/ISE_DS/settings64.sh
```

### "License not found"

```bash
export XILINXD_LICENSE_FILE=/path/to/Xilinx.lic
```

### "Cannot find xst"

ISE is not in PATH. Source the settings file:
```bash
source /opt/Xilinx/14.7/ISE_DS/settings64.sh
```

### Timing failures

Check `appsfpga.twr` for timing violations. May need to:
1. Adjust clock constraints in UCF files
2. Enable higher optimization levels in `appsfpga.xst`

## FPGA Device Info

| Property | Value |
|----------|-------|
| Device | Xilinx Virtex-5 LX50 |
| Package | FF1153 |
| Speed Grade | -1 |
| LUTs | 28,800 |
| BRAM | 48 |
| DCM | 6 |

## Files

```
APPSFPGA_MEM/
├── build_fpga.sh      # Main build script
├── build_fpga.bat     # Windows launcher
├── install_ise.sh     # ISE installation script
├── appsfpga.xst       # XST synthesis settings
├── appsfpga.prj       # Source file list
├── src/rtl/           # VHDL/Verilog sources
├── ipcore_dir/        # Xilinx IP cores
└── *.ucf              # Constraint files
```
