#!/usr/bin/env bash
# Ensures `/etc/ssh/sshd_config` ends with:
#   Include /etc/ssh/sshd_config.d/*.conf
# Uncomments/moves existing Include lines, or adds if missing.
# Backs up, validates, and reloads sshd.
#
# Idempotent: safe to run multiple times.
# Requires: root privileges.

set -euo pipefail

SSHD_CONFIG="/etc/ssh/sshd_config"
INCLUDE_LINE="Include /etc/ssh/sshd_config.d/*.conf"
DATE_TAG="$(date +%F-%H%M%S)"
BACKUP="${SSHD_CONFIG}.bak.${DATE_TAG}"

# Root check (recommended)
if [[ $EUID -ne 0 ]]; then
  echo "Please run as root (e.g. sudo $0)" >&2
  exit 1
fi

# Sanity: file exists
if [[ ! -f "$SSHD_CONFIG" ]]; then
  echo "ERROR: $SSHD_CONFIG not found." >&2
  exit 2
fi

# Ensure the include directory exists (harmless if it already does)
mkdir -p /etc/ssh/sshd_config.d

# Record current owner/group/mode so we can preserve after rewrite
OWNER_UID="$(stat -c '%u' "$SSHD_CONFIG")"
OWNER_GID="$(stat -c '%g' "$SSHD_CONFIG")"
OWNER_MODE="$(stat -c '%a' "$SSHD_CONFIG")"

# Backup
cp -a "$SSHD_CONFIG" "$BACKUP"

# Build a new file without any existing Include (commented or not),
# then append a clean Include at the end.
TMP="$(mktemp)"
awk '
  # Match an Include for /etc/ssh/sshd_config.d/*.conf, possibly commented and spaced
  /^[[:space:]]*#?[[:space:]]*Include[[:space:]]+\/etc\/ssh\/sshd_config\.d\/\*\.conf[[:space:]]*$/ { next }
  { print }
  END {
    print ""           # ensure trailing newline separation
    print "Include /etc/ssh/sshd_config.d/*.conf"
  }
' "$SSHD_CONFIG" > "$TMP"

# Overwrite and restore metadata
mv "$TMP" "$SSHD_CONFIG"
chown "$OWNER_UID:$OWNER_GID" "$SSHD_CONFIG"
chmod "$OWNER_MODE" "$SSHD_CONFIG"

# Validate config; if invalid, restore backup
if ! sshd -t 2>/tmp/sshd_config_error.log; then
  echo "ERROR: sshd config test failed; restoring backup." >&2
  mv -f "$BACKUP" "$SSHD_CONFIG"
  chown "$OWNER_UID:$OWNER_GID" "$SSHD_CONFIG"
  chmod "$OWNER_MODE" "$SSHD_CONFIG"
  echo "Details:" >&2
  cat /tmp/sshd_config_error.log >&2 || true
  exit 3
fi

# If we get here, new config is valid; keep backup and reload
systemctl reload sshd || systemctl reload ssh || true

echo "Success. '$INCLUDE_LINE' is now the final line in $SSHD_CONFIG."
echo "Backup saved at: $BACKUP"
