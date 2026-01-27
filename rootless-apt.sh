#!/bin/bash
set -e

# ---------------------------------------------------------
# DIRECTORIES
# ---------------------------------------------------------

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$HOME/.rootless-apt"

BIN_DIR="$ROOT/bin"
USR_DIR="$ROOT/usr"
ROOTFS="$ROOT/proot/rootfs"
STATUS_DIR="$ROOT/status"
ARCHIVES="$ROOT/archives"

mkdir -p "$BIN_DIR" "$USR_DIR/bin" "$STATUS_DIR" "$ARCHIVES"

# ---------------------------------------------------------
# PATH FIX
# ---------------------------------------------------------

ensure_path() {
    local LINE='[ -d "$HOME/.rootless-apt/bin" ] && PATH="$PATH:$HOME/.rootless-apt/bin"'
    local EXPORT='export PATH'

    if ! grep -Fxq "$LINE" "$HOME/.bashrc" 2>/dev/null; then
        {
            echo ""
            echo "# Added by rootless-apt"
            echo "$LINE"
            echo "$EXPORT"
        } >> "$HOME/.bashrc"
        . "$HOME/.bashrc"
    fi
}
ensure_path

# ---------------------------------------------------------
# TOOLS (bundled)
# ---------------------------------------------------------

FAKEROOT="$PROJECT_DIR/fakeroot/bin/fakeroot"
FAKELIB="$PROJECT_DIR/fakeroot/lib/libfakeroot-sysv.so"
FAKED="$PROJECT_DIR/fakeroot/bin/faked-sysv"
PROOT_BIN="$PROJECT_DIR/proot/bin/proot"

# ---------------------------------------------------------
# PARSE COMMANDLINE
# ---------------------------------------------------------

SUBCOMMAND="$1"
shift || true

USE_PROOT=0
PKGS=()

for arg in "$@"; do
    case "$arg" in
        --proot) USE_PROOT=1 ;;
        --*) echo "Unknown flag: $arg" >&2; exit 1 ;;
        *) PKGS+=("$arg") ;;
    esac
done

# ---------------------------------------------------------
# STATUS FUNCTIES
# ---------------------------------------------------------

get_proot_status() {
    local pkg="$1"
    local file="$STATUS_DIR/$pkg/proot"
    [ -f "$file" ] || { echo "unknown"; return; }
    cat "$file"
}

set_proot_status() {
    local pkg="$1"
    local mode="$2"
    mkdir -p "$STATUS_DIR/$pkg"
    echo "$mode" > "$STATUS_DIR/$pkg/proot"
}

remove_status() {
    rm -rf "$STATUS_DIR/$1"
}

# ---------------------------------------------------------
# EXECUTABLE DETECTIE
# ---------------------------------------------------------

is_exec_candidate() {
    local path="$1"
    [ -f "$path" ] || return 1
    [ -x "$path" ] || return 1
    return 0
}

