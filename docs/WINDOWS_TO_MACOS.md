# How Optimus differs on Windows and macOS

## Running Optimus

| Task | Windows | macOS |
| --- | --- | --- |
| Start | `Optimus.exe`, `Start-Optimus.bat` | `Optimus.app` |
| Start at sign-in | Run key / scheduled task | per-user LaunchAgent (`io.github.ag3nt47.optimus`) |
| Safe stop | `Safe-Stop-Optimus.ps1` | `scripts/safe-stop-optimus.sh` |
| Continue approved updates | `Continue-OptimusUpdates.bat` | `scripts/continue-optimus-updates.sh` |
| Performance report | `Read-OptimusPerformance.ps1` | `scripts/read-optimus-performance.sh` |
| Free-space targets | `Check-OptimusDriveBuffers.ps1` | `scripts/check-optimus-drive-space.sh` |
| Speed enhancements | `Speed-Enhancements.ps1` | `scripts/speed-enhancements.sh` (ships with Optimus) |
| Data folder | `%LOCALAPPDATA%\Optimus` | `~/Library/Application Support/Optimus` |
| Elevation | UAC prompt when needed | none; admin-only steps are printed for you to run |

## Features

| Windows feature | On macOS | This package |
| --- | --- | --- |
| Defender quick scan and threat review | No on-demand scanner; XProtect and XProtect Remediator scan automatically | `optimus-security-review.sh` reports their state and freshness |
| Windows Update, drivers | Apple Software Update (in Optimus), no separate drivers | — |
| WinGet / Chocolatey | Homebrew, optional Mac App Store provider (in Optimus) | `continue-optimus-updates.sh` |
| Startup entries, services, scheduled tasks | launchd agents and daemons | `optimus-startup-review.sh` |
| SSD TRIM / HDD defragmentation | TRIM is automatic on Apple SSDs; APFS needs no defrag | `optimus-storage-health.sh` |
| Restore points | Time Machine local snapshots | `optimus-system-health.sh` checks Time Machine is set up |
| Office / Edge / consumer-app removal, privacy switches | Apps are removed by moving them to the Bin; privacy is per-app in System Settings | — |
| Registry repair | No registry | — |
| `ipconfig /flushdns`, `netsh winsock reset` | `dscacheutil` + `mDNSResponder` (admin) | `optimus-dns-and-network-reset.sh` prints the command |
| Windows media upgrade | macOS installers come from Software Update / App Store | — |
| OneDrive duplicate review | Not available on macOS in Optimus | `optimus-duplicates.sh` finds identical files anywhere in your folders |
| Temporary/cache cleanup | Optimus cleaner plus Mac-only caches | `optimus-mac-cleanup.sh` (browsers, chat apps, developer tools, Homebrew) |
| Programs and Features uninstall | Drag the app to the Bin; support files stay in ~/Library | `optimus-app-leftovers.sh` finds and bins them |
| Task Manager / Resource Monitor review | Activity Monitor | `optimus-system-health.sh` (memory pressure, swap, CPU, heat, battery) |
| Storage Sense / disk usage | Storage settings | `optimus-large-files.sh` |

## Things that behave differently

- **Approval.** Windows features that need administrator rights ask through
  UAC. On macOS Optimus works as your account; anything that needs `sudo` is
  shown to you, never run silently.
- **Antimalware.** Windows lets Optimus start a Defender scan. macOS gives apps
  no scan command; XProtect runs on its own schedule, so the review checks that
  it is current instead.
- **Startup.** Windows startup entries can be toggled in Optimus. macOS login
  items are controlled in System Settings; the review lists launchd items and
  flags ones whose program no longer exists.
