# Windows Shell Basics & Forensics Guide

A beginner's reference covering everything you need to know about Windows shells, history files, and forensic context.

---

## 1. What is a Shell on Windows?

Just like macOS has `zsh` and `bash`, Windows has its own shells. A shell is a program that takes your typed commands and runs them.

```
You type a command
      ↓
Shell reads it and understands it
      ↓
Windows executes it
      ↓
Result shown to you
```

Windows has two main built-in shells:

| Shell | Full Name | Notes |
|---|---|---|
| **CMD** | Command Prompt | Old original Windows shell — been around since DOS days |
| **PowerShell** | PowerShell | Modern, powerful shell — default on Windows 10/11 |

Think of it like:
```
CMD         =  like the old /bin/sh on macOS — basic, old
PowerShell  =  like zsh on macOS — modern, feature-rich, default today
```

---

## 2. CMD vs PowerShell

| | CMD | PowerShell |
|---|---|---|
| Full name | Command Prompt | PowerShell |
| Age | Very old (since DOS) | Modern (since 2006) |
| Default on Windows 10/11 | ❌ | ✅ |
| History saved to disk | ❌ No | ✅ Yes |
| Scripting capability | Basic | Very powerful |
| File extension | `.bat` / `.cmd` | `.ps1` |

---

## 3. CMD History — Important Forensic Limitation

CMD history **only lives in memory** while the window is open.

```
CMD history
──────────────────────────────
Lives only while the window is open
Pressing up arrow = browse past commands
Close the window = history is GONE forever
No history file is saved to disk ← critical limitation
```

> **Forensic impact:** CMD leaves NO history file on disk. If someone used CMD to run malicious commands and closed the window, there is nothing to collect.

---

## 4. PowerShell History

PowerShell history **IS saved to a file on disk** and persists after the window is closed.

### 4.1 Where PowerShell history is stored

Each user has their own separate history file:

```
C:\Users\
├── john\
│   └── AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\
│       └── ConsoleHost_history.txt   ← john's history
│
├── sarah\
│   └── AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\
│       └── ConsoleHost_history.txt   ← sarah's history
│
└── Administrator\
    └── AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\
        └── ConsoleHost_history.txt   ← Administrator's history
```

Full path:
```
C:\Users\<username>\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt
```

### 4.2 PowerShell history format

Plain text, one command per line — no timestamps by default:
```
Get-Process
cd C:\Users
ls
Get-ChildItem -Path C:\Windows -Recurse
```

### 4.3 Practical commands — check PowerShell history

```powershell
# What version of PowerShell am I using?
$PSVersionTable

# Where is my history file?
(Get-PSReadLineOption).HistorySavePath

# See your last 20 commands
Get-History | Select-Object -Last 20

# See the raw history file directly
Get-Content (Get-PSReadLineOption).HistorySavePath | Select-Object -Last 20

# Count how many commands are stored
(Get-Content (Get-PSReadLineOption).HistorySavePath).Count

# Search history for a specific command
Get-Content (Get-PSReadLineOption).HistorySavePath | Select-String "sudo"
```

---

## 5. Windows Administrator Account

Just like macOS has `root`, Windows has the **Administrator** account.

| | macOS | Windows |
|---|---|---|
| Superuser name | `root` | `Administrator` |
| Home folder | `/var/root/` | `C:\Users\Administrator\` |
| History file | `/var/root/.bash_history` | `C:\Users\Administrator\AppData\Roaming\...\ConsoleHost_history.txt` |
| Default shell | `sh` | PowerShell / CMD |

### Key difference from macOS root

On macOS, `root` lives **outside** `/Users/` at `/var/root/` — which required a special case in the macOS script.

On Windows, `Administrator` lives **inside** `C:\Users\` just like all other users — so it gets captured automatically when the script loops through `C:\Users\*`. No special case needed.

### SYSTEM account

Windows also has a **SYSTEM** account (even more powerful than Administrator):
```
SYSTEM account
──────────────────────────────────────
Does NOT have a home folder in C:\Users\
Does NOT use PowerShell interactively
Does NOT generate a history file
Safe to ignore for shell history forensics
```

---

## 6. Permission Requirements

Just like macOS requires `sudo`, Windows requires **Administrator privileges** to read other users' files.

| Permission | Own history | Other users' history | Administrator history |
|---|---|---|---|
| Normal user | ✅ | ❌ Access denied | ❌ Access denied |
| Administrator / elevated | ✅ | ✅ | ✅ |

> **Rule to remember:** Normal user = only your own history. Administrator = everything on the machine.

---

## 7. Switching to Administrator in Terminal

On macOS you switch to root by typing `sudo su` in Terminal. Windows works differently — there is no direct single command equivalent, but here are all the ways to do it.

### Method 1 — Start-Process (open a new elevated PowerShell window)

```powershell
# Opens a NEW PowerShell window running as Administrator
Start-Process powershell -Verb RunAs
```

This is the closest equivalent to `sudo su` on macOS. A UAC prompt will appear asking you to confirm.

### Method 2 — runas command (run a specific command as Administrator)

```powershell
# Run a specific command as Administrator
runas /user:Administrator "powershell.exe"

