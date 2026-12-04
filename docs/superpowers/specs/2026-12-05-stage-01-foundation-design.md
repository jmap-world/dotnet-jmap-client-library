# Stage 1: Foundation

**Status:** proposed on 2026-12-05. Names of projects, recipes and jobs are provisional.

This document designs stage 1 of the
[umbrella specification](2026-12-05-umbrella-design.md) (§6.1 there). The stage turns the measured
single-library configuration into the repository every later stage builds in. It adds no library
behaviour.

Three documents are authoritative and are not repeated here:

- [`ARCHITECTURE.md`](../../../ARCHITECTURE.md): the design. "§12 of the architecture" points into
  it.
- [`docs/ANALYZER-CONFIG.md`](../../ANALYZER-CONFIG.md): the measured configuration, which this
  stage extends and rewrites.
- The umbrella: the rules every stage inherits ("rule 2" below is rule 2 of its §4).

## 1. Intent

Every later stage must be able to run the whole gate from its first commit, and trust it. The
configuration in `.scratch/measure/` proves the rules on one library, `Jmap`, for two Linux
platforms. The repository needs three assemblies, six platforms, one command that runs every check,
and a CI workflow that runs the same checks on machines nobody has touched.

A gate is trusted only once it has been seen to fail. The stage therefore closes on planted
violations, not on a green run.

## 2. Goals, non-goals and anti-goals

### Goals

- The measured configuration governs the repository root, unchanged except where this document
  says so.
- `Jmap.Core`, `Jmap.Mail` and `Jmap.Client` exist, each with a test project, and one AOT smoke app
  roots all three.
- Six platforms are locked and proven: Linux, Windows and macOS, each on x64 and arm64.
- `just ci` runs every check on the macOS host. CI runs the same checks on every push, on GitHub's
  native runners, with no emulation.
- Every code file carries the SPDX header, and a file without one fails the gate.
- Each gate has been seen to catch the violation it exists for.
- `docs/ANALYZER-CONFIG.md` describes the repository as it is.

### Non-goals

- Library behaviour, the consumer API, or any type the architecture names. Stage 2 declares the
  API.
- A devcontainer, Docker, or live servers. Stage 3 brings the servers.
- The in-repo analyzer and its `netstandard2.0` project (stage 5).
- Property testing, fuzzing or compile-failure tests (stage 6).
- NuGet package metadata, SourceLink or packing (stage 24).
- Pre-commit hooks, a dependency-update bot, a whitespace check.
- New package versions. Every package stays at the version measured.

### Anti-goals

- A gate that exists but has not been seen to fail.
- A check that passes on the host and is skipped, weakened or emulated in CI.
- A rule excluded, relaxed or silenced to make the three empty assemblies build.
- An ignore file, an allowlist or an inline suppression for any linter or scanner, added without
  the developer's approval of that one case.
- Sample code from `.scratch/measure/` carried into `src/` or `tests/`.

## 3. Decisions

| Topic | Decision |
| --- | --- |
| Platforms | `linux-x64`, `linux-arm64`, `win-x64`, `win-arm64`, `osx-x64`, `osx-arm64`: all six locked, all six proven in CI |
| CI | GitHub Actions, on every push and pull request, the six platforms in parallel, each on GitHub's native runner for it |
| What runs where | The .NET gate runs on all six platforms. The repository checks run once, on Linux. `just ci` on the host runs both. |
| Licence headers | C# files: the SDK's `IDE0073` with a `file_header_template`. Every other file that can hold a comment carries the header, and `REUSE.toml` covers only the files that cannot, so `reuse lint` fails on any other file without one. |
| `S1451` | Stays off. Its reason becomes: `IDE0073` enforces the header. |
| Rule-counting program | `docs/tools/count-analyzer-rules.cs` is removed. The counts it produced stay in `docs/ANALYZER-CONFIG.md`. |
| Secrets | The whole history is scanned for secrets in `just ci` |
| Empty assemblies | Each assembly holds one public placeholder type, so that each test project has one real test. Stage 2 deletes the placeholders. |
| Delivery | One pull request for the stage. Work is committed locally on a stage branch and pushed once, at the end. A CI failure is fixed by updating the pull request, which is merged when CI is green. |
| Packages | No new package. The analyzers, CSharpier.MsBuild, PublicApiAnalyzers and TUnit are those `docs/ANALYZER-CONFIG.md` adopts, at its versions. |

