# gh-badges.sh — GitHub Achievement Progress Script

## What it does
Queries GitHub APIs and scrapes the profile page to show progress toward every GitHub achievement badge with colored progress bars and tier tracking.

## Usage
```bash
bash gh-badges.sh            # authenticated user
bash gh-badges.sh <username>  # another user (experimental — see below)
```

## Achievement Definitions

Source: [Schweinepriester/github-profile-achievements](https://github.com/Schweinepriester/github-profile-achievements)

### Tiered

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

### Unknown / in testing

- **Heart On Your Sleeve** — React with a ❤️ emoji (being tested, criteria not confirmed)
- **Open Sourcerer** — PRs merged in multiple public repos (being tested, criteria not confirmed)

## Data Sources

| Achievement | Source | Method |
|---|---|---|
| Pull Shark | GraphQL | `user.pullRequests(states:MERGED).totalCount` |
| Starstruck | GraphQL | `user.repositories` top stargazerCount |
| Pair Extraordinaire | REST commit search | `"Co-authored-by"` commits minus `noreply@anthropic.com` commits |
| Galaxy Brain | GraphQL | `user.repositoryDiscussionComments(onlyAnswers:true).totalCount` |
| YOLO | Profile scrape | `data-achievement-slug="yolo"` |
| Quickdraw | Profile scrape | `data-achievement-slug="quickdraw"` |
| Public Sponsor | GraphQL | `user.sponsoring.totalCount > 0` |
| Arctic Code Vault | Profile scrape | `data-achievement-slug="arctic-code-vault-contributor"` |
| Mars 2020 | Profile scrape | `data-achievement-slug="mars-2020-contributor"` |

## Known Limitations

- **Pair Extraordinaire accuracy** — The actual achievement counts co-authored commits in *merged PRs*. Our code counts all co-authored commits via the commit search API, which has no way to filter by PR merge status. This overcounts when: (a) co-authored commits exist outside of merged PRs, or (b) multiple co-authored commits land in a single PR.
- **LLM co-author filtering** — Currently only subtracts `noreply@anthropic.com` (Claude) co-authors. Other LLM tools (GitHub Copilot, Cursor, etc.) may also add `Co-authored-by` headers that GitHub doesn't count toward the achievement. More testing is needed to identify which patterns to filter and whether GitHub actually excludes them.
- **Other users (experimental)** — When looking up a different user, the API and commit search only see public data. Private repo PRs, private co-authored commits, etc. are not included, so counts will be lower than reality. A warning is shown when this mode is used.
- **Profile scrape** — If a user hides achievements on their profile, YOLO/Quickdraw/Arctic/Mars won't be detected. A warning is shown when this happens.
- **Heart On Your Sleeve / Open Sourcerer** — Unlock criteria not confirmed, skipped entirely.

## Implementation Notes

- **Input validation** — Username is validated against GitHub's format (`[a-zA-Z0-9-]`, 1–39 chars) before use, preventing URL manipulation and terminal escape injection.
- **Parallel fetches** — The profile scrape, GraphQL query, and two commit searches run concurrently to reduce latency.
- **Column alignment** — Uses ANSI cursor positioning (`\033[27G`) instead of printf field widths to handle variable-width emoji icons.
- **Temp files** — All API responses written to a `mktemp -d` directory, cleaned up via `trap ... EXIT`.
- **`!` in GraphQL** — `String!` must go through a temp file (`-F query=@file`) because bash history expansion mangles `!` even in single quotes in some environments.
- **`gh` CLI shadowing** — The script auto-detects the real GitHub CLI (`github.com/cli/cli`) even if another `gh` is first on PATH.

## Possible Improvements

- Filter additional LLM co-author patterns once we confirm which ones GitHub excludes
- Add `--json` output mode for piping into other tools
- Cache profile scrape to avoid hitting GitHub on repeated runs
- Explore whether the GraphQL `pullRequests` connection can filter for co-authored PRs to fix Pair Extraordinaire accuracy
