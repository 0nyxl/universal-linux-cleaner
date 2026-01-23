#!/bin/bash

# ==============================================================================
#  UNIVERSAL LINUX CLEANUP & OPTIMIZATION SCRIPT
#  Version: 3.0
#  Author: Systems Engineering Team
#  License: MIT
#
#  Supports: Debian/Ubuntu (APT), Fedora/RHEL (DNF/YUM), Arch (Pacman), 
#            openSUSE (Zypper)
#  Features: Auto-detection, dry-run mode, comprehensive logging, safe cleanup
# ==============================================================================

set -euo pipefail

# ==============================================================================
# CONFIGURATION
# ==============================================================================

readonly SCRIPT_VERSION="3.0"
readonly LOG_DIR="/var/log"
readonly LOG_FILE="${LOG_DIR}/linux-cleanup-$(date +%Y%m%d-%H%M%S).log"

# Runtime flags
DRY_RUN=false
UNSAFE_MODE=false
SKIP_CONFIRMATION=false

# System detection variables
DISTRO_ID=""
DISTRO_NAME=""
PKG_MANAGER=""

# Cleanup statistics
SPACE_BEFORE=0
SPACE_AFTER=0
FILES_REMOVED=0
PACKAGES_REMOVED=0

# Age thresholds for temp file cleanup (in days)
readonly TMP_AGE_DAYS=7
readonly VAR_TMP_AGE_DAYS=30
readonly USER_CACHE_AGE_DAYS=30

# ==============================================================================
# TERMINAL FORMATTING
# ==============================================================================

# Terminal width detection
TERM_WIDTH=$(tput cols 2>/dev/null || echo 80)

# Color codes
readonly BOLD='\033[1m'
readonly DIM='\033[2m'
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly MAGENTA='\033[0;35m'
readonly GRAY='\033[0;90m'
readonly WHITE='\033[1;37m'
readonly NC='\033[0m' # No Color

# Box drawing characters (Unicode)
readonly BOX_TL="┌"  # Top-left
readonly BOX_TR="┐"  # Top-right
readonly BOX_BL="└"  # Bottom-left
readonly BOX_BR="┘"  # Bottom-right
readonly BOX_H="─"   # Horizontal
readonly BOX_V="│"   # Vertical
readonly BOX_VR="├"  # Vertical-right
readonly BOX_VL="┤"  # Vertical-left

# ==============================================================================
# UTILITY FUNCTIONS - OUTPUT & FORMATTING
# ==============================================================================

# Print a horizontal line
print_line() {
    local char="${1:-$BOX_H}"
    printf "${char}%.0s" $(seq 1 "$TERM_WIDTH")
    echo
}

