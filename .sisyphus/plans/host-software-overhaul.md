# Host Software Overhaul (pyusb backend, no DLL)

## TL;DR
Replace the Windows-only `D4100_usb.dll` (Cypress CyAPI) with a Python-native `pyusb` backend that works on Windows + Ubuntu, keeps the existing high-level Python API stable, and adds host-side wrappers for the new FPGA registers (pattern switch / sequencer / timing / trigger mux). Since no device is currently available, verification is via mock USB + unit tests, plus optional integration smoke tests that auto-skip when hardware is not detected.

## Context
- FPGA side is already complete and merged (Load2, USB pattern switch, sequencer, timing controller, trigger mux).
- Host side currently relies on `ctypes -> D4100_usb.dll -> CyAPI (Windows-only)`.
- `dlpc410/dmd_ctrl/usb_test.py` already demonstrates pyusb can see the device.

## Goals (Must Have)
- Remove the DLL requirement for host control (no `D4100_usb.dll`, no CyAPI dependency).
- Cross-platform host control: Windows + Ubuntu.
- Keep public Python API stable (existing `DDC4100Controller` / `dlp7000_ctrl` usage should not require call-site changes where feasible).
- Implement low-level USB ops via `pyusb`:
  - Register read/write (vendor request `0xBA`, 16-bit data)
  - Bulk data writes (EP2 OUT, 512B aligned)
  - Bulk data reads (EP6 IN, gated by vendor request `0xB3`)
  - FPGA programming flow (vendor request `0xBB` + EP8 OUT + verify `0xBC`) as an optional capability
- Add host wrappers for FPGA feature registers:
  - 0x29 USB pattern switch
  - 0x2A-0x2E sequencer
  - 0x2F, 0x35-0x37 timing controller
  - 0x33-0x34 trigger mux
  - 0x16 bit 8 Load2 enable
- Provide Load2 behavior guidance + a script to measure/estimate pattern rate when hardware is available.

## Non-Goals (Guardrails)
- No FPGA RTL changes.
- No new USB protocol features beyond the already-known requests/endpoints.
- No refactors unrelated to replacing the transport layer (avoid broad cleanup).
- No performance optimization beyond correctness and basic buffering (real-time not required).
- No macOS support in this phase.

## Critical Constraints / Risks
- Windows requires a libusb-compatible driver binding (typically WinUSB via Zadig). This changes the device driver association and may affect any existing Cypress/TI tooling on that machine.
- WSL USB access is not assumed; if used, it requires USB passthrough (e.g., usbipd). Primary Linux target is native Ubuntu.
- Without a device, functional verification relies on a protocol-faithful mock and unit tests that validate USB request formatting and chunking.

## Sources Of Truth
- USB protocol: `D4100-GUI-v2.0/D4100_dll/D4100_usb.cpp`
- Register map (authoritative FPGA decode): `APPSFPGA_MEM/src/rtl/control_registers.vhd`
- Register documentation: `docs/REGISTER_MAP.md`

## USB Protocol Summary (to implement)
- Device IDs: VID `0x0451`, PID `0xAF33`
- Endpoints (expected):
  - EP2 OUT: `0x02` bulk (image/config data), 512B alignment
  - EP6 IN: `0x86` bulk (readback)
  - EP8 OUT: `0x08` bulk (FPGA programming)

- Control transfers:
  - Register write: `bmRequestType=0x40`, `bRequest=0xBA`, `wValue=reg_addr`, `wIndex=0`, `data=[hi, lo]`
  - Register read: `bmRequestType=0xC0`, `bRequest=0xBA`, `wValue=reg_addr`, `wIndex=0`, `len=2`
  - Enable reads (before bulk read): `bmRequestType=0x40`, `bRequest=0xB3`
  - FPGA program start: `bmRequestType=0x40`, `bRequest=0xBB`
  - FPGA program verify: `bmRequestType=0xC0`, `bRequest=0xBC` (expect success code per C++ reference)

## FPGA Feature Registers (host wrappers)
- 0x16 CONTROL_2:
  - bit 7 = LOAD4_EN
  - bit 8 = LOAD2_EN
- 0x29 USB_PAT_SWITCH: `[15:1]=next_pattern_id`, `[0]=usb_switch_trigger (PULSE)`
- 0x2A SEQ_CONTROL: `[0]=seq_enable`, `[1]=one_shot`, `[2]=reset_index (PULSE)`
- 0x2B SEQ_LENGTH
- 0x2C SEQ_WRITE_ADDR
- 0x2D SEQ_WRITE_DATA (writing pulses seq_wr_en)
- 0x2E SEQ_STATUS (RO)
- 0x2F TIMING_CONTROL: `[0]=timing_enable`, `[1]=auto_trigger`
- 0x35 TIMING_WRITE_ADDR
- 0x36 TIMING_DATA_LO
- 0x37 TIMING_DATA_HI (writing pulses timing_wr_en)
- 0x33 TRIGGER_CONTROL: `[1:0]=source_sel`, `[2]=enable`, `[3]=reset_counter (PULSE)`
- 0x34 TRIGGER_STATUS (RO)

