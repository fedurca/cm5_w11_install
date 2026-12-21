# Windows 11 ARM on Raspberry Pi CM5

Replicable procedure for installing Windows 11 ARM64 in a libvirt/KVM guest on a Raspberry Pi Compute Module 5, then enabling SSH key login.

The GitHub repository is public. Passwords, private keys, and `.env` stay on the local machine only.

## What you get

- Windows 11 Pro ARM64 guest named `win11`
- Local administrator account `root`
- OpenSSH Server with public-key login
- Guest disk and firmware on the CM5 host

## Requirements

- CM5 host reachable over SSH, for example `ssh cm5`
- libvirt/KVM, UEFI firmware (AAVMF), and a Windows 11 ARM64 ISO
- VirtIO ARM64 drivers (`viostor`, `vioscsi`, `NetKVM`)
- A local `.env` file with the guest admin password
- Your SSH public key, typically `~/.ssh/id_ed25519.pub`

Copy the example env file and set a 12-character password:

```bash
cp .env.example .env
chmod 600 .env
```

`.env` is gitignored. Do not commit it.

## Host layout used here

| Item | Path or value |
| --- | --- |
| Guest name | `win11` |
| Disk | `/var/lib/libvirt/images/USB_SSD/win11.qcow2` |
| Windows ISO | Windows 11 ARM64 Czech ISO |
| Driver USB image | FAT32 image with `viostor`, `vioscsi`, `NetKVM`, `parts.txt`, `install.cmd` |
| Guest NAT address | `192.168.122.114` on libvirt network `default` |
| Admin user | `root` |

Windows Setup does not see virtio-blk or virtio-scsi CD-ROMs until the ARM64 storage drivers are loaded. The working path is the original ISO plus a partitioned FAT32 driver USB.

## Install Windows

1. Create the guest with UEFI, TPM, virtio disk, virtio network, USB keyboard/tablet, and VNC.
2. Attach the Windows ISO and the driver USB.
3. Boot the ISO. In WinPE, load the storage drivers from the USB:

```bat
drvload C:\vioscsi\vioscsi.inf
drvload C:\viostor\viostor.inf
drvload C:\NetKVM\netkvm.inf
```

4. Partition the virtio disk and apply Windows 11 Pro with the helper scripts:

```bat
diskpart /s C:\parts.txt
C:\install.cmd
```

`scripts/parts.txt` creates the EFI, MSR, and Windows partitions. `scripts/install.cmd` applies image index 2, injects the VirtIO drivers, and writes UEFI boot files.

5. Boot from the virtio disk and finish first boot. If Setup stops on the graphical drive screen, continue from the WinPE command prompt instead of the GUI.

## Create the local admin account

During OOBE, open an elevated prompt with Shift+F10. Load the password from the local `.env` file and create the account:

```bat
net user root <password-from-.env> /add
net localgroup Administrators root /add
```

Do not put the password in this repository, in screenshots you publish, or in shell history you commit.

## Enable SSH and install your key

Windows 11 ARM64 may not have OpenSSH Server installed, and the optional capability download can stall during OOBE. The reliable method is the official Win32-OpenSSH ARM64 package.

1. Download `OpenSSH-ARM64.zip` from [PowerShell/Win32-OpenSSH releases](https://github.com/PowerShell/Win32-OpenSSH/releases).
2. Extract it on the guest to `C:\OpenSSH`.
3. Install and start the service:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File C:\OpenSSH\OpenSSH-ARM64\install-sshd.ps1
powershell -NoProfile -Command Set-Service sshd -StartupType Automatic
net start sshd
powershell -NoProfile -Command New-NetFirewallRule -Name sshd -DisplayName sshd -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow
```

4. For the administrator account, install the public key into `C:\ProgramData\ssh\administrators_authorized_keys`.
5. Restrict the file ACL to `SYSTEM` and `Administrators` only:

```bat
icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant SYSTEM:F
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant Administrators:F
net stop sshd
net start sshd
```

`sshd_config` must keep:

```
PubkeyAuthentication yes
Match Group administrators
       AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys
```

## Connect

The guest currently uses libvirt NAT, so SSH from another machine goes through the CM5 host:

```bash
ssh -J cm5 -i ~/.ssh/id_ed25519 root@192.168.122.114
```

A successful login returns the guest hostname and `desktop-...\root`.

## Finish OOBE

If Setup is still on the OOBE screens after the local admin exists, mark OOBE complete and reboot:

```bat
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE" /v SkipMachineOOBE /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE" /v SkipUserOOBE /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE" /v LaunchUserOOBE /t REG_DWORD /d 0 /f
shutdown /r /t 0
```

After reboot, confirm the desktop is available and that key-based SSH still works.

## Files

- `scripts/parts.txt` — disk layout for the offline install
- `scripts/install.cmd` — apply Windows, inject VirtIO drivers, write boot files
- `.env.example` — local password template
- `.gitignore` — keeps `.env`, disk images, and ISOs out of git
