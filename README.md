# Universal Linux Cleanup & Optimization Script

![Bash](https://img.shields.io/badge/Language-Bash-4EAA25?style=flat-square&logo=gnu-bash&logoColor=white)
![Linux](https://img.shields.io/badge/Platform-Linux-FCC624?style=flat-square&logo=linux&logoColor=black)
![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)
![Version](https://img.shields.io/badge/Version-3.0-orange?style=flat-square)

A comprehensive, safe, and automated Bash utility designed to clean and optimize Linux systems. It automatically detects your distribution and package manager to perform targeted maintenance, remove bloat, and reclaim disk space without breaking your system.

**Built with safety in mind:** Features a robust "Dry Run" mode to preview all changes before they happen.

---

## 🚀 Features

### 🔧 Core Capabilities
* **Multi-Distribution Support:** Auto-detects Debian/Ubuntu, RHEL/Fedora, Arch Linux, and openSUSE
* **Smart Package Cleaning:** Removes orphaned packages and clears local repository caches
* **Kernel Management:** Safely removes old kernels while **always** preserving the currently running kernel
* **Container Maintenance:** Cleans unused resources for Docker, Podman, Snap, and Flatpak
* **Developer Friendly:** Cleans specific caches for `npm`, `pip`, `go`, and `cargo`
* **Privacy Aware:** Cleans browser caches (Firefox, Chrome, Brave) while strictly preserving passwords, history, and cookies
* **Detailed Logging:** Generates comprehensive log files for every run in `/var/log`

### 🛡️ Safety Features
* **Dry Run Mode:** Preview all operations before making any changes
* **Running Kernel Protection:** Never removes the currently active kernel
* **Browser Profile Safety:** Preserves all passwords, bookmarks, history, and extensions
* **Volume Preservation:** Docker/Podman volumes are safe by default (requires `--unsafe` flag)
* **Comprehensive Logging:** Every action is logged with timestamps for audit trails

---

## 📋 Supported Systems

The script automatically detects the following package managers:

| Package Manager | Distributions |
|-----------------|---------------|
| **APT** | Debian, Ubuntu, Linux Mint, Pop!_OS, Elementary OS |
| **DNF/YUM** | Fedora, RHEL, CentOS, AlmaLinux, Rocky Linux |
| **PACMAN** | Arch Linux, Manjaro, EndeavourOS, Garuda Linux |
| **ZYPPER** | openSUSE (Leap & Tumbleweed), SUSE Linux Enterprise |

---

## 📥 Installation

### Quick Start

```bash
# Download the script
wget https://raw.githubusercontent.com/0nyxl/universal-linux-cleaner/main/cleanup.sh

# Make it executable
chmod +x cleanup.sh

# Run with dry-run to preview changes (RECOMMENDED FIRST)
sudo ./cleanup.sh --dry-run

# Run the actual cleanup
sudo ./cleanup.sh
```

### Clone Repository

```bash
git clone https://github.com/0nyxl/universal-linux-cleaner.git
cd universal-linux-cleaner
chmod +x cleanup.sh
sudo ./cleanup.sh
```

---

## 🎯 Usage

### Basic Usage

```bash
# Interactive mode with confirmation
sudo ./cleanup.sh

# Preview changes without making modifications (RECOMMENDED)
sudo ./cleanup.sh --dry-run

# Skip confirmation prompt
sudo ./cleanup.sh --yes

# Enable unsafe operations (removes Docker/Podman volumes)
sudo ./cleanup.sh --unsafe
```

### Command-Line Options

| Option | Description |
|--------|-------------|
| `--dry-run` | Simulate cleanup without making changes - safe for testing |
| `--unsafe` | Enable risky operations (Docker/Podman volume removal) |
| `--yes`, `-y` | Skip confirmation prompt - useful for automation |
| `--help`, `-h` | Display help message with usage information |

### Examples

```bash
# Safe preview on production servers
sudo ./cleanup.sh --dry-run

# Automated cleanup in scripts
sudo ./cleanup.sh --yes

# Deep cleanup including container volumes
sudo ./cleanup.sh --unsafe --yes
```

---

## 🧹 Cleanup Operations

The script performs **12 comprehensive cleanup steps**:

### 1. Package Manager Cache Cleanup
Removes cached package files to reclaim disk space:
- **APT:** `apt-get clean` and `autoclean`
- **DNF/YUM:** `dnf clean all`
- **Pacman:** `paccache` (keeps 3 most recent versions)
- **Zypper:** `zypper clean --all`

### 2. Orphaned Package Removal
Identifies and removes packages that were installed as dependencies but are no longer needed:
- Automatically detects orphaned packages
- Safe removal with dependency checking
- Preserves explicitly installed packages

### 3. Old Kernel Removal
Removes outdated kernel versions while ensuring system stability:
- **Always preserves** the currently running kernel
- Keeps current + one previous version (fallback option)
- Prevents accidental removal of active kernel
- Frees up significant `/boot` partition space

### 4. System Logs & Crash Dumps
Manages system logging and diagnostic files:
- **Journald vacuum:** Limits systemd journal to 100MB
- **Core dumps:** Removes `/var/lib/systemd/coredump` files
- **Rotated logs:** Cleans compressed `.gz` and numbered log files
- Preserves recent logs for troubleshooting

### 5. Package Manager Config Artifacts
Removes leftover configuration files from package updates:
- **APT:** `.dpkg-old`, `.dpkg-dist`, `.ucf-old`
- **DNF/YUM/Zypper:** `.rpmnew`, `.rpmsave`
- **Pacman:** `.pacnew`, `.pacsave`
- Safe to delete - no impact on active configurations

### 6. Container System Cleanup
Optimizes containerized application storage:
- **Flatpak:** Removes unused runtimes and repairs installations
- **Snap:** Deletes old revisions of installed snaps
- **Docker:** Prunes dangling images, stopped containers, unused networks
- **Podman:** System prune (images, containers, networks)
- **Safety:** Volumes preserved unless `--unsafe` flag used

### 7. Filesystem Optimization
Btrfs-specific optimization (if applicable):
- **Balance operations:** Rebalances data chunks for better space utilization
- **Safety check:** Skips if disk usage >90% (prevents full-disk issues)
- **Metadata optimization:** Balances metadata chunks separately
- Only runs on Btrfs filesystems

### 8. Development Tool Caches
Cleans language-specific package caches:
- **npm:** `npm cache clean --force`
- **pip/pip3:** `pip cache purge`
- **Go:** `go clean -modcache`
- **Cargo:** Cleans registry cache and source files
- Processes both system-wide and per-user caches

### 9. User Trash & Thumbnails
Empties user desktop environment caches:
- **Trash directories:** `.local/share/Trash/*`
- **Thumbnail cache:** `.cache/thumbnails`
- Processes all users with UID ≥ 1000
- Safe deletion - equivalent to "Empty Trash"

### 10. Browser Cache Cleanup
Cleans web browser caches while preserving important data:

**What is PRESERVED:**
- ✅ Passwords and login credentials
- ✅ Bookmarks and favorites
- ✅ Browsing history
- ✅ Cookies and sessions
- ✅ Extensions and add-ons
- ✅ User profiles and settings

**What is CLEANED:**
- **Firefox:** `cache2`, `Cache`, `OfflineCache`
- **Chromium-based:** Chrome, Brave, Edge, Vivaldi, Opera caches
- **Code caches:** JavaScript compilation caches

### 11. Temporary Files (Age-Based)
Removes old temporary files using configurable age thresholds:
- **`/tmp`:** Files older than 7 days
- **`/var/tmp`:** Files older than 30 days
- **User caches:** Files in `~/.cache` older than 30 days
- Respects systemd-tmpfiles if configured

### 12. Cleanup Summary
Generates comprehensive cleanup report:
- Disk space analysis (before/after comparison)
- Files and packages removed counts
- Container image statistics
- Log file location for detailed review

---

## 📊 Sample Output

```
╔══════════════════════════════════════════════════════════════════════════════╗
│                 UNIVERSAL LINUX CLEANUP & OPTIMIZATION v3.0                  │
╚══════════════════════════════════════════════════════════════════════════════╝

    [INFO] Detecting system configuration...
           Distribution: Ubuntu 22.04.3 LTS (ubuntu)
           Package Manager: apt
           Kernel: 5.15.0-89-generic

──────────────────────────────────────────────────────────────────────────────────
[STEP 1/12] Package Manager Cache Cleanup
──────────────────────────────────────────────────────────────────────────────────
    [INFO] Cleaning APT cache...
    [DONE] APT cache cleaned

[STEP 2/12] Orphaned Package Removal
──────────────────────────────────────────────────────────────────────────────────
    [WARN] Removing orphaned packages with 'apt autoremove'
    [DONE] Orphaned packages removed

...

╔══════════════════════════════════════════════════════════════════════════════╗
│                             CLEANUP SUMMARY                                  │
╚══════════════════════════════════════════════════════════════════════════════╝

SYSTEM INFORMATION
  Distribution: Ubuntu 22.04.3 LTS (ubuntu)
  Package Manager: apt
  Running Kernel: 5.15.0-89-generic

DISK SPACE ANALYSIS
  Root Partition: 12.5G free / 50G total (Used: 35.2G - 71%)
  Space Freed: ~2.8 GB

CLEANUP STATISTICS
  Files Removed: 12,847
  Packages Removed: 23

LOG FILE
  /var/log/linux-cleanup-20250123-143052.log

══════════════════════════════════════════════════════════════════════════════════
✓ SYSTEM CLEANUP COMPLETED SUCCESSFULLY
══════════════════════════════════════════════════════════════════════════════════
```

---

## 🔒 Safety Considerations

### What is ALWAYS Safe
- Running with `--dry-run` flag (simulation mode)
- Package cache cleanup (can be re-downloaded)
- Orphaned package removal (unused dependencies)
- Browser cache cleanup (temporary web files)
- Temporary file cleanup (age-based thresholds)

### What Requires Attention
- **Old kernel removal:** Keeps current + one previous (safe fallback)
- **Container cleanup:** Volumes preserved unless `--unsafe` specified
- **Config artifacts:** Old `.rpmnew`/`.dpkg-old` files (usually safe to remove)

### Never Removed
- Currently running kernel
- Browser passwords, bookmarks, history
- Docker/Podman volumes (without `--unsafe`)
- Active configuration files
- User documents and data

---

## 📝 Logging

Every script execution creates a detailed log file:

**Location:** `/var/log/linux-cleanup-YYYYMMDD-HHMMSS.log`

**Log Contents:**
- Timestamp for each operation
- Commands executed (or simulated in dry-run)
- Files and packages removed
- Errors and warnings
- Final summary statistics

**Example:**
```bash
# View the most recent log
sudo tail -f /var/log/linux-cleanup-*.log

# Search all cleanup logs
sudo grep -r "Space Freed" /var/log/linux-cleanup-*.log
```

---

## 🛠️ Troubleshooting

### Script Requires Root Permissions
**Error:** `This script must be run as root`

**Solution:**
```bash
sudo ./cleanup.sh
```

### Package Manager Not Detected
**Error:** `Could not detect package manager`

**Cause:** Unsupported distribution or missing package manager binary

**Solution:** Manually install the appropriate package manager or open an issue

### Dry Run Shows No Changes
**Cause:** System already clean or thresholds not met

**Solution:** This is normal - your system is already optimized

### Permission Denied Errors
**Cause:** Some files/directories require elevated permissions

**Solution:** Ensure you're running with `sudo`

---

## 🤝 Contributing

Contributions are welcome! Here's how you can help:

1. **Fork the repository**
2. **Create a feature branch:** `git checkout -b feature/new-cleanup-module`
3. **Make your changes** and test thoroughly
4. **Commit your changes:** `git commit -am 'Add new cleanup module'`
5. **Push to the branch:** `git push origin feature/new-cleanup-module`
6. **Submit a Pull Request**

### Areas for Contribution
- Support for additional distributions (Gentoo, Void, etc.)
- New cleanup modules (systemd timers, logs, etc.)
- Improved error handling
- Translation/localization
- Performance optimizations

---

## 📜 License

This project is licensed under the **MIT License** - see the [LICENSE](LICENSE) file for details.

**Summary:** You are free to use, modify, and distribute this script, even for commercial purposes, with attribution.

---

## ⚠️ Disclaimer

This script is provided "as is" without warranty of any kind. While it includes extensive safety measures:

- **Always run with `--dry-run` first** on production systems
- **Review the log files** after execution
- **Maintain backups** of critical data
- **Test in a VM** if uncertain about your environment

The authors are not responsible for any data loss or system issues arising from use of this script.

---

## 📞 Support

- **Issues:** [GitHub Issues](https://github.com/0nyxl/universal-linux-cleaner/issues)
- **Discussions:** [GitHub Discussions](https://github.com/0nyxl/universal-linux-cleaner/discussions)
- **Security:** For security vulnerabilities, please email privately rather than opening a public issue

---

## 🌟 Acknowledgments

- Inspired by various distribution-specific cleanup utilities
- Community feedback and contributions
- Open-source ecosystem tools (Docker, Flatpak, systemd)

---

## 📈 Roadmap

- [ ] GUI version with progress visualization
- [ ] Systemd timer integration for automatic scheduled cleanups
- [ ] Cloud VM optimizations (AWS, GCP, Azure)
- [ ] Extended container support (LXC/LXD, Kubernetes)
- [ ] Backup integration before cleanup operations
- [ ] Web dashboard for remote monitoring

---

**Star ⭐ this repository if you find it useful!!!**