## Execution Strategy

### Wave 0 (Prereqs / Ground Truth)
1. Confirm current Python call surface that must remain stable
   - Inventory which DLL-exported functions are used by `dlpc410/dmd_ctrl/dlpc7000_class.py`.
2. Confirm the register addresses in `APPSFPGA_MEM/src/rtl/control_registers.vhd` match `docs/REGISTER_MAP.md` for 0x29-0x37.

Acceptance criteria:
- A short note (in this plan or a follow-up doc) listing the exact Python entrypoints currently used by higher layers.
- Confirmed register addresses and pulse semantics (reset_index/seq_wr_en/timing_wr_en/reset_counter).

### Wave 1 (New pyusb Transport Layer)
Create a new backend module (recommended path):
- `dlpc410/dmd_ctrl/usb_backend_pyu.py`

Responsibilities:
- Device discovery/open/close, keep handle open across calls.
- `register_write(addr: int, value: int)`
- `register_read(addr: int) -> int`
- `bulk_write_ep2(data: bytes)` with 512-byte padding
- `bulk_read_ep6(nbytes: int) -> bytes` gated by vendor `0xB3`
- Optional: `program_fpga(bitstream_bytes: bytes)` matching the C++ bit-reversal + 0xBB/EP8/0xBC flow

Acceptance criteria:
- Unit tests verify correct ctrl_transfer parameters for read/write.
- Unit tests verify bulk write chunking/padding to 512 bytes.
- Backend raises clear exceptions on device-not-found, USB timeout, short read/write.

### Wave 2 (Integrate Backend into Existing Controllers)
Modify `dlpc410/dmd_ctrl/dlpc7000_class.py` to use the pyusb backend instead of ctypes+DLL.

Rules:
- Preserve existing public class/method names where possible.
- Isolate the backend swap behind a small interface layer (so future backends are possible).
- Avoid sweeping refactors.

Acceptance criteria:
- Importing and instantiating the controller works without attempting to load the DLL.
- A hardware-detection path exists:
  - If device not present, a user-facing error explains how to install driver/permissions.

### Wave 3 (Add New Register Wrapper Methods)
Add explicit, documented Python methods for:
- USB pattern switch (0x29)
- Sequencer setup/program/status (0x2A-0x2E)
- Timing table programming (0x2F, 0x35-0x37)
- Trigger mux control/status (0x33-0x34)
- Load2 enable/disable (0x16 bit 8)

Acceptance criteria:
- Unit tests validate the exact register writes for each wrapper method.
- Wrapper methods use the authoritative addresses listed above.

### Wave 4 (Testing Without Hardware)
Implement a mock layer that can be used by unit tests:
- A `MockUsbDevice` with `ctrl_transfer(...)` behavior and endpoint read/write stubs.
- Assert that higher-level methods send the correct USB requests in the correct order.

Add optional integration smoke tests:
- A script that runs only when VID/PID is detected and prints:
  - endpoints discovered
  - a register read/write echo test using register `0x02` (ECHO)

Acceptance criteria:
- Unit test suite runs on Windows and Ubuntu without hardware.
- Smoke test auto-skips cleanly when no device is found.

### Wave 5 (Load2 Pattern Rate Analysis + Script)
Deliverables:
- A short doc note clarifying Load2 tradeoffs (capacity vs speed) based on FPGA implementation.
- A script that, when hardware is available, can:
  - enable/disable Load2 (0x16 bit 8)
  - run a repeatable trigger loop and measure effective pattern switching rate (best-effort measurement)

Acceptance criteria:
- Script runs and provides deterministic logging without hanging when device is absent.

## Verification Checklist
- Static:
  - No `ctypes` dependency on `D4100_usb.dll` remains in the runtime path.
  - All new register wrappers match `APPSFPGA_MEM/src/rtl/control_registers.vhd` decode.
- Tests:
  - Unit tests cover: reg R/W formatting, padding/chunking, error cases.
  - Smoke test: endpoint enumeration + ECHO register round-trip (when device present).

## Notes For Windows/Linux Setup (Operator-Run)
- Windows: bind WinUSB to the device interface (commonly via Zadig) so libusb/pyusb can access it.
- Linux: add udev rule to allow non-root access to VID/PID `0451:af33`.

## Suggested Commit Strategy (only when user asks)
- 1: `feat(usb): add pyusb backend for D4100 protocol`
- 2: `refactor(host): switch controller transport from DLL to pyusb`
- 3: `feat(host): add wrappers for sequencer/timing/trigger registers`
- 4: `test(host): add mock usb and unit tests`
- 5: `tools(host): add optional hardware smoke test + Load2 rate script`
