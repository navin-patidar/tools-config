RESTIC_BACKUP_DEST="/run/media/navin/ex-hd-navin/google_backup/gdrive"
export RESTIC_PASSWORD_FILE="${HOME}/.config/restic/password"
RESTIC_SOURCE="${HOME}/gdrive"

restic-init() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: restic-init"
    echo "Initialize a restic repository at \$RESTIC_BACKUP_DEST."
    echo "Prompts for a password if no password file exists."
    return 0
  }
  if [[ ! -f "$RESTIC_PASSWORD_FILE" ]]; then
    mkdir -p "$(dirname "$RESTIC_PASSWORD_FILE")"
    echo "Enter password for restic repository:"
    read -rs password
    echo
    echo "$password" > "$RESTIC_PASSWORD_FILE"
    chmod 600 "$RESTIC_PASSWORD_FILE"
  fi

  if ! restic -r "$RESTIC_BACKUP_DEST" snapshots &>/dev/null; then
    echo "Initializing restic repository at $RESTIC_BACKUP_DEST ..."
    RESTIC_PASSWORD_FILE="$RESTIC_PASSWORD_FILE" \
      restic init --repo "$RESTIC_BACKUP_DEST"
  else
    echo "Repository already initialized at $RESTIC_BACKUP_DEST"
  fi
}

restic-backup-gdrive() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: restic-backup-gdrive"
    echo "Back up \$RESTIC_SOURCE to restic repository at \$RESTIC_BACKUP_DEST."
    echo "Tags the snapshot with the current date."
    return 0
  }
  if ! command -v restic &>/dev/null; then
    echo "restic not installed."
    return 1
  fi

  if [[ ! -d "$RESTIC_BACKUP_DEST" ]]; then
    echo "Backup destination not found: $RESTIC_BACKUP_DEST"
    echo "Make sure the external drive is mounted."
    return 1
  fi

  if [[ ! -f "$RESTIC_PASSWORD_FILE" ]]; then
    echo "No password file found. Run restic-init first."
    return 1
  fi

  if ! restic -r "$RESTIC_BACKUP_DEST" snapshots &>/dev/null; then
    echo "Repository not initialized. Run restic-init first."
    return 1
  fi

  RESTIC_PASSWORD_FILE="$RESTIC_PASSWORD_FILE" \
    restic backup \
    --repo "$RESTIC_BACKUP_DEST" \
    --tag "gdrive-$(date +%Y-%m-%d)" \
    --verbose \
    "$RESTIC_SOURCE"
}

restic-status() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: restic-status"
    echo "List snapshots in the restic repository."
    return 0
  }
  if [[ ! -f "$RESTIC_PASSWORD_FILE" ]]; then
    echo "No password file found."
    return 1
  fi

  RESTIC_PASSWORD_FILE="$RESTIC_PASSWORD_FILE" \
    restic -r "$RESTIC_BACKUP_DEST" snapshots
}

restic-restore-gdrive() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: restic-restore-gdrive [target]"
    echo "  target  Restore destination (default: \$RESTIC_SOURCE.restore)"
    echo ""
    echo "Restore the latest snapshot from the restic repository."
    return 0
  }
  local target="${1:-${RESTIC_SOURCE}.restore}"

  if [[ ! -f "$RESTIC_PASSWORD_FILE" ]]; then
    echo "No password file found."
    return 1
  fi

  RESTIC_PASSWORD_FILE="$RESTIC_PASSWORD_FILE" \
    restic restore latest \
    --repo "$RESTIC_BACKUP_DEST" \
    --target "$target"

  echo "Restored to: $target"
}

restic-check() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: restic-check"
    echo "Check the restic repository integrity."
    return 0
  }
  if [[ ! -f "$RESTIC_PASSWORD_FILE" ]]; then
    echo "No password file found."
    return 1
  fi

  RESTIC_PASSWORD_FILE="$RESTIC_PASSWORD_FILE" \
    restic -r "$RESTIC_BACKUP_DEST" check
}

