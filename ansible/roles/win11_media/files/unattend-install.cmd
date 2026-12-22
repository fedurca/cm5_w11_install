@echo off
setlocal EnableDelayedExpansion
REM Unattended DISM install for Windows 11 ARM64. Passwords stay out of this file.
REM WinPE on this ISO has no PowerShell, and the install media is read-only.

set MEDIA=
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
  if exist %%D:\viostor\viostor.inf set MEDIA=%%D:
  if exist %%D:\VIRTIOARM.tag set MEDIA=%%D:
)
if not defined MEDIA (
  echo VirtIO driver media not found
  exit /b 1
)

set LOG=X:\unattend-install.log
echo unattend-install start
echo unattend-install start>"%LOG%"

drvload %MEDIA%\viostor\viostor.inf >>"%LOG%" 2>&1
drvload %MEDIA%\vioscsi\vioscsi.inf >>"%LOG%" 2>&1
drvload %MEDIA%\NetKVM\netkvm.inf >>"%LOG%" 2>&1

>X:\ld.txt echo list disk
diskpart /s X:\ld.txt > X:\ld.out
set DISK=
for /f "tokens=2,4" %%A in ('find "Disk" X:\ld.out') do (
  echo %%A %%B>>"%LOG%"
  if %%B GEQ 40 set DISK=%%A
)
if not defined DISK (
  echo install disk not found>>"%LOG%"
  exit /b 1
)
echo using disk !DISK!
echo using disk !DISK!>>"%LOG%"

set WIM=
if exist X:\sources\install.wim set WIM=X:\sources\install.wim
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
  if exist %%D:\sources\install.wim set WIM=%%D:\sources\install.wim
)
if not defined WIM (
  echo install.wim not found>>"%LOG%"
  exit /b 1
)

>X:\parts.txt echo select disk !DISK!
>>X:\parts.txt echo clean
>>X:\parts.txt echo convert gpt
>>X:\parts.txt echo create partition efi size=260
>>X:\parts.txt echo format quick fs=fat32 label=System
>>X:\parts.txt echo assign letter=S
>>X:\parts.txt echo create partition msr size=16
>>X:\parts.txt echo create partition primary
>>X:\parts.txt echo format quick fs=ntfs label=Windows
>>X:\parts.txt echo assign letter=W
diskpart /s X:\parts.txt >>"%LOG%" 2>&1

echo applying image
dism /Apply-Image /ImageFile:%WIM% /Index:2 /ApplyDir:W:\
if errorlevel 1 (
  echo dism apply failed>>"%LOG%"
  exit /b 1
)

dism /Image:W:\ /Add-Driver /Driver:%MEDIA%\viostor\viostor.inf >>"%LOG%" 2>&1
dism /Image:W:\ /Add-Driver /Driver:%MEDIA%\vioscsi\vioscsi.inf >>"%LOG%" 2>&1
dism /Image:W:\ /Add-Driver /Driver:%MEDIA%\NetKVM\netkvm.inf >>"%LOG%" 2>&1
bcdboot W:\Windows /s S: /f UEFI >>"%LOG%" 2>&1

mkdir W:\Windows\Panther\Unattend 2>nul
copy /Y %MEDIA%\oobe-unattend.xml W:\Windows\Panther\Unattend\unattend.xml >>"%LOG%" 2>&1
mkdir W:\Windows\Setup\Scripts 2>nul
copy /Y %MEDIA%\SetupComplete.cmd W:\Windows\Setup\Scripts\SetupComplete.cmd >>"%LOG%" 2>&1

reg load HKLM\OFFSOFT W:\Windows\System32\config\SOFTWARE >>"%LOG%" 2>&1
reg add HKLM\OFFSOFT\Microsoft\Windows\CurrentVersion\OOBE /v BypassNRO /t REG_DWORD /d 1 /f >>"%LOG%" 2>&1
reg unload HKLM\OFFSOFT >>"%LOG%" 2>&1

echo INSTALL_DONE>>"%LOG%"
wpeutil reboot
