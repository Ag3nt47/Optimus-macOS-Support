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
| `optimus-malware-scan.sh` | Defender quick scan | No (reports only: launch agents/daemons, app signatures, ClamAV file scan when installed) |
| `optimus-startup-review.sh` | Startup entries and services | No (launchd agents/daemons, missing programs) |
| `optimus-storage-health.sh` | Drive optimization (TRIM/defrag) | No (TRIM, SMART, APFS free space) |
| `optimus-dns-and-network-reset.sh` | `ipconfig /flushdns`, `netsh winsock reset` | No (prints the admin command) |
| `optimus-compat.sh` | (macOS only) | No (download, macOS coverage, tools) |
| `optimus-mac-cleanup.sh` | Cleaner (CCleaner-style) | Scan by default; `--clean` removes caches, logs, build data in your home; extras move old installers to the Bin |
| `optimus-large-files.sh` | Storage analyzer | No (largest folders/files, old installers, iOS backups) |
| `optimus-app-leftovers.sh` | Uninstaller leftovers | Lists; `--trash ID` moves a removed app's files to the Bin |
| `optimus-system-health.sh` | Performance / health checks | No (memory, swap, CPU, battery, heat, Time Machine, Spotlight) |
| `optimus-duplicates.sh` | Duplicate finder | No (identical files by SHA-256) |
| `optimus-autorun.sh` | (macOS only) | Runs every check; Optimus starts it after launch |

## What runs automatically

Each time Optimus starts on a Mac it:

1. installs this package, or updates it when Optimus pins a newer revision;
2. re-checks every installed file against the verified `manifest.txt`, and
   refuses to run anything that changed after installation;
3. runs `optimus-autorun.sh` in the background. That runs every read-only check
   above (the duplicate finder only with `--full`), with a time limit per check;
4. saves the reports in
   `~/Library/Application Support/Optimus/macos-support/reports/` (the newest
   ten runs, with `latest` pointing at the newest) and writes `summary.json`,
   which Optimus reads.

The Optimus window then shows **✓ macOS support package 1.3.0 installed** in
its bottom-right corner, with the result under it (for example *Mac checks: 2
warnings · 3.4 GB can be cleaned*). The border turns amber when a check found
something. Optimus also posts one notification when the checks finish.
Click the notice for its menu:

| Menu item | What it does |
| --- | --- |
| Open latest Mac reports | Opens the newest report folder in Finder |
| Run Mac checks now | Runs `optimus-autorun.sh` again |
| Mac deep clean… | Shows the cleanup scan, asks, then runs `optimus-mac-cleanup.sh --clean` |
| Run Mac checks automatically when Optimus starts | On by default; turn it off to stop step 1–3 |
| Also run checks weekly when Optimus is closed | Installs or removes the per-user LaunchAgent |

Cleaning happens only when you choose **Mac deep clean** or run
`optimus-mac-cleanup.sh --clean` yourself. Runs started by the schedule or
by hand post a Notification Center banner themselves.

```sh
sh optimus-autorun.sh                            # run all checks now
sh optimus-autorun.sh --full                     # include the duplicate finder
sh optimus-autorun.sh --clean                    # checks, then the deep clean
sh optimus-autorun.sh --install-schedule weekly  # or daily; runs without Optimus
sh optimus-autorun.sh --remove-schedule
sh optimus-autorun.sh --status                   # latest summary and schedule
```

## Mac deep clean

`optimus-mac-cleanup.sh` scans first and changes nothing until `--clean`:

- app caches older than 3 days, app logs older than 7 days, crash-reporter
  data older than 30 days
- Safari, Chrome, Edge, Brave, Firefox, Arc, Opera and Vivaldi caches
- Slack, Discord, Teams (classic), Notion, Obsidian, Postman, Claude, VS Code,
  Cursor, Spotify and Steam caches
- Adobe media caches (Premiere Pro, After Effects, Media Encoder, Audition),
  often tens of gigabytes
- Xcode DerivedData, Xcode cache, documentation cache, previews, device logs,
  Products, device-support files older than 90 days, simulator caches and
  simulators for removed Xcode versions
- Swift Package Manager, Carthage, CocoaPods, JetBrains IDE and Android SDK
  caches
- npm, Yarn, pnpm, Bun, Deno, Gradle, Cargo, Go, pip, uv, Poetry and Composer
  caches
- Homebrew old versions (`brew cleanup --prune=30`), unused Conda packages
  (`conda clean --all`), saved iPhone/iPad updates (`.ipsw`) and old iOS app
  downloads (`.ipa`)

Extras, each only when you add its option:

