#!/usr/bin/env bash
set -euo pipefail

UBUNTU_BASE_URL="${UBUNTU_BASE_URL:-https://cdimage.ubuntu.com/ubuntu-base/releases/24.04/release/ubuntu-base-24.04.3-base-arm64.tar.gz}"
OUTPUT_NAME="${OUTPUT_NAME:-kaizen-ubuntu-24.04-arm64-max.tar.gz}"
WORK_DIR="$(pwd)/build-rootfs"
ROOTFS_DIR="${WORK_DIR}/rootfs"
DIST_DIR="$(pwd)/dist"

echo "==> [1/6] Preparing build directories..."
rm -rf "${WORK_DIR}" "${DIST_DIR}"
mkdir -p "${ROOTFS_DIR}" "${DIST_DIR}"

echo "==> [2/6] Downloading Ubuntu 24.04.3 ARM64 base tarball..."
curl -fL --retry 3 --retry-delay 3 -o "${WORK_DIR}/ubuntu-base.tar.gz" "${UBUNTU_BASE_URL}"

echo "==> [3/6] Extracting base rootfs..."
tar --numeric-owner -xzf "${WORK_DIR}/ubuntu-base.tar.gz" -C "${ROOTFS_DIR}"

ARCH="$(uname -m)"
USE_QEMU=0
if [ "${ARCH}" != "aarch64" ] && [ "${ARCH}" != "arm64" ]; then
  echo "==> Host arch is ${ARCH}; copying qemu-aarch64-static for cross-chroot..."
  cp /usr/bin/qemu-aarch64-static "${ROOTFS_DIR}/usr/bin/"
  USE_QEMU=1
else
  echo "==> Host arch is ${ARCH}; running native ARM64 chroot!"
fi

echo "==> [4/6] Applying Android PRoot optimizations & DNS..."
cat > "${ROOTFS_DIR}/etc/resolv.conf" <<'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
nameserver 9.9.9.9
EOF

mkdir -p "${ROOTFS_DIR}/etc/apt/apt.conf.d"
cat > "${ROOTFS_DIR}/etc/apt/apt.conf.d/99kaizen-proot" <<'EOF'
APT::Sandbox::User "root";
Acquire::Languages "none";
DPkg::Options {
  "--force-confdef";
  "--force-confold";
};
EOF

mkdir -p "${ROOTFS_DIR}/etc/profile.d"
cat > "${ROOTFS_DIR}/etc/profile.d/kaizen-env.sh" <<'EOF'
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$HOME/.local/bin"
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export PYTHONUNBUFFERED="1"
export PIP_BREAK_SYSTEM_PACKAGES="1"
export PIP_NO_CACHE_DIR="1"
export UV_LINK_MODE="copy"
export NPM_CONFIG_FUND="false"
export NPM_CONFIG_AUDIT="false"
export GIT_TERMINAL_PROMPT="0"
export TERM="${TERM:-xterm-256color}"
EOF
chmod 644 "${ROOTFS_DIR}/etc/profile.d/kaizen-env.sh"

# Ensure non-login shells also get kaizen-env.sh
if [ -f "${ROOTFS_DIR}/etc/bash.bashrc" ]; then
  echo '[ -f /etc/profile.d/kaizen-env.sh ] && . /etc/profile.d/kaizen-env.sh' >> "${ROOTFS_DIR}/etc/bash.bashrc"
fi

# Bind virtual filesystems for chroot
mount --bind /dev "${ROOTFS_DIR}/dev"
mount --bind /dev/pts "${ROOTFS_DIR}/dev/pts"
mount -t proc proc "${ROOTFS_DIR}/proc"
mount -t sysfs sysfs "${ROOTFS_DIR}/sys"

cleanup() {
  set +e
  umount -lf "${ROOTFS_DIR}/dev/pts" 2>/dev/null || true
  umount -lf "${ROOTFS_DIR}/dev" 2>/dev/null || true
  umount -lf "${ROOTFS_DIR}/proc" 2>/dev/null || true
  umount -lf "${ROOTFS_DIR}/sys" 2>/dev/null || true
}
trap cleanup EXIT

