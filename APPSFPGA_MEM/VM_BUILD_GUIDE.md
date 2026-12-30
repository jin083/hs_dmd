# VirtualBox VM에서 DMD FPGA 빌드 가이드

## 1. 프로젝트 파일 VM으로 전송

### 방법 A: Git Clone (권장)
```bash
# VM 터미널에서
cd ~
git clone https://github.com/your-repo/hs_dmd.git
cd hs_dmd/APPSFPGA_MEM
```

### 방법 B: Shared Folder
1. VirtualBox → VM 설정 → 공유 폴더
2. `C:\Users\wlsgu\project\Git repos\hs_dmd` 추가
3. VM에서 마운트:
```bash
sudo mkdir -p /mnt/hs_dmd
sudo mount -t vboxsf hs_dmd /mnt/hs_dmd
cd /mnt/hs_dmd/APPSFPGA_MEM
```

### 방법 C: SCP/SFTP
```bash
# 호스트 Windows에서
scp -r "C:\Users\wlsgu\project\Git repos\hs_dmd" user@vm-ip:~/
```

## 2. ISE 환경 설정

```bash
# 환경 변수 설정
source /opt/Xilinx/14.7/ISE_DS/settings64.sh

# xst 확인
which xst
xst -h
```

## 3. 라이선스 설정

### WebPACK 라이선스 생성
1. https://www.xilinx.com/getlicense 접속
2. **Create New License** 클릭
3. **ISE WebPACK License** 선택
4. Host ID (MAC 주소) 입력:
```bash
ip link show eth0 | grep link/ether | awk '{print $2}'
```
5. 라이선스 다운로드

### 라이선스 설치
```bash
mkdir -p ~/.Xilinx
# 다운로드한 .lic 파일을 ~/.Xilinx/ 에 복사
export XILINXD_LICENSE_FILE=~/.Xilinx/Xilinx.lic
echo 'export XILINXD_LICENSE_FILE=~/.Xilinx/Xilinx.lic' >> ~/.bashrc
```

## 4. 빌드 실행

```bash
cd ~/hs_dmd/APPSFPGA_MEM
chmod +x build_fpga.sh

# 전체 빌드
./build_fpga.sh full

# 합성만
./build_fpga.sh synth

# 정리
./build_fpga.sh clean
```

## 5. 수동 빌드 (스크립트 없이)

```bash
source /opt/Xilinx/14.7/ISE_DS/settings64.sh
cd ~/hs_dmd/APPSFPGA_MEM

# 합성
xst -ifn appsfpga.xst -ofn appsfpga.syr

# 변환
ngdbuild -p xc5vlx50-1-ff1153 appsfpga.ngc appsfpga.ngd

# 매핑
map -p xc5vlx50-1-ff1153 -o appsfpga_map.ncd appsfpga.ngd appsfpga.pcf

# 배치/배선
par -w appsfpga_map.ncd appsfpga.ncd appsfpga.pcf

# 타이밍 분석
trce -v 3 appsfpga.ncd appsfpga.pcf -o appsfpga.twr

# 비트스트림 생성
bitgen -w appsfpga.ncd appsfpga.bit
```

## 6. 출력 파일

| 파일 | 설명 |
|------|------|
| `appsfpga.bit` | FPGA 비트스트림 |
| `appsfpga.twr` | 타이밍 분석 리포트 |
| `appsfpga.syr` | 합성 리포트 |

## 문제 해결

### "xst: command not found"
```bash
source /opt/Xilinx/14.7/ISE_DS/settings64.sh
```

### "License not found"
```bash
export XILINXD_LICENSE_FILE=/path/to/Xilinx.lic
```

### 타이밍 실패
- `appsfpga.twr` 파일 확인
- PLL 설정 점검: `PLL_400.vhd`, `PLL_mem_150.vhd`