# Run as a specific domain admin user
runas /user:DOMAIN\AdminUser "powershell.exe"
```

You will be prompted to enter the Administrator password.

### Method 3 — Check if you are already running as Administrator

```powershell
# Check if current session is running as Administrator
([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
# Returns: True = you are Admin / False = you are not
```

### Method 4 — whoami (check current user)

```powershell
# Check who you are currently running as
whoami

# Check your current privileges
whoami /priv

# Check your group memberships
whoami /groups
```

### macOS vs Windows — switching to superuser

| | macOS | Windows |
|---|---|---|
| Switch to superuser | `sudo su` | `Start-Process powershell -Verb RunAs` |
| Run one command as superuser | `sudo <command>` | `runas /user:Administrator "<command>"` |
| Check who you are | `whoami` | `whoami` |
| Check if superuser | `whoami` → shows `root` | `whoami` → shows `Administrator` |

### Important difference from macOS

On macOS `sudo su` switches you **in the same terminal window**.
On Windows `Start-Process powershell -Verb RunAs` opens a **new separate window** as Administrator. There is no native way to elevate the current window — you always get a new one.

### Inside WSL — works exactly like macOS

If you are inside a WSL terminal, you can use the same Linux commands:
```bash
# Switch to root inside WSL — works exactly like macOS
sudo su

# Check who you are inside WSL
whoami

# Run one command as root inside WSL
sudo <command>
```

---

## 8. Git Bash

### 8.1 What is Git?

Git is a **version control tool** that tracks changes to code/files over time. Think of it like "Time Machine" for code. Developers use it to save snapshots, go back to older versions, and collaborate.

### 8.2 What is Git Bash?

When you install Git on Windows, it comes with a bonus tool called **Git Bash** — a full bash shell for Windows. It brings the Linux/macOS terminal experience to Windows.

```
Without Git Bash          With Git Bash
─────────────────         ──────────────────────────────
CMD or PowerShell only    CMD + PowerShell + bash shell
Windows commands only     Can also run Linux commands
```

### 8.3 Why developers use Git Bash

Developers who work on both Mac/Linux and Windows want the same commands everywhere:
```bash
# These Linux/macOS commands work in Git Bash on Windows
ls -la          # list files
grep "text"     # search
cat file.txt    # read file
chmod +x        # permissions
ssh             # remote connection
```

### 8.4 Where Git Bash is installed

```
C:\Program Files\Git\                  ← Git installation folder
C:\Program Files\Git\bin\bash.exe      ← the bash shell itself
```

### 8.5 Where Git Bash saves history

Same filename and format as macOS bash history:
```
C:\Users\<username>\.bash_history
```

### 8.6 How to check if Git Bash is installed

```powershell
# Method 1 — Check if Git is installed
git --version

# Method 2 — Check the installation folder
Test-Path "C:\Program Files\Git\bin\bash.exe"

# Method 3 — Check if bash history file exists
Test-Path "$env:USERPROFILE\.bash_history"
```

### 8.7 Forensic significance

If a developer or attacker has Git installed on a Windows machine, they have a full bash shell available. Commands run in Git Bash:
- **Do NOT appear** in PowerShell history
- **Only appear** in `C:\Users\<user>\.bash_history`

---

## 9. WSL — Windows Subsystem for Linux

### 9.1 What is WSL?

WSL = **Windows Subsystem for Linux**

It is a full **Linux operating system running inside Windows**. When you install WSL, you pick a Linux distribution (distro) to install — just like installing an app.

```
Your Windows machine
└── Windows 11
    ├── PowerShell              ← Windows shell
    ├── CMD                     ← Windows shell
    └── WSL (Ubuntu)            ← Full Linux OS running inside Windows
        ├── bash                ← Linux shell inside WSL (default)
        ├── zsh                 ← Linux shell inside WSL (if installed)
        └── fish                ← Linux shell inside WSL (if installed)
```

### 9.2 WSL bash vs WSL zsh

These are bash and zsh running inside the Linux environment within WSL — same shells as macOS, just running on Windows through WSL.

| | WSL bash | WSL zsh |
|---|---|---|
| What it is | bash shell inside Linux OS in WSL | zsh shell inside Linux OS in WSL |
| Default? | ✅ Yes — default in most Linux distros | ❌ No — must be installed manually |
| History file | `~/.bash_history` inside WSL | `~/.zsh_history` inside WSL |

### 9.3 Two separate users — Windows user vs Linux user

Inside WSL there is a **separate Linux username** that may differ from the Windows username:

```
Windows user:  john          (logs into Windows)
Linux user:    johnlinux     (logs into WSL/Ubuntu)
```

They can be the same name or completely different — the Linux user is created when WSL is first set up.

### 9.4 Where WSL history files live on Windows disk

WSL stores the entire Linux filesystem inside a Windows folder. Full path breakdown:

```
C:\Users\<windowsuser>\
└── AppData\Local\Packages\
    └── CanonicalGroupLimited.Ubuntu\    ← the WSL distro (Ubuntu)
        └── LocalState\
            └── rootfs\                  ← root of the Linux filesystem
                └── home\                ← Linux /home folder
                    └── <linuxuser>\     ← Linux username inside WSL
                        ├── .bash_history  ← WSL bash history
                        └── .zsh_history   ← WSL zsh history (if installed)
```

Full path example:
```
C:\Users\john\AppData\Local\Packages\CanonicalGroupLimited.Ubuntu\LocalState\rootfs\home\johnlinux\.bash_history
```

### 9.5 Supported WSL distros captured by script

```
Ubuntu, Debian, Kali, openSUSE, Fedora, SUSE, Pengwin, Alpine, CanonicalGroup
```

### 9.6 How to check if WSL is installed

```powershell
# Method 1 — quickest, use this first
wsl --list --verbose

# Method 2 — check if WSL feature is enabled
Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux

# Method 3 — check if distro folders exist on disk
Get-ChildItem "C:\Users\*\AppData\Local\Packages" -ErrorAction SilentlyContinue |
Where-Object { $_.Name -match "Ubuntu|Debian|kali|openSUSE|fedora|Alpine" }

# Method 4 — check installed WSL distros from the store
Get-AppxPackage | Where-Object { $_.Name -match "Ubuntu|Debian|Kali|openSUSE|Alpine|Pengwin" }
```

**Output if WSL is installed:**
```
  NAME            STATE           VERSION
* Ubuntu          Running         2
  Debian          Stopped         2
```

**Output if WSL is NOT installed:**
```
Windows Subsystem for Linux has no installed distributions.
```

### 9.7 Forensic significance

Someone can:
1. Log into Windows as `john`
2. Open WSL
3. Do malicious things inside the Linux environment
4. Commands save to `.bash_history` inside the WSL rootfs
5. If you only check PowerShell history — **you miss everything done in WSL**

---

## 10. Terminal Apps on Windows

A terminal app is just the **window** — it is not the shell. The shell runs inside the terminal app.

| Terminal App | Notes |
|---|---|
| CMD window | Built-in, runs CMD shell |
| PowerShell window | Built-in, runs PowerShell |
| Windows Terminal | Modern tabbed terminal from Microsoft — can run PowerShell, CMD, or WSL |
| Git Bash window | Comes with Git, runs bash |
| Warp | AI-powered terminal — runs PowerShell, CMD, or bash inside it |
| Hyper | Developer-focused terminal |

### Terminal app vs shell — the key distinction

```
Terminal App  =  the window you see on screen
Shell         =  the program running inside that window
```

### Does installing a new terminal app affect history collection?

**No — terminal apps do not create their own history files.** History is saved by whichever shell runs inside the terminal app.

```
Warp running PowerShell  →  history saves to ConsoleHost_history.txt  ✅ captured
Warp running bash        →  history saves to .bash_history            ✅ captured
Warp running CMD         →  no history file saved to disk             ❌ nothing to capture
```

> **Rule:** As long as the script captures all known shell history files, it automatically covers any terminal app that uses those shells — including Warp, Hyper, Windows Terminal, and any future terminal apps.

---

## 11. How to Check All Users on Windows

```powershell
# List all user accounts on the machine
Get-ChildItem C:\Users\

# Check history file for a specific user (as Administrator)
Get-Content "C:\Users\<username>\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt"

# Check if Git Bash history exists for a user
Test-Path "C:\Users\<username>\.bash_history"

# Find ALL PowerShell history files across all users (requires Administrator)
Get-ChildItem "C:\Users\*\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt" -ErrorAction SilentlyContinue

# Find ALL bash history files across all users
Get-ChildItem "C:\Users\*\.bash_history" -ErrorAction SilentlyContinue
```

---

## 12. Timestamps — Default State and How to Enable

By default, **no Windows shell saves timestamps** with its history. This section covers the default state and how to configure each shell to record timestamps going forward.

> Past history cannot be backfilled — timestamps only apply to new commands after configuration is applied.

---

### 12.1 PowerShell — Default State

PSReadLine (the module that saves PowerShell history) saves commands **without timestamps**:
```
Get-Process
cd C:\Users
ls
Get-ChildItem -Path C:\Windows -Recurse
```

There is no built-in setting to enable timestamps in `ConsoleHost_history.txt`. This is a known PSReadLine limitation.

**How to verify the default state:**
```powershell
# Open the history file and confirm no timestamps
Get-Content (Get-PSReadLineOption).HistorySavePath | Select-Object -Last 10
```

### 12.2 PowerShell — How to Enable Timestamps (Workaround)

Since there is no native setting, you add a custom `prompt` function to your PowerShell profile that logs timestamped commands to a separate file alongside the normal history file.

**Step 1 — Check if your profile file exists:**
```powershell
Test-Path $PROFILE
# True = exists, False = need to create it
```

**Step 2 — Create the profile file if it does not exist:**
```powershell
New-Item -Path $PROFILE -ItemType File -Force
```

**Step 3 — Open the profile file:**
```powershell
notepad $PROFILE
```

**Step 4 — Add this block at the bottom:**
```powershell
$LogPath = "$env:USERPROFILE\ps_history_timestamped.log"

function prompt {
    $cmd = (Get-History -Count 1).CommandLine
    $ts  = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    if ($cmd) {
        Add-Content -Path $LogPath -Value "$ts`t$cmd"
    }
    return "PS $($executionContext.SessionState.Path.CurrentLocation)> "
}
```

**Step 5 — Save, close Notepad, then reload the profile:**
```powershell
. $PROFILE
```

**Step 6 — Verify it is working:**
```powershell
# Run a test command
Get-Date

# Check the timestamped log
Get-Content "$env:USERPROFILE\ps_history_timestamped.log" | Select-Object -Last 5
# Should show: 2026-04-26 10:30:00   Get-Date
```

**Where the timestamped log is saved:**
```
C:\Users\<username>\ps_history_timestamped.log
```

Format: `YYYY-MM-DD HH:MM:SS    <command>` (tab-separated)

---

### 12.3 Git Bash — Default State

Git Bash uses bash, which saves history **without timestamps** by default:
```
ls -la
cd Downloads
git status
```

**How to verify the default state:**
```bash
cat ~/.bash_history | tail -10
```

### 12.4 Git Bash — How to Enable Timestamps

Add `HISTTIMEFORMAT` to your bash config file:

**Step 1 — Open your bash config:**
```bash
notepad ~/.bash_profile
# or if that doesn't exist:
notepad ~/.bashrc
```

**Step 2 — Add this line:**
```bash
HISTTIMEFORMAT="%Y-%m-%d %H:%M:%S "
export HISTTIMEFORMAT
```

**Step 3 — Save and reload:**
```bash
source ~/.bash_profile
```

**Step 4 — Verify it is working:**
```bash
ls
history | tail -3
# Should show: 123  2026-04-26 10:30:00 ls
```

**Format saved in `~/.bash_history`:**
```
#1714123456
ls -la
```
A `#timestamp` line precedes each command. The extractor reads this automatically.

---

### 12.5 WSL bash — Default State and How to Enable

WSL bash works exactly like regular Linux bash — no timestamps by default.

**How to check:**
```bash
# Inside WSL terminal
cat ~/.bash_history | tail -10
```

**How to enable — same as Git Bash:**
```bash
# Open bash config inside WSL
nano ~/.bashrc

# Add this line
HISTTIMEFORMAT="%Y-%m-%d %H:%M:%S "
export HISTTIMEFORMAT

# Save and reload
source ~/.bashrc
```

**Verify:**
```bash
ls
history | tail -3
# Should show: 123  2026-04-26 10:30:00 ls
```

---

### 12.6 WSL zsh — Default State and How to Enable

WSL zsh works exactly like zsh on macOS — no timestamps by default.

**How to enable — same as macOS zsh:**
```bash
# Inside WSL terminal (if using zsh)
echo 'setopt EXTENDED_HISTORY' >> ~/.zshrc
source ~/.zshrc
```

**Verify:**
```bash
ls
tail -2 ~/.zsh_history
# Should show: : 1714123456:0;ls
```

---

### 12.7 Summary — Timestamp Support on Windows

| Shell | Timestamps by Default | How to Enable |
|---|---|---|
| PowerShell | ❌ No | Custom `prompt` function in `$PROFILE` → logs to separate `.log` file |
| CMD | ❌ No | Not possible — no history file at all |
| Git Bash | ❌ No | `HISTTIMEFORMAT` in `~/.bash_profile` |
| WSL bash | ❌ No | `HISTTIMEFORMAT` in `~/.bashrc` inside WSL |
| WSL zsh | ❌ No | `setopt EXTENDED_HISTORY` in `~/.zshrc` inside WSL |

---

## 13. Complete Picture — All Windows Shell History Files

| Shell | History File Location | Timestamps | Captured by Script |
|---|---|---|---|
| CMD | None — memory only | ❌ | ❌ Nothing to capture |
| PowerShell | `C:\Users\<user>\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt` | ❌ (workaround available) | ✅ |
| Git Bash | `C:\Users\<user>\.bash_history` | ❌ by default | ✅ |
| WSL bash | `C:\Users\<user>\AppData\Local\Packages\<distro>\LocalState\rootfs\home\<linuxuser>\.bash_history` | ❌ by default | ✅ |
| WSL zsh | Same path but `.zsh_history` | ❌ by default | ✅ |

---

## 14. macOS vs Windows — Side by Side Comparison

| | macOS | Windows |
|---|---|---|
| Default shell | `zsh` | PowerShell |
| Superuser | `root` at `/var/root/` | `Administrator` at `C:\Users\Administrator\` |
| History location | `~/.zsh_history` | `AppData\Roaming\...\ConsoleHost_history.txt` |
| No history shell | None | CMD |
| Linux-like shell | bash, zsh, fish (native) | Git Bash, WSL bash/zsh |
| Run as superuser | `sudo ./script.sh` | Run PowerShell as Administrator |
| Superuser special path | Yes — `/var/root/` outside `/Users/` | No — `C:\Users\Administrator\` same as others |

---

## 15. Quick Reference Card

```powershell
# What shell am I using?
$PSVersionTable

# Where is my PowerShell history file?
(Get-PSReadLineOption).HistorySavePath

# See last 20 commands
Get-History | Select-Object -Last 20

# Read raw history file
Get-Content (Get-PSReadLineOption).HistorySavePath | Select-Object -Last 20

# Count commands in history
(Get-Content (Get-PSReadLineOption).HistorySavePath).Count

# List all users on the machine
Get-ChildItem C:\Users\

# Check if Git is installed
git --version

# Check if Git Bash history exists
Test-Path "$env:USERPROFILE\.bash_history"

# Check if WSL is installed
wsl --list --verbose

# Check if WSL feature is enabled
Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux

# Find all PowerShell history files across all users (needs Admin)
Get-ChildItem "C:\Users\*\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt" -ErrorAction SilentlyContinue

# Find all bash history files across all users (needs Admin)
Get-ChildItem "C:\Users\*\.bash_history" -ErrorAction SilentlyContinue

# Find all WSL history files (needs Admin)
Get-ChildItem "C:\Users\*\AppData\Local\Packages\*\LocalState\rootfs\home\*\.bash_history" -ErrorAction SilentlyContinue
```