# Print a centered box header
print_box_header() {
    local title="$1"
    local title_len=${#title}
    local padding=$(( (TERM_WIDTH - title_len - 4) / 2 ))
    
    echo -e "${BOLD}${BLUE}"
    echo -n "$BOX_TL"
    printf "${BOX_H}%.0s" $(seq 1 $((TERM_WIDTH - 2)))
    echo "$BOX_TR"
    
    echo -n "$BOX_V"
    printf "%${padding}s" ""
    echo -n "  $title  "
    printf "%$((TERM_WIDTH - padding - title_len - 5))s" ""
    echo "$BOX_V"
    
    echo -n "$BOX_BL"
    printf "${BOX_H}%.0s" $(seq 1 $((TERM_WIDTH - 2)))
    echo -e "$BOX_BR${NC}"
}

# Print a section header with step number
print_section() {
    local step="$1"
    local title="$2"
    echo
    echo -e "${BOLD}${CYAN}[$step]${NC} ${BOLD}$title${NC}"
    echo -e "${GRAY}$(print_line)${NC}"
}

# Logging functions with both console and file output
log() {
    local msg="$1"
    echo -e "${BLUE}    [INFO]${NC} $msg" | tee -a "$LOG_FILE"
}

log_detail() {
    local msg="$1"
    echo -e "${GRAY}           $msg${NC}" | tee -a "$LOG_FILE"
}

warning() {
    local msg="$1"
    echo -e "${YELLOW}    [WARN]${NC} $msg" | tee -a "$LOG_FILE"
}

error() {
    local msg="$1"
    echo -e "${RED}    [ERROR]${NC} $msg" | tee -a "$LOG_FILE"
}

success() {
    local msg="$1"
    echo -e "${GREEN}    [DONE]${NC} $msg" | tee -a "$LOG_FILE"
}

# ==============================================================================
# UTILITY FUNCTIONS - SYSTEM DETECTION
# ==============================================================================

# Detect Linux distribution and package manager
detect_system() {
    log "Detecting system configuration..."
    
    # Detect distribution from /etc/os-release
    if [ -f /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        DISTRO_ID="${ID:-unknown}"
        DISTRO_NAME="${NAME:-Unknown Linux}"
    elif [ -f /etc/redhat-release ]; then
        DISTRO_ID="rhel"
        DISTRO_NAME="Red Hat Enterprise Linux"
    elif [ -f /etc/debian_version ]; then
        DISTRO_ID="debian"
        DISTRO_NAME="Debian"
    else
        DISTRO_ID="unknown"
        DISTRO_NAME="Unknown Linux"
    fi
    
    # Detect package manager
    if command -v dnf &> /dev/null; then
        PKG_MANAGER="dnf"
    elif command -v yum &> /dev/null; then
        PKG_MANAGER="yum"
    elif command -v apt-get &> /dev/null; then
        PKG_MANAGER="apt"
    elif command -v pacman &> /dev/null; then
        PKG_MANAGER="pacman"
    elif command -v zypper &> /dev/null; then
        PKG_MANAGER="zypper"
    else
        PKG_MANAGER="unknown"
        warning "Could not detect package manager"
    fi
    
    log_detail "Distribution: $DISTRO_NAME ($DISTRO_ID)"
    log_detail "Package Manager: $PKG_MANAGER"
    log_detail "Kernel: $(uname -r)"
}

# ==============================================================================
# UTILITY FUNCTIONS - EXECUTION & CLEANUP
# ==============================================================================

# Execute command or simulate in dry-run mode
execute() {
    if $DRY_RUN; then
        log_detail "DRY RUN: Would execute: $*"
        return 0
    else
        "$@"
    fi
}

# Safe directory cleanup using find (avoids .* glob issues)
safe_cleanup_dir() {
    local target_dir="$1"
    local description="${2:-directory}"
    
    if [ ! -d "$target_dir" ]; then
        return 0
    fi
    
    if $DRY_RUN; then
        local item_count
        item_count=$(find "$target_dir" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l)
        if [ "$item_count" -gt 0 ]; then
            log_detail "Would clean $description: $target_dir ($item_count items)"
        fi
    else
        local removed_count
        removed_count=$(find "$target_dir" -mindepth 1 2>/dev/null | wc -l)
        find "$target_dir" -mindepth 1 -delete 2>/dev/null || true
        FILES_REMOVED=$((FILES_REMOVED + removed_count))
    fi
}

# Get current disk usage in KB
get_disk_usage() {
    df / | tail -1 | awk '{print $3}'
}

# ==============================================================================
# CLEANUP MODULES - PACKAGE MANAGEMENT
# ==============================================================================

# Clean package manager caches
cleanup_package_cache() {
    print_section "STEP 1/12" "Package Manager Cache Cleanup"
    
    case $PKG_MANAGER in
        dnf|yum)
            log "Cleaning DNF/YUM cache..."
            execute "$PKG_MANAGER" clean all
            success "DNF/YUM cache cleaned"
            ;;
        apt)
            log "Cleaning APT cache..."
            execute apt-get clean
            execute apt-get autoclean
            success "APT cache cleaned"
            ;;
        pacman)
            log "Cleaning Pacman cache..."
            if command -v paccache &> /dev/null; then
                warning "Keeping 3 most recent package versions"
                execute paccache -r
                execute paccache -ruk0  # Remove all uninstalled
            else
                warning "paccache not found, skipping cache cleanup"
            fi
            success "Pacman cache cleaned"
            ;;
        zypper)
            log "Cleaning Zypper cache..."
            execute zypper clean --all
            success "Zypper cache cleaned"
            ;;
        *)
            warning "Unknown package manager, skipping cache cleanup"
            ;;
    esac
}

