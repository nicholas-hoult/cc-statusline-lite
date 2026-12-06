# cc-statusline-lite

A tiny, fast status line for [Claude Code](https://docs.claude.com/en/docs/claude-code). One POSIX shell script, no Node, no daemon.

```
Model: Opus 5.5 | Context: 629.8k | ⎇ main | (+19,-6) | Cost: $12.35
Session: 25.0% | Resets: 1h 58m | Weekly: 31.4% | Weekly resets: 5d 18h 53m
```

![The status line in Claude Code: model, context size, git branch, uncommitted line changes, cost, and session / weekly usage with reset times](screenshots/statusline.jpg)

Set `CC_STATUSLINE_LANG=zh` for Chinese labels:

![Chinese labels](screenshots/statusline-zh.jpg)

*(Screenshots are the script's real output, fed with a demo input.)*

## Why

Status lines run on every refresh of every open session. With a dozen sessions open, a Node-based status line that boots a multi-megabyte bundle and runs `git diff` each time can eat whole CPU cores.

This script does the minimum per refresh:

- **one `jq` call** to read the JSON Claude Code pipes in;
- reads only the **tail of the transcript** for context size, extracting numbers with `grep` instead of parsing huge lines;
- `git diff --shortstat` runs **in the background at most every 30 s** and is cached;
- session / weekly usage come from the **`rate_limits` field Claude Code already provides** — no keychain access, no network calls.

Measured on an Intel MacBook under the same load, same input:

| | wall time per refresh | CPU time |
|---|---|---|
| a popular Node-based status line | ~1.55 s | ~1.65 s |
| cc-statusline-lite | ~0.08 s | ~0.09 s |

## Install

Requires `sh`, `jq`, `git` (macOS or Linux).

```sh
curl -fsSL https://raw.githubusercontent.com/nicholas-hoult/cc-statusline-lite/main/statusline.sh -o ~/.claude/statusline.sh
chmod +x ~/.claude/statusline.sh
```

Then in `~/.claude/settings.json`:

```json
{
  "statusLine": { "type": "command", "command": "~/.claude/statusline.sh", "padding": 0 }
}
```

Open a new Claude Code session to see it.

## Options

- `CC_STATUSLINE_LANG=zh` — Chinese labels (also picked automatically when `LANG` starts with `zh`).

## Notes

- **Cost** is `cost.total_cost_usd` from Claude Code — an API-price estimate. On a subscription plan it is not what you are billed.
- The usage line only appears when Claude Code includes `rate_limits` in the status line input.

---

## 中文说明

给 Claude Code 用的轻量状态栏，只有一个 shell 脚本，不需要 Node。每次刷新只调用一次 jq；git 改动在后台最多 30 秒更新一次；会话用量和周用量直接读 Claude Code 传进来的 `rate_limits` 字段，不读钥匙串，也不联网。在同样的负载下，比常见的 Node 状态栏快约 19 倍。

安装方法见上面的 Install。设置 `CC_STATUSLINE_LANG=zh` 可以显示中文；系统语言是中文时会自动切换。

## License

MIT
