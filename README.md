# Shell History Forensics Toolkit

A toolkit for collecting and extracting shell command history forensic artifacts from macOS and Windows devices. Designed for use by forensic analysts and incident responders.

> **New to shells or using this toolkit for the first time?**
> Read [`MACOS_SHELL_BASICS.md`](MACOS_SHELL_BASICS.md) first if you are on macOS. It covers what a shell is, what history is, where history files are stored, the difference between normal users and root, and how to manually check history in Terminal — written for complete beginners with no prior knowledge assumed.
> For Windows, read [`WINDOWS_SHELL_BASICS.md`](WINDOWS_SHELL_BASICS.md) instead. It covers PowerShell, CMD, Git Bash, WSL, the Administrator account, and how to enable timestamps — also written for beginners.

---

## 1. Scripts Overview

| Script | Platform | Purpose |
|---|---|---|
| `mac_shell_history_collection.sh` | macOS | Collects shell history files from all users including root |
| `win_shell_history_collection.ps1` | Windows | Collects shell history files from all user profiles including WSL |
| `extract_shell_history.py` | macOS / Windows | Parses collected history files into CSV format |

---

## 2. How It Works

### Step 1 — Collection (on target device)
Run the collection script on the target device. It:
- Collects history files from **known shells** (bash, zsh, fish, sh, ksh, tcsh, csh)
- Collects history for **all users** under `/Users/` (macOS) or `C:\Users\` (Windows)
- Separately collects **root history** from `/var/root/` (macOS) — root is a separate user with its own history
- Automatically detects **unknown or new shell history files** via broad scan (Phase 2 fallback)
- Derives a **meaningful shell/app name** from each discovered file instead of a generic label
- Creates a **password-protected zip** (`hostname_timestamp.zip`) in the temp folder
- Deletes the plain folder — only the zip remains on the device

### Step 2 — Extraction (on analyst machine)
Run the Python script against the unzipped folder. It:
- Parses each history file using the correct format for its shell
- Converts Unix timestamps to **human-readable UTC** where available
- Outputs a **CSV per shell** + one **combined CSV**
- Reports any files that could not be parsed with actionable notes

---

## 3. Supported Shells

| Shell | macOS | Windows | History File |
|---|---|---|---|
| zsh | ✅ | — | `~/.zsh_history`, `~/.zhistory` |
| zsh sessions | ✅ | — | `~/.zsh_sessions/<UUID>.history` |
| bash | ✅ | ✅ (Git Bash / WSL) | `~/.shell_history` |
| fish | ✅ | — | `~/.config/fish/fish_history` |
| sh | ✅ | — | `~/.sh_history` |
| ksh | ✅ | — | `~/.ksh_history` |
| tcsh | ✅ | — | `~/.tcsh_history` |
| csh | ✅ | — | `~/.history` |
| PowerShell | — | ✅ | `AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt` |
| WSL bash | — | ✅ | Inside WSL distro rootfs per user |
| **Any unknown shell** | ✅ | ✅ | Auto-detected via fallback scan |

> Unknown or newly released shells/tools that store history files are automatically detected and named using the script's smart fallback logic.

---

## 4. How the Collection Script Works — Phase 1 & Phase 2

### Phase 1 — Known Shells
The script checks specific hardcoded paths for each known shell:
```
bash  → ~/.shell_history
zsh   → ~/.zsh_history and ~/.zhistory
fish  → ~/.config/fish/fish_history
sh    → ~/.sh_history
ksh   → ~/.ksh_history
tcsh  → ~/.tcsh_history
csh   → ~/.history
```
Each found file is copied into: `<output>/<username>/<shellname>/`

### Phase 2 — Smart Fallback
After Phase 1, the script scans the entire home folder for any file with `history` in its name that was not already collected:
```bash
find "$user_home" -maxdepth 3 \( -name "*_history" -o -name "*history*" \) -type f
```
Instead of dumping everything into a generic bucket, the script **derives a meaningful name** from each file:

| File found | How name is derived | Folder used |
|---|---|---|
| `.superterm_history` | Strip dot + `_history` from filename → `superterm` | `<user>/superterm/` |
| `UUID.history` inside `.zsh_sessions/` | Filename is UUID — use parent folder name → `zsh_sessions` | `<user>/zsh_sessions/` |
| `.osquery/.history` | Filename is `.history` — use parent folder name → `osquery` | `<user>/osquery/` |
| Truly unrecognisable | Cannot determine name | `<user>/unknown/` |

This ensures the `Shell` column in your CSV always tells you **which app or shell** produced each command.

### Root History
Root is a completely separate user on macOS with its own home folder at `/var/root/`. The script explicitly collects root's history in addition to all normal users:
```
/Users/john.doe/  → normal user history
/var/root/                → root history (sudo su commands end up here)
```

---

## 5. Usage

### 5.1 macOS Collection

```bash
chmod +x mac_shell_history_collection.sh
./mac_shell_history_collection.sh
```

**Output:** `/tmp/<hostname>_shellhistory_<timestamp>.zip`
**Password:** `infected`

### 5.2 Windows Collection

```powershell
powershell.exe -ExecutionPolicy Bypass -File win_shell_history_collection.ps1
```

**Output:** `C:\Windows\Temp\<hostname>_shellhistory_<timestamp>.zip`
**Password:** `infected` (requires 7-Zip for password protection, falls back to unencrypted if not found)

### 5.3 Data Extraction (Python)

**Requirements:** Python 3.x — no external libraries needed.

```bash
# Step 1 — Unzip the collected file
unzip -P infected hostname_timestamp.zip -d ./output

