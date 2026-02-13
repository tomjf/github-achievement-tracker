#!/usr/bin/env bash
set +H 2>/dev/null || true   # disable history expansion (! in String!)
set -euo pipefail

# ── Colors & formatting ──────────────────────────────────────────────
RST='\033[0m'
BOLD='\033[1m'
DIM='\033[2m'
GREEN='\033[32m'
YELLOW='\033[33m'
RED='\033[31m'
CYAN='\033[36m'

# ── Resolve the real GitHub CLI (may be shadowed by other tools) ──────
GH=""
for candidate in gh /usr/bin/gh /usr/local/bin/gh; do
    if command -v "$candidate" &>/dev/null && "$candidate" --version 2>&1 | grep -q 'github.com/cli/cli'; then
        GH="$candidate"
        break
    fi
done

if [[ -z "$GH" ]]; then
    echo -e "${RED}Error: GitHub CLI ('gh') is not installed. Install it from https://cli.github.com${RST}" >&2
    exit 1
fi

if ! "$GH" auth status &>/dev/null; then
    echo -e "${RED}Error: 'gh' is not authenticated. Run 'gh auth login' first.${RST}" >&2
    exit 1
fi

# ── Determine target user ────────────────────────────────────────────
OTHER_USER=false
if [[ $# -ge 1 ]]; then
    USERNAME="$1"
    OTHER_USER=true
else
    USERNAME=$("$GH" api user -q .login)
fi

if ! [[ "$USERNAME" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,37}[a-zA-Z0-9])?$ ]]; then
    echo -e "${RED}Error: Invalid GitHub username '${USERNAME//[^a-zA-Z0-9-]/}'${RST}" >&2
    exit 1
fi

echo -e "${BOLD}${CYAN}GitHub Achievement Progress for @${USERNAME}${RST}"
if [[ "$OTHER_USER" == true ]]; then
    echo -e "${YELLOW}⚠ Experimental: looking up another user — only public data is visible, counts may be inaccurate${RST}"
fi
echo ""

# ── Helper: progress bar (16 chars wide) ─────────────────────────────
progress_bar() {
    local current=$1 target=$2 width=16
    if (( target == 0 )); then
        printf '%0.s█' $(seq 1 $width)
        return
    fi
    local filled=$(( current * width / target ))
    if (( filled > width )); then filled=$width; fi
    local empty=$(( width - filled ))
    if (( filled > 0 )); then printf '%0.s█' $(seq 1 $filled); fi
    if (( empty > 0 ));  then printf '%0.s░' $(seq 1 $empty); fi
}

