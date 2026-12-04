---
name: py-app-reflect
description: "Propose or apply durable project learnings across callsite comments, ast-grep rules, skills, instructions.md, MEMORIES.md, and USER.md. Use at the end of a task when high-signal corrections, business/domain insights, or non-obvious root causes emerged, or when the user invokes /py-app-reflect."
---

# Reflect & Propose Learnings

Review the session and propose concise, high-signal learnings — or apply items the user just approved. Never mutate `MEMORIES.md`, `USER.md`, `instructions.md`, `.config/ast-grep/`, or skills without explicit approval unless the user's prompt directly asked to persist a specific rule.

## 1. Route Each Learning to One Home (Narrowest Wins)

Pick the **earliest** target that fits. One fact lives in **one** store, never duplicated:

1. **Callsite comment / `TODO`** — gotcha, workaround, or external library quirk tied to one function or config line. Put a 1-line lowercase why-comment in the code instead of polluting session-wide memory.
2. **`.config/ast-grep/` rule** — syntactically checkable pattern enforceable by `just py_lint` / `just js_lint` at zero prompt token cost.
3. **Skill** (`~/Projects/ai-skills/skills/<name>/SKILL.md`, installed in `~/.agents/skills/`) — multi-step workflows, debugging playbooks, and task-specific pitfalls (`<imperative rule> — <why mechanism>`). Patch an existing `py-app-*` or class-level umbrella skill (or its `references/`) before proposing a new skill; never name a skill after a PR, date, or single bug.
4. **`instructions.md`** (prefer a glob-scoped `## Section` over top-level; place template/stack-wide rules above `<!-- END CLONED INSTRUCTIONS -->` and app-only coding rules below it) — prescriptive coding and architectural invariants (`Use X`, `Never Y`).
5. **`MEMORIES.md`** (committed; hard cap: 150 lines) — declarative facts about **what this app builds and why**: product purpose, domain terminology, business logic/pricing/state-machine invariants, user workflows, and non-obvious 3rd-party integration/sandbox quirks (Clerk, Stripe, PostHog) not evident from types/code alone. Never coding style rules.
6. **`USER.md`** (gitignored; hard cap: 80 lines) — declarative facts split into:
   - `## Preferences` (undated durable workflow/communication preferences)
   - `## Environment Quirks` (decay-prone local OS/WM/firewall/credential quirks tagged with `[verified: YYYY-MM-DD]` or `[verified: YYYY-MM-DD | check: <safe-read-only-cmd>]`).

## 2. Grounding, Deduplication, & Staleness Rules

- **Read before proposing:** Always read the destination file/skill in this turn before drafting a proposal. Edit or strengthen an existing bullet in place rather than appending a duplicate or `"UPDATE: ..."`.
- **Consolidate at cap:** When `MEMORIES.md` (>150 lines) or `USER.md` (>80 lines) is near its cap, propose merging or pruning stale entries alongside any addition.
- **Staleness audit (on explicit `/py-app-reflect`):** Check all `[verified: YYYY-MM-DD ...]` entries older than 60 days across `USER.md` and `MEMORIES.md`. Run any safe, non-privileged `check:` probes and propose bumping `verified` dates or removing resolved quirks. Also flag any entry contradicted by tool output during the session.
- **Grounded only:** Every proposal must trace to a user statement or verified tool outcome from this session. Never infer personal traits from tone, and never generalize a one-off request unless marked standing (`always`, `never`, `from now on`, `I hate X`).
- **Do NOT capture:**
  - Transient setup state (`mise install` needed, stale `/etc/hosts`, unapplied migrations, unpulled Docker images, temporary DNS/network blips).
  - Unresolved dead ends when a session ended without a verified fix.
  - Negative claims that harden temporary bugs into refusals (`"X is broken"` — record the fix/setup command instead).
  - PR numbers, ticket IDs, dates (except `[verified: YYYY-MM-DD]`), or session narratives.

## 3. Proposal Format

Append a compact block at the end of your reply (omit completely on passive end-of-task checks when zero items qualify):

```text
---
**Proposed Learnings** (reply `apply all`, `apply 1,2`, or skip)
1. **[Target -> Section]** Proposed 1-2 line addition or in-place edit (tag `[upstream]` if stack-wide for starter-template / llm-ide-rules / ai-skills).
```

## 4. Applying Approved Learnings

- Apply only the numbered items the user approved.
- If `instructions.md` was modified, run `llm-ide-rules explode` so `.agents/`, `.cursor/`, `.claude/`, `.github/`, and `.opencode/` stay in sync (and update `.gitignore` via `llm-ide-rules ignores` if a new `## Section` added new exploded rule files).
- If a skill in `~/Projects/ai-skills/skills/<name>` was created, ensure `~/.agents/skills/<name>` is symlinked or installed so harnesses discover it immediately.
