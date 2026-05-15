# Shell Basics & Forensics Guide

A beginner's reference covering everything you learned today — concepts, commands, and forensic context.

---

## 1. What is a Shell?

When you open Terminal on your Mac, you are using a **shell** — a program that takes your typed commands and runs them.

```
You type a command
      ↓
Shell reads it and understands it
      ↓
macOS executes it
      ↓
Result shown to you
```

The shell is the **engine**. The Terminal app (iTerm2, Terminal.app) is the **window** around it.

---

## 2. What is a Terminal App vs a Shell?

| | What it is | Examples |
|---|---|---|
| **Terminal App** | The window you see on screen | Terminal.app, iTerm2, Warp, Hyper |
| **Shell** | The program running inside the window | zsh, bash, fish, sh |

You can run `zsh` inside iTerm2 or inside Terminal.app — same shell, different window.

---

## 3. Shells Available on macOS

| Shell | Full Name | Notes |
|---|---|---|
| `zsh` | Z Shell | Default on macOS since 2019 (Catalina) — most likely what you use |
| `bash` | Bourne Again Shell | Was default before 2019, still very common on Linux/servers |
| `fish` | Friendly Interactive Shell | Popular with developers, not pre-installed |
| `pwsh` | PowerShell Core | Microsoft's cross-platform shell — not pre-installed, but supported on macOS |
| `sh` | Bourne Shell | Very basic, used by root on macOS by default |
| `ksh` | Korn Shell | Enterprise Unix/Linux |
| `tcsh` | TENEX C Shell | Older BSD Unix systems |
| `csh` | C Shell | Very old Unix systems |

macOS ships zsh, bash, sh, ksh, tcsh, and csh by default. `fish` and `pwsh` (PowerShell) must be installed separately.

---

## 4. How to Check Which Shell You Are Using

```bash
# Check your current shell
echo $SHELL

# Check which shell is actively running right now
echo $0

# List ALL shells installed on the Mac
cat /etc/shells
```

`/etc/shells` = the menu of available shells on the Mac.
Being listed there does NOT mean someone is using it — it just means it is installed.

---

## 5. What is Shell History?

Every command you type in Terminal is **automatically saved to a text file**.

Why it exists:
- Press the up arrow to reuse old commands
- Search past commands with Ctrl+R
- **Forensically: see everything someone did on a machine**

---

## 6. Where is History Stored?

Each shell saves to its own file inside the user's home folder (`~` = `/Users/yourusername/`):

| Shell | History File Location |
|---|---|
| `bash` | `~/.shell_history` |
| `zsh` | `~/.zsh_history` |
| `zsh` (alternate) | `~/.zhistory` |
| `zsh` (per session) | `~/.zsh_sessions/<UUID>.history` |
| `fish` | `~/.config/fish/fish_history` |
| `pwsh` (PowerShell) | `~/.local/share/powershell/PSReadLine/ConsoleHost_history.txt` |
| `sh` | `~/.sh_history` |
| `ksh` | `~/.ksh_history` |
| `tcsh` | `~/.tcsh_history` |
| `csh` | `~/.history` |

All of these are **plain text files** — readable in any text editor or Terminal.

### What is `~/.zsh_sessions/`?

macOS saves a separate history file for each Terminal session using a random UUID name:
```
~/.zsh_sessions/ED89C5CB-E52E-4177-BE7E-2E9153926A08.history
~/.zsh_sessions/CE5F6F98-95EB-4823-80D1-352AECE3F50B.history
```
Each file = one terminal session. This is created automatically by macOS.

---

## 7. Practical Commands — Check History in Terminal

```bash
# What shell am I using?
echo $SHELL

# Where is my history file?
echo $HISTFILE

# See your last 20 commands
history | tail -20

# See the raw history file directly
cat ~/.zsh_history | tail -20

# Check if history file exists and its size
ls -lh ~/.zsh_history

# Check the file type
file ~/.zsh_history

# Count how many commands are stored
wc -l ~/.zsh_history

# Search history for a specific command
history | grep "sudo"

# Check which history files exist on your Mac right now
for f in ~/.shell_history ~/.zsh_history ~/.zhistory ~/.sh_history \
          ~/.ksh_history ~/.tcsh_history ~/.history \
          ~/.config/fish/fish_history \
          ~/.local/share/powershell/PSReadLine/ConsoleHost_history.txt; do
    if [ -f "$f" ]; then
        count=$(wc -l < "$f")
        size=$(ls -lh "$f" | awk '{print $5}')
        echo "EXISTS  | $f | $count lines | $size"
    else
        echo "missing | $f"
    fi
done
```

---

## 8. History File Formats

