@echo off
REM Runs as SYSTEM after Windows setup. No passwords belong in this file.
set LOG=C:\Windows\Temp\setupcomplete.log
echo SetupComplete start>>"%LOG%"

set MEDIA=
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
  if exist %%D:\OpenSSH-ARM64.zip set MEDIA=%%D:
)
if not defined MEDIA (
  echo OpenSSH media not found>>"%LOG%"
  exit /b 1
)

if not exist C:\OpenSSH mkdir C:\OpenSSH
powershell -NoProfile -Command "Expand-Archive -Force '%MEDIA%\OpenSSH-ARM64.zip' 'C:\OpenSSH'" >>"%LOG%" 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -File C:\OpenSSH\OpenSSH-ARM64\install-sshd.ps1 >>"%LOG%" 2>&1
powershell -NoProfile -Command "Set-Service sshd -StartupType Automatic; Start-Service sshd" >>"%LOG%" 2>&1
powershell -NoProfile -Command "if (-not (Get-NetFirewallRule -Name sshd -ErrorAction SilentlyContinue)) { New-NetFirewallRule -Name sshd -DisplayName sshd -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow | Out-Null }" >>"%LOG%" 2>&1

if not exist C:\ProgramData\ssh mkdir C:\ProgramData\ssh
copy /Y "%MEDIA%\authorized_keys" C:\ProgramData\ssh\administrators_authorized_keys >>"%LOG%" 2>&1
icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r >>"%LOG%" 2>&1
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant SYSTEM:F >>"%LOG%" 2>&1
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant Administrators:F >>"%LOG%" 2>&1
net stop sshd >>"%LOG%" 2>&1
net start sshd >>"%LOG%" 2>&1
echo SetupComplete done>>"%LOG%"
