#!/bin/bash
# Rootless APT - Bash script
# Copyright (C) 2025 Your Name
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.

set -e

ROOT="$HOME/.rootless-apt"
ARCHIVES="$ROOT/archives"
PACKAGES="$ROOT/packages"
STATUS="$ROOT/status"

mkdir -p "$ARCHIVES" "$PACKAGES" "$STATUS"

die() { echo "$*" >&2; exit 1; }

# Resolve dependencies
resolve_deps() {
    local pkg="$1"
    apt-rdepends "$pkg" 2>/dev/null \
        | awk '/^[[:space:]]*Depends:/ {next} /^[[:space:]]*$/ {next} /^[A-Za-z0-9.+:-]+$/ {print $1}' \
        | sort -u
}

# Update PATH and LD_LIBRARY_PATH
update_paths() {
    local path_line="export PATH=\"$PACKAGES/usr/bin:\$PATH\""
    local ld_line="export LD_LIBRARY_PATH=\"$PACKAGES/usr/lib:\$LD_LIBRARY_PATH\""

    if ! grep -Fxq "$path_line" ~/.bashrc; then
        echo "$path_line" >> ~/.bashrc
        export PATH="$PACKAGES/usr/bin:$PATH"
        echo "Added to ~/.bashrc: PATH"
    fi

    : "${LD_LIBRARY_PATH:=}"
    if ! grep -Fxq "$ld_line" ~/.bashrc; then
        echo "$ld_line" >> ~/.bashrc
        export LD_LIBRARY_PATH="$PACKAGES/usr/lib:$LD_LIBRARY_PATH"
        echo "Added to ~/.bashrc: LD_LIBRARY_PATH"
    fi
    hash -r
}

# Install a package
cmd_install() {
    cd "$ARCHIVES"
    local pkg="$1"
    echo "Resolving dependencies for $pkg ..."
    for dep in $(resolve_deps "$pkg"); do
        mkdir -p "$STATUS/$dep"

        # Download deb if not already in ARCHIVES
        if ! ls "$ARCHIVES"/"$dep"_*.deb >/dev/null 2>&1; then
            echo "Downloading $dep ..."
            apt-get download -o=dir::cache::archives="$ARCHIVES" "$dep"
        fi

        # Use the latest deb for dep
        local DEBFILE
        DEBFILE=$(ls -t "$ARCHIVES"/"$dep"_*.deb | head -n1)

        echo "Extracting $dep ..."
        dpkg-deb -x "$DEBFILE" "$PACKAGES"
        dpkg-deb -f "$DEBFILE" Version > "$STATUS/$dep/version"
        dpkg-deb -c "$DEBFILE" | awk '{print $6}' > "$STATUS/$dep/files.txt"
    done

    update_paths
    echo "$pkg installation complete."
}

# Remove a package
cmd_remove() {
    local pkg="$1"
    local pkgdir="$STATUS/$pkg"
    [ -d "$pkgdir" ] || { echo "$pkg is not installed"; return; }

    echo "Removing $pkg ..."
    while read -r f; do
        [[ -z "$f" || "$f" = "." || "$f" = ".." || "$f" = "./" || "$f" = "../" ]] && continue
        rm -f "$PACKAGES/$f" 2>/dev/null || rm -rf "$PACKAGES/$f" 2>/dev/null
    done < "$pkgdir/files.txt"

    rm -rf "$pkgdir"
    echo "$pkg removed"
}

# Update a single package
cmd_update() {
    local pkg="$1"
    local pkgdir="$STATUS/$pkg"
    local installed_version=""
    [ -f "$pkgdir/version" ] && installed_version=$(cat "$pkgdir/version")
    local available_version=$(apt-cache show "$pkg" 2>/dev/null | awk '/^Version:/ {print $2}' | head -n1)

    if [ "$installed_version" = "$available_version" ]; then
        echo "$pkg is already up-to-date ($installed_version)"
        return
    fi

    echo "$pkg is outdated ($installed_version -> $available_version), updating..."
    cmd_remove "$pkg"
    cmd_install "$pkg"
}

# Update all rootless packages
cmd_update_all() {
    echo "Updating all rootless packages ..."
    for d in "$STATUS"/*; do
        [ -d "$d" ] || continue
        pkg=$(basename "$d")
        cmd_update "$pkg"
    done
    echo "All packages checked."
}

# List installed rootless packages
cmd_list() {
    for d in "$STATUS"/*; do
        [ -d "$d" ] || continue
        pkg=$(basename "$d")
        ver=$(cat "$STATUS/$pkg/version")
        echo "$pkg $ver"
    done
}

# Main program
case "${1-}" in
    install)     [ $# -eq 2 ] || die "Usage: $0 install <package>" ; cmd_install "$2" ;;
    remove)      [ $# -eq 2 ] || die "Usage: $0 remove <package>"  ; cmd_remove "$2" ;;
    update)      [ $# -eq 2 ] || die "Usage: $0 update <package>"  ; cmd_update "$2" ;;
    update-all)  cmd_update_all ;;
    list)        cmd_list ;;
    *) echo "Usage: $0 {install|remove|update|update-all|list} <package>" ;;
esac