# Step 2 — Run the extractor
python3 extract_shell_history.py ./output/hostname_timestamp/
```

**CSV output** is saved to `./output/hostname_timestamp/csv/`:

```
csv/
├── zsh.csv
├── zsh_sessions.csv
├── bash.csv
├── sh.csv
├── PowerShell.csv
├── osquery.csv          ← example of a fallback-detected tool
└── all_shells.csv       ← combined — your main investigation file
```

---

## 6. Understanding the CSV Output

### 6.1 Per-shell CSV columns
```
User | Timestamp | Command
```

### 6.2 Combined CSV columns (`all_shells.csv`)
```
User | Shell | Timestamp | Command
```

### 6.3 Example rows
```
User,             Shell,        Timestamp,           Command
john.doe, zsh,          2026-01-15 09:00:00, ls -la
john.doe, zsh_sessions, ,                    git status
root,             sh,           2026-01-15 09:03:00, cat /etc/passwd
root,             sh,           2026-01-15 09:04:00, useradd hacker123
root,             zsh,          2026-01-15 09:06:00, rm -rf /var/log/*
```

### 6.4 Column meanings

| Column | Tells you |
|---|---|
| `User` | WHO ran the command — normal user or root |
| `Shell` | WHICH shell or app generated the history |
| `Timestamp` | WHEN it was run (empty if extended history was not enabled on that machine) |
| `Command` | WHAT was run |

### 6.5 Why Timestamp may be empty
Shell history timestamps are only recorded if the user had **extended history enabled** before the commands were run. Most machines do not have this enabled by default. Empty timestamps are normal and do not mean data is missing — the commands are still fully captured.

See **Section 7** for how to enable timestamps on each shell.

---

## 7. Enabling Timestamps (Per Shell)

By default most shells save commands with **no timestamp**. You must explicitly enable this. The setting only applies going forward — past history cannot be backfilled.

### 7.1 zsh (macOS default shell)

Add to `~/.zshrc`:
```bash
# Step 1 — Open the config file
nano ~/.zshrc

# Step 2 — Add this line at the bottom
setopt EXTENDED_HISTORY

# Step 3 — Save and reload
source ~/.zshrc
```

Or run as a single command:
```bash
echo 'setopt EXTENDED_HISTORY' >> ~/.zshrc && source ~/.zshrc
```

**Verify it is working** — run a command then check the history file:
```bash
ls -la
tail -2 ~/.zsh_history
# Should now show:  : 1714123456:0;ls -la
```

**Format saved:**
```
: 1714123456:0;ls -la
```
`1714123456` = Unix timestamp (seconds since Jan 1, 1970). The extractor converts this to `YYYY-MM-DD HH:MM:SS UTC` automatically.

---

### 7.2 bash

Add to `~/.bash_profile` or `~/.bashrc`:
```bash
# Step 1 — Open the config file
nano ~/.bash_profile

# Step 2 — Add these lines at the bottom
HISTTIMEFORMAT="%Y-%m-%d %H:%M:%S "
export HISTTIMEFORMAT

# Step 3 — Save and reload
source ~/.bash_profile
```

Or run as a single command:
```bash
echo 'HISTTIMEFORMAT="%Y-%m-%d %H:%M:%S "' >> ~/.bash_profile && source ~/.bash_profile
```

**Verify it is working:**
```bash
ls -la
history | tail -3
# Should now show:  123  2026-04-26 10:30:00 ls -la
```

**Format saved in `~/.shell_history`:**
```
#1714123456
ls -la
```
A `#timestamp` line precedes each command. The extractor reads this automatically.

---

### 7.3 fish

Fish shell **always saves timestamps automatically** — no configuration needed. Every command in `~/.config/fish/fish_history` already includes a `when:` timestamp field:
```yaml
- cmd: ls -la
  when: 1714123456
```
No action required.

---

### 7.4 PowerShell (Windows)

PowerShell history saved by PSReadLine does **not include timestamps** — this is a known limitation of PSReadLine. There is no native setting to enable it.

**Workaround — log to a separate file with timestamps:**

Add to your PowerShell profile (`$PROFILE`):
```powershell
# Step 1 — Open your PowerShell profile
notepad $PROFILE

# Step 2 — Add this block at the bottom
$LogPath = "$env:USERPROFILE\ps_history_timestamped.log"
Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -Action {
    # Not reliable — use prompt function instead
} | Out-Null

function prompt {
    $cmd = (Get-History -Count 1).CommandLine
    $ts  = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    if ($cmd) {
        Add-Content -Path $LogPath -Value "$ts`t$cmd"
    }
    return "PS $($executionContext.SessionState.Path.CurrentLocation)> "
}

# Step 3 — Save and reload
. $PROFILE
```

This creates `ps_history_timestamped.log` in the user's home folder with a tab-separated `timestamp + command` per line.

> **Note:** The standard `ConsoleHost_history.txt` file will still be collected by the toolkit without timestamps. The timestamped log is an optional enhancement for environments where timing is critical.

---

### 7.5 sh / ksh / tcsh / csh

These older shells have **no built-in timestamp support** in their history files. Timestamps are not available for these shell types regardless of configuration.

---

### 7.6 Summary — Timestamp Support by Shell

| Shell | Timestamps Available | How to Enable |
|---|---|---|
| `zsh` | ✅ Yes | `setopt EXTENDED_HISTORY` in `~/.zshrc` |
| `bash` | ✅ Yes | `HISTTIMEFORMAT="%Y-%m-%d %H:%M:%S "` in `~/.bash_profile` |
| `fish` | ✅ Yes (automatic) | Nothing needed — always on |
| `PowerShell` | ⚠️ Workaround only | Custom `prompt` function in `$PROFILE` |
| `sh` | ❌ No | Not supported |
| `ksh` | ❌ No | Not supported |
| `tcsh` | ❌ No | Not supported |
| `csh` | ❌ No | Not supported |

---

## 8. Collected Output Folder Structure

After collection and unzipping, the folder looks like this:

```
<hostname>_shellhistory_<timestamp>/
├── john.doe/
│   ├── zsh/
│   │   └── .zsh_history
│   ├── zsh_sessions/
│   │   ├── ED89C5CB-...-..history
│   │   └── CE5F6F98-...-..history
│   └── osquery/
│       └── .history
├── root/
│   ├── sh/
│   │   └── .sh_history
│   └── zsh/
│       └── .zsh_history        ← only if root ever ran sudo zsh
└── csv/                        ← created by extract_shell_history.py
    ├── zsh.csv
    ├── zsh_sessions.csv
    └── all_shells.csv
```

---

## 9. Remote Execution via Endpoint Security Tools

Both collection scripts are designed to run cleanly under remote execution context. They can be deployed through any endpoint security or remote management platform that supports running shell scripts (macOS) or PowerShell scripts (Windows) on managed devices — such as EDR tools, MDM solutions, or IT remote access consoles.

### 9.1 macOS
Upload `mac_shell_history_collection.sh` to your platform and execute it remotely as a shell script. The output zip will be written to:
```
/tmp/<hostname>_shellhistory_<timestamp>.zip
```
Retrieve the zip using your platform's file download or get command.

### 9.2 Windows
Upload `win_shell_history_collection.ps1` to your platform and execute it remotely as a PowerShell script. The output zip will be written to:
```
C:\Windows\Temp\<hostname>_shellhistory_<timestamp>.zip
```
Retrieve the zip using your platform's file download or get command.

> The scripts automatically detect the logged-in user even when executed under a system or elevated context, so results are correctly attributed regardless of how the script was launched.

---

## 10. Forensic Investigation Tips

### 10.1 Why root history matters
If you only collect `/Users/*/` you miss everything root did. A bad actor can `sudo su`, perform malicious actions, and those commands are stored only in `/var/root/` — completely separate from normal user history.

### 10.2 Suspicious patterns to look for in `all_shells.csv`

```bash
grep "sudo"               # privilege escalation attempts
grep "curl\|wget"         # downloading files from internet
grep "chmod\|chown"       # changing file permissions
grep "rm -rf"             # deleting files or logs
grep "nc \|netcat"        # network connections
grep "base64"             # encoding / obfuscation
grep "crontab"            # setting up persistence
grep "useradd\|adduser"   # creating new user accounts
grep "ssh"                # remote connections
grep "python\|perl\|ruby" # scripting / execution
```

### 10.3 Check how many commands each user ran

```bash
tail -n +2 all_shells.csv | cut -d',' -f1 | sort | uniq -c | sort -rn
```

### 10.4 Check which shells were used

```bash
tail -n +2 all_shells.csv | cut -d',' -f2 | sort | uniq -c | sort -rn
```

### 10.5 Build a timeline (when extended history is available)

```bash
# Sort all_shells.csv by timestamp
(head -1 all_shells.csv; tail -n +2 all_shells.csv | sort -t',' -k3) > timeline.csv
```

---

## 11. Notes

### 11.1 Required Permission Level

The script must be run with **root / administrator privileges** to capture the full picture. Here is exactly what each permission level collects:

| Permission | Own history | Other users' history | Root history (`/var/root/`) |
|---|---|---|---|
| Normal user | ✅ | ❌ Permission denied | ❌ Permission denied |
| Root / sudo | ✅ | ✅ | ✅ |

**Running as root collects everything** — all normal users' history AND root's own history — because root can read any file on the system.

**macOS — run with sudo:**
```bash
sudo ./mac_shell_history_collection.sh
```

**Windows — run as Administrator:**
```powershell
# Right-click PowerShell → Run as Administrator, then:
powershell.exe -ExecutionPolicy Bypass -File win_shell_history_collection.ps1
```

> When deployed via an endpoint security tool's remote console, scripts typically execute as root (macOS) or SYSTEM (Windows) automatically — giving full collection coverage without any extra steps.

### 11.2 macOS — Root History
Root's default shell on macOS is `/bin/sh`. Commands run under `sudo su` save to `/var/root/.sh_history`. If root explicitly used `sudo zsh` or `sudo bash`, those histories are also collected from `/var/root/`.

### 11.3 Remote Execution Compatibility
Both collection scripts are designed to run correctly under elevated/system context. The logged-in user is detected automatically regardless of execution context:
- **macOS:** `stat -f "%Su" /dev/console`
- **Windows:** `Win32_ComputerSystem.UserName` with fallback chain

### 11.3 Cleanup After Collection
Once the zip has been copied to your forensic workstation, delete both the **artifact zip** and the **collection script** from the device.

**macOS:**
```bash
rm -f "/tmp/hostname_timestamp.zip"
rm -f "/path/to/mac_shell_history_collection.sh"
```

**Windows:**
```powershell
Remove-Item -Path "C:\Windows\Temp\hostname_timestamp.zip" -Force
Remove-Item -Path "C:\path\to\win_shell_history_collection.ps1" -Force
```

> Leaving scripts or artifacts on the device after collection is a security risk. Always clean up once the task is complete.

---

## 12. File Structure

```
shell_history/
├── mac_shell_history_collection.sh   # macOS collection script
├── win_shell_history_collection.ps1  # Windows collection script
├── extract_shell_history.py          # Python history parser
├── MACOS_SHELL_BASICS.md            # Beginner's guide to macOS shells and history
├── WINDOWS_SHELL_BASICS.md          # Beginner's guide to Windows shells and history
└── README.md                        # This file
```

---

## 13. Disclaimer

This toolkit is intended for **authorized forensic investigations and incident response** only. Always ensure you have proper authorization before collecting data from any device.
