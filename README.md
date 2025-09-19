# sshd-include-assert

Ensure the OpenSSH daemon’s main config (`/etc/ssh/sshd_config`) always ends with:

```
Include /etc/ssh/sshd_config.d/*.conf
```

This script normalises that **Include** directive so your numbered files in `/etc/ssh/sshd_config.d/` apply in *lexical order* and your `99-*.conf` truly has the last word.

## What it does

- Finds **any** existing `Include /etc/ssh/sshd_config.d/*.conf` line in `/etc/ssh/sshd_config` (commented or not).
- Removes **all** such occurrences wherever they appear.
- Appends a **clean, enabled** `Include /etc/ssh/sshd_config.d/*.conf` line to the **very end** of the file.
- Creates a dated backup of the original file.
- Validates the syntax with `sshd -t` and restores the backup if validation fails.
- Reloads `sshd` (best effort).

Idempotent: safe to run repeatedly.

## Why

OpenSSH expands `Include` globs in **lexical order**. Placing the `Include` at the very end of `sshd_config` ensures the final effective configuration comes from the highest‑numbered file in `sshd_config.d/` (e.g. `99-local.conf`).

## Usage

> Requires root privileges.

```bash
# Copy to a safe location and run:
sudo ./assert-sshd-include-order.sh
```

You can also curl it to a host:

```bash
curl -fsSL -o /root/assert-sshd-include-order.sh https://raw.githubusercontent.com/<YOUR-ORG>/<YOUR-REPO>/main/assert-sshd-include-order.sh
chmod +x /root/assert-sshd-include-order.sh
sudo /root/assert-sshd-include-order.sh
```

## Verification

Check the last lines and the effective config:

```bash
tail -n5 /etc/ssh/sshd_config
sshd -T | grep -iE 'include|port|permitrootlogin|passwordauthentication'
```

## Rollback

Every run creates a dated backup, e.g. `/etc/ssh/sshd_config.bak.2025-09-19-121314`. To restore:

```bash
sudo cp /etc/ssh/sshd_config.bak.YYYY-MM-DD-HHMMSS /etc/ssh/sshd_config
sudo sshd -t && sudo systemctl reload sshd
```

## Compatibility

- OpenSSH 8.2+ (works with Ubuntu 20.04/22.04/24.04, Debian 11/12, RHEL 9, etc.).
- Will not modify files inside `/etc/ssh/sshd_config.d/`; it only fixes the include position in the main file.

## Notes

- If your distro’s service unit is `ssh` instead of `sshd`, the script will try both.
- The script preserves file ownership and mode.
- If `sshd -t` fails, the original file is restored automatically.

## License

MIT — see `LICENSE`.