## 4. Repository layout

```text
.editorconfig                  promoted, plus file_header_template
.gitattributes                 LF everywhere
.github/workflows/ci.yml
.markdownlint-cli2.jsonc
AGENTS.md  CLAUDE.md           CLAUDE.md is a symlink to AGENTS.md
BannedSymbols.txt              bans common to every project
Directory.Build.props          promoted, six platforms
Directory.Build.targets        promoted, plus the reference guards
Directory.Packages.props       promoted
Nullable.Guard.targets         promoted
Jmap.slnx
global.json                    promoted
justfile
mise.toml
nuget.config                   nuget.org only, with package source mapping
REUSE.toml  LICENSE  LICENSES/
docs/
  ANALYZER-CONFIG.md           rewritten
  rfcs/                        the RFC texts
  superpowers/specs/  superpowers/plans/
src/
  Jmap.Core/                   project, placeholder, PublicAPI.*.txt, BannedSymbols.txt, lock file
  Jmap.Mail/                   the same
  Jmap.Client/                 the same
tests/
  .editorconfig                promoted: the four test-only exclusions
  Jmap.Core.Tests/             project, one test, lock file
  Jmap.Mail.Tests/             the same
  Jmap.Client.Tests/           the same
  Jmap.AotSmoke/               project, Program.cs, lock file
```

`docs/tools/` no longer exists.

## 5. Build configuration

The files in `.scratch/measure/` are copied to the root as they stand: `global.json`,
`Directory.Build.props`, `Directory.Build.targets`, `Directory.Packages.props`, `.editorconfig`,
`tests/.editorconfig`, `BannedSymbols.txt` and `Nullable.Guard.targets`. The sample library, its
tests and its lock files are not copied. The changes are these and no others:

1. **Platforms.** `RuntimeIdentifiers` lists the six platforms of §3.
2. **File header.** `.editorconfig` gains, under `[*.cs]`:
   `file_header_template = SPDX-License-Identifier: MPL-2.0\nCopyright (c) 2026 Aryan Ameri`.
   Measured on the sample library: 24 files without the header gave `IDE0073` as an error on each;
   with the header the build, CSharpier's check included, was clean.
3. **`S1451`.** The comment beside its exclusion gives the new reason (§3).
4. **Banned symbols per assembly.** `Directory.Build.targets` adds the project's own
   `BannedSymbols.txt`, when one exists, beside the common one (§6.2).
5. **Reference guards.** `Directory.Build.targets` gains two guards in the manner of
   `Nullable.Guard.targets` (§6.3).
6. **Package source.** `nuget.config` clears inherited sources and maps every package to
   nuget.org, so a machine's own NuGet configuration cannot change what restores.

No rule's severity changes, no exclusion is added, and no package version moves.

## 6. Projects

| Project | References | Settings beyond the common ones |
| --- | --- | --- |
| `src/Jmap.Core` | — | `IsAotCompatible`, `VerifyReferenceAotCompatibility`, `VerifyReferenceTrimCompatibility`, PublicApiAnalyzers |
| `src/Jmap.Mail` | `Jmap.Core` | the same |
| `src/Jmap.Client` | `Jmap.Core` | the same |
| `tests/Jmap.Core.Tests` | `Jmap.Core` | `PublishAot`, TUnit |
| `tests/Jmap.Mail.Tests` | `Jmap.Mail` | the same |
| `tests/Jmap.Client.Tests` | `Jmap.Client` | the same |
| `tests/Jmap.AotSmoke` | all three | `OutputType Exe`, `PublishAot`, a `TrimmerRootAssembly` for each of the three |