path_score() {
    case "$1" in
        */usr/bin/*)        echo 100 ;;
        */bin/*)            echo 90 ;;
        */usr/games/*)      echo 80 ;;
        */usr/sbin/*)       echo 70 ;;
        */sbin/*)           echo 60 ;;
        */usr/local/bin/*)  echo 50 ;;
        */usr/local/sbin/*) echo 40 ;;
        */usr/libexec/*)    echo 30 ;;
        */usr/lib/*)        echo 20 ;;
        *)                  echo 10 ;;
    esac
}

choose_best_executable() {
    local pkg="$1"
    local best_path=""
    local best_score=-1
    local best_size=999999999

    while IFS= read -r f; do
        is_exec_candidate "$f" || continue

        local score
        score="$(path_score "$f")"

        local base
        base="$(basename "$f")"
        [ "$base" = "$pkg" ] && score=$((score + 1000))

        local magic
        magic="$(head -c 4 "$f" 2>/dev/null || true)"

        if [ "$magic" = $'\x7fELF' ]; then
            score=$((score + 200))
        elif head -c 2 "$f" | grep -q '^#!'; then
            score=$((score + 100))
        fi

        local size
        size=$(stat -c '%s' "$f" 2>/dev/null || echo 999999999)

        if [ "$score" -gt "$best_score" ] || { [ "$score" -eq "$best_score" ] && [ "$size" -lt "$best_size" ]; }; then
            best_score="$score"
            best_size="$size"
            best_path="$f"
        fi
    done

    [ -n "$best_path" ] && echo "$best_path"
}

# ---------------------------------------------------------
# WRAPPER GENERATOR (voor PROOT installs)
# ---------------------------------------------------------

make_wrapper() {
    local pkg="$1"
    local target="$2"

    cat > "$BIN_DIR/$pkg" <<EOF
#!/bin/bash
exec "$PROOT_BIN" -0 -R "$ROOTFS" "$target" "\$@"
EOF

    chmod +x "$BIN_DIR/$pkg"
}

# ---------------------------------------------------------
# NORMAL INSTALL (rootless extract)
# ---------------------------------------------------------

normal_install() {
    local pkg="$1"

    cd "$ARCHIVES"
    apt-get download "$pkg"

    local debfile
    debfile=$(ls -t "${pkg}"_*.deb | head -n1)

    dpkg-deb -x "$debfile" "$ROOT"

    local binpath
    binpath="$(dpkg-deb -c "$debfile" | awk '{print $6}' | while read -r f; do
        case "$f" in
            /*) echo "$ROOT$f" ;;
            *)  echo "$ROOT/$f" ;;
        esac
    done | choose_best_executable "$pkg")"

    [ -n "$binpath" ] && ln -sf "$binpath" "$BIN_DIR/$pkg"

    set_proot_status "$pkg" "no"
}

# ---------------------------------------------------------
# PROOT ROOTFS
# ---------------------------------------------------------

ensure_rootfs() {
    [ -d "$ROOTFS" ] && return

    if ! command -v mmdebstrap >/dev/null 2>&1; then
        echo "[bootstrap] mmdebstrap missing, installing rootless…"
        USE_PROOT=0
        normal_install mmdebstrap
        echo "[bootstrap] mmdebstrap installed."
    fi

    mkdir -p "$ROOT/proot"

    "$FAKEROOT" \
        --lib "$FAKELIB" \
        --faked "$FAKED" \
        mmdebstrap \
            --mode=chrootless \
            --variant=minbase \
            trixie \
            "$ROOTFS"
}

# ---------------------------------------------------------
# PROOT INSTALL
# ---------------------------------------------------------

find_proot_binary() {
    local pkg="$1"
    ensure_rootfs

    "$PROOT_BIN" -0 -R "$ROOTFS" dpkg -L "$pkg" | while read -r f; do
        case "$f" in
            /*) echo "$ROOTFS$f" ;;
            *)  echo "$ROOTFS/$f" ;;
        esac
    done | choose_best_executable "$pkg"
}

proot_install() {
    local pkg="$1"

    ensure_rootfs
    "$PROOT_BIN" -0 -R "$ROOTFS" apt-get update
    "$PROOT_BIN" -0 -R "$ROOTFS" apt-get install -y "$pkg"

    local binpath
    binpath="$(find_proot_binary "$pkg")"

    if [ -n "$binpath" ]; then
        local inside="${binpath#"$ROOTFS"}"
        make_wrapper "$pkg" "$inside"
    fi

    set_proot_status "$pkg" "yes"
}

# ---------------------------------------------------------
# REMOVE / CLEAN / RESET
# ---------------------------------------------------------

remove_pkg() {
    local pkg="$1"
    local status
    status="$(get_proot_status "$pkg")"

    if [ "$status" = "yes" ]; then
        ensure_rootfs
        "$PROOT_BIN" -0 -R "$ROOTFS" apt-get remove -y "$pkg"
    fi

    rm -f "$BIN_DIR/$pkg"
    remove_status "$pkg"
}

clean_rootless() {
    rm -rf "$ARCHIVES"/*
    rm -rf "$ROOTFS/var/cache/apt/"* 2>/dev/null || true
    rm -rf "$ROOTFS/var/lib/apt/lists/"* 2>/dev/null || true
}

reset_rootless() {
    rm -rf "$ROOT"
    mkdir -p "$BIN_DIR" "$USR_DIR/bin" "$STATUS_DIR" "$ARCHIVES"
}

# ---------------------------------------------------------
# GENERIC PROOT APT
# ---------------------------------------------------------

proot_apt_generic() {
    ensure_rootfs
    "$PROOT_BIN" -0 -R "$ROOTFS" apt-get "$SUBCOMMAND" "${PKGS[@]}"
}

# ---------------------------------------------------------
# MAIN
# ---------------------------------------------------------

case "$SUBCOMMAND" in

    reset) reset_rootless ;;

    clean) clean_rootless ;;

    install)
        for pkg in "${PKGS[@]}"; do
            mode="$(get_proot_status "$pkg")"
            if [ "$USE_PROOT" -eq 1 ] || [ "$mode" = "yes" ]; then
                proot_install "$pkg"
            else
                normal_install "$pkg"
            fi
        done
        ;;

    remove)
        for pkg in "${PKGS[@]}"; do remove_pkg "$pkg"; done
        ;;

    update|upgrade|search|show|depends|autoremove|dist-upgrade)
        [ "$USE_PROOT" -eq 1 ] || { echo "ERROR: apt command '$SUBCOMMAND' requires --proot"; exit 1; }
        proot_apt_generic
        ;;

    *)
        [ "$USE_PROOT" -eq 1 ] || { echo "ERROR: apt command '$SUBCOMMAND' requires --proot"; exit 1; }
        proot_apt_generic
        ;;
esac