| Option | What it does |
| --- | --- |
| `--old-installers` | Moves "Install macOS …" apps (12 GB+ each) in /Applications to the Bin |
| `--old-downloads` | Moves `.dmg`, `.pkg`, `.iso`, `.xip` files in Downloads untouched for 90 days to the Bin |
| `--privacy` | Clears recent-document lists and Quick Look thumbnails |
| `--font-cache` | Resets your user font cache (fixes garbled fonts; rebuilt at next sign-in) |
| `--empty-trash` | Empties your Bin |
| `--all-extras` | All of the above except `--empty-trash` |

Items moved to the Bin go through Finder, so **Put Back** restores them. The
scan also lists damaged preference files (`.plist` files that no longer
parse), which make apps forget settings or fail to open; it never removes them.

A location is skipped while its app is open (versioned apps such as
"Adobe Premiere Pro 2025" are recognized too). Nothing outside your home folder,
no documents, photos, mail, passwords, bookmarks, cookies, history or app
settings are touched, and nothing asks for administrator rights. Symbolic
links are never followed, and the generic cache sweep leaves Apple's own
`com.apple.*` caches alone.

```sh
sh optimus-mac-cleanup.sh                  # scan: sizes per location, nothing changed
sh optimus-mac-cleanup.sh --json           # the same scan for Optimus
sh optimus-mac-cleanup.sh --clean          # remove what the scan listed
sh optimus-mac-cleanup.sh --clean --all-extras  # plus installers, downloads, privacy, fonts
sh optimus-mac-cleanup.sh --clean --empty-trash
```

## Other Mac tools

```sh
sh optimus-large-files.sh --top 25 --min-mib 250   # where the space went
sh optimus-app-leftovers.sh                        # files of apps you removed
sh optimus-app-leftovers.sh --app /Applications/Foo.app   # everything Foo keeps in ~/Library
sh optimus-app-leftovers.sh --trash com.example.foo       # move those leftovers to the Bin
sh optimus-system-health.sh --updates               # health check plus pending Apple updates
sh optimus-duplicates.sh --path ~/Downloads --min-mib 5
```

`--trash` refuses Apple and Optimus identifiers, and any identifier that
still belongs to an installed app. Items go to the Bin, so it can be undone.

Your Bin and iPhone/iPad backups are protected by macOS. The tools report them
only when the app running the script (Terminal or Optimus) has Full Disk
Access in System Settings > Privacy & Security; otherwise they say so and skip
them.

## Safety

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

Then commit, push, and update the commit, `MANIFEST_SHA256` and
`MANIFEST_SIZE` pinned in Optimus's `Get-Optimus-macOS-Support.command` (the
values `build_manifest.py` prints). Until then Optimus keeps installing the
previous reviewed revision. The pinned commit must stay reachable on GitHub:
merge without squashing or rebasing, or re-pin to the merged commit.

Scripts are linted with `shellcheck -s sh` and must stay POSIX `sh` using
only tools a default macOS install has.

## Changes

**1.3.0**: New `optimus-malware-scan.sh`, a real virus, malware and spyware
scan for the Mac. It checks XProtect, Gatekeeper and System Integrity
Protection; flags launch agents and daemons that start programs or scripts
from temporary, shared, Downloads, cache or hidden folders, or unsigned
programs; asks Gatekeeper to assess every app in Applications and Downloads;
and, when ClamAV is installed (`brew install clamav`), scans Downloads,
Desktop, shared and temporary folders (`--full` adds Documents, Applications
and Application Support). It only reports; nothing is deleted. Optimus runs it
during each cleanup when *Scan for viruses, malware and spyware* is on, and the
automatic checks run its quick part (`--no-clamav`).

**1.2.0**: Deep clean adds Xcode cache and documentation cache, Swift Package
Manager, Carthage, JetBrains, Android, Bun, Deno, uv, Poetry and Cargo source
caches; Teams, Notion, Obsidian, Postman, Claude, Cursor, Steam and Adobe media
caches; old `.ipa` downloads and crash-reporter data; `conda clean`; and the
`--old-installers`, `--old-downloads`, `--font-cache` and `--all-extras`
options. The scan reports damaged preference files.

**1.1.0**: Optimus installs the package and runs `optimus-autorun.sh` after
every launch, with a bottom-right status notice. New tools:
`optimus-mac-cleanup.sh` (deep clean), `optimus-large-files.sh`,
`optimus-app-leftovers.sh`, `optimus-system-health.sh`,
`optimus-duplicates.sh`, `optimus-autorun.sh` (reports, `summary.json`,
optional weekly schedule).

**1.0.0**: Mac counterparts of the Windows-only Optimus scripts and the
security, startup, storage, network and compatibility reviews.

MIT licensed; see [LICENSE](LICENSE).