The three library projects take their settings from the measured `Jmap.csproj`; the test projects
and the smoke app from their measured counterparts. Each project's root namespace is its assembly
name until stage 4 fixes the namespace layout.

### 6.1 Placeholders

A test project with no tests fails: the test runner exits with code 8, "zero tests ran" (measured
on the sample test project with its tests removed). Each assembly therefore holds one public
placeholder type with one member, documented as the rules require and entered in
`PublicAPI.Unshipped.txt`.

- Its name says it is a placeholder. It is not a type the architecture names and it decides
  nothing about the design.
- Each test project has one test, which reads its assembly's placeholder. That proves the project
  reference, test discovery, the JIT run and the native run.
- The smoke app reads all three placeholders and exits 0.
- Stage 2 deletes the placeholders and their lock-file entries when it declares the real API.

### 6.2 Banned symbols

The common `BannedSymbols.txt` applies to every project, as measured. It gains two entries:
`System.Diagnostics.CodeAnalysis.SuppressMessageAttribute` and
`UnconditionalSuppressMessageAttribute`. `S1309` already reports `#pragma warning disable`; the
attributes are the other in-source way to silence a rule, and rule 2 forbids both.

Each shipped assembly adds its own list, from §4 of the architecture:

| Assembly | Also banned | Why |
| --- | --- | --- |
| `Jmap.Core`, `Jmap.Mail` | `System.Threading.Tasks`, `System.Net`, `System.IO`, `System.Environment` | Layers 1 to 3 have no effects |
| `Jmap.Client` | `System.Text.Json` | Nothing above Codec speaks JSON |

A namespace-wide entry is the intended form. The stage measures whether BannedApiAnalyzers honours
one, and whether it reaches nested namespaces such as `System.Net.Http`. Where it does not, the
list names types instead, and what a list cannot express is recorded under *Not enforced* in
`docs/ANALYZER-CONFIG.md` for stage 5 to close.

### 6.3 Reference guards

Project references make a cycle impossible, but nothing stops `Jmap.Mail` from referencing
`Jmap.Client`, or a shipped assembly from taking a package. Two build errors close that:

- **Layer direction.** The project references each shipped project may hold are declared once, in
  `Directory.Build.targets`: none for `Jmap.Core`, `Jmap.Core` alone for `Jmap.Mail` and for
  `Jmap.Client`. A shipped project that references anything else fails the build.
- **No runtime dependency.** A shipped project with a package reference that a consumer would
  inherit (one without `PrivateAssets="all"`) fails the build.

Both are in the build, so they run wherever the build runs. The table lives outside the project
files so that a project cannot grant itself a reference.

## 7. Platforms and lock files

Native AOT compiles only for the machine it runs on, so each platform is proven by its own runner:

| Platform | Runner | Also |
| --- | --- | --- |
| `linux-x64` | `ubuntu-26.04` | the repository checks |
| `linux-arm64` | `ubuntu-26.04-arm` | |
| `win-x64` | `windows-2025` | |
| `win-arm64` | `windows-11-arm` | |
| `osx-x64` | `macos-26-intel` | |
| `osx-arm64` | `macos-26` | the developer's host |

Every lock file has a section for each of the six platforms. They are generated once, on the host,
and a locked restore must then succeed unchanged on all six runners. No AOT step names a platform:
a publish takes the platform of the machine it runs on.

Measured on the host with `osx-arm64` added to the two Linux platforms: the lock files gained the
third section, the locked restore passed, and the smoke app published and ran. The other three
platforms are measured by this stage.

## 8. Licence headers and REUSE

