@echo off
REM Install and start OpenSSH Server on Windows 11 ARM64.
REM Extract OpenSSH-ARM64.zip to C:\OpenSSH before running this script.
REM Do not put passwords or private keys in this file.

if not exist C:\OpenSSH\OpenSSH-ARM64\install-sshd.ps1 (
  echo Extract OpenSSH-ARM64.zip to C:\OpenSSH first.
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File C:\OpenSSH\OpenSSH-ARM64\install-sshd.ps1
powershell -NoProfile -Command Set-Service sshd -StartupType Automatic
net start sshd
powershell -NoProfile -Command "if (-not (Get-NetFirewallRule -Name sshd -ErrorAction SilentlyContinue)) { New-NetFirewallRule -Name sshd -DisplayName sshd -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow | Out-Null }"

if "%~1"=="" (
  echo Usage: enable-ssh.cmd path\to\authorized_keys
  echo sshd is installed. Re-run with your public key file to enable key login.
  exit /b 0
)

if not exist C:\ProgramData\ssh mkdir C:\ProgramData\ssh
copy /Y "%~1" C:\ProgramData\ssh\administrators_authorized_keys
icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant SYSTEM:F
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant Administrators:F
net stop sshd
net start sshd
echo SSH key login is enabled.
