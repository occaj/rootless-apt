# rootless-apt
A fully rootless package manager for Debian/Ubuntu systems — no sudo, no system modifications, and no privileged operations. Everything runs entirely in user space, fully isolated inside $HOME/.rootless-apt.

rootless-apt provides two installation modes:
1. Rootless extraction using dpkg-deb  
2. PROOT-based APT inside a private Debian minbase rootfs  

This allows you to install and run Debian packages even on systems where you do not have root access.

## Features

### Fully rootless
No sudo required.  
No system-wide changes.  
No external dependencies beyond:
- apt-get  
- dpkg-deb  
- bundled fakeroot (internal use only)  
- bundled proot  
- automatically installed mmdebstrap  

Everything is contained inside $HOME/.rootless-apt.

### Automatic bootstrap
On first use, rootless-apt will:
1. Install mmdebstrap rootlessly (via dpkg-deb -x)  
2. Build a chrootless Debian minbase rootfs  
3. Automatically switch to PROOT for APT-based installs  

All without root privileges.

### Smart executable selection
rootless-apt scans every file inside a package and automatically selects the best executable.

Selection rules:
- Any file with the x-bit is a candidate  
- ELF binaries get +200 score  
- Shebang scripts get +100 score  
- Filename matches package name → +1000 score  
- Path priority (/usr/bin > /bin > /usr/sbin > …)  
- If scores tie, the smallest file wins  

This ensures the correct binary is always chosen, even for complex packages.

## Installation modes

### 1. Rootless install (dpkg-deb extract)
Used when installing without --proot.

- Downloads the .deb  
- Extracts it into $HOME/.rootless-apt  
- Selects the best executable  
- Creates a symlink in $HOME/.rootless-apt/bin  

Rootless-installed programs run directly on the host.

### 2. PROOT install (APT inside rootfs)
Used when installing with --proot.

- Runs apt-get inside the private rootfs  
- Installs packages exactly like a real system  
- Selects the best executable  
- Creates a wrapper script in $HOME/.rootless-apt/bin  

Wrapper format:
#!/bin/bash  
exec proot -0 -R "$HOME/.rootless-apt/proot/rootfs" <path-inside-rootfs> "$@"  

PROOT-installed programs always run inside the PROOT environment.

## Directory layout

~/.rootless-apt/  
    bin/          → symlinks (rootless) + wrapper scripts (PROOT)  
    usr/          → rootless-extracted files  
    proot/rootfs/ → private Debian minbase for PROOT installs  
    archives/     → downloaded .deb files  
    status/       → per-package install mode tracking  

Nothing touches your real system.

## Usage

Install a package rootlessly:  
./rootless-apt.sh install cowsay  

Install a package inside PROOT:  
./rootless-apt.sh install sl --proot  

Remove a package:  
./rootless-apt.sh remove sl  

Clean caches:  
./rootless-apt.sh clean  

Reset everything:  
./rootless-apt.sh reset  

## Why rootless-apt exists
Many environments (shared servers, university systems, restricted VMs, containers) do not allow:
- sudo  
- installing system packages  
- modifying /usr or /etc  

rootless-apt provides a clean, deterministic way to install and run Debian packages anyway — without touching the host system.

## License
This project is licensed under the **GNU General Public License v3.0 (GPLv3)**.  
See the `LICENSE` file for full details.