The header is two comment lines, in the file's own comment syntax, at the top of the file or
directly under a line that must come first (a shebang, an XML declaration):

```text
SPDX-License-Identifier: MPL-2.0
Copyright (c) 2026 Aryan Ameri
```

`reuse lint` accepts this form by itself (measured: a C# file and a project file carrying it pass
with no annotation; a file without it fails).

- **C# files** are held to it by `IDE0073` at build.
- **Every other file that can hold a comment** carries it: project files, `.props`, `.targets`,
  `.slnx`, `nuget.config`, `justfile`, workflow files, `.editorconfig`, `.gitattributes`,
  `.gitignore`, `.markdownlint-cli2.jsonc`. The files that already carry a header in the
  `SPDX-FileCopyrightText` form (`mise.toml`, `REUSE.toml`, `.gitignore`) keep it.
- **`REUSE.toml` stops covering code by glob.** Its code annotation lists only the files that
  cannot hold a comment: `global.json`, `packages.lock.json`, `.claude/settings.json`, and the
  `PublicAPI.*.txt` and `BannedSymbols.txt` files if the analyzers that read them reject a comment
  line (measured by the stage; if they accept one, they carry the header instead).
- **Documents** stay as they are: Markdown under CC-BY-4.0 by annotation, `docs/superpowers/**`
  under CC0-1.0 by annotation, neither with a header.
- **RFC texts** are annotated as in `~/projects/jmap-client`: `LicenseRef-IETF-Trust`, with its
  licence text copied to `LICENSES/`.

## 9. Tools

`mise.toml` is the one place a tool version is written. Every tool is pinned to an exact version,
the latest stable when the PLAN is written.

| Tool | For |
| --- | --- |
| `dotnet` 11.0.100 | everything .NET; `global.json` repeats the version |
| `just` | the recipes |
| `uv`, `reuse` | REUSE compliance (already pinned) |
| `node`, `markdownlint-cli2` | Markdown lint |
| `actionlint`, `zizmor`, `pinact` | workflow lint, workflow audit, action pins |
| `betterleaks` | the secrets scan |
| `jq` | reading `just`'s recipe list in the consistency checks, if the PLAN needs it |

All of these are tools the developer's other repositories already pin. CSharpier runs through its
MSBuild package, so no formatter is installed. The platform jobs in CI install only `dotnet` and
`just`.

## 10. `just ci`

Recipes run under `mise exec`, so a shell with another .NET on its path still uses the pinned one.

| Recipe | Does | Runs in CI on |
| --- | --- | --- |
| `reuse` | `reuse lint` | Linux |
| `markdown` | lints every tracked Markdown file | Linux |
| `workflows` | `actionlint`; `zizmor` at its strictest; `pinact` checks every action is pinned to a commit and its version comment is true | Linux |
| `secrets` | scans every commit of every ref for secrets | Linux, with full history |
| `versions` | fails unless `global.json` names the SDK `mise.toml` pins | Linux |
| `mirror` | fails unless every recipe `ci` runs appears in `ci.yml` as a step of the right job | Linux |
| `restore` | restores the solution in locked mode | all six |
| `build` | builds the solution; a warning is an error | all six |
| `test` | runs the three test projects | all six |
| `aot-smoke` | publishes the smoke app with the AOT compiler and runs it | all six |
| `aot-test` | publishes each test project as a native executable and runs it | all six |
| `ci` | all of the above, then fails if any of them changed the worktree | the host |

The first six are the repository checks; the next five are the .NET gate.

- **Markdown lint** allows 100 columns, exempts tables and code blocks, and honours no inline
  configuration. The RFC texts are not Markdown and are not linted.
- **No check has an ignore file or an allowlist.** A finding is fixed. Where it cannot be, rule 2
  applies to linters and scanners as it does to analyzers: the agent stops and reports.
- **`fmt`** is a recipe outside `ci` that runs CSharpier over the solution. Formatting is checked
  by the build.

