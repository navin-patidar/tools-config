# Symlink herdr config into ~/.config so herdr picks it up
HERDR_CONFIG_SRC="${TOOLS_CONFIG_DIR}/configs/herdr/config.toml"
HERDR_CONFIG_DST="${HOME}/.config/herdr/config.toml"

if [[ -f "$HERDR_CONFIG_SRC" ]] && [[ ! -L "$HERDR_CONFIG_DST" || "$(readlink "$HERDR_CONFIG_DST")" != "$HERDR_CONFIG_SRC" ]]; then
  mkdir -p "${HOME}/.config/herdr"
  ln -sfn "$HERDR_CONFIG_SRC" "$HERDR_CONFIG_DST"
fi

herdr-init() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: herdr-init [--reset]"
    echo "  --reset  Overwrite config.toml with output from 'herdr --default-config'"
    echo ""
    echo "Install herdr (if missing), symlink config.toml to ~/.config/herdr/, and validate it."
    return 0
  }

  if ! command -v herdr &>/dev/null; then
    echo "Installing herdr via brew..."
    brew install herdr || return 1
  fi

  if [[ "$1" == "--reset" || ! -f "$HERDR_CONFIG_SRC" ]]; then
    mkdir -p "$(dirname "$HERDR_CONFIG_SRC")"
    herdr --default-config > "$HERDR_CONFIG_SRC" || return 1
    echo "Generated default config at $HERDR_CONFIG_SRC"
  fi

  mkdir -p "${HOME}/.config/herdr"
  ln -sfn "$HERDR_CONFIG_SRC" "$HERDR_CONFIG_DST"
  echo "Linked $HERDR_CONFIG_DST -> $HERDR_CONFIG_SRC"

  herdr config check
}

herdr-config() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: herdr-config"
    echo "Open herdr config.toml in \$EDITOR (default: nvim)."
    return 0
  }
  "${EDITOR:-nvim}" "$HERDR_CONFIG_SRC"
}

herdr-reload() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: herdr-reload"
    echo "Validate config.toml and reload a running herdr server."
    return 0
  }
  if ! command -v herdr &>/dev/null; then
    echo "herdr not installed. Run herdr-init first."
    return 1
  fi
  herdr config check && herdr server reload-config
}

herdr-status() {
  [[ "$1" == "--help" || "$1" == "-h" ]] && {
    echo "Usage: herdr-status"
    echo "Show herdr binary, config paths, symlink status, and config validation."
    return 0
  }
  echo "=== herdr ==="
  printf "  %-16s : %s\n" "Binary" "$(command -v herdr 2>/dev/null || echo 'not installed')"
  if command -v herdr &>/dev/null; then
    printf "  %-16s : %s\n" "Version" "$(herdr --version 2>/dev/null || echo 'unknown')"
  fi
  printf "  %-16s : %s\n" "Config source" "$HERDR_CONFIG_SRC"
  if [[ -L "$HERDR_CONFIG_DST" ]]; then
    printf "  %-16s : %s -> %s\n" "Config target" "$HERDR_CONFIG_DST" "$(readlink "$HERDR_CONFIG_DST")"
  elif [[ -f "$HERDR_CONFIG_DST" ]]; then
    printf "  %-16s : %s (regular file, not symlink)\n" "Config target" "$HERDR_CONFIG_DST"
  else
    printf "  %-16s : %s (missing)\n" "Config target" "$HERDR_CONFIG_DST"
  fi
  if command -v herdr &>/dev/null; then
    echo ""
    herdr config check
  fi
}
