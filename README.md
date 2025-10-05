# Rootless APT

Rootless APT is a Bash-based package management script that allows you to install, update, and remove Debian packages **without root privileges**. It installs packages in a user directory and manages dependencies automatically.

## Features

- Install Debian packages locally in `~/.rootless-apt/packages`
- Automatically resolves and downloads dependencies
- Update single packages or all installed packages
- Remove packages cleanly
- Keeps track of installed versions and files
- Updates PATH and LD_LIBRARY_PATH for local packages

## Installation

1. Clone or download this repository.
2. Make the script executable:

chmod +x rootless-apt.sh

3. Run commands using:

./rootless-apt.sh <command> <package>

## Usage

./rootless-apt.sh install <package>      # Install a package locally  
./rootless-apt.sh remove <package>       # Remove a local package  
./rootless-apt.sh update <package>       # Update a local package  
./rootless-apt.sh update-all             # Update all local packages  
./rootless-apt.sh list                    # List all installed local packages  

## Environment Variables

The script automatically adds:

export PATH="$HOME/.rootless-apt/packages/usr/bin:$PATH"  
export LD_LIBRARY_PATH="$HOME/.rootless-apt/packages/usr/lib:$LD_LIBRARY_PATH"  

to your `~/.bashrc` if not already present.

## Directory Structure

~/.rootless-apt/  
├── archives/    # Downloaded .deb files  
├── packages/    # Extracted packages  
└── status/      # Installed package info (versions and files)  

## Dependencies

- apt-get (for downloading packages)  
- dpkg-deb (for extracting packages)  
- apt-rdepends (for resolving dependencies)  
- Standard GNU utilities (awk, sort, grep, ls, etc.)  

## License

This project is licensed under the **GNU General Public License v3 (GPLv3)**. See `LICENSE` for details.  

## Notes

- This script **does not require root**.  
- Only packages compatible with your system architecture will work.  
- Files are installed under your home directory and do not interfere with system packages.  