## 11. CI workflow

One workflow, `ci.yml`, on every push and every pull request.

| Job | Runner | Steps |
| --- | --- | --- |
| `checks` | `ubuntu-26.04` | the six repository checks, one step each |
| `dotnet` | a matrix of the six runners of §7 | the five .NET gate recipes, one step each |
| `required` | `ubuntu-26.04` | fails unless both jobs above succeeded on every runner |

- **The six platform jobs run in parallel** and one failing does not cancel the others, so a
  failure shows which platforms it affects.
- **Every job ends by checking that the worktree is unchanged**, as `just ci` does.
- **`required` is the one check a branch rule needs to name**, so the job list can change without
  touching the rule. A skipped or cancelled job counts as a failure.
- **Actions are pinned to a commit**, with the version in a comment. Permissions are empty at the
  top and granted per job. Checkouts do not persist credentials.
- **Tools come from `mise.toml`** through the mise action, itself pinned. Where mise cannot install
  the SDK on a runner, that job takes the SDK from `global.json` through `actions/setup-dotnet`;
  the `versions` check keeps the two equal.

## 12. Documents

- **`docs/ANALYZER-CONFIG.md` is rewritten in place** to state the configuration as it now is: six
  platforms and their runners, three assemblies, the lock-file rules, where each platform is
  verified, the file-header rule, the per-assembly banned lists, the reference guards, and the
  `S1451` reason. Statements that no longer hold are removed, not amended: the Linux devcontainer,
  "restore inside Linux only", the pitfall about restoring on the macOS host, and every mention of
  the rule-counting program. The rule counts stay, with how they were read.
- **`AGENTS.md` gains the standing rules** beside the commit rules: no rule relaxed and no package
  adopted without the developer's approval of that one case; the architecture followed; the public
  API locked; `just ci` before any claim that work is done; SPEC before PLAN before code; one pull
  request per stage; where
  documents live and how they are licensed; the header on every code file.
- **`docs/rfcs/`** receives every RFC text from `~/projects/jmap-client/docs/rfcs/`, unchanged.
- **The umbrella** is amended with this document: six platforms, Windows verified, and CI on all
  six.

## 13. Evidence

The stage closes when all of these hold:

1. `just ci` passes on the host from a clean clone.
2. `ci.yml` passes on the stage's pull request: `checks`, all six `dotnet` jobs, and `required`.
3. `docs/ANALYZER-CONFIG.md` describes six platforms and three assemblies as measured, with a
   verification-log row for each measurement this document asks for.
4. Each planted violation below fails where the table says.

A planted violation is a probe: made in a working tree or on a local throwaway branch, observed,
and discarded. None is merged, and none but the one named below is pushed. Each is recorded in the
verification log with what was planted and what reported it.

| Planted | Expected to fail |
| --- | --- |
| An analyzer violation in a library (`==` on two strings) | `build`, on an analyzer rule |
| `DateTime.UtcNow` in `Jmap.Client` | `build`, `RS0030`, from the common list |
| A `Task` in `Jmap.Core`; a `JsonElement` in `Jmap.Client` | `build`, `RS0030`, from the assembly's own list |
| A `[SuppressMessage]` attribute; a `#pragma warning disable` | `build`, `RS0030`; `S1309` |
| `#nullable disable` | `build`, `NULL001` |
| A C# file laid out differently from CSharpier's output | `build`, CSharpier's check |
| A C# file without the header | `build`, `IDE0073` |
| A project file without the header | `reuse` |
| A public member not entered in the API lock | `build`, `RS0016` |
| A package version changed without regenerating the lock files | `restore`, `NU1004` |
| `Jmap.Mail` referencing `Jmap.Client` | `build`, the layer guard |
| A package reference in `Jmap.Core` without `PrivateAssets="all"` | `build`, the dependency guard |
| Reflection in a library, hidden from the build-time analyzers | `aot-smoke`, `IL2026` or `IL3050` from the AOT compiler |
| A failing assertion | `test`, and `aot-test` |
| A Markdown line over the limit | `markdown` |
| An action referenced by tag | `workflows` |
| A fabricated credential committed on a local throwaway branch | `secrets` |
| `global.json` naming another SDK | `versions` |
| A recipe added to `ci` with no step in `ci.yml` | `mirror` |
| A recipe that rewrites a tracked file | `ci`, the worktree check |

