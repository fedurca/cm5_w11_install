# Windows 11 ARM na Raspberry Pi CM5

Replikovatelný postup instalace Windows 11 ARM64 do libvirt/KVM guestu na Raspberry Pi Compute Module 5 a zapnutí SSH s přihlášením klíčem.

Repozitář je veřejný. Heslo, privátní klíče a `.env` zůstávají jen lokálně.

## Výsledek

- Windows 11 Pro ARM64 v guestu `win11`
- Lokální administrátor `root`
- OpenSSH Server s přihlášením veřejným klíčem
- Disk a firmware guestu na hostiteli CM5

Ověřené přihlášení po instalaci:

```bash
ssh -J cm5 -i ~/.ssh/id_ed25519 root@192.168.122.114
```

## Požadavky

- CM5 dostupný přes SSH, například `ssh cm5`
- libvirt/KVM, QEMU aarch64 a UEFI firmware AAVMF
- ISO Windows 11 ARM64
- `virtio-win.iso` s ARM64 ovladači `viostor`, `vioscsi` a `NetKVM`
- Nástroje na hostiteli: `7z`, `sfdisk`, `losetup`, `mkfs.vfat`, `qemu-img`, `virsh`
- Lokální soubor `.env` s heslem administrátora
- Veřejný SSH klíč, typicky `~/.ssh/id_ed25519.pub`

```bash
cp .env.example .env
chmod 600 .env
```

Do `.env` patří 12znakové heslo. Soubor je v `.gitignore` a nesmí se commitovat.

## Rozložení na hostiteli

| Položka | Hodnota |
| --- | --- |
| Guest | `win11` |
| CPU / RAM | 2 vCPU, 8 GB |
| Stroj | `aarch64`, `virt-7.2`, UEFI, TPM 2.0, `ramfb`, VNC |
| Disk | `/var/lib/libvirt/images/USB_SSD/win11.qcow2`, 180 GB, virtio |
| Windows ISO | `/home/fedurca/Downloads/Windows11_Client_arm64_cs-cz_26300_9457.iso` |
| VirtIO ISO | `/var/lib/libvirt/images/virtio-win.iso` |
| USB s ovladači | `/var/lib/libvirt/images/virtio-arm64.img`, MBR + FAT32, label `VIRTIOARM` |
| Síť guestu | libvirt `default`, adresa `192.168.122.114` |
| Administrátor | `root` |

Windows Setup neuvidí virtio-blk disk ani virtio-scsi CD, dokud se nenačtou ARM64 ovladače úložiště. SATA/AHCI na tomto aarch64 `virt` stroji disk ve Windows Setupu nezpřístupnil. Funkční cesta je původní ISO plus rozdělený FAT32 USB s ovladači.

## 1. Příprava disku a USB s ovladači

Na CM5 vytvoř cílový disk:

```bash
qemu-img create -f qcow2 /var/lib/libvirt/images/USB_SSD/win11.qcow2 180G
```

Sestav USB obraz s ovladači a instalačními skripty. Skript vytvoří MBR oddíl a FAT32 svazek `VIRTIOARM`:

```bash
sudo bash scripts/build-driver-usb.sh
sudo chown libvirt-qemu:kvm /var/lib/libvirt/images/virtio-arm64.img
```

Na USB mají být adresáře `viostor`, `vioscsi`, `NetKVM` a soubory `parts.txt` a `install.cmd`.

## 2. Vytvoření guestu

Guest potřebuje UEFI, TPM, virtio disk, virtio síť, USB klávesnici a tablet, VNC a připojené Windows ISO i USB s ovladači. CD mechaniky mohou zůstat na virtio-scsi; Setup je bez ovladače stejně neuvidí, proto se ovladače berou z USB.

Příklad vytvoření guestu ve virt-manageru nebo přes `virt-install`:

