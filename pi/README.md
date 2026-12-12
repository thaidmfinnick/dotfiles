# pi coding agent

Config for the [pi](https://pi.dev) coding agent. Stows to `~/.pi/agent/`.

```bash
stow --adopt --no-folding --target="$HOME" pi
git diff   # expect empty; investigate anything that shows up
```

`--adopt` is required the first time because a real `~/.pi/agent/` already
exists on a machine where pi has run. It absorbs the live files into this repo
and replaces them with symlinks. Always `git diff` afterwards to confirm the
machine's files matched what is committed here.

## What is tracked

| Path | Contents |
| --- | --- |
| `.pi/agent/settings.json` | Installed packages, powerline layout, extension toggles |
| `.pi/agent/extensions/*.ts` | Personal single-file extensions (e.g. `context-bar.ts`, `claude-keychain-token.ts`) |

Nothing else. Extensions installed with `pi install npm:<pkg>` are recorded in
`settings.json` and restored by rerunning that command, so `npm/node_modules/`
is never committed.

## Credentials are machine-local and never committed

pi writes secrets into the same directory tree as its config:

| File | Why it stays local |
| --- | --- |
| `.pi/agent/auth.json` | OAuth access/refresh tokens for every provider |
| `.pi/agent/claude-account-source.txt` | Account identity |
| `.pi/agent/sessions/` | Full conversation history, may quote secrets |
| `.pi/agent/memory/` | Agent memory, may quote secrets |
| `.pi/agent/models-store.json`, `mcp-onboarding.json`, `missions/` | Machine state |

`.gitignore` therefore uses an **allowlist**, not a denylist:

```gitignore
pi/.pi/**
!pi/.pi/agent/
!pi/.pi/agent/settings.json
!pi/.pi/agent/extensions/
!pi/.pi/agent/extensions/*.ts
```

Everything under `pi/.pi/` is ignored by default and only the two entries above
are re-admitted. A denylist would silently leak any new secret file a future pi
version starts writing; the allowlist fails closed instead.

Do not copy `auth.json` between machines.

## Anthropic auth comes from the Claude Code Keychain (macOS)

`extensions/claude-keychain-token.ts` makes pi use the Claude Code OAuth token
stored in the macOS Keychain entry `Claude Code-credentials`, so pi and Claude
Code share one refresh chain instead of rotating each other's tokens out.

- Pi checks `expires` of the `anthropic` credential before every request and
  calls the extension's `refreshToken` when less than 5 minutes remain.
- The extension returns the Keychain token if Claude Code already refreshed it;
  otherwise it refreshes with Anthropic and writes the new tokens back to the
  Keychain.
- It only registers `oauth`. Request shaping (billing header, user-agent,
  Claude Code version floor) stays with `@gotgenes/pi-anthropic-auth`.
- Log (no secrets): `~/.pi/agent/claude-keychain-token.log`.

On a new Mac: run `claude` once to sign in, then `pi` → `/login` → Anthropic,
which seeds `auth.json` from the Keychain without opening a browser. On
Linux/Windows the extension is a no-op; use `/login anthropic` there.

Verify before committing:

```bash
git add -An pi/   # must list only settings.json and extensions/*.ts
```