Every violation is planted on the host. One is also shown in CI, because a workflow that has only
ever passed is unproven: once the pull request is green, the hidden reflection is pushed to it as
one commit, all six platform jobs and `required` are seen to fail, and the commit is then dropped
from the branch, so the pull request merges without it. The fabricated credential stays on a local
branch and is never pushed.

## 14. Measurements the stage owes

Each is answered on a build or a run and entered in the verification log. Where an answer blocks
the design, the agent stops and reports to the developer; it does not work around it.

The host side is built to completion before anything is pushed, so the questions marked CI are
answered by the pull request's own runs. The workflow is written from the runners' documentation,
and whatever a runner then does differently is fixed in the pull request.

| Question | Where |
| --- | --- |
| Does a locked restore of the host-generated lock files pass on all six runners? | CI |
| Does each runner AOT-publish and run the smoke app and the tests with the toolchain it ships? | CI |
| Does mise install the pinned SDK and `just` on each runner? | CI |
| Do the recipes run under the Windows runners' bash? | CI |
| Does a Windows checkout pass CSharpier's check with `.gitattributes` forcing LF? | CI |
| How long does a clean restore of six platforms' AOT compiler packages take, and how large is it? | CI |
| Does BannedApiAnalyzers honour a namespace-wide entry, nested namespaces included? | host |
| Do `PublicAPI.*.txt` and `BannedSymbols.txt` accept a comment line? | host |
| Which rule reports `[SuppressMessage]` before the ban is added? | host |
| Do the existing Markdown documents pass the lint? | host |

If the clean restore is slow enough to matter, the PLAN adds a package cache keyed on the lock
files; otherwise CI restores fresh.

## 15. Foreseen conflicts

For the developer's decision if they arise (rule 2):

- **The secrets scan and the RFC texts.** RFCs print example tokens and keys. If the scan reports
  one, the choices are an allowlist entry for that file, or scanning with the RFC directory
  excluded. Neither is taken without approval.
- **Markdown lint and the existing documents.** `ARCHITECTURE.md` and the umbrella are reshaped to
  pass, in layout only. If a rule cannot be met without changing what a document says, that rule
  is reported.
- **`zizmor` at its strictest** may report a pattern the workflow needs. The finding is reported,
  not ignored.
- **A runner that cannot AOT-publish.** If a platform's runner lacks a working toolchain and none
  can be installed in the job, that platform cannot be proven as §3 requires.

## 16. What the stage needs from the developer

- **The word to push.** The remote `origin` is `github.com/jmap-world/dotnet-jmap-client-library`,
  a public and still empty repository, so the standard runners cost nothing. At the end of the
  stage, `main` as it stood before the stage is pushed as the base, and the stage branch is pushed
  and opened as the pull request. Neither happens before the developer says so.
- **The merge.** An agent merges the pull request only when the developer says so.
- A branch rule that requires the `required` check, if wanted. It is a repository setting, outside
  the stage.

## 17. Left to the PLAN

- The order of work, and how it is split into commits.
- The placeholder's name and member.
- Exact tool versions, and the mise version and checksum the workflow pins.
- How `versions` and `mirror` are written, and whether they need `jq`.
- The build configuration each recipe uses, and whether `test` builds or reuses `build`'s output.
- The wording of the two guard errors and their codes.
- The triggers' branch filters and the workflow's concurrency group.
- The sections and wording of `AGENTS.md`.
