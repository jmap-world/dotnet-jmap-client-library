# Agent instructions

These rules apply to every change in this repository, whether a person or a coding agent makes it.

## Standing rules

- **No rule is relaxed.** Reshape the code until it satisfies the rule. Never add an
  `.editorconfig` severity, a `NoWarn`, a `WarningsNotAsErrors`, a `#pragma` or a
  `[SuppressMessage]`, and never remove or weaken an analyzer or a compiler setting. Linters and
  scanners are held to the same rule: no ignore file, no allowlist, no inline suppression. When a
  rule cannot be satisfied, stop and report the rule, the code, why reshaping fails, and the
  narrowest exclusion that would work. The developer decides each case.
- **No third-party package is adopted.** Prefer the base class library. Propose a package to the
  developer with measurements, and reference it only after the developer approves that one
  package. Licences are the developer's concern.
- **Follow the architecture.** [`ARCHITECTURE.md`](ARCHITECTURE.md) is the design. Propose a change
  to the developer before making one, then rewrite the document in place.
- **The public API is locked.** Every change to a public member appears in a `PublicAPI.*.txt`
  diff.
- **Run `just ci` before any claim that work is done**, and read its output. It runs every check
  CI runs.
- **SPEC before PLAN, PLAN before code.** A stage's SPEC is in `docs/superpowers/specs/` and its
  PLAN in `docs/superpowers/plans/`. The stages are in the umbrella specification there.

## Working in the repository

- `mise install` installs every tool at the version `mise.toml` pins. It is the one place a tool
  version is written.
- `just ci` runs every check. `just --list` names the single checks.
- `just fmt` formats the C# files. The build fails on a file that is not formatted.
- After a deliberate change to a package or a project reference, regenerate the lock files with
  `mise exec -- dotnet restore Jmap.slnx --force-evaluate` and commit them. They are generated on
  the macOS host and hold all six platforms.
- [`docs/ANALYZER-CONFIG.md`](docs/ANALYZER-CONFIG.md) explains the configuration and what it
  makes code look like.

## Licences and headers

- Code is MPL-2.0. Every file that can hold a comment starts with these two lines, in the file's
  own comment syntax:

  ```text
  SPDX-License-Identifier: MPL-2.0
  Copyright (c) 2026 Aryan Ameri
  ```

  The build enforces it on C# files and `reuse lint` on the rest.
- A code file that cannot hold a comment is listed in `REUSE.toml`.
- Markdown is CC-BY-4.0 through `REUSE.toml` and carries no header.
- Documents under `docs/superpowers/` are CC0-1.0 through `REUSE.toml`, are committed, and carry
  no header.
- `docs/rfcs/` holds the RFC texts, unchanged.

## Branches and pull requests

Each stage of the umbrella specification is one pull request:

- Commit a stage's SPEC, PLAN and work locally, on that stage's own branch.
- Do not push while the stage is in progress. Push once, when the work is complete and `just ci`
  passes, and open the stage's pull request.
- If CI fails, fix it by updating that pull request. Do not open a second one.
- The pull request is merged once CI is green. Push, and merge, only when the developer says so.

## Git commit messages

Write commit messages in the Linux kernel's form:

- The subject is `unit: imperative subject`, under 75 characters. The unit is the component or area
  the change is in, such as `docs`, `licence` or `ci`. Use the imperative mood: "add", not "added"
  or "adds".
- A blank line follows the subject.
- The body is wrapped at 72 columns or fewer. It says why the change is needed, not only what it
  does. Give only reasons that are known: never invent one.
- Write the message as a person would.

These two trailers end every commit message, after a blank line:

```text
Developed-by: Aryan Ameri <github@aryan.ameri.coffee>
Assisted-by: <NAME_OF_LLM_MODEL>
```

`Assisted-by` names the model that helped, as `<Vendor:model>`: for example
`<Claude:claude-5.2-fable>` for Claude Fable 5.2, or `<Claude:claude-5.5-opus>` for Claude Opus 5.5.

No other AI or LLM attribution appears in a commit message, in any form:

- no `Co-Authored-By:`, `Co-developed-by:` or `Signed-off-by:` trailer for a model or a tool;
- no "generated with" line or similar footer.

If your tool adds such a trailer or footer by default, remove it before you commit.

For example:

```text
licence: move code to MPL-2.0 and mark generated docs CC0

The code licence changes from BSD-2-Clause to MPL-2.0. LICENSE becomes
a symlink to LICENSES/MPL-2.0.txt, so the text exists once and the
root still shows a licence for hosting sites to detect.

Developed-by: Aryan Ameri <github@aryan.ameri.coffee>
Assisted-by: <Claude:claude-5.2-fable>
```