```bash
virt-install \
  --name win11 \
  --memory 8192 \
  --vcpus 2 \
  --arch aarch64 \
  --machine virt \
  --cpu host-passthrough \
  --boot uefi \
  --tpm backend.type=emulator,backend.version=2.0 \
  --disk path=/var/lib/libvirt/images/USB_SSD/win11.qcow2,bus=virtio,format=qcow2 \
  --disk path=/home/fedurca/Downloads/Windows11_Client_arm64_cs-cz_26300_9457.iso,device=cdrom,bus=scsi \
  --disk path=/var/lib/libvirt/images/virtio-win.iso,device=cdrom,bus=scsi \
  --disk path=/var/lib/libvirt/images/virtio-arm64.img,bus=usb,format=raw,readonly=on \
  --network network=default,model=virtio \
  --graphics vnc,listen=127.0.0.1 \
  --video ramfb \
  --input keyboard,bus=usb \
  --input tablet,bus=usb \
  --os-variant win11 \
  --noautoconsole
```

Nabootuj z Windows ISO. Grafický Setup se zastaví na výběru disku, protože chybí ovladač úložiště:

![Setup hlásí chybějící ovladač](docs/screenshots/01-setup-missing-driver.png)

Místo GUI pokračuj v příkazovém řádku WinPE. Otevři ho v Setupu klávesami Shift+F10, případně z opravného prostředí.

## 3. Načtení ovladačů ve WinPE

USB s ovladači se má hlásit jako `VIRTIOARM`. V tomto běhu to bylo `C:`, Windows ISO `D:`:

![USB VIRTIOARM s ovladači a instalačními skripty](docs/screenshots/02-usb-virtioarm.png)

Načti ovladače:

```bat
drvload C:\vioscsi\vioscsi.inf
drvload C:\viostor\viostor.inf
drvload C:\NetKVM\netkvm.inf
```

Po `drvload viostor.inf` diskpart uvidí cílový disk, tady 180 GB jako Disk 1. USB je Disk 0 o velikosti 64 MB:

![Disk 1 je po načtení viostor vidět](docs/screenshots/03-disk-visible-after-drvload.png)

Pokud má cílový disk jiné číslo, uprav `parts.txt` před spuštěním instalace. Česká klávesnice ve WinPE: dvojtečka je Shift + tečka, lomítko je numerické `/`.

## 4. Rozdělení disku a instalace Windows

Spusť připravené skripty z USB:

```bat
diskpart /s C:\parts.txt
C:\install.cmd
```

`scripts/parts.txt` vytvoří EFI, MSR a oddíl Windows. `scripts/install.cmd` načte ovladače, rozdělí disk, aplikuje `install.wim` index 2, vloží VirtIO ovladače a zapíše UEFI boot.

![Diskpart dokončil oddíly a DISM začíná apply](docs/screenshots/04-diskpart-and-apply.png)

![DISM aplikuje Windows 11 Pro](docs/screenshots/05-dism-apply.png)

Úspěšný konec vypadá takto:

![Ovladače vložené, boot soubory zapsané, INSTALL_DONE](docs/screenshots/06-install-done.png)

Pak nastav boot z disku a spusť guest z virtio disku. ISO může zůstat připojené.

## 5. První start a OOBE

První boot z disku spustí služby a přípravu Windows:

![První boot Windows: Spouštění služeb](docs/screenshots/07-first-boot.png)

OOBE dojde k licenční smlouvě a dalším obrazovkám:

![OOBE: licenční smlouva](docs/screenshots/08-oobe-license.png)

Na libovolné obrazovce OOBE otevři zvýšený příkazový řádek klávesami Shift+F10:

![OOBE administrátorský příkazový řádek](docs/screenshots/09-oobe-admin-cmd.png)

Během OOBE běží dočasný účet `defaultuser0`:

![whoami v OOBE vrací defaultuser0](docs/screenshots/10-oobe-whoami.png)

## 6. Lokální administrátor root

Heslo načti z lokálního `.env`. Do repozitáře, screenshotů ani commitované historie ho nedávej.

```bat
net user root <heslo-z-.env> /add
net localgroup Administrators root /add
net user root
```

Účet `root` má být aktivní a ve skupině Administrators:

![Účet root je členem Administrators](docs/screenshots/11-root-administrator.png)

## 7. SSH a veřejný klíč