Not all history files look the same. There are two formats:

### Plain format (no timestamps)
```
ls -la
cd Downloads
git status
```
Commands only, no time recorded. This is what you have by default.

### Extended format (with timestamps)
```
: 1714123456:0;ls -la
: 1714123457:0;cd Downloads
: 1714123458:0;git status
```
The `: 1714123456:0;` part is a Unix timestamp (seconds since Jan 1, 1970).

### How to enable timestamps going forward (zsh)
```bash
echo 'setopt EXTENDED_HISTORY' >> ~/.zshrc
source ~/.zshrc
```
Past history will NOT be backfilled — only new commands from this point forward will have timestamps.

---

## 9. Terminal Apps Installed — How to Check

```bash
# Check Applications folder for known terminal apps
ls /Applications/ | grep -iE "terminal|iterm|warp|hyper|alacritty|kitty|tabby|fig"

# Also check Utilities folder
ls /Applications/Utilities/ | grep -iE "terminal|console"
```

Common terminal apps and what they are:

| App | Notes |
|---|---|
| `Terminal.app` | Built into macOS, always present |
| `iTerm2` | Most popular third-party terminal for Mac |
| `Warp` | AI-powered terminal |
| `Hyper` | Developer-focused terminal |
| `Alacritty` | Fast GPU-accelerated terminal |
| `Kitty` | Feature-rich terminal |

---

## 10. Normal User vs Root — Where History is Saved

This is critical for forensics.

### Normal user
```
Who:          john.doe
Home folder:  /Users/john.doe/
History file: /Users/john.doe/.zsh_history
```

### Root user
```
Who:          root
Home folder:  /var/root/
History file: /var/root/.sh_history   ← root's default shell is sh on macOS
```

Root is a **completely separate user** with its own home folder and its own history files.

### Check root's default shell
```bash
dscl . -read /Users/root UserShell
# Result: UserShell: /bin/sh
```

### How to switch to root and where history saves
```bash
sudo command          # borrow root powers for ONE command — saves to YOUR history
sudo su               # fully become root — commands save to /var/root/.sh_history
sudo zsh              # become root using zsh — saves to /var/root/.zsh_history
sudo bash             # become root using bash — saves to /var/root/.shell_history
```

### How to check root's history (requires sudo)
```bash
sudo cat /var/root/.sh_history
sudo ls -la /var/root/
```

---

## 11. Checking History for All Users

```bash
# List all user accounts on the Mac
ls /Users/

# Check history files for a specific user (as admin/root)
sudo ls -la /Users/otherusername/

# Check root's home directory
sudo ls -la /var/root/

# Find ALL history files across ALL users (requires root)
sudo find /Users /var/root -maxdepth 3 \
    \( -name "*_history" -o -name "*history*" \) \
    -type f 2>/dev/null
```

---

## 12. Forensic Investigation Tips

### Why root history matters
If you only collect `/Users/*/` history you miss everything root did. A bad actor can `sudo su`, perform malicious actions, and those commands are stored only in `/var/root/` — completely separate from normal user history.

### What to look for in history
```bash
# Suspicious patterns to grep for in all_shells.csv
grep "sudo"          # privilege escalation
grep "curl\|wget"    # downloading files
grep "chmod\|chown"  # changing permissions
grep "rm -rf"        # deleting files
grep "nc \|netcat"   # network connections
grep "base64"        # encoding/obfuscation
grep "crontab"       # persistence
grep "useradd\|adduser"  # creating accounts
```

### Empty timestamps = normal
Most machines do not have extended history enabled. Empty `Timestamp` column is not a problem — the commands are still captured and useful.

### Check what shells were actually used
```bash
# In all_shells.csv — see unique shells found
cut -d',' -f2 all_shells.csv | sort | uniq -c | sort -rn
```

---

## 13. Quick Reference Card

```bash
# What shell am I using?
echo $SHELL

# Where is my history file?
echo $HISTFILE

# See last 20 commands
history | tail -20

# Count commands in history
wc -l ~/.zsh_history

# Check all shells installed
cat /etc/shells

# Check terminal apps installed
ls /Applications/ | grep -iE "terminal|iterm|warp|hyper"

# Find all history files for current user
find ~ -maxdepth 3 -name "*history*" -type f 2>/dev/null

# Find all history files across all users (needs sudo)
sudo find /Users /var/root -maxdepth 3 -name "*history*" -type f 2>/dev/null

# Check root's default shell
dscl . -read /Users/root UserShell

# Enable timestamps in zsh going forward
echo 'setopt EXTENDED_HISTORY' >> ~/.zshrc && source ~/.zshrc
```
