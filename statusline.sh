#!/bin/sh
# cc-statusline-lite — a tiny, fast status line for Claude Code.
#
#   Model: Opus | Context: 12.3k | ⎇ main | (+19,-6) | Cost: $1.23
#   Session: 25.0% | Resets: 1h 59m | Weekly: 20.0% | Weekly resets: 5d 18h 49m
#
# Why it is fast: every refresh only reads the JSON Claude Code pipes in (one jq call),
# the tail of the transcript, and one cache file. `git diff` runs in the background at
# most every 30 s. Usage numbers come straight from the `rate_limits` field Claude Code
# already provides, so there is no keychain access and no network request.
#
# Requires: sh, jq, git. Works on macOS and Linux.
# Labels: Chinese when CC_STATUSLINE_LANG=zh (or LANG starts with zh), English otherwise.

in=$(cat)
# One jq call for every field (each extra jq process costs tens of milliseconds).
eval "$(printf '%s' "$in" | jq -r '@sh "model=\(.model.display_name // "?") cwd=\(.workspace.current_dir // .cwd // ".") tp=\(.transcript_path // "") u5=\(.rate_limits.five_hour.used_percentage // "") r5=\(.rate_limits.five_hour.resets_at // "") uw=\(.rate_limits.seven_day.used_percentage // "") rw=\(.rate_limits.seven_day.resets_at // "") cost=\(.cost.total_cost_usd // "")"')"

case "${CC_STATUSLINE_LANG:-$LANG}" in
  zh*) L_MODEL="模型"; L_CTX="上下文"; L_COST="成本"; L_SESS="会话"; L_RESET="重置"; L_WEEK="周用量"; L_WRESET="周重置"; U_D="天 "; U_H="时 "; U_M="分" ;;
  *)   L_MODEL="Model"; L_CTX="Context"; L_COST="Cost"; L_SESS="Session"; L_RESET="Resets"; L_WEEK="Weekly"; L_WRESET="Weekly resets"; U_D="d "; U_H="h "; U_M="m" ;;
esac

C=${TMPDIR:-/tmp}/cc-statusline; mkdir -p "$C"
now=$(date +%s)
mtime() { stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null; }
age() { [ -f "$1" ] && echo $(( now - $(mtime "$1") )) || echo 999999; }
c() { printf '\033[0;38;5;%sm%s' "$1" "$2"; }   # 256-color segment
SEP=$(c 246 ' | ')

# Context size: usage of the last assistant message in the transcript. Transcript lines can be
# hundreds of KB, so grep the three numbers out instead of parsing the line with jq.
ctx=""
if [ -n "$tp" ] && [ -f "$tp" ]; then
  ctx=$(tail -n 60 "$tp" | grep '"cache_read_input_tokens"' | tail -1 \
        | grep -o -E '"(input_tokens|cache_read_input_tokens|cache_creation_input_tokens)":[0-9]+' \
        | head -3 | awk -F: '{s+=$2} END{if(NR) printf "%.1fk", s/1000}')
fi

# Branch is cheap to read; line changes are cached and refreshed in the background every 30 s.
key=$(printf '%s' "$cwd" | cksum | cut -d' ' -f1)
br=$(git -C "$cwd" symbolic-ref --short -q HEAD 2>/dev/null || git -C "$cwd" rev-parse --short HEAD 2>/dev/null)
gf="$C/git-$key"
if [ -n "$br" ] && [ "$(age "$gf")" -gt 30 ]; then
  touch "$gf"
  ( git -C "$cwd" diff --shortstat HEAD 2>/dev/null \
      | awk '{a=0;d=0;for(i=1;i<=NF;i++){if($(i+1)~/insertion/)a=$i;if($(i+1)~/deletion/)d=$i};printf "(+%s,-%s)",a,d}' > "$gf.tmp" \
      && mv "$gf.tmp" "$gf" ) >/dev/null 2>&1 &
fi
diff=$(cat "$gf" 2>/dev/null)

# Seconds until a reset timestamp → "5d 18h 49m" / "1h 59m".
left() {
  [ -z "$1" ] && return
  s=$(( ${1%.*} - now )); [ "$s" -lt 0 ] && s=0
  d=$(( s / 86400 )); h=$(( s % 86400 / 3600 )); m=$(( s % 3600 / 60 ))
  if [ "$d" -gt 0 ]; then printf '%s%s%s%s%s%s' "$d" "$U_D" "$h" "$U_H" "$m" "$U_M"; else printf '%s%s%s%s' "$h" "$U_H" "$m" "$U_M"; fi
}

l1="$(c 30 "$L_MODEL: $model")"
[ -n "$ctx" ] && l1="$l1$SEP$(c 59 "$L_CTX: $ctx")"
[ -n "$br" ] && l1="$l1$SEP$(c 96 "⎇ $br")"
[ -n "$diff" ] && l1="$l1$SEP$(c 178 "$diff")"
# cost.total_cost_usd is an API-price estimate; on a subscription it is not what you are billed.
[ -n "$cost" ] && l1="$l1$SEP$(c 136 "$L_COST: \$$(printf '%.2f' "$cost")")"

l2=""
if [ -n "$u5$uw" ]; then
  [ -n "$u5" ] && l2=$(c 70 "$L_SESS: $(printf '%.1f' "$u5")%")
  r=$(left "$r5"); [ -n "$r" ] && l2="${l2:+$l2$SEP}$(c 59 "$L_RESET: $r")"
  [ -n "$uw" ] && l2="${l2:+$l2$SEP}$(c 26 "$L_WEEK: $(printf '%.1f' "$uw")%")"
  r=$(left "$rw"); [ -n "$r" ] && l2="${l2:+$l2$SEP}$(c 59 "$L_WRESET: $r")"
fi

printf '%s\033[0m' "$l1"
[ -n "$l2" ] && printf '\n%s\033[0m' "$l2"