Na Windows 11 ARM64 nemusí být OpenSSH Server nainstalovaný a stažení optional capability může během OOBE uváznout. Spolehlivá cesta je oficiální balík Win32-OpenSSH ARM64.

1. Stáhni `OpenSSH-ARM64.zip` z [PowerShell/Win32-OpenSSH releases](https://github.com/PowerShell/Win32-OpenSSH/releases). V tomto postupu šlo o Win32-OpenSSH 10.4.0.0 ARM64.
2. Rozbal ho v guestu do `C:\OpenSSH`.
3. Nainstaluj službu, nastav automatický start a otevři firewall. Totéž dělá `scripts/enable-ssh.cmd`.

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File C:\OpenSSH\OpenSSH-ARM64\install-sshd.ps1
powershell -NoProfile -Command Set-Service sshd -StartupType Automatic
net start sshd
powershell -NoProfile -Command New-NetFirewallRule -Name sshd -DisplayName sshd -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow
```

![OpenSSH služba sshd je nainstalovaná](docs/screenshots/12-sshd-installed.png)

4. Veřejný klíč administrátora patří do `C:\ProgramData\ssh\administrators_authorized_keys`.
5. ACL souboru nech jen pro `SYSTEM` a `Administrators`:

```bat
scripts\enable-ssh.cmd C:\path\to\authorized_keys
```

Nebo ručně:

```bat
icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant SYSTEM:F
icacls C:\ProgramData\ssh\administrators_authorized_keys /grant Administrators:F
net stop sshd
net start sshd
```

V `sshd_config` musí zůstat:

```
PubkeyAuthentication yes
Match Group administrators
       AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys
```

![Klíč je nahraný, ACL je omezené, sshd běží](docs/screenshots/13-ssh-key-installed.png)

## 8. Dokončení OOBE

Pokud OOBE po vytvoření `root` pořád běží, označ ho za dokončené a restartuj guest:

```bat
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE" /v SkipMachineOOBE /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE" /v SkipUserOOBE /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE" /v LaunchUserOOBE /t REG_DWORD /d 0 /f
shutdown /r /t 0
```

Po restartu má být dostupná plocha a SSH klíčem:

![Plocha Windows 11 po dokončení instalace](docs/screenshots/14-desktop.png)

## Připojení

Guest je na libvirt NAT, takže z jiného stroje se jde přes CM5:

```bash
ssh -J cm5 -i ~/.ssh/id_ed25519 root@192.168.122.114
```

Úspěšné přihlášení vrátí hostname guestu a `desktop-...\root`.

## Ansible

Playbooky jsou v `ansible/`. Heslo administrátora se bere jen z lokálního `.env` nebo z prostředí `WIN11_ADMIN_PASSWORD`. Do gitu nepatří `.env`, `ansible/secrets.yml` ani vygenerované answer soubory.

Provozní stav hypervizoru, bez přeinstalace produkční VM:

```bash
./scripts/run-ansible.sh ansible/site.yml
```

Unattended instalace Windows 11. Výchozí cíl je testovací guest `win11-unattend`, ne produkční `win11`. Playbook odmítne sáhnout na produkční disk, dokud to výslovně nepovolíš.

```bash
./scripts/run-ansible.sh ansible/win11-install.yml
```

Instalace sestaví boot ISO s ovladači VirtIO, upraví Windows Setup tak, aby sám aplikoval image index 2, po zápisu disku nabootuje z disku a počká na SSH klíčem.

## Soubory

- `scripts/build-driver-usb.sh` — sestavení rozděleného FAT32 USB s ARM64 ovladači
- `scripts/parts.txt` — rozložení disku pro offline instalaci
- `scripts/install.cmd` — apply Windows, VirtIO ovladače, boot soubory
- `scripts/enable-ssh.cmd` — instalace sshd a nahrání veřejného klíče
- `docs/screenshots/` — screenshoty z tohoto postupu
- `.env.example` — šablona lokálního hesla
- `.gitignore` — drží mimo git `.env`, ISO a diskové obrazy
- `ansible/` — playbooky pro hypervizor a unattended instalaci Windows 11
- `scripts/run-ansible.sh` — spuštění playbooku s heslem z lokálního `.env`