# Remove orphaned/unneeded packages
cleanup_orphaned_packages() {
    print_section "STEP 2/12" "Orphaned Package Removal"
    
    case $PKG_MANAGER in
        dnf|yum)
            warning "Removing orphaned packages with '$PKG_MANAGER autoremove'"
            
            if $DRY_RUN; then
                local orphan_count
                orphan_count=$("$PKG_MANAGER" repoquery --unneeded 2>/dev/null | wc -l || echo 0)
                if [ "$orphan_count" -gt 0 ]; then
                    log_detail "Would remove approximately $orphan_count orphaned packages"
                fi
            else
                execute "$PKG_MANAGER" autoremove -y
                success "Orphaned packages removed"
            fi
            ;;
        apt)
            warning "Removing orphaned packages with 'apt autoremove'"
            
            if $DRY_RUN; then
                local orphan_list
                orphan_list=$(apt-get --dry-run autoremove 2>/dev/null | grep -Po '^\s+\K[^ ]+' || true)
                if [ -n "$orphan_list" ]; then
                    log_detail "Would remove packages:"
                    echo "$orphan_list" | head -10 | while read -r pkg; do
                        log_detail "  - $pkg"
                    done
                fi
            else
                execute apt-get autoremove -y
                success "Orphaned packages removed"
            fi
            ;;
        pacman)
            log "Checking for orphaned packages..."
            
            if $DRY_RUN; then
                local orphans
                orphans=$(pacman -Qdtq 2>/dev/null || true)
                if [ -n "$orphans" ]; then
                    log_detail "Would remove orphaned packages:"
                    echo "$orphans" | head -10 | while read -r pkg; do
                        log_detail "  - $pkg"
                    done
                fi
            else
                local orphans
                orphans=$(pacman -Qdtq 2>/dev/null || true)
                if [ -n "$orphans" ]; then
                    echo "$orphans" | xargs pacman -Rns --noconfirm 2>/dev/null || true
                    success "Orphaned packages removed"
                else
                    success "No orphaned packages found"
                fi
            fi
            ;;
        zypper)
            log "Removing orphaned packages..."
            
            if ! $DRY_RUN; then
                zypper packages --orphaned | awk 'NR>2 {print $5}' | \
                    xargs -r zypper remove -y 2>/dev/null || true
                success "Orphaned packages removed"
            else
                log_detail "Would remove orphaned packages"
            fi
            ;;
        *)
            warning "Orphaned package removal not supported for $PKG_MANAGER"
            ;;
    esac
}

# Remove old kernels (keeping current and one previous)
cleanup_old_kernels() {
    print_section "STEP 3/12" "Old Kernel Removal"
    
    local running_kernel
    running_kernel=$(uname -r)
    log_detail "Currently running kernel: $running_kernel"
    
    case $PKG_MANAGER in
        dnf|yum)
            local old_kernels
            old_kernels=$("$PKG_MANAGER" repoquery --installonly --latest-limit=-2 -q 2>/dev/null | \
                grep -v "$running_kernel" || true)
            
            if [ -n "$old_kernels" ]; then
                log "Found old kernels to remove:"
                echo "$old_kernels" | while read -r kernel; do
                    log_detail "$kernel"
                done
                
                # Safety check: ensure we're not removing running kernel
                if echo "$old_kernels" | grep -q "$running_kernel"; then
                    error "SAFETY VIOLATION: Attempted to remove running kernel!"
                    return 1
                fi
                
                execute "$PKG_MANAGER" remove $old_kernels -y
                PACKAGES_REMOVED=$((PACKAGES_REMOVED + $(echo "$old_kernels" | wc -l)))
                success "Old kernels removed safely"
            else
                success "No old kernels to remove"
            fi
            ;;
        apt)
            if ! $DRY_RUN; then
                local old_kernels
                old_kernels=$(dpkg --list | grep -E 'linux-image-[0-9]' | \
                    awk '{print $2}' | grep -v "$running_kernel" | \
                    grep -v "linux-image-generic" || true)
                
                if [ -n "$old_kernels" ]; then
                    log "Found old kernels to remove:"
                    echo "$old_kernels" | while read -r kernel; do
                        log_detail "$kernel"
                    done
                    
                    apt-get purge -y $old_kernels 2>/dev/null || true
                    PACKAGES_REMOVED=$((PACKAGES_REMOVED + $(echo "$old_kernels" | wc -l)))
                    success "Old kernels removed"
                else
                    success "No old kernels to remove"
                fi
            else
                log_detail "Would check for and remove old kernels (preserving $running_kernel)"
            fi
            ;;
        pacman)
            warning "Pacman kernel management requires manual intervention"
            log_detail "Use 'pacman -Q linux' to view installed kernels"
            log_detail "Manually remove old kernels with 'pacman -R linux-VERSION'"
            ;;
        zypper)
            log "Checking for old kernels..."
            if ! $DRY_RUN; then
                # Keep running and one previous kernel
                zypper packages --installed | grep 'kernel-default' | \
                    tail -n +3 | awk '{print $3}' | \
                    xargs -r zypper remove -y 2>/dev/null || true
                success "Old kernels removed"
            else
                log_detail "Would remove old kernels (preserving current)"
            fi
            ;;
        *)
            warning "Old kernel removal not supported for $PKG_MANAGER"
            ;;
    esac
}

