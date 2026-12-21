#!/usr/bin/env bash
set -euo pipefail

# Build wuqingwei/DiffCode natively on Ubuntu 20.04 (glibc 2.31)
REPO_URL="https://github.com/wuqingwei/DiffCode.git"
WORK_DIR="${WORK_DIR:-$PWD/DiffCode-build}"
OUT_DIR="${OUT_DIR:-$PWD}"

echo "[1/5] Installing system dependencies..."
sudo apt-get update
sudo apt-get install -y \
  build-essential \
  pkg-config \
  curl \
  git \
  python3 \
  ca-certificates \
  libgtk-3-dev \
  libgdk-pixbuf2.0-dev \
  libpango1.0-dev \
  libcairo2-dev

echo "[2/5] Checking Rust toolchain (requires >= 1.85)..."
if ! command -v cargo >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable
  # shellcheck source=/dev/null
  source "$HOME/.cargo/env"
fi
rustc --version
cargo --version

echo "[3/5] Cloning ihou/DiffCode..."
if [ -d "$WORK_DIR/.git" ]; then
  git -C "$WORK_DIR" fetch --depth 1 origin main
  git -C "$WORK_DIR" reset --hard origin/main
else
  git clone --depth 1 "$REPO_URL" "$WORK_DIR"
fi

echo "[4/5] Building DiffCode (release, LTO enabled — may take several minutes)..."
cd "$WORK_DIR/windows"
cargo build -p diffcode --release --locked

BIN_PATH="$WORK_DIR/windows/target/release/DiffCode"
if [ ! -f "$BIN_PATH" ]; then
  echo "Error: expected binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "=== Highest required GLIBC symbols ==="
objdump -T "$BIN_PATH" | grep -oE 'GLIBC_[0-9.]+' | sort -uV | tail -n 5 || true

echo "[5/5] Packaging tarball..."
ARCH="$(uname -m)"
PKG_ROOT="$WORK_DIR/windows/target/package"
PKG_DIR="$PKG_ROOT/DiffCode"
rm -rf "$PKG_ROOT"
mkdir -p "$PKG_DIR"

python3 installer/notices.py "$PKG_DIR/THIRD-PARTY-NOTICES.txt" "${ARCH}-unknown-linux-gnu" || true
install -m 755 "$BIN_PATH" "$PKG_DIR/DiffCode"
install -m 755 installer/linux/install.sh "$PKG_DIR/install.sh"
install -m 644 crates/app/res/DiffCode.png "$PKG_DIR/DiffCode.png"
install -m 644 ../LICENSE "$PKG_DIR/LICENSE.txt"

"$PKG_DIR/DiffCode" --version || true

TAR_OUT="$OUT_DIR/DiffCode-linux-${ARCH}-ubuntu2004.tar.gz"
tar -C "$PKG_ROOT" -czf "$TAR_OUT" DiffCode
echo "Done: $TAR_OUT"
echo "To install, extract the tarball and run: ./DiffCode/install.sh"
