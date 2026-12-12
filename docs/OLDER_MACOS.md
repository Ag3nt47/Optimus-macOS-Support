# Older macOS versions

| macOS | Optimus app | These scripts |
| --- | --- | --- |
| Apple Silicon, macOS 26 | Release-tested | Full |
| Intel, macOS 15 | Release-tested | Full |
| 13 Ventura – 14 Sonoma | Usable, not runtime-validated | Full |
| 11 Big Sur – 12 Monterey | Use the editable source with a compatible Python/Qt | Full (read-only scripts; app-driven scripts need a working Optimus) |
| 10.13 – 10.15 | Not supported by the app | Read-only scripts work |

Run `scripts/optimus-compat.sh` to see where a Mac stands.

## How the scripts adapt

| Item | Newer macOS | Older macOS |
| --- | --- | --- |
| XProtect definitions | `/Library/Apple/System/Library/CoreServices` | `/System/Library/CoreServices` (before 10.15) |
| Background malware remediation | XProtect Remediator (12.3+) | Malware Removal Tool (MRT) |
| DNS cache flush | `dscacheutil` + `killall -HUP mDNSResponder` | `discoveryutil` on 10.10 |
| Settings app name | System Settings (13+) | System Preferences |
| Local snapshots | `tmutil` (10.13+, APFS) | not available |
| Scheduled checks | `launchctl bootstrap gui/UID` (10.10+) | `launchctl load -w` |
| Battery maximum capacity | `system_profiler SPPowerDataType` (newer macOS) | cycle count and condition only |
| Mac App Store-sandboxed caches | skipped (in app containers macOS protects) | skipped |
| Bin, iOS backups | need Full Disk Access for the app running the script | readable without it before 10.14 |

Scripts use only tools in a default macOS install and POSIX `sh`, so they run
under the bash 3.2 that every macOS ships.