# ==============================================================================
# CLEANUP MODULES - SYSTEM LOGS & CONFIGS
# ==============================================================================

# Clean system logs and crash dumps
cleanup_system_logs() {
    print_section "STEP 4/12" "System Logs & Crash Dumps"
    
    # Journald vacuum (systemd systems)
    if command -v journalctl &> /dev/null; then
        log "Vacuuming systemd journal (keeping last 100MB)..."
        execute journalctl --vacuum-size=100M
    fi
    
    # Core dumps
    if [ -d /var/lib/systemd/coredump ]; then
        log "Removing core dumps..."
        if $DRY_RUN; then
            local dump_count
            dump_count=$(find /var/lib/systemd/coredump -type f 2>/dev/null | wc -l)
            [ "$dump_count" -gt 0 ] && log_detail "Would remove $dump_count core dump(s)"
        else
            safe_cleanup_dir "/var/lib/systemd/coredump" "core dumps"
        fi
    fi
    
    # Rotated log files
    log "Cleaning old rotated logs..."
    if $DRY_RUN; then
        local log_count
        log_count=$(find /var/log -type f -regex ".*\.\(gz\|[0-9]\)$" 2>/dev/null | wc -l)
        [ "$log_count" -gt 0 ] && log_detail "Would remove $log_count rotated log file(s)"
    else
        find /var/log -type f -regex ".*\.\(gz\|[0-9]\)$" -delete 2>/dev/null || true
    fi
    
    success "System logs cleaned"
}

# Clean package manager configuration artifacts
cleanup_config_artifacts() {
    print_section "STEP 5/12" "Package Manager Config Artifacts"
    
    case $PKG_MANAGER in
        dnf|yum)
            log "Removing RPM config artifacts (.rpmnew, .rpmsave)..."
            if $DRY_RUN; then
                local rpmnew_count rpmsave_count
                rpmnew_count=$(find /etc -name "*.rpmnew" 2>/dev/null | wc -l)
                rpmsave_count=$(find /etc -name "*.rpmsave" 2>/dev/null | wc -l)
                [ "$rpmnew_count" -gt 0 ] && log_detail "Would remove $rpmnew_count .rpmnew files"
                [ "$rpmsave_count" -gt 0 ] && log_detail "Would remove $rpmsave_count .rpmsave files"
            else
                find /etc -name "*.rpmnew" -delete 2>/dev/null || true
                find /etc -name "*.rpmsave" -delete 2>/dev/null || true
            fi
            success "RPM config artifacts removed"
            ;;
        apt)
            log "Removing APT config artifacts (.dpkg-old, .dpkg-dist, .ucf-old)..."
            if $DRY_RUN; then
                local dpkg_old dpkg_dist ucf_old
                dpkg_old=$(find /etc -name "*.dpkg-old" 2>/dev/null | wc -l)
                dpkg_dist=$(find /etc -name "*.dpkg-dist" 2>/dev/null | wc -l)
                ucf_old=$(find /etc -name "*.ucf-old" 2>/dev/null | wc -l)
                [ "$dpkg_old" -gt 0 ] && log_detail "Would remove $dpkg_old .dpkg-old files"
                [ "$dpkg_dist" -gt 0 ] && log_detail "Would remove $dpkg_dist .dpkg-dist files"
                [ "$ucf_old" -gt 0 ] && log_detail "Would remove $ucf_old .ucf-old files"
            else
                find /etc -name "*.dpkg-old" -delete 2>/dev/null || true
                find /etc -name "*.dpkg-dist" -delete 2>/dev/null || true
                find /etc -name "*.ucf-old" -delete 2>/dev/null || true
            fi
            success "APT config artifacts removed"
            ;;
        pacman)
            log "Removing Pacman config artifacts (.pacnew, .pacsave)..."
            if $DRY_RUN; then
                local pacnew_count pacsave_count
                pacnew_count=$(find /etc -name "*.pacnew" 2>/dev/null | wc -l)
                pacsave_count=$(find /etc -name "*.pacsave" 2>/dev/null | wc -l)
                [ "$pacnew_count" -gt 0 ] && log_detail "Would remove $pacnew_count .pacnew files"
                [ "$pacsave_count" -gt 0 ] && log_detail "Would remove $pacsave_count .pacsave files"
            else
                find /etc -name "*.pacnew" -delete 2>/dev/null || true
                find /etc -name "*.pacsave" -delete 2>/dev/null || true
            fi
            success "Pacman config artifacts removed"
            ;;
        zypper)
            log "Removing Zypper config artifacts (.rpmnew, .rpmsave)..."
            if $DRY_RUN; then
                local artifact_count
                artifact_count=$(find /etc -name "*.rpmnew" -o -name "*.rpmsave" 2>/dev/null | wc -l)
                [ "$artifact_count" -gt 0 ] && log_detail "Would remove $artifact_count config artifacts"
            else
                find /etc -name "*.rpmnew" -delete 2>/dev/null || true
                find /etc -name "*.rpmsave" -delete 2>/dev/null || true
            fi
            success "Zypper config artifacts removed"
            ;;
        *)
            log_detail "No config artifact cleanup needed"
            ;;
    esac
}

