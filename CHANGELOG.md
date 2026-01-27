# Changelog

All notable changes to this project will be documented in this file.  
The project follows a simple date-based format.

## [2026-01-27] - v2.0  
### Major rewrite with PROOT wrapper architecture

- Complete rewrite of `rootless-apt.sh`
- Added two distinct installation modes:
  - Rootless extract (dpkg-deb) with direct symlinks
  - PROOT-based APT with automatic wrapper script generation
- PROOT-installed programs now always run inside the PROOT rootfs via generated wrapper scripts
- Removed incorrect symlink behavior for PROOT binaries
- Added automatic bootstrap:
  - Rootless installation of `mmdebstrap`
  - Creation of a chrootless Debian minbase rootfs
- Improved executable detection:
  - x-bit filtering
  - ELF and shebang scoring
  - Path priority scoring
  - Package-name bonus scoring
  - Smallest-file tie-breaking
- Clean separation of environments:
  - `bin/` for symlinks + wrappers
  - `usr/` for rootless-extracted files
  - `proot/rootfs/` for PROOT installs
  - `archives/` for downloaded .deb files
  - `status/` for per-package install mode tracking
- Updated README to reflect new architecture
- Updated project license to GPLv3
- General cleanup, improved structure, and more robust behavior

## [2025-10-05] - v0.1  
- Initial release of `rootless-apt.sh`
- Features included:
  - Install Debian packages locally without root
  - Remove rootless packages
  - Update a single package or all rootless packages
  - List installed rootless packages
- Automatic download of dependencies
- Updates PATH and LD_LIBRARY_PATH automatically
- Directory structure:
  - `~/.rootless-apt/archives/` for downloaded .deb files
  - `~/.rootless-apt/packages/` for extracted files
  - `~/.rootless-apt/status/` for version and file information
- Compatible with Debian-based systems

