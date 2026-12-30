# Draft: Host Software Overhaul (D4100-GUI-v2.0 + dlpc410 + Cross-Platform)

## Requirements (confirmed)
- 요청 1: D4100-GUI-v2.0을 64비트 환경에서 컴파일 가능하게 변경 (이미 직접 컴파일하여 실기기에서 확인함)
- 요청 2: D4100-GUI-v2.0과 dlpc410 합치기 — DLL 없는 환경 또는 input 비트로만 작동 가능한 방향
- 요청 3: Windows + Linux 크로스플랫폼 지원 (Cypress USB 대체/확장)
- 요청 4: 새 FPGA 메모리 관련 API 함수 추가 (패턴 시퀀서, 타이밍 컨트롤러, 트리거 Mux 등)
- 요청 5: Load4 pattern rate 향상 메커니즘 확인 → Load2에서도 pattern rate 향상 가능한지

## Research Findings

### D4100-GUI-v2.0 C++ DLL Analysis
- **Source files**: D4100_usb.cpp (942줄) + FirmwareLoader/loader.cpp (151줄) — 2파일뿐
- **Build**: Visual Studio 2013 .sln, Win32 platform only
- **Cypress dependency**: CyAPI.lib (32-bit) AND CyAPI_64.lib (64-bit) — **이미 64비트 라이브러리 존재!**
- **All exported functions**: extern "C" + __declspec(dllexport) — 40+ functions
- **USB protocol**: 
  - 레지스터 R/W: vendor request 0xBA (control endpoint)
  - FPGA 프로그래밍: vendor request 0xBB (bulk endpoint pipe 1)
  - 데이터 전송: bulk endpoint (512byte 정렬)
  - 펌웨어 업로드: ANCHOR_LOAD_INTERNAL (0xA0), ANCHOR_LOAD_EXTERNAL (0xA3)
- **32-bit 관련**: `short`, `UCHAR`, `LONG` 사용 — Windows에서 LONG은 64비트에서도 32비트이므로 변경 불필요
- **치명적 패턴**: 모든 함수가 open→use→close 패턴 (매 호출마다 USB 디바이스 재연결)

### dlpc410 Python Wrapper Analysis
- **Architecture**: Python ctypes → D4100_usb.dll → CyAPI → USB → FX2 → FPGA
- **DLL functions used**: ~40개 (SetBlkMd, GetBlkMd, LoadData, LoadControl, etc.)
- **Higher-level logic**: 모든 DMD operation logic (block/global load, Load4, image processing)은 Python에 있음
- **DLL은 단순 USB 래퍼**: register read/write + bulk transfer만 수행

### Cross-Platform Feasibility
- CyAPI.h = Windows-only (Cypress/Infineon proprietary)
- USB protocol = standard USB vendor requests + bulk transfers
- **libusb**: 완벽한 대체 가능 — vendor request, bulk transfer, FX2 firmware upload 모두 지원
- **pyusb**: Python-only 솔루션으로 libusb 래핑 — ctypes+DLL 완전 대체 가능
- FX2 firmware loading은 표준 메커니즘 (ANCHOR_LOAD 0xA0/0xA3)

### Load4/Load2 Pattern Rate
- **Load4 confirmed**: 23k → 48k patterns/sec (from docs/image.png)
- **Mechanism**: 4개 행에 같은 데이터 → 1/4 row loads 필요 → array loaded time 감소
- **Load2**: FPGA에 이미 구현됨 (control_registers.vhd register 0x16 bit 8 = load2_enable)
- **Load2 pattern rate prediction**: ~2x normal (약 35-40k patterns/sec 예상) — 확인 필요

### New FPGA Registers (Host API 미지원)
FPGA에 추가된 레지스터 (host에서 RegisterWrite/RegisterRead로 접근 가능하지만 wrapper 함수 없음):
- 0x29: USB_PATTERN_SWITCH — 패턴 스위칭
- 0x2A: SEQ_CONTROL — 시퀀서 제어
- 0x2B: SEQ_LENGTH — 시퀀스 길이
- 0x2C: SEQ_WR_ADDR — 시퀀스 쓰기 주소
- 0x2D: SEQ_WR_DATA — 시퀀스 쓰기 데이터
- 0x2E: SEQ_STATUS — 시퀀스 상태 (읽기 전용)
- 0x2F: TIMING_CONTROL — 타이밍 제어
- 0x30: TIMING_WR_ADDR — 타이밍 쓰기 주소
- 0x31: TIMING_WR_LO — 타이밍 하위 16비트
- 0x32: TIMING_WR_HI — 타이밍 상위 16비트
- 0x33: TRIGGER_MUX — 트리거 멀티플렉서
- 0x34: TRIGGER_COUNT — 트리거 카운터 (읽기 전용)

## Technical Decisions
- (pending) 64-bit 컴파일 방식: vcxproj x64 platform 추가
- (pending) DLL 통합 방향: pyusb 기반 Python-native vs libusb 기반 C 라이브러리
- (pending) 크로스플랫폼 전략: DLL 유지 vs Python-only vs C shared library

## Open Questions
1. 요청 1과 2의 우선순위/관계: DLL 합치기(2)가 성공하면 64비트 컴파일(1)이 불필요?
2. 크로스플랫폼(3)에서 Linux만? macOS도?
3. pyusb로 완전 대체 시 performance 우려 (Python overhead)?
4. 기존 실험 workflow에서 어떤 함수들을 주로 사용하는지?
5. Load2 pattern rate: 이론적 분석만? 실험 검증도 필요?
6. 테스트: 실제 디바이스 없이 어떻게 검증?

## Scope Boundaries
- INCLUDE: D4100-GUI-v2.0 빌드 수정, dlpc410 Python 래퍼 확장, 크로스플랫폼 USB 백엔드, 새 API 함수
- EXCLUDE: FPGA RTL 수정 (이미 완료), DMD optical alignment, raw_results 분석