# ==============================================================================
# CLEANUP MODULES - CONTAINERS
# ==============================================================================

# Clean container systems (Flatpak, Snap, Docker, Podman)
cleanup_containers() {
    print_section "STEP 6/12" "Container System Cleanup"
    
    # Flatpak
    if command -v flatpak &> /dev/null; then
        log "Cleaning Flatpak unused runtimes..."
        if $DRY_RUN; then
            local unused_count
            unused_count=$(flatpak uninstall --unused --assumeno 2>/dev/null | \
                grep -c "^[[:space:]]*[0-9]" || echo "0")
            [ "$unused_count" -gt 0 ] && log_detail "Would remove $unused_count unused runtime(s)"
        else
            flatpak uninstall --unused -y 2>/dev/null || true
            flatpak repair 2>/dev/null || true
        fi
        success "Flatpak cleaned"
    fi
    
    # Snap
    if command -v snap &> /dev/null; then
        log "Cleaning Snap old revisions..."
        if ! $DRY_RUN; then
            snap list --all | awk '/disabled/{print $1, $3}' | \
                while read -r snapname revision; do
                    snap remove "$snapname" --revision="$revision" 2>/dev/null || true
                done
            success "Snap old revisions removed"
        else
            local disabled_count
            disabled_count=$(snap list --all | grep -c "disabled" || echo "0")
            [ "$disabled_count" -gt 0 ] && log_detail "Would remove $disabled_count disabled Snap revision(s)"
        fi
    fi
    
    # Docker
    if command -v docker &> /dev/null; then
        if $UNSAFE_MODE; then
            warning "Pruning Docker (UNSAFE: including volumes)"
            execute docker system prune -a -f --volumes
        else
            log "Pruning Docker (preserving volumes)"
            execute docker system prune -a -f
        fi
        success "Docker cleaned"
    fi
    
    # Podman
    if command -v podman &> /dev/null; then
        if $UNSAFE_MODE; then
            warning "Pruning Podman (UNSAFE: including volumes)"
            execute podman system prune -a -f --volumes
        else
            log "Pruning Podman (preserving volumes)"
            execute podman system prune -a -f
        fi
        success "Podman cleaned"
    fi
}

# ==============================================================================
# CLEANUP MODULES - FILESYSTEM
# ==============================================================================

# Optimize Btrfs filesystem
cleanup_filesystem() {
    print_section "STEP 7/12" "Filesystem Optimization"
    
    if mount | grep -q "on / type btrfs"; then
        local disk_usage
        disk_usage=$(df / | tail -1 | awk '{print $5}' | sed 's/%//')
        
        if [ "$disk_usage" -gt 90 ]; then
            warning "Disk usage >90% ($disk_usage%). Skipping Btrfs balance (unsafe on full drives)"
        else
            log "Btrfs filesystem detected. Performing balance (usage=50)..."
            
            if $DRY_RUN; then
                log_detail "Would balance data chunks: btrfs balance start -dusage=50 /"
                log_detail "Would balance metadata chunks: btrfs balance start -musage=50 /"
            else
                log_detail "Balancing data chunks..."
                btrfs balance start -dusage=50 / 2>&1 | tee -a "$LOG_FILE" || \
                    warning "Data balance failed (non-critical)"
                
                log_detail "Balancing metadata chunks..."
                btrfs balance start -musage=50 / 2>&1 | tee -a "$LOG_FILE" || \
                    warning "Metadata balance failed (non-critical)"
            fi
            
            success "Btrfs balance complete"
        fi
    else
        log_detail "Not using Btrfs, skipping filesystem optimization"
    fi
}

# ==============================================================================
# CLEANUP MODULES - DEVELOPMENT TOOLS
# ==============================================================================

