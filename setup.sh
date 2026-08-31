#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# setup.sh — one-command setup after cloning (or after a `git pull`).
#
# Safe to re-run any time. It NEVER overwrites an existing run.sh, so your email
# credentials survive every pull, and it never touches your database, so you are
# never re-emailed roles you have already seen.
#
#   git clone https://github.com/KavinSankar123/newgrad-job-watcher.git
#   cd newgrad-job-watcher && ./setup.sh
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Checking Python..."
if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: python3 not found. Install Python 3.10+ and re-run ./setup.sh"
  echo "  macOS:  brew install python3   (or https://www.python.org/downloads/)"
  exit 1
fi
python3 --version

if [ -d .venv ]; then
  echo "==> Reusing existing virtual environment (.venv)"
else
  echo "==> Creating virtual environment (.venv)..."
  python3 -m venv .venv
fi

echo "==> Installing/updating dependencies..."
.venv/bin/python -m pip install --quiet --upgrade pip
.venv/bin/python -m pip install --quiet -r requirements.txt

# --- launcher: create from template ONLY if missing ---------------------------
# This is what makes `git pull` safe: run.sh is git-ignored and is never
# regenerated once it exists, so your password is never clobbered.
created=""
if [ ! -f run.sh ]; then
  cp run.sh.example run.sh
  chmod 700 run.sh
  created="yes"
fi

echo "==> Verifying the install (offline self-test, no network)..."
.venv/bin/python newgrad_watcher.py --selftest >/dev/null && echo "    new-grad watcher OK"

echo
echo "============================================================"
if [ -n "$created" ]; then
  echo " SETUP COMPLETE — created run.sh"
  echo
  echo " STEP 1 — Add your email credentials."
  echo "   Open run.sh and fill in the three values at the top."
  echo "   Gmail needs an APP PASSWORD (not your normal password):"
  echo "       https://myaccount.google.com/apppasswords"
  echo "       (turn on 2-Step Verification first)"
else
  echo " SETUP COMPLETE — your existing run.sh was left untouched."
fi
cat <<'EOM'

 STEP 2 — Try it. These send NO email:
     ./run.sh --list       # the companies being watched
     ./run.sh --preview    # every matching role open right now

 STEP 3 — Start watching. The first run emails everything open right
          now; after that you're emailed only NEW roles:
     ./run.sh --once              # one pass now
     ./run.sh --once --quiet-seed # ...or start quiet instead

 STEP 4 — Run it in the background, forever (macOS launchd):
     ./install_agent.sh install   # checks every 2 hours, survives reboot

 TO GET NEW COMPANIES LATER:
     git pull        # picks up any companies added upstream
     ./run.sh --once # you'll be emailed their open roles

   Your credentials and your "already seen" database are git-ignored,
   so pulling never overwrites them.
============================================================

EOM
