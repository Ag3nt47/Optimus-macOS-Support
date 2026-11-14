# Optimus macOS Support Package

An **optional** add-on for [Optimus](https://github.com/Ag3nt47/Optimus) on
macOS. Optimus's `Get-Optimus-macOS-Support.command` asks before downloading
anything; Optimus works without it.

It adds Mac counterparts of the Windows-only Optimus scripts, Mac reviews for
features that are Windows-only inside the app, and documentation of how the
two platforms differ.

| Script | Windows counterpart | Changes anything? |
| --- | --- | --- |
| `safe-stop-optimus.sh` | `Safe-Stop-Optimus.ps1` | Asks Optimus to stop safely; never kills |
| `read-optimus-performance.sh` | `Read-OptimusPerformance.ps1` | No (read-only report) |
| `continue-optimus-updates.sh` | `Continue-OptimusUpdates.ps1/.bat` | Runs only updates you already approved |
| `check-optimus-drive-space.sh` | `Check-OptimusDriveBuffers.ps1` | No |
| `optimus-security-review.sh` | Defender quick-scan review | No (XProtect, Gatekeeper, SIP, FileVault, firewall) |
| `optimus-startup-review.sh` | Startup entries and services | No (launchd agents/daemons, missing programs) |
| `optimus-storage-health.sh` | Drive optimization (TRIM/defrag) | No (TRIM, SMART, APFS free space) |
| `optimus-dns-and-network-reset.sh` | `ipconfig /flushdns`, `netsh winsock reset` | No (prints the admin command) |
| `optimus-compat.sh` | (macOS only) | No (download, macOS coverage, tools) |

Nothing here requests administrator rights, disables a macOS protection, or
sends data anywhere. Scripts are POSIX `sh`, compatible with the bash 3.2
every macOS ships, and choose commands by macOS version.

## Install

From the Optimus folder, open **Get-Optimus-macOS-Support.command** and choose
**Download**. It fetches each file from this repository at one commit pinned
inside that command and refuses any byte that differs from its SHA-256. Files
go to `~/Library/Application Support/Optimus/macos-support/current/`.

```sh
sh Get-Optimus-macOS-Support.command --status
sh Get-Optimus-macOS-Support.command --uninstall
```

The scripts find `Optimus.app` in `~/Applications` or `/Applications`; pass
`--executable /path/to/Optimus` otherwise.

## Docs

- [How Optimus differs on Windows and macOS](docs/WINDOWS_TO_MACOS.md)
- [Older macOS versions](docs/OLDER_MACOS.md)

## Maintaining

```sh
python3 tools/build_manifest.py          # after any change
python3 -m pytest tests
```

Then update the commit, `MANIFEST_SHA256` and `MANIFEST_SIZE` pinned in
Optimus's `Get-Optimus-macOS-Support.command`. Until then Optimus keeps
installing the previous reviewed revision.

MIT licensed; see [LICENSE](LICENSE).