# Clean development tool caches
cleanup_dev_caches() {
    print_section "STEP 8/12" "Development Tool Caches"
    
    # System-wide caches
    log "Cleaning system-wide development caches..."
    
    if command -v npm &> /dev/null; then
        execute npm cache clean --force 2>/dev/null || true
    fi
    
    if command -v pip &> /dev/null; then
        execute pip cache purge 2>/dev/null || true
    fi
    
    if command -v pip3 &> /dev/null; then
        execute pip3 cache purge 2>/dev/null || true
    fi
    
    if command -v go &> /dev/null; then
        execute go clean -modcache 2>/dev/null || true
    fi
    
    # User-specific caches
    log "Cleaning user development caches (npm, pip, go, cargo)..."
    
    getent passwd | while IFS=: read -r username _ uid _ _ homedir _; do
        # Only process regular users (UID >= 1000)
        if [[ $uid -ge 1000 && -d "$homedir" ]]; then
            log_detail "Processing user: $username"
            
            # Define cache directories to clean
            local cache_dirs=(
                ".npm/_cacache"
                ".cache/pip"
                ".cache/go-build"
                ".cargo/registry/cache"
                ".cargo/registry/src"
            )
            
            for cache_dir in "${cache_dirs[@]}"; do
                local full_path="$homedir/$cache_dir"
                if [ -d "$full_path" ]; then
                    safe_cleanup_dir "$full_path" "$username/$cache_dir"
                fi
            done
        fi
    done
    
    success "Development caches cleaned"
}

# ==============================================================================
# CLEANUP MODULES - USER DATA
# ==============================================================================

# Clean user trash and thumbnails
cleanup_user_data() {
    print_section "STEP 9/12" "User Trash & Thumbnails"
    
    getent passwd | while IFS=: read -r username _ uid _ _ homedir _; do
        if [[ $uid -ge 1000 && -d "$homedir" ]]; then
            log_detail "Processing user: $username"
            
            # Trash directories
            if [ -d "$homedir/.local/share/Trash" ]; then
                safe_cleanup_dir "$homedir/.local/share/Trash/files" "$username trash files"
                safe_cleanup_dir "$homedir/.local/share/Trash/info" "$username trash info"
                safe_cleanup_dir "$homedir/.local/share/Trash/expunged" "$username trash expunged"
            fi
            
            # Thumbnail cache
            if [ -d "$homedir/.cache/thumbnails" ]; then
                safe_cleanup_dir "$homedir/.cache/thumbnails" "$username thumbnails"
            fi
        fi
    done
    
    success "User trash and thumbnails cleaned"
}

# Clean browser caches (preserving profiles, passwords, history)
cleanup_browser_caches() {
    print_section "STEP 10/12" "Browser Cache Cleanup"
    
    log "Preserving: profiles, cookies, history, passwords, bookmarks, extensions"
    
    getent passwd | while IFS=: read -r username _ uid _ _ homedir _; do
        if [[ $uid -ge 1000 && -d "$homedir" ]]; then
            log_detail "Processing user: $username"
            
            # Firefox - only clean cache directories
            if [ -d "$homedir/.mozilla/firefox" ]; then
                if ! $DRY_RUN; then
                    # Cache2 (modern Firefox)
                    find "$homedir/.mozilla/firefox" -type d -name "cache2" 2>/dev/null | \
                        while read -r cache_dir; do
                            safe_cleanup_dir "$cache_dir/entries" "Firefox cache2"
                        done
                    
                    # Legacy cache
                    find "$homedir/.mozilla/firefox" -type d -name "Cache" 2>/dev/null | \
                        while read -r cache_dir; do
                            safe_cleanup_dir "$cache_dir" "Firefox Cache"
                        done
                    
                    # Offline cache
                    find "$homedir/.mozilla/firefox" -type d -name "OfflineCache" 2>/dev/null | \
                        while read -r cache_dir; do
                            safe_cleanup_dir "$cache_dir" "Firefox OfflineCache"
                        done
                else
                    log_detail "  Would clean Firefox cache"
                fi
            fi
            
            # Chromium-based browsers
            local chromium_browsers=(
                "google-chrome"
                "chromium"
                "brave-browser"
                "microsoft-edge"
                "vivaldi"
                "opera"
            )
            
            for browser in "${chromium_browsers[@]}"; do
                local browser_found=false
                
                # Check both .cache and .config locations
                for base_dir in "$homedir/.cache/$browser" "$homedir/.config/$browser"; do
                    if [ -d "$base_dir" ]; then
                        browser_found=true
                        
                        if ! $DRY_RUN; then
                            # Clean Cache directories
                            find "$base_dir" -type d -name "Cache" 2>/dev/null | \
                                while read -r cache_dir; do
                                    safe_cleanup_dir "$cache_dir" "$browser Cache"
                                done
                            
                            # Clean Code Cache
                            find "$base_dir" -type d -name "Code Cache" 2>/dev/null | \
                                while read -r cache_dir; do
                                    safe_cleanup_dir "$cache_dir" "$browser Code Cache"
                                done
                        fi
                    fi
                done
                
                if $DRY_RUN && $browser_found; then
                    log_detail "  Would clean $browser cache"
                fi
            done
        fi
    done
    
    success "Browser caches cleaned (profiles/passwords/history preserved)"
}

