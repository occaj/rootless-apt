# Changelog

All notable changes to this project will be documented in this file.  
The project follows a simple date-based format.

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