restic-env() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: restic-env"
    echo "Show restic environment variables, configuration, and default paths."
    return 0
  }

  local cache_dir="${RESTIC_CACHE_DIR:-${XDG_CACHE_HOME:-${HOME}/.cache}/restic}"
  local restore_default="${RESTIC_SOURCE}.restore"
  local cron_script="${HOME}/.local/bin/restic-backup-gdrive"
  local cron_log="${HOME}/.local/share/restic-backup.log"
  local rc_file="${TOOLS_CONFIG_DIR:+$TOOLS_CONFIG_DIR/configs/restic/restic.rc.sh}"

  _path_state() {
    if [[ -d "$1" ]]; then
      echo "dir, exists"
    elif [[ -f "$1" ]]; then
      echo "file, exists"
    else
      echo "missing"
    fi
  }

  echo "=== Restic Environment Variables ==="
  printf "  %-24s = %s\n" "RESTIC_BACKUP_DEST" "${RESTIC_BACKUP_DEST:-<unset>}"
  printf "  %-24s = %s\n" "RESTIC_SOURCE" "${RESTIC_SOURCE:-<unset>}"
  printf "  %-24s = %s\n" "RESTIC_PASSWORD_FILE" "${RESTIC_PASSWORD_FILE:-<unset>}"

  local extra_vars
  extra_vars="$(env | grep '^RESTIC_' | grep -Ev '^RESTIC_(BACKUP_DEST|SOURCE|PASSWORD_FILE)=' | sort)"
  if [[ -n "$extra_vars" ]]; then
    local line key val
    while IFS='=' read -r key val; do
      [[ "$key" == "RESTIC_PASSWORD" ]] && val="<redacted>"
      printf "  %-24s = %s\n" "$key" "$val"
    done <<< "$extra_vars"
  fi

  echo ""
  echo "=== Restic Configuration ==="
  if command -v restic &>/dev/null; then
    printf "  %-24s : %s\n" "Binary" "$(command -v restic)"
    printf "  %-24s : %s\n" "Version" "$(restic version 2>/dev/null | head -n 1)"
  else
    printf "  %-24s : %s\n" "Binary" "not installed"
  fi
  [[ -n "$rc_file" ]] && printf "  %-24s : %s\n" "Config script" "$rc_file"
  if [[ -f "$RESTIC_PASSWORD_FILE" ]]; then
    local perms
    perms="$(stat -c '%a' "$RESTIC_PASSWORD_FILE" 2>/dev/null || stat -f '%Lp' "$RESTIC_PASSWORD_FILE" 2>/dev/null)"
    printf "  %-24s : present (mode %s)\n" "Password file" "${perms:-unknown}"
  else
    printf "  %-24s : missing\n" "Password file"
  fi
  if command -v crontab &>/dev/null; then
    local cron_entry
    cron_entry="$(crontab -l 2>/dev/null | grep -i 'restic' | head -n 1)"
    printf "  %-24s : %s\n" "Cron job" "${cron_entry:-none}"
  fi

  echo ""
  echo "=== Restic Default Paths ==="
  printf "  %-24s : %s [%s]\n" "Backup destination" "$RESTIC_BACKUP_DEST" "$(_path_state "$RESTIC_BACKUP_DEST")"
  printf "  %-24s : %s [%s]\n" "Backup source" "$RESTIC_SOURCE" "$(_path_state "$RESTIC_SOURCE")"
  printf "  %-24s : %s [%s]\n" "Default restore target" "$restore_default" "$(_path_state "$restore_default")"
  printf "  %-24s : %s [%s]\n" "Password file" "$RESTIC_PASSWORD_FILE" "$(_path_state "$RESTIC_PASSWORD_FILE")"
  printf "  %-24s : %s [%s]\n" "Cache directory" "$cache_dir" "$(_path_state "$cache_dir")"
  printf "  %-24s : %s [%s]\n" "Cron backup script" "$cron_script" "$(_path_state "$cron_script")"
  printf "  %-24s : %s [%s]\n" "Cron backup log" "$cron_log" "$(_path_state "$cron_log")"

  unset -f _path_state
}