cleanup_temp_files() {
    print_section "STEP 11/12" "Temporary Files (Age-Based Cleanup)"
    
    warning "Age thresholds: /tmp (${TMP_AGE_DAYS}+ days), /var/tmp (${VAR_TMP_AGE_DAYS}+ days), user caches (${USER_CACHE_AGE_DAYS}+ days)"
    
    # Clean /tmp
    if $DRY_RUN; then
        local tmp_count
        tmp_count=$(find /tmp -type f -atime "+${TMP_AGE_DAYS}" 2>/dev/null | wc -l)
        [ "$tmp_count" -gt 0 ] && log_detail "Would remove $tmp_count file(s) from /tmp"
    else
        find /tmp -type f -atime "+${TMP_AGE_DAYS}" -delete 2>/dev/null || true
    fi
    
    # Clean /var/tmp
    if $DRY_RUN; then
        local vartmp_count
        vartmp_count=$(find /var/tmp -type f -atime "+${VAR_TMP_AGE_DAYS}" 2>/dev/null | wc -l)
        [ "$vartmp_count" -gt 0 ] && log_detail "Would remove $vartmp_count file(s) from /var/tmp"
    else
        find /var/tmp -type f -atime "+${VAR_TMP_AGE_DAYS}" -delete 2>/dev/null || true
    fi
    
    # User cache files
    getent passwd | while IFS=: read -r username _ uid _ _ homedir _; do
        if [[ $uid -ge 1000 && -d "$homedir/.cache" ]]; then
            if $DRY_RUN; then
                local user_cache_count
                user_cache_count=$(find "$homedir/.cache" -type f -atime "+${USER_CACHE_AGE_DAYS}" 2>/dev/null | wc -l)
                [ "$user_cache_count" -gt 0 ] && \
                    log_detail "Would remove $user_cache_count cache file(s) for $username"
            else
                find "$homedir/.cache" -type f -atime "+${USER_CACHE_AGE_DAYS}" -delete 2>/dev/null || true
            fi
        fi
    done
    
    success "Temporary files cleaned"
}

generate_summary() {
    print_section "STEP 12/12" "Generating Cleanup Summary"
    
    SPACE_AFTER=$(get_disk_usage)
    local space_freed_kb=$((SPACE_BEFORE - SPACE_AFTER))
    local space_freed_mb=$((space_freed_kb / 1024))
    
    if ! $DRY_RUN; then
        echo
        print_box_header "CLEANUP SUMMARY"
        echo
        
        echo -e "${BOLD}SYSTEM INFORMATION${NC}"
        echo "  Distribution: $DISTRO_NAME ($DISTRO_ID)"
        echo "  Package Manager: $PKG_MANAGER"
        echo "  Running Kernel: $(uname -r)"
        echo
        
        echo -e "${BOLD}DISK SPACE ANALYSIS${NC}"
        df -h / | awk 'NR==2 {printf "  Root Partition: %s free / %s total (Used: %s - %s)\n", $4, $2, $3, $5}'
        
        if [ $space_freed_mb -gt 0 ]; then
            echo -e "  ${GREEN}Space Freed: ~${space_freed_mb} MB${NC}"
        elif [ $space_freed_mb -lt 0 ]; then
            echo -e "  ${YELLOW}Space Changed: ~$((-space_freed_mb)) MB (log rotation/indexing)${NC}"
        else
            echo "  Space Freed: Minimal change"
        fi
        echo
        
        echo -e "${BOLD}CLEANUP STATISTICS${NC}"
        echo "  Files Removed: $FILES_REMOVED"
        echo "  Packages Removed: $PACKAGES_REMOVED"
        echo
        
        if command -v docker &> /dev/null; then
            local docker_images
            docker_images=$(docker images -q 2>/dev/null | wc -l)
            echo "  Docker Images: $docker_images"
        fi
        
        if command -v podman &> /dev/null; then
            local podman_images
            podman_images=$(podman images -q 2>/dev/null | wc -l)
            echo "  Podman Images: $podman_images"
        fi
        echo
        
        echo -e "${BOLD}LOG FILE${NC}"
        echo "  $LOG_FILE"
        echo
        
        print_line "="
        echo -e "${GREEN}${BOLD}✓ SYSTEM CLEANUP COMPLETED SUCCESSFULLY${NC}"
        print_line "="
        
        log "Cleanup completed successfully"
        
        echo
        read -p "View detailed log file? [y/N] " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            less "$LOG_FILE"
        fi
    else
        echo
        print_box_header "DRY RUN COMPLETED"
        echo
        echo "No changes were made to the system."
        echo
        echo "Review the simulation log at:"
        echo "  $LOG_FILE"
        echo
        echo "To execute the cleanup, run:"
        echo "  $0"
        echo
        print_line "="
    fi
}

