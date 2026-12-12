/**
 * Claude Keychain Token — the `anthropic` OAuth token is taken from the
 * Claude Code macOS Keychain entry instead of a separate refresh chain.
 *
 * Pi checks `expires` of the `anthropic` credential in auth.json before every
 * request and calls `refreshToken` when less than 5 minutes remain. Here,
 * refresh means:
 *   1. Keychain token still valid (Claude Code already refreshed) → use it.
 *   2. Otherwise refresh with the Keychain refresh token and write the rotated
 *      tokens back to the Keychain so Claude Code keeps working.
 *
 * Only `oauth` is registered; request shaping (billing header, user-agent,
 * version floor) stays with @gotgenes/pi-anthropic-auth. Registration is
 * repeated on `session_start` because that extension calls
 * `unregisterProvider("anthropic")` while loading.
 *
 * Log: ~/.pi/agent/claude-keychain-token.log (no secrets).
 */

import { execFile } from "node:child_process";
import { appendFileSync } from "node:fs";
import { homedir, userInfo } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const execFileAsync = promisify(execFile);

const PROVIDER_ID = "anthropic";
const KEYCHAIN_SERVICE = "Claude Code-credentials";
const SECURITY = "/usr/bin/security";
const TOKEN_URL = "https://platform.claude.com/v1/oauth/token";
const CLIENT_ID = "9d1c250a-e61b-44d9-88ed-5944d1962f5e";
// Reuse the Keychain token only if it outlives pi's 5-minute refresh window
// by a comfortable margin; otherwise pi would ask again right away.
const MIN_REMAINING_MS = 10 * 60 * 1000;
const LOG_PATH = join(homedir(), ".pi", "agent", "claude-keychain-token.log");

type OAuthCredentials = { access: string; refresh: string; expires: number };

type KeychainOAuth = {
  accessToken: string;
  refreshToken: string;
  expiresAt: number;
  [key: string]: unknown;
};

type KeychainBlob = { claudeAiOauth?: KeychainOAuth; [key: string]: unknown };

function log(event: string, data: Record<string, unknown> = {}): void {
  try {
    appendFileSync(
      LOG_PATH,
      `${new Date().toISOString()} ${event} ${JSON.stringify(data)}\n`,
    );
  } catch {
    // Logging must never break auth.
  }
}

function minutesLeft(expiresAt: number): number {
  return Math.round((expiresAt - Date.now()) / 60000);
}

async function readKeychain(): Promise<KeychainBlob | undefined> {
  try {
    const { stdout } = await execFileAsync(
      SECURITY,
      ["find-generic-password", "-s", KEYCHAIN_SERVICE, "-w"],
      { timeout: 5000 },
    );
    const blob = JSON.parse(stdout.trim()) as KeychainBlob;
    return blob.claudeAiOauth?.accessToken ? blob : undefined;
  } catch (error) {
    log("keychain_read_failed", { error: String(error) });
    return undefined;
  }
}

async function keychainAccount(): Promise<string> {
  try {
    const { stdout } = await execFileAsync(
      SECURITY,
      ["find-generic-password", "-s", KEYCHAIN_SERVICE],
      { timeout: 5000 },
    );
    const match = stdout.match(/"acct"<blob>="([^"]*)"/);
    if (match?.[1]) return match[1];
  } catch {
    // Fall through to the OS username, which is what Claude Code uses.
  }
  return userInfo().username;
}

async function writeKeychain(blob: KeychainBlob): Promise<void> {
  try {
    await execFileAsync(
      SECURITY,
      [
        "add-generic-password",
        "-U",
        "-s",
        KEYCHAIN_SERVICE,
        "-a",
        await keychainAccount(),
        "-w",
        JSON.stringify(blob),
      ],
      { timeout: 5000 },
    );
    log("keychain_write_ok");
  } catch (error) {
    log("keychain_write_failed", { error: String(error) });
  }
}

function toCredentials(oauth: KeychainOAuth): OAuthCredentials {
  return {
    access: oauth.accessToken,
    refresh: oauth.refreshToken,
    expires: oauth.expiresAt,
  };
}

async function refreshWithAnthropic(
  refreshToken: string,
  signal?: AbortSignal,
): Promise<{ access: string; refresh: string; expiresAt: number }> {
  const response = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json" },
    body: JSON.stringify({
      grant_type: "refresh_token",
      client_id: CLIENT_ID,
      refresh_token: refreshToken,
    }),
    signal: signal ?? AbortSignal.timeout(15_000),
  });
  const body = await response.text();
  if (!response.ok) {
    throw new Error(`Anthropic token refresh failed: HTTP ${response.status} ${body}`);
  }
  const data = JSON.parse(body) as {
    access_token: string;
    refresh_token?: string;
    expires_in: number;
  };
  return {
    access: data.access_token,
    refresh: data.refresh_token ?? refreshToken,
    expiresAt: Date.now() + data.expires_in * 1000,
  };
}

async function freshCredentials(
  current: OAuthCredentials | undefined,
  signal?: AbortSignal,
): Promise<OAuthCredentials> {
  const blob = await readKeychain();
  const oauth = blob?.claudeAiOauth;

  if (!blob || !oauth) {
    if (!current) {
      throw new Error(
        `No Claude Code credentials in Keychain "${KEYCHAIN_SERVICE}". Run \`claude\` to sign in.`,
      );
    }
    log("refresh_fallback_current", { minutesLeft: minutesLeft(current.expires) });
    return current;
  }

  if (oauth.expiresAt - Date.now() > MIN_REMAINING_MS) {
    log("use_keychain_token", { minutesLeft: minutesLeft(oauth.expiresAt) });
    return toCredentials(oauth);
  }

  log("refresh_start", { keychainMinutesLeft: minutesLeft(oauth.expiresAt) });
  const fresh = await refreshWithAnthropic(oauth.refreshToken, signal);
  const updated: KeychainOAuth = {
    ...oauth,
    accessToken: fresh.access,
    refreshToken: fresh.refresh,
    expiresAt: fresh.expiresAt,
  };
  await writeKeychain({ ...blob, claudeAiOauth: updated });
  log("refresh_ok", { minutesLeft: minutesLeft(fresh.expiresAt) });
  return toCredentials(updated);
}

export default function claudeKeychainToken(pi: ExtensionAPI): void {
  if (process.platform !== "darwin") return;

  const register = () =>
    pi.registerProvider(PROVIDER_ID, {
      oauth: {
        name: "Claude Code (Keychain)",
        isSubscription: true,
        async login() {
          log("login");
          return freshCredentials(undefined);
        },
        async refreshToken(credentials, signal) {
          log("refresh_requested", { minutesLeft: minutesLeft(credentials.expires) });
          return freshCredentials(credentials, signal);
        },
        getApiKey(credentials) {
          return credentials.access;
        },
      },
    });

  register();
  pi.on("session_start", () => {
    register();
  });
}
