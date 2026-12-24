# Kaizen Ubuntu 24.04 ARM64 Max Rootfs

Custom, Android PRoot-optimized **Ubuntu 24.04 (Noble) ARM64** rootfs built specifically for **KaizenManas Advanced** AI agents.

Instead of booting into a bare `ubuntu-base` image with broken PRoot `apt` sandboxing, missing DNS, and zero dev tools, this image ships ready out of the box for autonomous coding, research, YouTube/media scraping, GitHub workflows, and Obsidian vault automation.

## Direct Download (Latest Release)

```text
https://github.com/Aj-Niplex/kaizen-ubuntu-rootfs/releases/latest/download/kaizen-ubuntu-24.04-arm64-max.tar.gz
```

## What's Inside

- **Android PRoot Fixes Pre-Applied**:
  - `APT::Sandbox::User "root";` so `apt-get` works cleanly without `_apt` permission errors under Android PRoot.
  - Pre-configured `/etc/resolv.conf` (`1.1.1.1`, `8.8.8.8`, `9.9.9.9`) and `en_US.UTF-8` locale.
  - `/etc/profile.d/kaizen-env.sh` with `PIP_BREAK_SYSTEM_PACKAGES=1`, `UV_LINK_MODE=copy` (prevents cross-mount hardlink failures on Android `/storage`), `PYTHONUNBUFFERED=1`, and non-interactive Git defaults.
  - `/usr/local/bin/kaizen-doctor` diagnostic command to verify the full toolchain and `/workspace` mount health in one shot.
- **Languages & Package Managers**: `python3`, `pip`, `venv`, `uv`, `nodejs`, `npm`, `gcc`/`g++`, `make`, `pkg-config`
- **Git & GitHub**: `git`, `git-lfs`, `gh` (GitHub CLI), `openssh-client`
- **Search, Data & Shell**: `ripgrep` (`rg`), `fd-find` (`fd`), `jq`, `sqlite3`, `tree`, `tmux`, `nano`, `vim`, `rsync`, `curl`, `wget`, `unzip`, `zip`, `zstd`, `htop`, `lsof`
- **Media, Research & Docs**: `yt-dlp`, `ffmpeg`, `pandoc`, `poppler-utils`, `python3-requests`, `python3-bs4`, `python3-lxml`, `python3-yaml`

## Automated Builds

GitHub Actions (`.github/workflows/build-rootfs.yml`) builds `kaizen-ubuntu-24.04-arm64-max.tar.gz` natively on ARM64 Linux (`ubuntu-24.04-arm`), generates its SHA-256 checksum and package manifest, and publishes directly to the `latest` release on every push to `main` and every Sunday.