show_usage() {
    cat << EOF
Universal Linux Cleanup & Optimization Script v${SCRIPT_VERSION}

USAGE:
    $0 [OPTIONS]

OPTIONS:
    --dry-run           Simulate cleanup without making changes
    --unsafe            Enable risky operations (remove Docker volumes, etc.)
    --yes               Skip confirmation prompt
    -h, --help          Show this help message

EXAMPLES:
    $0                  Run interactive cleanup
    $0 --dry-run        Preview what will be cleaned
    $0 --unsafe         Run with volume deletion enabled

SUPPORTED DISTRIBUTIONS:
    - Debian/Ubuntu (APT)
    - Fedora/RHEL/CentOS (DNF/YUM)
    - Arch Linux (Pacman)
    - openSUSE (Zypper)

CLEANUP OPERATIONS:
    1. Package manager caches
    2. Orphaned packages
    3. Old kernels (preserving current)
    4. System logs and crash dumps
    5. Config artifacts (.rpmnew, .dpkg-old, etc.)
    6. Containers (Flatpak, Snap, Docker, Podman)
    7. Btrfs filesystem balance
    8. Development caches (npm, pip, go, cargo)
    9. User trash and thumbnails
   10. Browser caches (preserving profiles)
   11. Temporary files (age-based)

SAFETY:
    - Running kernel is never removed
    - Browser profiles/passwords/history preserved
    - Docker/Podman volumes preserved (unless --unsafe)
    - Dry-run mode available for safe testing

EOF
}

parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --unsafe)
                UNSAFE_MODE=true
                shift
                ;;
            --yes|-y)
                SKIP_CONFIRMATION=true
                shift
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    done
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root"
        echo "Please run with: sudo $0"
        exit 1
    fi
}

show_banner() {
    clear
    print_box_header "UNIVERSAL LINUX CLEANUP & OPTIMIZATION v${SCRIPT_VERSION}"
    echo
}

show_intro() {
    echo -e "${BOLD}FEATURES:${NC}"
    echo "  • Multi-distribution support (Debian, Fedora, Arch, openSUSE)"
    echo "  • Safe dry-run mode for testing"
    echo "  • Comprehensive logging"
    echo "  • Smart kernel management"
    echo "  • Browser cache cleanup (preserves profiles)"
    echo
    
    if $DRY_RUN; then
        echo -e "${YELLOW}${BOLD}MODE: DRY RUN${NC} ${YELLOW}(Simulation only - no changes)${NC}"
    fi
    
    if $UNSAFE_MODE; then
        echo -e "${RED}${BOLD}MODE: UNSAFE${NC} ${RED}(Will remove Docker/Podman volumes)${NC}"
    fi
    
    echo
}

confirm_execution() {
    if $SKIP_CONFIRMATION; then
        return 0
    fi
    
    print_line "="
    echo -e "${BOLD}${YELLOW}WARNING: This will clean system files, caches, and containers.${NC}"
    echo
    read -p "Do you want to proceed? [y/N] " -n 1 -r
    echo
    print_line "="
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log "Operation cancelled by user"
        exit 0
    fi
}

main() {
    parse_arguments "$@"
    check_root
    show_banner
    detect_system
    show_intro
    confirm_execution
    
    log "Starting system cleanup (Version $SCRIPT_VERSION)"
    log "Mode: DRY_RUN=$DRY_RUN, UNSAFE=$UNSAFE_MODE"
    
    SPACE_BEFORE=$(get_disk_usage)
    
    cleanup_package_cache
    cleanup_orphaned_packages
    cleanup_old_kernels
    cleanup_system_logs
    cleanup_config_artifacts
    cleanup_containers
    cleanup_filesystem
    cleanup_dev_caches
    cleanup_user_data
    cleanup_browser_caches
    cleanup_temp_files
    generate_summary
}

main "$@"
