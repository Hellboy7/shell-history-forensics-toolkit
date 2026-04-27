#!/usr/bin/env python3
"""
Shell History Extractor
Extracts command history from collected shell history files into CSV format.

Usage:
    python3 extract_shell_history.py /path/to/hostname_shellhistory_timestamp/
"""

import os
import csv
import sys
import re
from datetime import datetime
from collections import defaultdict


ISSUES = []


# ---------------------------------------------------------------------------
# Timestamp Converter
# ---------------------------------------------------------------------------

def convert_unix_ts(ts):
    """Unix epoch integer → 'YYYY-MM-DD HH:MM:SS UTC'."""
    if not ts:
        return ""
    try:
        return datetime.utcfromtimestamp(int(ts)).strftime("%Y-%m-%d %H:%M:%S UTC")
    except Exception:
        return ""


# ---------------------------------------------------------------------------
# Parsers
# ---------------------------------------------------------------------------

def parse_bash(filepath):
    """
    Bash history: plain lines, or extended format with #<unix_timestamp> prefix lines.
    """
    rows = []
    pending_ts = ""
    with open(filepath, "r", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            if re.match(r'^#\d{9,11}$', line):
                pending_ts = convert_unix_ts(line[1:])
            elif line.strip():
                rows.append({"Timestamp": pending_ts, "Command": line})
                pending_ts = ""
    return rows


def parse_zsh(filepath):
    """
    Zsh history: extended format ': <unix_ts>:<elapsed>;<command>', or plain lines.
    """
    rows = []
    with open(filepath, "r", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            m = re.match(r'^: (\d+):\d+;(.*)', line)
            if m:
                rows.append({"Timestamp": convert_unix_ts(m.group(1)), "Command": m.group(2)})
            elif line.strip() and not line.startswith(": "):
                rows.append({"Timestamp": "", "Command": line})
    return rows


def parse_fish(filepath):
    """
    Fish history: YAML-like blocks with '- cmd:' and '  when:' fields.
    """
    rows = []
    current_cmd = ""
    current_ts = ""
    with open(filepath, "r", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            m_cmd = re.match(r'^- cmd:\s+(.*)', line)
            m_when = re.match(r'^\s+when:\s+(\d+)', line)
            if m_cmd:
                if current_cmd:
                    rows.append({"Timestamp": current_ts, "Command": current_cmd})
                current_cmd = m_cmd.group(1)
                current_ts = ""
            elif m_when and current_cmd:
                current_ts = convert_unix_ts(m_when.group(1))
    if current_cmd:
        rows.append({"Timestamp": current_ts, "Command": current_cmd})
    return rows


def parse_powershell(filepath):
    """
    PowerShell PSReadLine history: one command per line, no timestamps.
    """
    rows = []
    with open(filepath, "r", errors="replace") as f:
        for line in f:
            cmd = line.rstrip("\n")
            if cmd.strip():
                rows.append({"Timestamp": "", "Command": cmd})
    return rows


def parse_plain(filepath):
    """
    Fallback for sh, ksh, tcsh, csh, and unknown shells: plain lines, skip comments.
    """
    rows = []
    with open(filepath, "r", errors="replace") as f:
        for line in f:
            cmd = line.rstrip("\n")
            if cmd.strip() and not cmd.startswith("#"):
                rows.append({"Timestamp": "", "Command": cmd})
    return rows


# ---------------------------------------------------------------------------
# Format Detection
# ---------------------------------------------------------------------------

SHELL_FORMAT_MAP = {
    "bash":         "bash",
    "zsh":          "zsh",
    "zsh_sessions": "zsh",   # macOS per-session zsh history (~/.zsh_sessions/)
    "fish":         "fish",
    "PowerShell":   "powershell",
    "sh":           "plain",
    "ksh":          "plain",
    "tcsh":         "plain",
    "csh":          "plain",
}

PARSERS = {
    "bash":       parse_bash,
    "zsh":        parse_zsh,
    "fish":       parse_fish,
    "powershell": parse_powershell,
    "plain":      parse_plain,
}


def detect_format(shell_name, filepath):
    if shell_name in SHELL_FORMAT_MAP:
        return SHELL_FORMAT_MAP[shell_name]
    filename = os.path.basename(filepath).lower()
    if "fish"  in filename: return "fish"
    if "zsh"   in filename: return "zsh"
    if "bash"  in filename: return "bash"
    return "plain"


# ---------------------------------------------------------------------------
# Folder Walker
# ---------------------------------------------------------------------------

def walk_folder(input_dir):
    """
    Walk <input_dir>/<username>/<shell_name>/<file> and yield
    (username, shell_name, filepath). Skips the csv/ output directory.
    """
    input_dir = os.path.abspath(input_dir)
    for username in os.listdir(input_dir):
        if username == "csv":
            continue
        user_path = os.path.join(input_dir, username)
        if not os.path.isdir(user_path):
            continue
        for shell_name in os.listdir(user_path):
            shell_path = os.path.join(user_path, shell_name)
            if not os.path.isdir(shell_path):
                continue
            for fname in os.listdir(shell_path):
                fpath = os.path.join(shell_path, fname)
                if os.path.isfile(fpath):
                    yield username, shell_name, fpath


# ---------------------------------------------------------------------------
# CSV Writers
# ---------------------------------------------------------------------------

PER_SHELL_FIELDS = ["User", "Timestamp", "Command"]
COMBINED_FIELDS  = ["User", "Shell", "Timestamp", "Command"]


def write_csvs(input_dir, all_results):
    """
    Write per-shell CSVs and one combined CSV.
    all_results: list of (username, shell_name, rows)
    """
    csv_dir = os.path.join(input_dir, "csv")
    os.makedirs(csv_dir, exist_ok=True)

    shell_data = defaultdict(list)
    for username, shell_name, rows in all_results:
        for row in rows:
            shell_data[shell_name].append({"User": username, **row})

    for shell_name, rows in shell_data.items():
        safe_name = shell_name.replace("/", "_").replace("\\", "_")
        csv_path = os.path.join(csv_dir, f"{safe_name}.csv")
        with open(csv_path, "w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=PER_SHELL_FIELDS)
            writer.writeheader()
            writer.writerows(rows)
        print(f"  [+] {safe_name}.csv — {len(rows)} records")

    combined_path = os.path.join(csv_dir, "all_shells.csv")
    with open(combined_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=COMBINED_FIELDS)
        writer.writeheader()
        for shell_name, rows in shell_data.items():
            for row in rows:
                writer.writerow({"Shell": shell_name, **row})

    total = sum(len(r) for r in shell_data.values())
    print(f"  [+] all_shells.csv — {total} total records")
    print(f"\nCSVs saved to: {csv_dir}")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    if len(sys.argv) < 2:
        print("Usage: python3 extract_shell_history.py /path/to/unzipped/folder/")
        sys.exit(1)

    input_dir = sys.argv[1]

    if not os.path.isdir(input_dir):
        print(f"Error: '{input_dir}' is not a valid directory.")
        sys.exit(1)

    print(f"\n=== Shell History Extractor ===")
    print(f"Input : {input_dir}\n")

    all_results = []
    seen = set()

    for username, shell_name, fpath in walk_folder(input_dir):
        if fpath in seen:
            continue
        seen.add(fpath)

        fmt = detect_format(shell_name, fpath)
        print(f"  Scanning [{shell_name}] user={username} ({fmt})")

        try:
            rows = PARSERS[fmt](fpath)
        except Exception as e:
            msg = (
                f"  [!] ERROR   : [{shell_name}] user={username}\n"
                f"      File    : {fpath}\n"
                f"      Reason  : {e}\n"
                f"      NOTE    : This file could not be parsed.\n"
                f"                Manually inspect with: file \"{fpath}\""
            )
            print(msg)
            ISSUES.append({"shell": shell_name, "user": username, "file": fpath, "error": str(e)})
            continue

        if rows:
            all_results.append((username, shell_name, rows))

    if not all_results:
        print("No history data found.")
        sys.exit(0)

    print()
    write_csvs(input_dir, all_results)

    if ISSUES:
        print(f"\n{'='*50}")
        print(f"  ATTENTION — {len(ISSUES)} file(s) could not be extracted:")
        print(f"{'='*50}")
        for i, issue in enumerate(ISSUES, 1):
            print(f"  {i}. Shell  : {issue['shell']}  |  User : {issue['user']}")
            print(f"     File   : {issue['file']}")
            print(f"     Error  : {issue['error']}")
            print()
        print(f"  These files may contain forensic data. Do not ignore.")
        print(f"{'='*50}")
    else:
        print("\n  [✓] All files extracted successfully. No issues found.")

    print("\n=== Done ===")


if __name__ == "__main__":
    main()
