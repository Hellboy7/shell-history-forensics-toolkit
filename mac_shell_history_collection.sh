#!/bin/bash

# Create output folder: /tmp/<hostname>_shellhistory_<timestamp>
HOSTNAME=$(hostname)
TIMESTAMP=$(date +"%s")
OUTPUT_DIR="/tmp/${HOSTNAME}_shellhistory_${TIMESTAMP}"
mkdir -p "$OUTPUT_DIR"

# Shell history files relative to each user's home directory
# Format: "ShellName:rel_path1 rel_path2 ..."
SHELLS=(
    "bash:.bash_history"
    "zsh:.zsh_history .zhistory"
    "fish:.config/fish/fish_history"
    "PowerShell:.local/share/powershell/PSReadLine/ConsoleHost_history.txt"
    "sh:.sh_history"
    "ksh:.ksh_history"
    "tcsh:.tcsh_history .history"
    "csh:.history"
)

# Track paths already collected to avoid duplicates in fallback scan
COLLECTED_PATHS=()

collect_known_shells_for_user() {
    local username="$1"
    local user_home="$2"

    for entry in "${SHELLS[@]}"; do
        shell_name="${entry%%:*}"
        rel_paths="${entry#*:}"

        for rel_path in $rel_paths; do
            full_path="$user_home/$rel_path"
            [ -f "$full_path" ] || continue

            dest="$OUTPUT_DIR/$username/$shell_name"
            mkdir -p "$dest"
            cp "$full_path" "$dest/$(basename "$full_path")" 2>/dev/null \
                || echo "[WARN] Could not copy $full_path"
            COLLECTED_PATHS+=("$full_path")
        done
    done
}

derive_shell_name() {
    local filepath="$1"
    local fname parent derived

    fname=$(basename "$filepath")
    parent=$(basename "$(dirname "$filepath")")

    # Try to extract name from filename: strip leading dot, _history/.history suffix
    derived="${fname#.}"
    derived="${derived%_history}"
    derived="${derived%.history}"

    # Valid name = starts with letter, only letters/digits/underscore, 2-30 chars, not a UUID
    if echo "$derived" | grep -qE '^[a-zA-Z][a-zA-Z0-9_]{1,29}$'; then
        echo "$derived"
        return
    fi

    # Filename wasn't useful (e.g. UUID) — try parent directory name instead
    derived="${parent#.}"   # strip leading dot from dir name (e.g. .zsh_sessions → zsh_sessions)
    if echo "$derived" | grep -qE '^[a-zA-Z][a-zA-Z0-9_]{1,29}$'; then
        echo "$derived"
        return
    fi

    echo "unknown"
}

collect_fallback_for_user() {
    local username="$1"
    local user_home="$2"

    find "$user_home" -maxdepth 3 \
        \( -name "*_history" -o -name "*history*" \) \
        -type f 2>/dev/null \
    | while read -r f; do
        # Skip Trash — deleted files are not forensic history artifacts
        case "$f" in */.Trash/*) continue ;; esac

        # Skip already-collected paths
        already=0
        for collected in "${COLLECTED_PATHS[@]}"; do
            [ "$f" = "$collected" ] && already=1 && break
        done
        [ "$already" -eq 1 ] && continue

        # Skip non-text files
        file "$f" 2>/dev/null | grep -qi "text" || continue

        # Skip script files — .sh/.py/.rb etc are code, not history data
        case "$f" in *.sh|*.py|*.rb|*.pl|*.zsh|*.bash) continue ;; esac

        # Derive a meaningful shell/app name instead of generic "fallback"
        shell_name=$(derive_shell_name "$f")

        dest="$OUTPUT_DIR/$username/$shell_name"
        mkdir -p "$dest"
        cp "$f" "$dest/$(basename "$f")" 2>/dev/null \
            || echo "[WARN] Could not copy $f"
    done
}

# Iterate all user home directories under /Users/
for user_home in /Users/*/; do
    user_home="${user_home%/}"   # strip trailing slash so stored paths match find output
    username=$(basename "$user_home")

    # Skip macOS system entries
    case "$username" in
        Shared|.localized|Guest) continue ;;
    esac

    [ -d "$user_home" ] || continue

    collect_known_shells_for_user "$username" "$user_home"
    collect_fallback_for_user     "$username" "$user_home"
done

# Also collect root's history — root's home is /var/root, not under /Users/
if [ -d "/var/root" ]; then
    collect_known_shells_for_user "root" "/var/root"
    collect_fallback_for_user     "root" "/var/root"
fi

# Zip with password, delete original folder
ZIP_FILE="${OUTPUT_DIR}.zip"
FOLDER_NAME="${HOSTNAME}_shellhistory_${TIMESTAMP}"
(cd /tmp && zip -r -P "infected" "$ZIP_FILE" "$FOLDER_NAME") > /dev/null 2>&1
rm -rf "$OUTPUT_DIR"

echo ""
echo "=== Collection Complete ==="
echo "File : $ZIP_FILE"
echo ""
echo "Once zip is copied, delete it with:"
echo "  rm -f \"$ZIP_FILE\""
echo ""
echo "Also delete this script from the device:"
echo "  rm -f \"$0\""
