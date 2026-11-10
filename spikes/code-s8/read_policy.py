"""Spike S8, part 1: what each account's settings and organisation policy say about the things
Ferry Code depends on. Read-only. Prints only the keys that matter to Ferry, never tokens.

Run: python3 -I spikes/code-s8/read_policy.py > spikes/code-s8/out/policy.txt
"""
import json
import pathlib

HOME = pathlib.Path.home()
ACCOUNTS = {"Personal": HOME / ".claude-personal", "HUMAIN": HOME / ".claude-humain", "Default": HOME / ".claude"}
FILES = ["settings.json", "settings.local.json", "remote-settings.json", "policy-limits.json"]
MANAGED = [pathlib.Path("/Library/Application Support/ClaudeCode/managed-settings.json")]
KEYS = ["disableBypassPermissionsMode", "allowManagedHooksOnly", "disableAllHooks", "disableAgentView",
        "allowedHttpHookUrls", "httpHookAllowedEnvVars", "crossSessionInbound", "channelsEnabled",
        "allowedChannelPlugins", "skipDangerousModePermissionPrompt", "defaultMode", "permissions",
        "hooks", "statusLine", "dialogExpiry", "allowManagedPermissionRulesOnly", "allowManagedMcpServersOnly",
        "strictKnownMarketplaces", "sandbox", "remoteControl", "disableRemoteControl"]
SECRETISH = ("token", "secret", "key", "password", "auth")


def walk_keys(d, prefix=""):
    out = []
    if isinstance(d, dict):
        for k, v in d.items():
            p = f"{prefix}.{k}" if prefix else k
            out.append(p)
            if isinstance(v, dict) and len(p.split(".")) < 3:
                out.extend(walk_keys(v, p))
    return out


def summarise(name, value):
    if name == "hooks" and isinstance(value, dict):
        return {ev: sum(len(m.get("hooks", [])) for m in matchers) for ev, matchers in value.items()}
    if name == "permissions" and isinstance(value, dict):
        return {k: (v if k in ("defaultMode", "disableBypassPermissionsMode") else f"{len(v)} rules" if isinstance(v, list) else v)
                for k, v in value.items()}
    if name == "statusLine":
        return "set"
    return value


for account, folder in ACCOUNTS.items():
    print(f"\n## {account} ({folder})")
    for fname in FILES:
        f = folder / fname
        if not f.exists():
            continue
        try:
            data = json.loads(f.read_text())
        except Exception as e:  # noqa: BLE001
            print(f"- {fname}: unreadable ({e.__class__.__name__})")
            continue
        top = data.get("settings", data) if fname == "remote-settings.json" else data
        print(f"- {fname}: top-level keys {sorted(k for k in (top if isinstance(top, dict) else {}) if not any(s in k.lower() for s in SECRETISH))}")
        for k in KEYS:
            if isinstance(top, dict) and k in top:
                print(f"    {k} = {json.dumps(summarise(k, top[k]))[:400]}")
        if fname == "policy-limits.json":
            print(f"    keys: {[k for k in walk_keys(data) if not any(s in k.lower() for s in SECRETISH)][:40]}")
    cj = folder / ".claude.json"
    if cj.exists():
        try:
            d = json.loads(cj.read_text())
            org = (d.get("oauthAccount") or {}).get("organizationType") or (d.get("oauthAccount") or {}).get("billingType")
            print(f"- .claude.json: oauthAccount organizationType/billing = {org}; bypassPermissionsModeAccepted = {d.get('bypassPermissionsModeAccepted')}")
        except Exception as e:  # noqa: BLE001
            print(f"- .claude.json: unreadable ({e.__class__.__name__})")
for m in MANAGED:
    print(f"\n## managed {m}: {'present' if m.exists() else 'absent'}")
