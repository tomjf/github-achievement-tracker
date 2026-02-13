# GitHub Achievement Tracker

A bash script that shows your progress toward every GitHub achievement badge, with colored progress bars and tier tracking right in the terminal.

```bash
GitHub Achievement Progress for @octocat

Tiered Achievements
🦈 Pull Shark             ████████░░░░░░░░   42/128   → x3
⭐ Starstruck             ██████████████░░  3500/4096 → x4
👯 Pair Extraordinaire    ████████████████   48/48    → x4 ✔ MAXED
🧠 Galaxy Brain           ████░░░░░░░░░░░░    4/8     → x2

One-Time Achievements
🤠 YOLO                  ✔ Unlocked
💜 Public Sponsor        ✔ Unlocked
⚡ Quickdraw             ✗ Not yet

Retired Achievements
🧊 Arctic Code Vault     ✔ Unlocked
🚀 Mars 2020             ✗ Not yet

```
## Requirements

- [GitHub CLI (`gh`)](https://cli.github.com) — installed and authenticated (`gh auth login`)
- `bash` 4+
- `curl`

## Usage

```bash
# Check your own achievements
bash gh-badges.sh

# Check another user (experimental — only public data visible)
bash gh-badges.sh octocat
```

## Achievements

Achievement definitions from [Schweinepriester/github-profile-achievements](https://github.com/Schweinepriester/github-profile-achievements).

### Tiered (with progress bars)

| Achievement | Unlock condition | x1 | x2 | x3 | x4 |
|---|---|---|---|---|---|
| Pull Shark | Merged pull requests | 2 | 16 | 128 | 1024 |
| Starstruck | Stars on a repository you created | 16 | 128 | 512 | 4096 |
| Pair Extraordinaire | Co-authored commits in merged PRs | 1 | 10 | 24 | 48 |
| Galaxy Brain | Accepted answers in discussions | 2 | 8 | 16 | 32 |

### One-time

| Achievement | Unlock condition |
|---|---|
| YOLO | Merged your own PR without code review |
| Public Sponsor | Sponsoring open source work via GitHub Sponsors |
| Quickdraw | Closed an issue or PR within 5 minutes of opening |

### Retired (no longer earnable)

| Achievement | Unlock condition |
|---|---|
| Arctic Code Vault | Contributed to repos in the 2020 GitHub Archive Program |
| Mars 2020 | Contributed to repos used in the Mars 2020 Helicopter Mission |

## Known limitations

- **Pair Extraordinaire** — The actual achievement counts co-authored commits in *merged PRs*. The script counts all co-authored commits via the commit search API (no way to filter by PR merge status), so it can overcount.
- **LLM co-author filtering** — Currently only subtracts `noreply@anthropic.com` (Claude) co-authors. Other LLM tools may also add `Co-authored-by` headers — more testing needed to confirm which patterns GitHub excludes.
- **Other users (experimental)** — Looking up another user only sees public data. Private repo PRs, co-authored commits, etc. are not included.
- **Hidden profiles** — If a user hides achievements, YOLO, Quickdraw, Arctic Code Vault, and Mars 2020 can't be detected. The script warns when this happens.
- **Heart On Your Sleeve / Open Sourcerer** — Unlock criteria not confirmed; skipped.

## How it works

The script fires off four API calls in parallel to minimize latency:

1. **Profile HTML scrape** — `curl` fetches the user's achievements tab for badge detection
2. **GraphQL query** — pulls merged PR count, top repo stars, discussion answers, and sponsoring status
3. **REST commit search** — counts commits with `Co-authored-by` headers
4. **REST commit search** — counts Claude-specific co-authors to subtract from the pair count

Results are parsed and displayed with colored progress bars showing how close you are to each tier.
