# New-Grad Job Watcher

Emails you when a **new-graduate software engineering role** is posted at any of
**301 tech companies** — Amazon, NVIDIA, OpenAI, Palantir, Stripe, Databricks, Anthropic,
Netflix, Adobe, SpaceX and ~290 more.

It polls each company's **public job-board API** — no scraping, no browser, no login, no
API keys. It remembers everything it has already told you about in a local SQLite file, so
you get **each role exactly once**.

```
┌──────────────────────────────────────────────────────────────┐
│  Subject: [New Grad] 3 SWE role(s): NVIDIA, Palantir, Stripe │
├──────────────────────────────────────────────────────────────┤
│  NVIDIA — Systems Software Engineer, New College Grad 2027   │
│    Santa Clara, CA                                           │
│  Palantir — Software Engineer, New Grad                      │
│    Palo Alto, CA / New York, NY                              │
│  Stripe — Software Engineer, University Graduate             │
│    Seattle, WA                                               │
└──────────────────────────────────────────────────────────────┘
```

macOS only (the background scheduler uses launchd). The Python itself is portable.

---

## Table of contents

- [Requirements](#requirements)
- [Install](#install) — the 5-minute setup
- [Get a Gmail app password](#get-a-gmail-app-password)
- [First run](#first-run)
- [Run it in the background forever](#run-it-in-the-background-forever)
- [**Command-line flags**](#command-line-flags) ← every flag, explained
- [Environment variables](#environment-variables)
- [Which companies are watched](#which-companies-are-watched)
- [What counts as a "new grad" role](#what-counts-as-a-new-grad-role)
- [Tuning what gets matched](#tuning-what-gets-matched)
- [Adding a company](#adding-a-company)
- [The database](#the-database)
- [Troubleshooting](#troubleshooting)
- [Updating](#updating)
- [Uninstall](#uninstall)

---

## Requirements

| | |
|---|---|
| **OS** | macOS (tested on Sonoma/Sequoia). The `install_agent.sh` scheduler is macOS-only; everything else runs anywhere. |
| **Python** | 3.10 or newer. Check with `python3 --version`. If missing: `brew install python3` or grab it from [python.org](https://www.python.org/downloads/). |
| **Email** | A Gmail account with 2-Step Verification on, so you can create an **app password**. Any other SMTP provider works too — see [Environment variables](#environment-variables). |
| **Disk** | ~5 MB. One dependency (`requests`) into a local virtualenv. |
| **Network** | Outbound HTTPS. A full pass over all 301 boards fetches ~34,000 postings and takes about **5 minutes**. |

> **Where you clone matters.** Do **not** put this repo in `~/Downloads`, `~/Documents`
> or `~/Desktop`. macOS privacy protection (TCC) blocks background LaunchAgents from
> reading those folders, so the scheduler would install fine and then silently fail every
> run. `~/Projects` or anywhere else in your home folder is fine — `install_agent.sh`
> refuses to install from a protected folder rather than let it fail quietly.

---

## Install

```bash
git clone https://github.com/KavinSankar123/newgrad-job-watcher.git ~/Projects/newgrad-job-watcher
cd ~/Projects/newgrad-job-watcher
./setup.sh
```

`setup.sh` creates a virtualenv in `.venv/`, installs `requests`, copies
`run.sh.example` → `run.sh`, and runs the offline self-test to prove the install works.
It is safe to re-run at any time: it never overwrites your `run.sh` and never touches
your database.

Then open **`run.sh`** and fill in the three values at the top:

```bash
export EMAIL_USER="you@gmail.com"                  # the account that SENDS the alerts
export EMAIL_APP_PASSWORD="abcd efgh ijkl mnop"    # 16-char Gmail APP PASSWORD, not your login password
export EMAIL_TO="you@gmail.com"                    # where alerts land (can be the same address)
```

`run.sh` is **git-ignored**, so your password is never committed and `git pull` never
overwrites it.

Finally, confirm it works — this sends no email:

```bash
./run.sh --preview
```

You should see the new-grad roles that are open right now. That's the whole install.

---

## Get a Gmail app password

Gmail rejects your normal password over SMTP. You need a 16-character **app password**:

1. Turn on 2-Step Verification: <https://myaccount.google.com/signinoptions/two-step-verification>
2. Go to <https://myaccount.google.com/apppasswords>
3. Name it anything ("newgrad watcher") and click **Create**
4. Copy the 16 characters into `EMAIL_APP_PASSWORD` in `run.sh`

Spaces in the password are fine — keep them or strip them, either works. Do **not** put
spaces around the `=`.

**Not using Gmail?** Uncomment and set `EMAIL_SMTP_HOST` / `EMAIL_SMTP_PORT` in `run.sh`.
Port `465` uses SSL, port `587` uses STARTTLS.

---

## First run

```bash
./run.sh --once
```

**Unlike most job watchers, the first run emails you everything that's open right now**
rather than seeding silently. The matching set is only a few dozen roles, and new-grad
postings are time-sensitive, so a silent first run would hide every role currently open.

Prefer to start quiet? Seed the database without sending anything:

```bash
./run.sh --once --quiet-seed
```

Either way, every run after the first emails only roles it has never seen.

---

## Run it in the background forever

This installs a macOS **LaunchAgent** so the watcher runs with no terminal open. Unlike
`nohup ... &`, it survives closing the terminal, logging out, **and rebooting** — and a run
missed while the laptop was asleep fires once on wake.

```bash
./install_agent.sh install                     # check every 2 hours (default)
./install_agent.sh install --interval-hours 4  # ...or every 4 hours
./install_agent.sh status                      # loaded? last exit code? recent log lines
./install_agent.sh run-now                     # trigger a pass immediately
./install_agent.sh uninstall                   # stop it (keeps your DB and credentials)
```

| Command | What it does |
|---|---|
| `install` | Writes `~/Library/LaunchAgents/com.newgradwatcher.plist` and loads it. Runs once immediately, then every N hours. |
| `install --interval-hours N` | Sets the gap between runs. Must be a positive whole number. Default `2`. |
| `status` | Shows whether launchd has it loaded, the last exit code, and the last 5 log lines. |
| `run-now` | Kickstarts one pass right now without waiting for the timer. |
| `uninstall` | Unloads the agent and deletes the plist. Your database and `run.sh` are left alone. |

Output goes to `launchd.newgrad.out.log` (and `launchd.newgrad.err.log`) in the repo root:

```bash
tail -f launchd.newgrad.out.log
```

The agent runs `--once` on a timer rather than holding an `--interval` loop open. Each
fire is a fresh process, so a `git pull` that adds companies is picked up automatically on
the next run — no restart needed.

`install` **refuses to run** while `run.sh` still holds the placeholder password, since the
agent would otherwise fail silently every two hours.

---

## Command-line flags

Every flag below is passed through `./run.sh` (which just sets your email variables and
calls the Python). With no flags at all, it loops forever, checking every 120 minutes.

| Flag | Argument | Default | What it does |
|---|---|---|---|
| `--preview` | — | off | **Print** every matching role and exit. Sends **no email** and **does not touch the database**, so nothing is marked as seen. This is the safe way to check anything. Combine with `--company` to preview one firm. |
| `--once` | — | off | Run a single pass — fetch all boards, email anything new, record it, exit. This is what the LaunchAgent runs on a timer, and what you'd use from `cron`. |
| `--interval` | minutes (int) | `120` | Loop forever, sleeping this many minutes between passes. Used when neither `--once` nor another mode flag is given. `--interval 60` checks hourly. Overridable with the `CHECK_EVERY_MINUTES` environment variable. |
| `--list` | — | off | Print all 301 monitored companies, grouped by applicant-tracking system, then exit. No network, no email. |
| `--company` | company name | — | Scrape **one** firm right now, email anything new from it, then exit. Matched case- and punctuation-insensitively against the list from `--list` — an exact match wins, otherwise a substring match, but only if it is unambiguous. E.g. `--company NVIDIA`, `--company "epic games"`. Pair with `--preview` to look without sending. |
| `--email-db` | — | off | Email **everything already in the database** without scraping anything, then exit. A resend of your history — useful if you lost an alert or changed `EMAIL_TO`. ⚠️ This really does send mail; never use it as a "is the store OK?" check. |
| `--quiet-seed` | — | off | On the very first run, fill the database **silently** instead of emailing the current backlog. Only meaningful on the first run — afterwards it does nothing. Combine with `--once` or `--interval`. |
| `--selftest` | — | off | Run the offline parser/filter test suite and exit. No network, no email, no database. Exit code `0` means everything passed. |
| `-h`, `--help` | — | — | Print the flag list and exit. |

### Which flag wins

The mode flags are checked in this order, and the **first match wins** — later flags on the
same command line are ignored:

```
--selftest  →  --preview  →  --email-db  →  --list  →  --company  →  --once  →  (loop)
```

So `./run.sh --preview --once` previews (and never emails), and `./run.sh --selftest --list`
only runs the self-test. `--quiet-seed` and `--interval` are modifiers, not modes: they
apply to `--once` and to the default loop.

### Copy-paste recipes

```bash
./run.sh --preview                        # what would be emailed right now? (safe)
./run.sh --preview --company NVIDIA       # sanity-check one firm's filter output
./run.sh --list                           # the 301 companies, grouped by ATS
./run.sh --selftest                       # is the install healthy? (offline)

./run.sh --once                           # one pass; first run emails the backlog
./run.sh --once --quiet-seed              # one pass; first run starts quiet instead
./run.sh --company Palantir               # scrape ONE firm now and email what's new

./run.sh                                  # loop forever, every 120 min
./run.sh --interval 60                    # loop forever, every 60 min

./run.sh --email-db                       # resend your entire history (sends mail!)
```

---

## Environment variables

Set these in `run.sh`. Only the first two are required.

| Variable | Required | Default | Meaning |
|---|---|---|---|
| `EMAIL_USER` | **yes** | — | The account alerts are sent **from**. Also the SMTP username. |
| `EMAIL_APP_PASSWORD` | **yes** | — | The SMTP password. For Gmail this must be a 16-character [app password](#get-a-gmail-app-password), not your login password. |
| `EMAIL_TO` | no | `EMAIL_USER` | Where alerts land. Leave unset to email yourself. |
| `EMAIL_SMTP_HOST` | no | `smtp.gmail.com` | SMTP server, for non-Gmail providers. |
| `EMAIL_SMTP_PORT` | no | `465` | `465` → implicit SSL, `587` → STARTTLS. |
| `CHECK_EVERY_MINUTES` | no | `120` | Default for `--interval`. An explicit `--interval N` on the command line still wins. |

`--preview`, `--list` and `--selftest` never send mail, so they work with no email
configuration at all. Any mode that *would* email logs an error and sends nothing if
`EMAIL_USER`, `EMAIL_APP_PASSWORD` or `EMAIL_TO` is missing — nothing is silently marked
as seen.

---

## Which companies are watched

`./run.sh --list` prints the authoritative list; `COMPANIES` at the top of
[`newgrad_watcher.py`](newgrad_watcher.py) is where it's defined. As of now, **301
companies** across six adapters:

| Source | Count | Examples |
|---|---|---|
| **Greenhouse** | 164 | Stripe, Databricks, Anthropic, Airbnb, Coinbase, Cloudflare, MongoDB, Reddit, Pinterest, Figma, Discord, Robinhood, Datadog, Okta, Roblox, Waymo, CoreWeave, xAI, Block, Samsara, Twitch, Affirm, Twilio, GitLab, Lyft, Instacart, Dropbox, Duolingo, Flexport, Carta, SoFi, SpaceX, Toast, Epic Games, Riot Games |
| **Ashby** | 110 | OpenAI, Notion, Ramp, Plaid, Cursor, Cerebras, Crusoe, Perplexity, Snowflake, Linear, Supabase, Replit, Deepgram, Baseten, Suno, Hex, Alchemy, Anyscale, Redis, Midjourney, PostHog, WHOOP, Skydio, LangChain, Patreon, Substack |
| **Lever** | 22 | Palantir, Spotify, Shield AI, Zoox, Gopuff, Anchorage Digital, AngelList, Outreach, Wealthfront, Sysdig, Rigetti |
| **Workday** | 3 | NVIDIA, Micron, Adobe |
| **Amazon** (own API) | 1 | The largest new-grad SWE employer in the US — not on any ATS, so it gets a dedicated adapter |
| **Netflix** (own API) | 1 | Same reason |

Across all 301 boards that's roughly **34,000 postings**, of which a few dozen are US
new-grad SWE roles at any given time.

> **Coverage is about size, not count.** Adding companies is easy, but yield collapses on
> small ones: a probe of 88 additional boards (3,689 postings) produced **4** new-grad
> roles, while 6 large firms produce two-thirds of the total. New-grad reqs concentrate in
> big companies with formal university programs; startups under a few hundred people
> effectively never post them. The useful question is never "how many more companies" but
> "which big employers are still missing".
>
> Still missing, and why: **Microsoft** (SSL-blocked from some networks — may work on
> yours), and **Apple / Google / Meta / Tesla / TikTok / Bloomberg**, which block plain HTTP
> clients or need a headless browser.

---

## What counts as a "new grad" role

A posting is kept when its title looks like software engineering, is neither senior-tier
nor an internship, **and** carries an entry signal — either an explicit label or an
unlevelled entry title:

- **explicit** — `New Grad`, `New College Grad`, `University Graduate`, `Campus`,
  `Early Career`, `Entry Level`, `Class of 2027`, `2027 Start`, `Graduate Program`
- **unlevelled** — `Software Engineer I`, `Associate Software Engineer`

**US-only by default** (`US_ONLY = True`), using a strict rule: any US location → send; no
US but something foreign → drop; nothing placeable → fall back to the title, else send.
That title fallback exists for Workday, which collapses a multi-office posting's location
to `"3 Locations"` — unplaceable, so the rule above would send it, except NVIDIA names the
country in the title (`... Software Engineering - China`), so the title gets a vote.

### Title traps it handles

Every one of these was a real posting, and each is locked in by `--selftest`:

| Title | Verdict | Why it's tricky |
|---|---|---|
| `Systems Software Engineer - New College Grad 2026` | **keep** | "New College Grad" does *not* contain "new grad" — NVIDIA's phrasing needs its own pattern, or every NVIDIA role is silently missed |
| `Software Engineer II` | **drop** | Must not match the `Engineer I` rule |
| `System Software Engineer, SOC - New College Graduate` | **keep** | Contains the hardware keyword `SOC`, but an explicit "Software Engineer" outranks it |
| `Software Quality Assurance Engineer - 2026 New College Grad` | **drop** | Contains "software", but it's QA — the override above deliberately doesn't rescue it |
| `New College Grad - DRAM Design Engineer` | **drop** | Says "Engineer", but it's silicon |
| `Engineer I, Electrical Integration & Test` | **drop** | `Engineer, <domain>` word order — the reverse of the usual pattern |
| `Internal Tools Engineer I` | **keep** | Contains "intern" as a substring |
| `Software Engineer` | **drop** | Unlevelled with no entry signal — that's an experienced req |

### `strict_swe` — the hardware-company switch

The default filter accepts a bare "Engineer", which is right at a software company (nearly
every Engineer writes software) and catastrophic at a chip maker: Micron's board returned
23 New College Grad "Engineer" roles of which exactly **one** was software — the rest were
DRAM Design, Device, Equipment, Process Integration, Wet Etch/CMP/Bond Shift.

Blocklisting each of those is unwinnable, so hardware-heavy firms carry
`"strict_swe": True`, which requires the title to name a real software discipline
(software, SWE, developer, compiler, kernel, firmware, SRE, backend, ML, …). SpaceX is the
clearest case: it posts 16 `New Graduate Engineer` roles, of which only 10 are software —
the rest are Propulsion, GNC, Civil/Structural and Launch & Test.

The 23 firms currently flagged: NVIDIA, Micron, SpaceX, Astranis, Lucid Motors, Helsing,
Epirus, Ursa Major, Kodiak Robotics, Hermeus, Waabi, Skydio, WHOOP, insitro, Tenstorrent,
Graphcore, Lightmatter, PsiQuantum, IonQ, Wing, Rigetti, Etched, Extropic. **Set it on any
semiconductor, aerospace, defense, automotive, robotics or wearable firm you add.**

---

## Tuning what gets matched

All of these live at the top of [`newgrad_watcher.py`](newgrad_watcher.py). Edit, then run
`./run.sh --selftest && ./run.sh --preview` to see the effect without sending anything.

| Constant | Controls |
|---|---|
| `NEWGRAD_RE` / `ENTRY_LEVEL_RE` | What counts as an entry signal |
| `SWE_RE` / `STRICT_SWE_RE` | What looks like software (default vs. `strict_swe` firms) |
| `NON_SWE_RE` / `HARDWARE_RE` | "Engineer" roles that aren't software |
| `SOFTWARE_TITLE_RE` | The override that lets an explicit "Software Engineer" beat a hardware keyword |
| `SENIOR_RE` / `INTERN_RE` | Excluded above and below new-grad |
| `US_ONLY` | Set `False` to get roles anywhere in the world |

---

## Adding a company

Add an entry to `COMPANIES` in [`newgrad_watcher.py`](newgrad_watcher.py):

```python
{"name": "Some Firm", "adapter": "greenhouse", "board_token": "<token>"},
{"name": "Chip Co",   "adapter": "workday", "strict_swe": True,
 "wd_host": "chipco.wd1.myworkdayjobs.com", "wd_tenant": "chipco", "wd_site": "External"},
```

Then verify it before trusting it:

```bash
./run.sh --preview --company "Some Firm"
```

> **Verify the token first — a wrong one fails silently** and the firm simply never returns
> jobs. Greenhouse/Lever/Ashby tokens come straight out of the careers URL:
> `boards.greenhouse.io/<token>`, `jobs.lever.co/<token>`, `jobs.ashbyhq.com/<token>`.
>
> Workday is different: the tenant is usually guessable but the **site path is not**. An
> `HTTP 422` means the tenant is right and the site is wrong — read the real path out of the
> company's careers URL (`myworkdayjobs.com/<site>`). Guessing campus-specific site names
> (`..._Campus`, `..._University`, `Futureforce_Career_Site`) returns 404s; dedicated campus
> boards exist but have to be found, not guessed.

---

## The database

Roles you've already been emailed live in `seen_newgrad_jobs.sqlite3` (table
`seen_newgrad`), next to the script. It is git-ignored, so pulling never clobbers it.

```bash
# how many roles have I been told about?
sqlite3 seen_newgrad_jobs.sqlite3 "SELECT COUNT(*) FROM seen_newgrad;"

# which companies have produced the most?
sqlite3 seen_newgrad_jobs.sqlite3 \
  "SELECT company, COUNT(*) FROM seen_newgrad GROUP BY company ORDER BY 2 DESC;"

# the 20 most recent
sqlite3 seen_newgrad_jobs.sqlite3 \
  "SELECT company, title FROM seen_newgrad ORDER BY rowid DESC LIMIT 20;"

# start completely fresh (the next run re-emails everything currently open)
rm -f seen_newgrad_jobs.sqlite3*
```

⚠️ Never use `--email-db` as a "is the store OK?" check — it really does send mail. Use
`sqlite3` as above, or `--preview`.

---

## Troubleshooting

**No email arrives, but `--preview` shows roles.**
Your credentials aren't reaching the script. Check `run.sh` has all three `export` lines
with no spaces around `=`, and that `EMAIL_APP_PASSWORD` is a 16-character Gmail app
password rather than your login password. Check the log:
`grep -i 'smtp\|auth\|error' newgrad_watcher.log`.

**`Username and Password not accepted` from Gmail.**
That's a login password, not an app password. Create one at
<https://myaccount.google.com/apppasswords> (2-Step Verification must be on first).

**The alerts stopped, or a week goes by with nothing.**
Usually normal — new-grad hiring is seasonal, and quiet weeks happen. Confirm the watcher
still works with `./run.sh --preview`; if roles print, it's healthy. Expect volume to climb
sharply through September–November as the next cycle opens.

**The LaunchAgent installed but never runs / exit code 126.**
The repo is in `~/Downloads`, `~/Documents` or `~/Desktop`, where macOS blocks background
agents. Move it and reinstall:

```bash
mv ~/Downloads/newgrad-job-watcher ~/Projects/newgrad-job-watcher
cd ~/Projects/newgrad-job-watcher && rm -rf .venv && ./setup.sh
./install_agent.sh install
```

**`./install_agent.sh status` says NOT LOADED.**
Re-run `./install_agent.sh install` — it boots out any stale copy first. Then check
`launchd.newgrad.err.log`.

**One company never returns anything.**
Check the token with `./run.sh --preview --company "Name"`, then re-read
[Adding a company](#adding-a-company) — a bad Greenhouse/Ashby/Lever token or Workday site
path fails silently.

**A run takes ~5 minutes.** That's expected: 301 boards, ~34,000 postings, fetched politely
one at a time.

**Everything else.** Start with the self-test, then the log:

```bash
./run.sh --selftest
tail -n 50 newgrad_watcher.log
```

---

## Updating

```bash
git pull
./setup.sh        # picks up any new dependency; leaves run.sh and your DB alone
./run.sh --once   # you'll be emailed the open roles at any newly added companies
```

If you're running the LaunchAgent you don't even need that last step — each fire is a
fresh process, so new companies are picked up on the next scheduled run automatically.

---

## Uninstall

```bash
./install_agent.sh uninstall     # stop the background agent
rm -rf ~/Projects/newgrad-job-watcher
```

Nothing is installed outside the repo folder except
`~/Library/LaunchAgents/com.newgradwatcher.plist`, which `uninstall` removes.

---

## How it works

1. **Fetch** — one adapter per applicant-tracking system (Greenhouse, Lever, Ashby, Workday,
   plus bespoke ones for Amazon and Netflix) pulls each company's public JSON job feed.
2. **Filter** — each title runs through the regex gauntlet described above: software? not
   senior? not an intern? carries an entry signal? US-based?
3. **Dedup** — survivors are checked against `seen_newgrad_jobs.sqlite3`; anything already
   in there is dropped.
4. **Email** — what's left goes out in one message via SMTP, and is recorded so it never
   goes out again.

`--selftest` exercises steps 2 and 3 offline against captured fixtures, which is why it can
verify the install without touching the network.

## License

MIT