echo "==> [5/6] Installing max-level agent toolchain inside ARM64 chroot..."
chroot "${ROOTFS_DIR}" /usr/bin/env -i \
  HOME=/root \
  TERM=xterm-256color \
  DEBIAN_FRONTEND=noninteractive \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  /bin/bash -euxo pipefail -c '
    apt-get update
    apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      wget \
      gnupg \
      openssl \
      locales \
      tzdata \
      bash \
      coreutils \
      findutils \
      grep \
      sed \
      gawk \
      file \
      less \
      procps \
      psmisc \
      lsof \
      htop \
      tree \
      tmux \
      nano \
      vim-tiny \
      rsync \
      zip \
      unzip \
      tar \
      gzip \
      xz-utils \
      zstd \
      patch \
      diffutils \
      dnsutils \
      iputils-ping \
      netcat-openbsd \
      openssh-client \
      git \
      git-lfs \
      ripgrep \
      fd-find \
      jq \
      sqlite3 \
      make \
      gcc \
      g++ \
      pkg-config \
      python3 \
      python3-pip \
      python3-venv \
      python3-dev \
      python3-requests \
      python3-bs4 \
      python3-lxml \
      python3-yaml \
      nodejs \
      npm \
      ffmpeg \
      poppler-utils \
      pandoc

    # Generate UTF-8 locale
    sed -i "s/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/" /etc/locale.gen
    locale-gen en_US.UTF-8
    update-locale LANG=en_US.UTF-8

    # Convenience symlink for fd
    if command -v fdfind >/dev/null 2>&1 && ! command -v fd >/dev/null 2>&1; then
      ln -s "$(command -v fdfind)" /usr/local/bin/fd
    fi

    # Install GitHub CLI (gh) from official apt repo
    mkdir -p -m 755 /etc/apt/keyrings
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      | tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
    chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=arm64 signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list
    apt-get update
    apt-get install -y --no-install-recommends gh

    # Install uv (ultra-fast Python package/project manager)
    curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="/usr/local/bin" sh

    # Install latest yt-dlp standalone binary for ARM64
    curl -fL https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_linux_aarch64 \
      -o /usr/local/bin/yt-dlp
    chmod a+rx /usr/local/bin/yt-dlp

    # Create kaizen-doctor diagnostic utility
    cat > /usr/local/bin/kaizen-doctor << "DOCTOR"
#!/usr/bin/env bash
set -u
echo "=== KaizenManas Max Rootfs Doctor ==="
echo "OS:      $(grep PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d \")"
echo "Arch:    $(uname -m)"
echo "PWD:     $(pwd)"
echo "Workspace: $( [ -d /workspace ] && echo "/workspace OK ($(ls -A /workspace | wc -l) entries)" || echo "/workspace missing" )"
for bin in python3 pip3 uv node npm git gh rg fd jq sqlite3 yt-dlp ffmpeg pandoc tmux curl; do
  if command -v "$bin" >/dev/null 2>&1; then
    printf "  [OK] %-10s %s\n" "$bin" "$(command -v "$bin")"
  else
    printf "  [!!] %-10s MISSING\n" "$bin"
  fi
done
DOCTOR
    chmod +x /usr/local/bin/kaizen-doctor

    # Clean caches to keep rootfs compact
    apt-get autoremove -y
    apt-get clean
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/* /tmp/* /var/tmp/* /root/.cache
  '

# Record installed manifest before unmounting
chroot "${ROOTFS_DIR}" /usr/local/bin/kaizen-doctor > "${DIST_DIR}/manifest.txt" || true

# Unmount virtual filesystems
cleanup
trap - EXIT

if [ "${USE_QEMU}" -eq 1 ]; then
  rm -f "${ROOTFS_DIR}/usr/bin/qemu-aarch64-static"
fi

# Re-ensure clean resolv.conf (not host symlink)
rm -f "${ROOTFS_DIR}/etc/resolv.conf"
cat > "${ROOTFS_DIR}/etc/resolv.conf" <<'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
nameserver 9.9.9.9
EOF

echo "==> [6/6] Packing ${OUTPUT_NAME}..."
if command -v pigz >/dev/null 2>&1; then
  tar --numeric-owner -C "${ROOTFS_DIR}" -cf - . | pigz -9 > "${DIST_DIR}/${OUTPUT_NAME}"
else
  tar --numeric-owner -C "${ROOTFS_DIR}" -czf "${DIST_DIR}/${OUTPUT_NAME}" .
fi

(cd "${DIST_DIR}" && sha256sum "${OUTPUT_NAME}" > "${OUTPUT_NAME}.sha256")
ls -lh "${DIST_DIR}"
echo "==> Done!"
