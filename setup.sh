#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/dotfiles"
# Packages mirror $HOME: <pkg>/.config/<name> -> ~/.config/<name>, <pkg>/.zshenv -> ~/.zshenv
TARGET_DIR="$HOME"
BACKUP_DIR="$HOME/.dotfiles_backup/$(date +%Y-%m-%d_%H%M%S)"

PACKAGES=(
    alacritty
    autorandr
    ghostty
    gxkb
    i3
    i3status
    kitty
    nvim
    tmux
    zsh
)

usage() {
    echo "Usage: $(basename "$0") [--all | --only <pkg1> <pkg2> ...]"
    exit 1
}

# Ensure GNU stow is installed
if ! command -v stow &>/dev/null; then
    echo "❌ stow not found!"
    if grep -qi arch /etc/os-release; then
        echo "→ Installing stow with pacman..."
        sudo pacman -Sy --needed stow
    else
        echo "Please install stow manually."
        exit 1
    fi
fi

# Backup function
backup_if_exists() {
    local target="$1"
    if [ -e "$target" ] && [ ! -L "$target" ]; then
        mkdir -p "$BACKUP_DIR"
        echo "⚠️  Backing up existing $target → $BACKUP_DIR"
        mv "$target" "$BACKUP_DIR/"
    fi
}

# Parse args
if [[ $# -eq 0 ]]; then
    usage
fi

case "$1" in
    --all)
        SELECTED_PKGS=("${PACKAGES[@]}")
        ;;
    --only)
        shift
        [[ $# -eq 0 ]] && usage
        SELECTED_PKGS=("$@")
        ;;
    *)
        usage
        ;;
esac

echo "📂 Dotfiles directory: $DOTFILES_DIR"
echo "🎯 Target config dir: $TARGET_DIR"
echo "📦 Packages to stow: ${SELECTED_PKGS[*]}"
echo

cd "$DOTFILES_DIR" || {
    echo "❌ Failed to cd into $DOTFILES_DIR"
    exit 1
}

for pkg in "${SELECTED_PKGS[@]}"; do
    if [ ! -d "$pkg" ]; then
        echo "❌ No package directory: $DOTFILES_DIR/$pkg"
        exit 1
    fi

    echo "→ Preparing $pkg"
    # Move aside real files/dirs that the package's top-level entries would replace
    # (e.g. ~/.config/i3, ~/.zshenv); existing symlinks are left for stow to handle.
    shopt -s dotglob nullglob
    for entry in "$pkg"/* "$pkg"/.config/*; do
        rel="${entry#"$pkg"/}"
        [ "$rel" = ".config" ] && continue
        backup_if_exists "$TARGET_DIR/$rel"
    done
    shopt -u dotglob nullglob

    echo "→ Stowing $pkg"
    stow -v -R -t "$TARGET_DIR" "$pkg"
done

echo
echo "✅ All selected packages have been stowed successfully."
