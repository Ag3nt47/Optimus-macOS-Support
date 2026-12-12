# Optimus macOS Support Package

An add-on for [Optimus](https://github.com/Ag3nt47/Optimus) on macOS. Optimus
installs it automatically on a Mac (pinned and SHA-256 verified) and runs its
read-only checks after each launch; Optimus still works without it.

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
| `optimus-mac-cleanup.sh` | Cleaner (CCleaner-style) | Scan by default; `--clean` removes caches, logs, build data in your home |
| `optimus-large-files.sh` | Storage analyzer | No (largest folders/files, old installers, iOS backups) |
| `optimus-app-leftovers.sh` | Uninstaller leftovers | Lists; `--trash ID` moves a removed app's files to the Bin |
| `optimus-system-health.sh` | Performance / health checks | No (memory, swap, CPU, battery, heat, Time Machine, Spotlight) |
| `optimus-duplicates.sh` | Duplicate finder | No (identical files by SHA-256) |
| `optimus-autorun.sh` | (macOS only) | Runs every check; Optimus starts it after launch |

## What runs automatically

Once installed, Optimus runs `optimus-autorun.sh` in the background each time
it starts on a Mac. It runs every read-only check above, saves the reports in
`~/Library/Application Support/Optimus/macos-support/reports/` (the newest ten
runs), writes `summary.json` for Optimus, and posts one Notification Center
banner. The Optimus window shows **macOS support package installed** in its
bottom-right corner with the result. Cleaning happens only when you choose
**Mac deep clean** in Optimus or run `optimus-mac-cleanup.sh --clean`.

```sh
sh optimus-autorun.sh                          # run all checks now
sh optimus-autorun.sh --install-schedule weekly  # also run weekly without Optimus
sh optimus-autorun.sh --status
```

## Mac deep clean

`optimus-mac-cleanup.sh` scans first and changes nothing until `--clean`:

- app caches older than 3 days and app logs older than 7 days
- Safari, Chrome, Edge, Brave, Firefox, Arc, Opera and Vivaldi caches
- Slack, Discord, VS Code and Spotify caches
- Xcode DerivedData, previews, device logs, old device-support files,
  simulator caches and simulators for removed Xcode versions
- npm, Yarn, pnpm, CocoaPods, Gradle, Cargo, Go, pip and Composer caches
- Homebrew old versions (`brew cleanup --prune=30`) and saved iPhone/iPad
  updates (`.ipsw`)
- with `--privacy`: recent-document lists and Quick Look thumbnails
- with `--empty-trash`: your Bin

A location is skipped while its app is open. Nothing outside your home folder,
no documents, photos, mail, passwords, bookmarks, cookies, history or app
settings are touched, and nothing asks for administrator rights.

Nothing here requests administrator rights, disables a macOS protection, or
sends data anywhere. Only the cleanup and leftover tools change files, and only
when you ask them to. Scripts are POSIX `sh`, compatible with the bash 3.2
every macOS ships, and choose commands by macOS version.

## Install

Optimus installs and updates the package itself when it starts on a Mac. To
install it by hand, open **Get-Optimus-macOS-Support.command** in the Optimus
folder and choose **Download**. It fetches each file from this repository at one commit pinned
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