# ── Helper: tier calculation ─────────────────────────────────────────
calc_tier() {
    local count=$1; shift
    local tiers=("$@")
    local tier_count=${#tiers[@]}
    if (( count >= tiers[tier_count - 1] )); then
        echo "x${tier_count} ${tiers[tier_count - 1]} maxed"
        return
    fi
    for i in "${!tiers[@]}"; do
        if (( count < tiers[i] )); then
            local next_tier=$(( i + 1 ))
            echo "x${next_tier} ${tiers[i]} progress"
            return
        fi
    done
}

# ── Helper: print a tiered achievement line ──────────────────────────
print_achievement() {
    local icon="$1" name="$2" count="$3"
    shift 3
    local tiers=("$@")

    local result
    result=$(calc_tier "$count" "${tiers[@]}")
    local tier_label next_target status
    tier_label=$(echo "$result" | cut -d' ' -f1)
    next_target=$(echo "$result" | cut -d' ' -f2)
    status=$(echo "$result" | cut -d' ' -f3)

    local bar color
    bar=$(progress_bar "$count" "$next_target")

    if [[ "$status" == "maxed" ]]; then
        color="$GREEN"
    else
        color="$YELLOW"
    fi

    printf "%s %s\033[27G${color}%s${RST}  %4d/%-4d → %s" \
        "$icon" "$name" "$bar" "$count" "$next_target" "$tier_label"
    if [[ "$status" == "maxed" ]]; then
        printf " ${GREEN}✔ MAXED${RST}"
    fi
    printf "\n"
}

# ── Helper: print a one-time achievement line ────────────────────────
print_onetime() {
    local icon="$1" name="$2" unlocked="$3"
    if (( unlocked > 0 )); then
        printf "%s %s\033[27G${GREEN}✔ Unlocked${RST}\n" "$icon" "$name"
    else
        printf "%s %s\033[27G${DIM}✗ Not yet${RST}\n" "$icon" "$name"
    fi
}

# ── Parallel data collection ─────────────────────────────────────────
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

# 1. Scrape the profile achievements page (source of truth for badges)
curl -sf "https://github.com/${USERNAME}?tab=achievements" \
    >"$tmpdir/profile.html" 2>/dev/null &

# 2. Main GraphQL query — counts for tiered achievements
BANG='!'
cat > "$tmpdir/q_main.graphql" <<GRAPHQL
query(\$login: String${BANG}) {
  user(login: \$login) {
    pullRequests(states: MERGED) { totalCount }
    repositories(first: 1, ownerAffiliations: OWNER, orderBy: {field: STARGAZERS, direction: DESC}) {
      nodes { stargazerCount }
    }
    repositoryDiscussionComments(onlyAnswers: true) { totalCount }
    sponsoring { totalCount }
  }
}
GRAPHQL

"$GH" api graphql -F query=@"$tmpdir/q_main.graphql" \
    -f login="$USERNAME" \
    >"$tmpdir/main.json" 2>/dev/null &

# 3. Pair Extraordinaire — co-authored commits (total)
"$GH" api "search/commits?q=author:${USERNAME}+%22Co-authored-by%22&per_page=1" \
    -q '.total_count' \
    >"$tmpdir/pair_total" 2>/dev/null &

# 4. Pair Extraordinaire — subtract Claude co-authors (noreply@anthropic.com)
"$GH" api "search/commits?q=author:${USERNAME}+%22noreply%40anthropic.com%22&per_page=1" \
    -q '.total_count' \
    >"$tmpdir/pair_claude" 2>/dev/null &

wait || true

# ── Parse profile HTML for actual badges ─────────────────────────────
has_badge() {
    grep -q "data-achievement-slug=\"$1\"" "$tmpdir/profile.html" 2>/dev/null
}

# ── Parse main GraphQL JSON ──────────────────────────────────────────
read_result() {
    local file="$1"
    if [[ ! -f "$file" ]]; then echo "0"; return; fi
    local val
    val=$(<"$file") || true
    val="${val//[[:space:]]/}"
    if [[ "$val" =~ ^[0-9]+$ ]]; then echo "$val"; else echo "0"; fi
}

if [[ -f "$tmpdir/main.json" ]]; then
    main_json=$(<"$tmpdir/main.json") || true
    pull_shark=$(echo "$main_json" | grep -o '"pullRequests":{"totalCount":[0-9]*' | grep -o '[0-9]*$') || true
    starstruck=$(echo "$main_json" | grep -o '"stargazerCount":[0-9]*' | head -1 | grep -o '[0-9]*$') || true
    galaxy_brain=$(echo "$main_json" | grep -o '"repositoryDiscussionComments":{"totalCount":[0-9]*' | grep -o '[0-9]*$') || true
    sponsor=$(echo "$main_json" | grep -o '"sponsoring":{"totalCount":[0-9]*' | grep -o '[0-9]*$') || true
else
    pull_shark=0; starstruck=0; galaxy_brain=0; sponsor=0
fi

: "${pull_shark:=0}"; : "${starstruck:=0}"; : "${galaxy_brain:=0}"; : "${sponsor:=0}"

pair_total=$(read_result "$tmpdir/pair_total")
pair_claude=$(read_result "$tmpdir/pair_claude")
pair_extra=$(( pair_total - pair_claude ))
if (( pair_extra < 0 )); then pair_extra=0; fi

# ── Print: Tiered Achievements ───────────────────────────────────────
echo -e "${BOLD}Tiered Achievements${RST}"
print_achievement "🦈" "Pull Shark"            "$pull_shark"   2 16 128 1024
print_achievement "⭐" "Starstruck"            "$starstruck"   16 128 512 4096
print_achievement "👯" "Pair Extraordinaire"   "$pair_extra"   1 10 24 48
print_achievement "🧠" "Galaxy Brain"          "$galaxy_brain" 2 8 16 32

# ── Detect if profile achievements are visible ───────────────────────
profile_visible=false
if grep -q 'data-achievement-slug=' "$tmpdir/profile.html" 2>/dev/null || \
   grep -q 'Earned achievements' "$tmpdir/profile.html" 2>/dev/null; then
    profile_visible=true
fi

# ── Print: One-Time Achievements ─────────────────────────────────────
# Public Sponsor uses API (sponsoring count); others use profile scrape.
echo ""
echo -e "${BOLD}One-Time Achievements${RST}"
print_onetime "🤠" "YOLO"             "$(has_badge yolo && echo 1 || echo 0)"
print_onetime "💜" "Public Sponsor"   "$(( sponsor > 0 ? 1 : 0 ))"
print_onetime "⚡" "Quickdraw"        "$(has_badge quickdraw && echo 1 || echo 0)"

# ── Print: Retired Achievements (from profile scrape) ────────────────
echo ""
echo -e "${BOLD}Retired Achievements${RST}"
print_onetime "🧊" "Arctic Code Vault"   "$(has_badge arctic-code-vault-contributor && echo 1 || echo 0)"
print_onetime "🚀" "Mars 2020"           "$(has_badge mars-2020-contributor && echo 1 || echo 0)"

echo ""
if [[ "$profile_visible" == false ]]; then
    echo -e "${DIM}Note: Profile achievements are hidden — YOLO, Quickdraw, Arctic, Mars may be inaccurate${RST}"
fi
echo -e "${DIM}Heart On Your Sleeve & Open Sourcerer have unknown unlock criteria${RST}"
