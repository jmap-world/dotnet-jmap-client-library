# Stage 1: Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development
> (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the measured single-library configuration into the repository every later stage
builds in: three assemblies, six locked platforms, one `just ci`, and a CI workflow, with every
gate seen to fail on the violation it exists for.

**Architecture:** The files of `.scratch/measure/` move to the repository root with six named
changes. Three placeholder assemblies, a test project for each and one AOT smoke app prove the
configuration. A `justfile` holds every check, and `ci.yml` runs the same recipes on six native
runners. Each gate is closed on a planted violation, recorded in `docs/ANALYZER-CONFIG.md`.

**Tech Stack:** .NET SDK 11.0.100, C# 15, MSBuild, TUnit 1.90.1 on Microsoft.Testing.Platform,
Native AOT, mise, just, REUSE, actionlint, zizmor, pinact, betterleaks, jq, GitHub Actions.

**Spec:** [`docs/superpowers/specs/2026-12-05-stage-01-foundation-design.md`](../specs/2026-12-05-stage-01-foundation-design.md).
"§" below points into it. Read it, [`docs/ANALYZER-CONFIG.md`](../../ANALYZER-CONFIG.md) and
[`AGENTS.md`](../../../AGENTS.md) before starting.

## Global Constraints

- **SDK** 11.0.100 exactly (`rollForward: disable`). **Packages** stay at the versions in
  `.scratch/measure/Directory.Packages.props`. No package is added and no version moves.
- **No rule is relaxed.** No `.editorconfig` severity changes, no exclusion is added, and no
  `NoWarn`, `WarningsNotAsErrors`, `#pragma` or `[SuppressMessage]` appears. Code is reshaped.
- **No linter or scanner gets an ignore file, an allowlist or an inline suppression**, beyond the
  two cases the developer granted on 2026-12-05 (§3): `.github/actionlint.yaml` declaring the two
  runner labels, and `docs/rfcs` left out of the secrets scan in the recipe's command line.
- **Stop and report** to the developer, through the question tool, when a rule cannot be satisfied
  by reshaping code, when a measurement blocks the design, or when a check needs weakening to pass.
  Do not work around it.
- **Nothing from `.scratch/measure/src` or `.scratch/measure/tests`** is carried into `src/` or
  `tests/`. Only the eight configuration files of §5 are copied.
- **Header.** Every file that can hold a comment starts with these two lines in its own comment
  syntax, under any line that must come first (an XML declaration):
  `SPDX-License-Identifier: MPL-2.0` and `Copyright (c) 2026 Aryan Ameri`.
  C# uses two `//` lines. XML uses two one-line comments (`<!-- … -->`). `#` files use two `#`
  lines. `mise.toml`, `REUSE.toml` and `.gitignore` keep the header they have. Files under
  `docs/superpowers/` and other Markdown carry none.
- **Branch.** All work is committed locally on `stage-01-foundation`. Nothing is pushed before
  Task 12, and Task 12 starts only on the developer's word.
- **Commits** follow `AGENTS.md`: `unit: imperative subject` under 75 characters, a body wrapped at
  72 columns giving only known reasons, then the trailers
  `Developed-by: Aryan Ameri <github@aryan.ameri.coffee>` and
  `Assisted-by: <Claude:claude-5.2-fable>` (name the model actually used). No other attribution.
- **Commands.** Run .NET as `mise exec -- dotnet …` and recipes as `mise exec -- just …`: the
  default `dotnet` on the host is another version.
- **A probe is discarded.** A planted violation is made in the worktree, observed, and removed
  with `git checkout -- <paths>` and `git clean -fd <paths>`. `git status --short` is empty before
  the task's commit is staged. No probe is committed, except the one Task 12 names.
- **Every probe and measurement gets a row** in the table *The repository gate* in the
  verification log of `docs/ANALYZER-CONFIG.md` (Task 3 creates it), written when it is observed:
  what was planted, the command, and what reported it.
- Documents are wrapped at 100 columns. Markdown is not linted. The developer is "the developer".

## Review Focus

Failure modes the spec implies and its planted-violation table does not exercise. Each has a test
in the task named.

1. **A banned type that appears only in a signature.** A reader expects `Task` as a return type in
   `Jmap.Core` to fail. BannedApiAnalyzers reports uses in executable code and attributes only.
   Task 3 probes it and records the gap under *Not enforced* for stage 5.
2. **A shipped project the layer table does not name.** A new project under `src/` must not gain
   references by being forgotten. Task 4 probes that it may reference nothing.
3. **A shallow clone.** A secrets scan of one commit passes and proves nothing. Task 6 makes the
   recipe refuse a shallow clone and tests it.
4. **A worktree that is dirty before `just ci`.** The check must compare state, not demand a clean
   tree, or nobody can run it while working. Task 7 runs `just ci` with an untracked file present.
5. **A `just` step in the wrong job.** A gate recipe that runs only in `checks` runs on one
   platform, not six. Task 7 moves a step and expects `mirror` to fail.

## What planning already measured

Measured on the host (`osx-arm64`, SDK 11.0.100) in a scratch copy on 2026-12-05. The tasks
reproduce each result in the repository and log it; a different result is a reason to stop.

| Question | Result |
| --- | --- |
| Six platforms locked on the host | each lock file gets seven sections; locked restore, build, tests, smoke publish and native tests pass |
| The placeholder as a `const` | `S2339` asks for a static read-only property; the form below builds clean |
| A magic number in the smoke app | `S109`; the form below builds clean |
| `==` on two strings | `MA0006` |
| `[SuppressMessage]` before the ban | `S1309` reports it. `S1309` does not report `[UnconditionalSuppressMessage]`; the ban does. |
| A namespace-wide ban (`N:`) | honoured, nested namespaces included (`System.Net.Http.HttpMethod` reports `System.Net`). The implicit usings do not trip it. |
| A banned type only in a signature | not reported (Review Focus 1) |
| A comment line in `BannedSymbols.txt` | `//` lines are accepted |
| A comment line in `PublicAPI.*.txt` | rejected: `RS0024` before the `#nullable enable` marker, `RS0025` after it. These files go in `REUSE.toml`. |
| The two reference guards | fire as written below. A locked restore reports `NU1004` first, so each probe regenerates the lock files. |
| `PrivateAssets="All"` | accepted: MSBuild compares without case |
| Hiding reflection with `#pragma` | no longer possible: `S1309` fails the build. `IsAotCompatible` set to `false` in `Jmap.Mail` hides it instead; the build passes and the smoke publish fails with `IL2026` and `IL3050` from `ilc`. |
| `mise exec` with a tool missing | installs it, unless `MISE_AUTO_INSTALL=false` |
| The mise action's `sha256` | the hash of the unpacked `mise` binary, so each platform has its own |
| The secrets scan over the RFC texts | 26 findings in five files; none with `docs/rfcs` left out, and a fabricated token on another branch is still found |
| `actionlint` 1.7.12 | does not know `ubuntu-26.04` or `ubuntu-26.04-arm` |
| `reuse lint` and the root `.editorconfig` | passes once the file has its own header; the `file_header_template` line alone supplies a copyright and no licence |
| Markdown that quotes the header | `reuse` reads the quoted lines as the file's own licence unless its annotation has `precedence = "override"` |
| An untracked file | `reuse lint` checks it; `just ci` passes with one present that the checks leave alone |
| `just ci` as written below | exit 0, worktree unchanged |

## File structure

| File | Responsibility | Task |
| --- | --- | --- |
| `mise.toml` | every tool version | 1, 6 |
| `global.json`, `Directory.Build.props`, `Directory.Packages.props`, `Nullable.Guard.targets`, `.editorconfig`, `tests/.editorconfig` | the measured configuration, promoted | 1 |
| `nuget.config` | nuget.org only, every package mapped to it | 1 |
| `.gitattributes` | LF on every platform | 1 |
| `Jmap.slnx` | the seven projects | 1, 2 |
| `src/Jmap.{Core,Mail,Client}/` | project, `Placeholder.cs`, `PublicAPI.*.txt`, lock file | 1, 2 |
| `tests/Jmap.{Core,Mail,Client}.Tests/` | project, `PlaceholderTests.cs`, lock file | 1, 2 |
| `tests/Jmap.AotSmoke/` | project, `Program.cs`, lock file | 2 |
| `BannedSymbols.txt`, `src/Jmap.*/BannedSymbols.txt` | the common bans; each assembly's own | 1, 3 |
| `Directory.Build.targets` | banned-symbol files, the layer table, the two guards | 1, 3, 4 |
| `REUSE.toml`, `LICENSES/LicenseRef-IETF-Trust.txt`, `docs/rfcs/` | licensing of what cannot hold a header; the RFC texts | 5 |
| `justfile`, `.gitignore` | every check as a recipe; `artifacts/` ignored | 2, 6 |
| `.github/workflows/ci.yml`, `.github/actionlint.yaml` | the same recipes on six runners | 7 |
| `AGENTS.md` | the standing rules | 8 |
| `docs/ANALYZER-CONFIG.md` | the configuration as it is, and the verification log | 3–7, 9, 10, 12 |
| `docs/tools/count-analyzer-rules.cs` | removed | 9 |

---

### Task 1: The promoted configuration, `Jmap.Core` and its test

**Files:**
- Modify: `mise.toml`
- Create: `global.json`, `Directory.Build.props`, `Directory.Build.targets`,
  `Directory.Packages.props`, `Nullable.Guard.targets`, `BannedSymbols.txt`, `.editorconfig`,
  `tests/.editorconfig`, `nuget.config`, `.gitattributes`, `Jmap.slnx`
- Create: `src/Jmap.Core/Jmap.Core.csproj`, `src/Jmap.Core/Placeholder.cs`,
  `src/Jmap.Core/PublicAPI.Shipped.txt`, `src/Jmap.Core/PublicAPI.Unshipped.txt`
- Test: `tests/Jmap.Core.Tests/Jmap.Core.Tests.csproj`, `tests/Jmap.Core.Tests/PlaceholderTests.cs`
- Generated: `src/Jmap.Core/packages.lock.json`, `tests/Jmap.Core.Tests/packages.lock.json`

**Interfaces:**
- Consumes: the eight files of `.scratch/measure/` named in §5.
- Produces: `Jmap.Core.Placeholder.AssemblyName` (`public static string`, value `"Jmap.Core"`);
  the root configuration every later project inherits; `Jmap.slnx`.

- [ ] **Step 1: Check the branch**

Run: `git branch --show-current && git status --short`
Expected: `stage-01-foundation`, and no other output.

- [ ] **Step 2: Pin the SDK in `mise.toml`**

Add as the first entries under `[tools]`:

```toml
# -- .NET -------------------------------------------------------------------
# global.json repeats this version; `just versions` keeps the two equal.
dotnet = "11.0.100"
```

Run: `mise install && mise exec -- dotnet --version`
Expected: `11.0.100`. If `dotnet` is killed with exit 137, apply pitfall 10 of
`docs/ANALYZER-CONFIG.md`.

- [ ] **Step 3: Copy the eight configuration files and apply the changes of §5**

Copy from `.scratch/measure/` to the same relative path at the root, add the header to each file
that can hold one, and change only what this table names:

| File | Header | Change |
| --- | --- | --- |
| `global.json` | none (JSON) | none |
| `Directory.Build.props` | XML | `RuntimeIdentifiers` and its comment, below |
| `Directory.Build.targets` | XML | none yet |
| `Directory.Packages.props` | XML | none |
| `Nullable.Guard.targets` | XML | none |
| `BannedSymbols.txt` | two `//` lines, then a blank line | none yet |
| `.editorconfig` | two `#` lines, then a blank line, above `root = true` | the two edits below |
| `tests/.editorconfig` | two `#` lines, then a blank line | none |

`Directory.Build.props`, replacing the old comment and value:

```xml
    <!-- The six platforms the AOT checks publish for. Native AOT compiles only for the machine it
         runs on, so each is proven on its own CI runner. Every restore locks all six, so a locked
         restore succeeds on any of them. -->
    <RuntimeIdentifiers>linux-x64;linux-arm64;win-x64;win-arm64;osx-x64;osx-arm64</RuntimeIdentifiers>
```

`.editorconfig`, directly under `[*.cs]` and `indent_size = 4`:

```ini
# IDE0073 fails the build on a C# file that does not start with these two lines.
file_header_template = SPDX-License-Identifier: MPL-2.0\nCopyright (c) 2026 Aryan Ameri
```

`.editorconfig`, the comment above `dotnet_diagnostic.S1451.severity = none` becomes:

```ini
# IDE0073 enforces the licence header, through file_header_template above.
```

- [ ] **Step 4: Create `nuget.config` and `.gitattributes`**

`nuget.config`:

```xml
<?xml version="1.0" encoding="utf-8"?>
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<configuration>
  <!-- A machine's own NuGet configuration cannot change what restores: inherited sources are
       cleared, and every package maps to nuget.org. -->
  <packageSources>
    <clear />
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
  </packageSources>
  <packageSourceMapping>
    <packageSource key="nuget.org">
      <package pattern="*" />
    </packageSource>
  </packageSourceMapping>
</configuration>
```

`.gitattributes`:

```gitattributes
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Aryan Ameri

# Line endings are LF on every platform, so a Windows checkout builds the same bytes.
* text=auto eol=lf
```

- [ ] **Step 5: Write the failing test**

`Jmap.slnx`:

```xml
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<Solution>
  <Folder Name="/src/">
    <Project Path="src/Jmap.Core/Jmap.Core.csproj" />
  </Folder>
  <Folder Name="/tests/">
    <Project Path="tests/Jmap.Core.Tests/Jmap.Core.Tests.csproj" />
  </Folder>
</Solution>
```

`src/Jmap.Core/Jmap.Core.csproj` (the measured `Jmap.csproj`, renamed):

```xml
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>Jmap.Core</RootNamespace>
    <!-- Turns on the trimming, AOT and single-file analyzers; consumers may publish Native AOT. -->
    <IsAotCompatible>true</IsAotCompatible>
    <!-- A dependency not built as AOT- and trim-compatible fails the build (IL3058, IL2125). -->
    <VerifyReferenceAotCompatibility>true</VerifyReferenceAotCompatibility>
    <VerifyReferenceTrimCompatibility>true</VerifyReferenceTrimCompatibility>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="Microsoft.CodeAnalysis.PublicApiAnalyzers" PrivateAssets="all" />
  </ItemGroup>
</Project>
```

`src/Jmap.Core/PublicAPI.Shipped.txt` and `src/Jmap.Core/PublicAPI.Unshipped.txt`: the single line
`#nullable enable` each, with no header.

`tests/Jmap.Core.Tests/Jmap.Core.Tests.csproj` (the measured `Jmap.Tests.csproj`, renamed):

```xml
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <RootNamespace>Jmap.Core.Tests</RootNamespace>
    <!-- The suite also publishes as a native executable, so the tests run exactly as a Native AOT
         consumer would; it also puts the AOT analyzers over the test code. -->
    <PublishAot>true</PublishAot>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="TUnit" />
  </ItemGroup>

  <ItemGroup>
    <ProjectReference Include="../../src/Jmap.Core/Jmap.Core.csproj" />
  </ItemGroup>
</Project>
```

`tests/Jmap.Core.Tests/PlaceholderTests.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

namespace Jmap.Core.Tests;

internal sealed class PlaceholderTests
{
    [Test]
    internal async Task Placeholder_names_its_assembly()
    {
        string? assemblyName = typeof(Placeholder).Assembly.GetName().Name;

        await Assert.That(assemblyName).IsEqualTo(Placeholder.AssemblyName);
    }
}
```

- [ ] **Step 6: Run it to see it fail**

Run: `mise exec -- dotnet restore Jmap.slnx && mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 | grep -E ' error |Build succeeded' | sort -u`
Expected: the restore writes two `packages.lock.json` files; the build fails in
`PlaceholderTests.cs` because `Placeholder` does not exist (`CS0246` or `CS0103`).

- [ ] **Step 7: Add the placeholder, and see the API lock reject it**

`src/Jmap.Core/Placeholder.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

namespace Jmap.Core;

/// <summary>A placeholder that gives the assembly one public type until stage 2 declares the API.</summary>
public static class Placeholder
{
    /// <summary>The name of the assembly that holds this placeholder.</summary>
    public static string AssemblyName => "Jmap.Core";
}
```

Run: the build command of Step 6.
Expected: FAIL with `RS0016` twice, for `Placeholder` and for `AssemblyName.get`.

- [ ] **Step 8: Enter the placeholder in the API lock**

`src/Jmap.Core/PublicAPI.Unshipped.txt` becomes:

```text
#nullable enable
Jmap.Core.Placeholder
static Jmap.Core.Placeholder.AssemblyName.get -> string!
```

Run: the build command of Step 6, then
`mise exec -- dotnet test --solution Jmap.slnx -c Release --no-build 2>&1 | tail -6`
Expected: `Build succeeded.`; then `total: 1`, `failed: 0`, `succeeded: 1`.

- [ ] **Step 9: Check the lock files and the licence information**

Run: `mise exec -- dotnet restore Jmap.slnx --locked-mode 2>&1 | grep -c error; grep -c '"net11.0' src/Jmap.Core/packages.lock.json tests/Jmap.Core.Tests/packages.lock.json; mise exec -- reuse lint | tail -1`
Expected: `0`; `7` for each lock file (the framework and six platforms); the REUSE line starting
`Congratulations!`.

- [ ] **Step 10: Commit**

```bash
git add mise.toml global.json Directory.Build.props Directory.Build.targets \
  Directory.Packages.props Nullable.Guard.targets BannedSymbols.txt .editorconfig \
  tests/.editorconfig nuget.config .gitattributes Jmap.slnx src/Jmap.Core tests/Jmap.Core.Tests
git status --short   # nothing left untracked or unstaged
git commit   # subject: "build: promote the measured configuration and add Jmap.Core"
```

The body says that the configuration of `.scratch/measure/` now governs the root, for six
platforms, and that `Jmap.Core` holds a placeholder so its test project has a test.

---

### Task 2: `Jmap.Mail`, `Jmap.Client`, their tests and the AOT smoke app

**Files:**
- Create: `src/Jmap.Mail/` and `src/Jmap.Client/`, each with `<name>.csproj`, `Placeholder.cs`,
  `PublicAPI.Shipped.txt`, `PublicAPI.Unshipped.txt`
- Test: `tests/Jmap.Mail.Tests/` and `tests/Jmap.Client.Tests/`, each with `<name>.csproj` and
  `PlaceholderTests.cs`
- Create: `tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`, `tests/Jmap.AotSmoke/Program.cs`
- Modify: `Jmap.slnx`, `.gitignore`
- Generated: five more `packages.lock.json` files

**Interfaces:**
- Consumes: Task 1's files as templates; `Jmap.Core.Placeholder`.
- Produces: `Jmap.Mail.Placeholder.AssemblyName` (`"Jmap.Mail"`),
  `Jmap.Client.Placeholder.AssemblyName` (`"Jmap.Client"`); the smoke app, which exits 0; the
  publish directory `artifacts/aot/<project>/`, which later recipes reuse.

- [ ] **Step 1: Write the failing tests**

Create the two library projects without `Placeholder.cs`, and the two test projects with their
test. Each file is Task 1's counterpart with `Core` replaced by `Mail` or `Client` throughout
(root namespace, project path, test namespace), plus this in each library project, after the
package `ItemGroup`:

```xml
  <ItemGroup>
    <ProjectReference Include="../Jmap.Core/Jmap.Core.csproj" />
  </ItemGroup>
```

`PublicAPI.Shipped.txt` and `PublicAPI.Unshipped.txt` start as `#nullable enable` alone.

`Jmap.slnx` becomes:

```xml
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<Solution>
  <Folder Name="/src/">
    <Project Path="src/Jmap.Client/Jmap.Client.csproj" />
    <Project Path="src/Jmap.Core/Jmap.Core.csproj" />
    <Project Path="src/Jmap.Mail/Jmap.Mail.csproj" />
  </Folder>
  <Folder Name="/tests/">
    <Project Path="tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj" />
    <Project Path="tests/Jmap.Client.Tests/Jmap.Client.Tests.csproj" />
    <Project Path="tests/Jmap.Core.Tests/Jmap.Core.Tests.csproj" />
    <Project Path="tests/Jmap.Mail.Tests/Jmap.Mail.Tests.csproj" />
  </Folder>
</Solution>
```

- [ ] **Step 2: Write the smoke app**

`tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`:

```xml
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <RootNamespace>Jmap.AotSmoke</RootNamespace>
    <PublishAot>true</PublishAot>
  </PropertyGroup>

  <ItemGroup>
    <ProjectReference Include="../../src/Jmap.Core/Jmap.Core.csproj" />
    <ProjectReference Include="../../src/Jmap.Mail/Jmap.Mail.csproj" />
    <ProjectReference Include="../../src/Jmap.Client/Jmap.Client.csproj" />
    <!-- Rooting each library makes the AOT compiler analyse every member of it, not only what
         this program or the tests reach. -->
    <TrimmerRootAssembly Include="Jmap.Core" />
    <TrimmerRootAssembly Include="Jmap.Mail" />
    <TrimmerRootAssembly Include="Jmap.Client" />
  </ItemGroup>
</Project>
```

`tests/Jmap.AotSmoke/Program.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

string[] assemblyNames =
[
    Jmap.Core.Placeholder.AssemblyName,
    Jmap.Mail.Placeholder.AssemblyName,
    Jmap.Client.Placeholder.AssemblyName,
];
return Array.TrueForAll(assemblyNames, static name => name.Length > 0) ? 0 : 1;
```

- [ ] **Step 3: Run the build to see it fail**

Run: `mise exec -- dotnet restore Jmap.slnx && mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 | grep -E ' error |Build succeeded' | sort -u`
Expected: FAIL, naming `Placeholder` in the two new test files and in `Program.cs`.

- [ ] **Step 4: Add the two placeholders and their API entries**

`Placeholder.cs` and `PublicAPI.Unshipped.txt` in `src/Jmap.Mail` and `src/Jmap.Client`, as in
Task 1 Steps 7 and 8 with the namespace and the returned string changed to `Jmap.Mail` and
`Jmap.Client`.

- [ ] **Step 5: Ignore the publish directory**

Append to `.gitignore`, after the `.NET build output` group:

```gitignore
# Native executables the AOT recipes publish
artifacts/
```

- [ ] **Step 6: Run the whole sequence**

```bash
mise exec -- dotnet restore Jmap.slnx --locked-mode
mise exec -- dotnet build Jmap.slnx -c Release --no-restore
mise exec -- dotnet test --solution Jmap.slnx -c Release --no-build
mise exec -- dotnet publish tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj -c Release --no-restore \
  -o artifacts/aot/Jmap.AotSmoke
artifacts/aot/Jmap.AotSmoke/Jmap.AotSmoke; echo "smoke exit $?"
for project in Jmap.Core.Tests Jmap.Mail.Tests Jmap.Client.Tests; do
  mise exec -- dotnet publish "tests/${project}/${project}.csproj" -c Release --no-restore \
    -o "artifacts/aot/${project}"
  "artifacts/aot/${project}/${project}"
done
```

Expected: every command exits 0; the build reports no warning; the JIT run reports `total: 3`,
`succeeded: 3`; `smoke exit 0`; each native run reports `total: 1`, `succeeded: 1`. No publish
names a platform. The `xcode-select` line and the linker's debug-map notes on macOS are not
warnings of the build.

- [ ] **Step 7: Check the lock files**

Run: `ls src/*/packages.lock.json tests/*/packages.lock.json | wc -l; grep -L '"net11.0/win-arm64"' src/*/packages.lock.json tests/*/packages.lock.json; git status --short | grep -v '^??'`
Expected: `7`; no file listed by `grep -L`; no modified tracked file other than `Jmap.slnx` and
`.gitignore`.

- [ ] **Step 8: Commit**

```bash
git add Jmap.slnx .gitignore src/Jmap.Mail src/Jmap.Client tests/Jmap.Mail.Tests \
  tests/Jmap.Client.Tests tests/Jmap.AotSmoke
git commit   # subject: "build: add Jmap.Mail, Jmap.Client and the AOT smoke app"
```

---

### Task 3: Banned symbols, common and per assembly

**Files:**
- Modify: `BannedSymbols.txt`, `Directory.Build.targets`, `docs/ANALYZER-CONFIG.md`
- Create: `src/Jmap.Core/BannedSymbols.txt`, `src/Jmap.Mail/BannedSymbols.txt`,
  `src/Jmap.Client/BannedSymbols.txt`
- Probes (never committed): `src/Jmap.Core/Probe.cs`, `src/Jmap.Core/IProbe.cs`,
  `src/Jmap.Client/Probe.cs`

**Interfaces:**
- Consumes: the three library projects.
- Produces: `RS0030` on the symbols of §6.2; the table *The repository gate* in the verification
  log, which every later task appends to.

- [ ] **Step 1: Create the log table**

In `docs/ANALYZER-CONFIG.md`, under `## Verification log` and after its existing table, add:

```markdown
### The repository gate

Measured in this repository on the macOS host (osx-arm64, SDK 11.0.100), except rows that name CI.
A planted violation was made in the worktree, observed and discarded.

| Claim | How | Result |
|---|---|---|
```

- [ ] **Step 2: Write the failing probe for `Jmap.Core`**

A project that fails hides the projects that depend on it, so the two assemblies are probed one
after the other. `src/Jmap.Core/Probe.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

using System.Diagnostics.CodeAnalysis;

namespace Jmap.Core;

/// <summary>Probe.</summary>
[SuppressMessage("Design", "CA1000", Justification = "probe")]
public static class Probe
{
    /// <summary>Probe.</summary>
    [UnconditionalSuppressMessage("Trimming", "IL2026", Justification = "probe")]
    public static Task Wait() => Task.CompletedTask;

    /// <summary>Probe.</summary>
    public static string Verb() => System.Net.Http.HttpMethod.Get.Method;

    /// <summary>Probe.</summary>
    public static System.IO.Stream Empty() => System.IO.Stream.Null;

    /// <summary>Probe.</summary>
    public static string Line() => Environment.NewLine;
}
```

- [ ] **Step 3: Run it before the bans exist**

Run: `mise exec -- dotnet build src/Jmap.Core/Jmap.Core.csproj -c Release --no-restore 2>&1 | grep -oE 'Probe.cs\([0-9,]+\): error (RS0030|S1309)[^[]*' | sort -u`
Expected: one line, `S1309` on the `[SuppressMessage]` line. Nothing reports `Task`,
`System.Net`, `System.IO`, `Environment` or `[UnconditionalSuppressMessage]`. Log the row "which
rule reports `[SuppressMessage]` before the ban".

- [ ] **Step 4: Add the bans**

Append to the common `BannedSymbols.txt`:

```text
T:System.Diagnostics.CodeAnalysis.SuppressMessageAttribute;A rule is never silenced in source; reshape the code or ask the developer.
T:System.Diagnostics.CodeAnalysis.UnconditionalSuppressMessageAttribute;A rule is never silenced in source; reshape the code or ask the developer.
```

`src/Jmap.Core/BannedSymbols.txt` and `src/Jmap.Mail/BannedSymbols.txt`, identical:

```text
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

N:System.Threading.Tasks;Layers 1 to 3 have no effects; only Jmap.Client is asynchronous.
N:System.Net;Layers 1 to 3 have no effects; only Jmap.Client touches the network.
N:System.IO;Layers 1 to 3 have no effects; only Jmap.Client performs I/O.
T:System.Environment;Layers 1 to 3 have no effects; nothing here reads the environment.
```

`src/Jmap.Client/BannedSymbols.txt`:

```text
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

N:System.Text.Json;Nothing above Codec speaks JSON; Exchange passes bytes.
```

In `Directory.Build.targets`, the `ItemGroup` becomes:

```xml
  <ItemGroup>
    <AdditionalFiles Include="$(MSBuildThisFileDirectory)BannedSymbols.txt" />
    <!-- A project's own list, when it has one, applies beside the common one. -->
    <AdditionalFiles Include="$(MSBuildProjectDirectory)/BannedSymbols.txt"
                     Condition="Exists('$(MSBuildProjectDirectory)/BannedSymbols.txt')" />
  </ItemGroup>
```

- [ ] **Step 5: Run the Core probe again**

Run: the command of Step 3.
Expected: `RS0030` naming `SuppressMessageAttribute`, `UnconditionalSuppressMessageAttribute`,
`System.Threading.Tasks`, `System.Net` (on `System.Net.Http.HttpMethod`: a nested namespace),
`System.IO` and `Environment`; and `S1309` as before. Log one row for the two suppression
attributes, one for the assembly's own list, and one for "a namespace-wide entry reaches nested
namespaces".

- [ ] **Step 6: Probe a banned type that appears only in a signature (Review Focus 1)**

Delete `src/Jmap.Core/Probe.cs` and create `src/Jmap.Core/IProbe.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

namespace Jmap.Core;

/// <summary>Probe.</summary>
public interface IProbe
{
    /// <summary>Probe.</summary>
    /// <param name="stream">Probe.</param>
    /// <param name="cancellationToken">Probe.</param>
    Task RunAsync(Stream stream, CancellationToken cancellationToken);

    /// <summary>Probe.</summary>
    System.Net.IPAddress? Address { get; }
}
```

Run: `mise exec -- dotnet build src/Jmap.Core/Jmap.Core.csproj -c Release --no-restore 2>&1 | grep -c RS0030`
Expected: `0`. The analyzer reports uses in executable code and attributes, not a type named only
in a declaration. Log the row, and add this row to the *Not enforced* table:

```markdown
| A banned type named only in a signature | BannedApiAnalyzers reports a banned symbol where code uses it or an attribute applies it. A return type, parameter type or property type that is never used in a body is not reported: `Task RunAsync(Stream stream, …)` on an interface in `Jmap.Core` builds. The in-repo analyzer of stage 5 closes this. |
```

Discard: `rm src/Jmap.Core/IProbe.cs`.

- [ ] **Step 7: Probe `Jmap.Client`**

`src/Jmap.Client/Probe.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

using System.Text.Json;

namespace Jmap.Client;

/// <summary>Probe.</summary>
public static class Probe
{
    /// <summary>Probe.</summary>
    /// <param name="element">Probe.</param>
    public static JsonValueKind Kind(JsonElement element) => element.ValueKind;

    /// <summary>Probe.</summary>
    public static DateTime Now() => DateTime.UtcNow;
}
```

Run: `mise exec -- dotnet build src/Jmap.Client/Jmap.Client.csproj -c Release --no-restore 2>&1 | grep -oE 'Probe.cs\([0-9,]+\): error RS0030[^[]*' | sort -u`
Expected: `RS0030` naming `System.Text.Json` (the assembly's own list) and `DateTime.UtcNow` (the
common list). Log both rows.

Discard: `rm src/Jmap.Client/Probe.cs`. Then check the build is clean:

```bash
mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 \
  | grep -E ' error |Build succeeded' | sort -u
git status --short
```

Expected: `Build succeeded.`, with only this task's files in the status.

- [ ] **Step 8: Commit**

```bash
git add BannedSymbols.txt Directory.Build.targets src/Jmap.Core/BannedSymbols.txt \
  src/Jmap.Mail/BannedSymbols.txt src/Jmap.Client/BannedSymbols.txt docs/ANALYZER-CONFIG.md
git commit   # subject: "build: ban suppression attributes and each layer's forbidden APIs"
```

---

### Task 4: The reference guards

**Files:**
- Modify: `Directory.Build.targets`, `docs/ANALYZER-CONFIG.md`
- Probes (never committed): edits to `src/Jmap.Mail/Jmap.Mail.csproj` and
  `src/Jmap.Core/Jmap.Core.csproj`, a project `src/Jmap.Probe/`, and regenerated lock files

**Interfaces:**
- Consumes: Task 3's `Directory.Build.targets`.
- Produces: build errors `LAYER001` and `DEPEND001`; the property `IsShippedProject` (`true` for a
  project under `src/`); the layer table (`AllowedProjectReferences`).

- [ ] **Step 1: Plant the layer violation and see the build accept it**

In `src/Jmap.Mail/Jmap.Mail.csproj`, add beside the existing reference:
`<ProjectReference Include="../Jmap.Client/Jmap.Client.csproj" />`

Run: `mise exec -- dotnet restore Jmap.slnx --locked-mode 2>&1 | grep -c NU1004; mise exec -- dotnet restore Jmap.slnx --force-evaluate >/dev/null && mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 | grep -E ' error |Build succeeded' | sort -u`
Expected: a count above 0 (a locked restore already rejects the new reference); then, with the
lock files regenerated, `Build succeeded.`: nothing in the build stops the reference.

- [ ] **Step 2: Write the guards**

`Directory.Build.targets` becomes, in full:

```xml
<!-- SPDX-License-Identifier: MPL-2.0 -->
<!-- Copyright (c) 2026 Aryan Ameri -->
<Project>
  <ItemGroup>
    <AdditionalFiles Include="$(MSBuildThisFileDirectory)BannedSymbols.txt" />
    <!-- A project's own list, when it has one, applies beside the common one. -->
    <AdditionalFiles Include="$(MSBuildProjectDirectory)/BannedSymbols.txt"
                     Condition="Exists('$(MSBuildProjectDirectory)/BannedSymbols.txt')" />
  </ItemGroup>

  <!-- A shipped project is one under src/. The project references each may hold are declared here,
       outside the project files, so that a project cannot grant itself one. A shipped project that
       is not named here may reference nothing. -->
  <PropertyGroup>
    <IsShippedProject Condition="$([MSBuild]::MakeRelative('$(MSBuildThisFileDirectory)', '$(MSBuildProjectDirectory)').Replace('\', '/').StartsWith('src/'))">true</IsShippedProject>
    <AllowedProjectReferences Condition="'$(MSBuildProjectName)' == 'Jmap.Mail'">Jmap.Core</AllowedProjectReferences>
    <AllowedProjectReferences Condition="'$(MSBuildProjectName)' == 'Jmap.Client'">Jmap.Core</AllowedProjectReferences>
  </PropertyGroup>

  <Import Project="$(MSBuildThisFileDirectory)Nullable.Guard.targets" />

  <!-- Project references cannot form a cycle, but nothing else stops Jmap.Mail from referencing
       Jmap.Client. -->
  <Target Name="GuardLayerDirection" BeforeTargets="CoreCompile" Condition="'$(IsShippedProject)' == 'true'">
    <ItemGroup>
      <_ForbiddenProjectReference Include="@(ProjectReference)"
                                  Condition="!$([System.String]::Copy(';$(AllowedProjectReferences);').Contains(';%(ProjectReference.Filename);'))" />
    </ItemGroup>

    <Error Condition="'@(_ForbiddenProjectReference)' != ''"
           Code="LAYER001"
           File="$(MSBuildProjectFullPath)"
           Text="$(MSBuildProjectName) references %(_ForbiddenProjectReference.Filename), which the layer table in Directory.Build.targets does not allow." />
  </Target>

  <!-- A package reference without PrivateAssets=all becomes a dependency of every consumer. -->
  <Target Name="GuardRuntimeDependencies" BeforeTargets="CoreCompile" Condition="'$(IsShippedProject)' == 'true'">
    <ItemGroup>
      <_InheritedPackageReference Include="@(PackageReference)"
                                  Condition="'%(PackageReference.PrivateAssets)' != 'all'" />
    </ItemGroup>

    <Error Condition="'@(_InheritedPackageReference)' != ''"
           Code="DEPEND001"
           File="$(MSBuildProjectFullPath)"
           Text="$(MSBuildProjectName) references the package %(_InheritedPackageReference.Identity) without PrivateAssets=&quot;all&quot;; a shipped assembly has no runtime dependencies." />
  </Target>
</Project>
```

- [ ] **Step 3: See the layer guard fail the planted reference**

Run: `mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 | grep -oE 'error [A-Z]+[0-9]+: [^[]*' | sort -u`
Expected: `error LAYER001: Jmap.Mail references Jmap.Client, which the layer table in
Directory.Build.targets does not allow.`

Discard: `git checkout -- src tests`. Log the row, noting that `restore` reports `NU1004` first.

- [ ] **Step 4: Plant a runtime dependency**

In `src/Jmap.Core/Jmap.Core.csproj`, remove ` PrivateAssets="all"` from the PublicApiAnalyzers
reference.

Run: `mise exec -- dotnet restore Jmap.slnx --force-evaluate >/dev/null && mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 | grep -oE 'error [A-Z]+[0-9]+: [^[]*' | sort -u`
Expected: `error DEPEND001: Jmap.Core references the package
Microsoft.CodeAnalysis.PublicApiAnalyzers without PrivateAssets="all"; a shipped assembly has no
runtime dependencies.`

Discard: `git checkout -- src tests`. Log the row.

- [ ] **Step 5: Probe a shipped project the table does not name (Review Focus 2)**

Create `src/Jmap.Probe/Jmap.Probe.csproj`: the header, then a `Microsoft.NET.Sdk` project whose
only content is a `ProjectReference` to `../Jmap.Core/Jmap.Core.csproj`.

Run: `mise exec -- dotnet build src/Jmap.Probe/Jmap.Probe.csproj -c Release 2>&1 | grep -oE 'error [A-Z]+[0-9]+: [^[]*' | sort -u`
Expected: `error LAYER001: Jmap.Probe references Jmap.Core, …`.

Discard: `rm -rf src/Jmap.Probe`. Log the row.

- [ ] **Step 6: Check `PrivateAssets` is compared without case**

In `src/Jmap.Core/Jmap.Core.csproj`, change `PrivateAssets="all"` to `PrivateAssets="All"`.

Run: `mise exec -- dotnet restore Jmap.slnx --locked-mode 2>&1 | grep -c error; mise exec -- dotnet build Jmap.slnx -c Release --no-restore 2>&1 | grep -E ' error |Build succeeded' | sort -u`
Expected: `0`, then `Build succeeded.`

Discard: `git checkout -- src`. Then run the same two commands again and expect the same result;
`git status --short` lists only `Directory.Build.targets` and `docs/ANALYZER-CONFIG.md`.

- [ ] **Step 7: Commit**

```bash
git add Directory.Build.targets docs/ANALYZER-CONFIG.md
git commit   # subject: "build: fail on a reference that crosses a layer or adds a dependency"
```

---

### Task 5: Licence headers, `REUSE.toml` and the RFC texts

**Files:**
- Modify: `REUSE.toml`, `docs/ANALYZER-CONFIG.md`
- Create: `docs/rfcs/` (60 files), `LICENSES/LicenseRef-IETF-Trust.txt`
- Probe (never committed): the header removed from `tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`;
  a comment line in `src/Jmap.Core/PublicAPI.Unshipped.txt`

**Interfaces:**
- Consumes: every file Tasks 1 to 4 created, each already carrying its header.
- Produces: `reuse lint` failing on any comment-capable file without a header.

- [ ] **Step 1: Plant a project file without the header and see `reuse lint` accept it**

Delete the two header lines of `tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`.

Run: `mise exec -- reuse lint | tail -1`
Expected: the line starting `Congratulations!`: the globs of `REUSE.toml` still cover the file.

- [ ] **Step 2: Rewrite `REUSE.toml`**

Keep its two header lines and `version = 1`. Replace every annotation with these four, in this
order:

```toml
# =============================================================================
# Code that cannot hold a comment (MPL-2.0). Every other code file carries its
# own header, so a file without one fails `reuse lint`.
# =============================================================================

[[annotations]]
path = [
  "global.json",
  "**/packages.lock.json",
  ".claude/settings.json",
  "**/PublicAPI.Shipped.txt",
  "**/PublicAPI.Unshipped.txt",
]
SPDX-FileCopyrightText = "2026 Aryan Ameri <github@aryan.ameri.coffee>"
SPDX-License-Identifier = "MPL-2.0"

# =============================================================================
# Documentation (CC-BY-4.0). The annotation overrides what a document contains,
# because documents quote the code header.
# =============================================================================

[[annotations]]
path = ["**/*.md"]
precedence = "override"
SPDX-FileCopyrightText = "2026 Aryan Ameri <github@aryan.ameri.coffee>"
SPDX-License-Identifier = "CC-BY-4.0"

# =============================================================================
# AI-generated documents (CC0-1.0): after Documentation, to take precedence.
# They carry no inline headers.
# =============================================================================

[[annotations]]
path = ["docs/superpowers/**"]
precedence = "override"
SPDX-FileCopyrightText = "2026 Aryan Ameri <github@aryan.ameri.coffee>"
SPDX-License-Identifier = "CC0-1.0"

# =============================================================================
# RFC texts (IETF Trust), unchanged
# =============================================================================

[[annotations]]
path = ["docs/rfcs/**"]
precedence = "override"
SPDX-FileCopyrightText = "IETF Trust and the persons identified as authors of the code"
SPDX-License-Identifier = "LicenseRef-IETF-Trust"
```

- [ ] **Step 3: See `reuse lint` fail, then restore the header**

Run: `mise exec -- reuse lint | grep -A3 'MISSING COPYRIGHT'`
Expected: `tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj` listed, and no other file.

Discard: `git checkout -- tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`. Log the row.

- [ ] **Step 4: Copy the RFC texts and their licence**

```bash
mkdir -p docs/rfcs
cp ~/projects/jmap-client/docs/rfcs/*.txt docs/rfcs/
cp ~/projects/jmap-client/LICENSES/LicenseRef-IETF-Trust.txt LICENSES/
ls docs/rfcs | wc -l
diff -rq ~/projects/jmap-client/docs/rfcs docs/rfcs && echo identical
mise exec -- reuse lint | tail -1
```

Expected: `60`; `identical`; the line starting `Congratulations!`.

Run: `mise exec -- reuse spdx | grep -A6 -E 'FileName: \./(AGENTS\.md|docs/superpowers/plans/2026-12-05-stage-01-foundation\.md)$' | grep LicenseInfoInFile`
Expected: `CC-BY-4.0` for `AGENTS.md` and `CC0-1.0` for this plan, although the plan quotes the
code header.

- [ ] **Step 5: Audit the headers**

Run after `git add -A` (it lists tracked files only):

```bash
git ls-files | while read -r file; do
  [[ -L "${file}" ]] && continue
  head -5 "${file}" | grep -q 'SPDX-License-Identifier' || echo "${file}"
done | grep -vE '^(LICENSES/|docs/rfcs/|docs/superpowers/)|\.md$|(^|/)packages\.lock\.json$|(^|/)PublicAPI\.(Shipped|Unshipped)\.txt$'
```

Expected: exactly `.claude/settings.json` and `global.json`.

- [ ] **Step 6: Measure comment lines in the API lock and the banned lists**

In `src/Jmap.Core/PublicAPI.Unshipped.txt`, add `; probe` as line 2.

Run: `mise exec -- dotnet build src/Jmap.Core/Jmap.Core.csproj -c Release --no-restore 2>&1 | grep -oE 'error RS[0-9]+' | sort -u`
Expected: `error RS0025` (the line is read as a symbol). Discard with
`git checkout -- src/Jmap.Core/PublicAPI.Unshipped.txt`. Log two rows: the API lock rejects a
comment line; `BannedSymbols.txt` accepts `//` lines (the four lists carry the header and Task 3's
bans fire).

- [ ] **Step 7: Commit**

```bash
git add REUSE.toml LICENSES/LicenseRef-IETF-Trust.txt docs/rfcs docs/ANALYZER-CONFIG.md
git status --short   # empty
git commit   # subject: "licence: require a header on every code file and add the RFC texts"
```

---

### Task 6: The `justfile`

**Files:**
- Modify: `mise.toml`, `docs/ANALYZER-CONFIG.md`
- Create: `justfile`
- Probes (never committed): `global.json` edited; a branch `probe-secret`; a shallow clone outside
  the repository; a misformatted `src/Jmap.Core/Placeholder.cs`

**Interfaces:**
- Consumes: `Jmap.slnx`, the seven projects, `artifacts/aot/` (ignored), `REUSE.toml`.
- Produces: the recipes `reuse`, `workflows`, `secrets`, `versions`, `mirror`, `restore`, `build`,
  `test`, `aot-smoke`, `aot-test`, `ci`, `fmt`; the private lists `_checks` and `_gate`, which
  `mirror` and Task 7's workflow are held to. `workflows`, `mirror` and `ci` need Task 7's files
  and are first run there.

- [ ] **Step 1: Pin the remaining tools in `mise.toml`**

Add under `[tools]`, after the licence tooling:

```toml
# -- Recipes ----------------------------------------------------------------
"aqua:casey/just" = "1.59.0"
# jq reads global.json and just's own recipe list in the consistency checks.
"aqua:jqlang/jq" = "1.8.2"

# -- Workflow and history checks --------------------------------------------
"aqua:rhysd/actionlint" = "1.7.12"
"aqua:zizmorcore/zizmor" = "1.33.1"
"aqua:suzuki-shunsuke/pinact" = "5.0.2"
"aqua:betterleaks/betterleaks" = "1.10.1"
```

Run: `mise install && mise exec -- just --version`
Expected: `just 1.59.0`.

- [ ] **Step 2: Write the `justfile`**

```just
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Aryan Ameri

# Every recipe runs under mise, so its tools are the ones mise.toml pins, whatever else the
# caller's PATH holds.

set shell := ["mise", "exec", "--", "bash", "-euo", "pipefail", "-c"]

just := quote(just_executable()) + " --justfile " + quote(justfile())
solution := "Jmap.slnx"
workflow := ".github/workflows/ci.yml"

# Native executables are published here; .gitignore covers it
aot := "artifacts/aot"

# List the recipes
default:
    @{{ just }} --list

# ── Repository checks: CI runs these once, on Linux ──────────────────

# Fail on a file with no licence or copyright information
reuse:
    reuse lint

# zizmor's online audits and pinact both read GitHub, so they take a token:
# CI's job token, or on a developer's machine the one gh holds.

# Lint and audit the workflows, and check each action is pinned to the commit its comment names
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
workflows:
    token="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
    if [[ -z "${token}" ]] && command -v gh >/dev/null; then
      token="$(gh auth token)"
    fi
    if [[ -z "${token}" ]]; then
      echo "workflows: set GH_TOKEN; zizmor's online audits and pinact need a GitHub token" >&2
      exit 1
    fi
    export GH_TOKEN="${token}" GITHUB_TOKEN="${token}"
    actionlint
    zizmor --persona=auditor --no-config --no-ignores --strict-collection .
    pinact run --check --verify-comment

# A shallow clone holds too little history to scan, so the recipe refuses one. docs/rfcs is left
# out, by the developer's decision of 2026-12-05: the RFC texts print example tokens and keys.
# --ignore-gitleaks-allow reports a secret whatever comment sits beside it.

# Fail on a secret anywhere in the history of every ref
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
secrets:
    if [[ "$(git rev-parse --is-shallow-repository)" != false ]]; then
      echo "secrets: this is a shallow clone; the scan needs the whole history" >&2
      exit 1
    fi
    betterleaks git --ignore-gitleaks-allow --redact --verbose --no-color --no-banner \
      --log-opts="--all -- . :(exclude)docs/rfcs" .

# Fail unless global.json names the SDK mise.toml pins
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
versions:
    pinned="$(sed -n 's/^dotnet = "\(.*\)"$/\1/p' mise.toml)"
    sdk="$(jq -r '.sdk.version' global.json)"
    if [[ -z "${pinned}" || "${pinned}" != "${sdk}" ]]; then
      echo "versions: mise.toml pins dotnet '${pinned}' and global.json names '${sdk}'" >&2
      exit 1
    fi

# Fail unless the workflow runs every recipe of `ci` as a step of the right job
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
mirror:
    status=0
    # mirrored JOB LIST: each recipe the private recipe LIST depends on is a step of JOB
    mirrored() {
      local job="$1" list="$2" recipe recipes
      recipes="$({{ just }} --dump --dump-format json \
        | jq -r --arg list "${list}" '.recipes[$list].dependencies[].recipe')"
      for recipe in ${recipes}; do
        if ! awk -v job="  ${job}:" -v step="        run: just ${recipe}" '
            /^  [A-Za-z0-9_-]+:$/ { inside = ($0 == job) }
            inside && $0 == step { found = 1 }
            END { exit !found }' {{ quote(workflow) }}; then
          echo "mirror: {{ workflow }}: the job ${job} has no step 'run: just ${recipe}'" >&2
          status=1
        fi
      done
    }
    mirrored checks _checks
    mirrored dotnet _gate
    exit "${status}"

# ── .NET gate: CI runs these on each of the six platforms ────────────

# Restore the solution exactly as the lock files record it
restore:
    dotnet restore {{ solution }} --locked-mode

# Build the solution; a warning is an error
build:
    dotnet build {{ solution }} --configuration Release --no-restore

# Run the test projects on the JIT
test:
    dotnet test --solution {{ solution }} --configuration Release --no-build

# A publish names no platform, so it compiles for the machine it runs on.

# Publish the smoke app with the AOT compiler and run it
aot-smoke:
    dotnet publish tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj --configuration Release --no-restore --output {{ aot }}/Jmap.AotSmoke
    {{ aot }}/Jmap.AotSmoke/Jmap.AotSmoke

# Publish each test project as a native executable and run it
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
aot-test:
    for project in Jmap.Core.Tests Jmap.Mail.Tests Jmap.Client.Tests; do
      dotnet publish "tests/${project}/${project}.csproj" --configuration Release --no-restore --output "{{ aot }}/${project}"
      "{{ aot }}/${project}/${project}"
    done

# ── Everything ───────────────────────────────────────────────────────

# Run every check, then fail if one of them changed the worktree
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
ci:
    # The worktree may be dirty before the checks run, so its state is compared, not required
    # clean: the status, the diff, and a hash of each untracked file.
    state() {
      git status --porcelain=v1 --untracked-files=all
      git diff
      git ls-files --others --exclude-standard -z | while IFS= read -r -d '' path; do
        if [[ -f "${path}" && ! -L "${path}" ]]; then
          git hash-object -- "${path}"
        fi
      done
    }
    before="$(state | git hash-object --stdin)"
    {{ just }} _checks _gate
    after="$(state | git hash-object --stdin)"
    if [[ "${before}" != "${after}" ]]; then
      echo "ci: a check changed the worktree:" >&2
      git status --short >&2
      exit 1
    fi

[private]
_checks: reuse workflows secrets versions mirror

[private]
_gate: restore build test aot-smoke aot-test

# ── Outside the gate ─────────────────────────────────────────────────

# With its check switched off, CSharpier's build step rewrites each file it would have reported.

# Format every C# file with CSharpier
fmt:
    dotnet build {{ solution }} --configuration Release --no-restore -p:CSharpier_Check=false
```

Run: `mise exec -- just --list`
Expected: twelve recipes and `default`, each with its comment; `_checks` and `_gate` not listed.

- [ ] **Step 3: Run the .NET gate and `reuse`**

Run: `mise exec -- just reuse restore build test aot-smoke aot-test; echo "exit $?"`
Expected: `exit 0`; three tests on the JIT; the smoke app runs; one test in each native run.

- [ ] **Step 4: Probe `versions`**

Run: `mise exec -- just versions; echo "exit $?"` Expected: `exit 0`.
In `global.json`, change the SDK version to `11.0.101`, and run it again.
Expected: `versions: mise.toml pins dotnet '11.0.100' and global.json names '11.0.101'`, exit 1.
Discard: `git checkout -- global.json`. Log the row.

- [ ] **Step 5: Probe `secrets` with a fabricated credential**

```bash
mise exec -- just secrets; echo "exit $?"          # expected: no leaks found, exit 0
git switch -c probe-secret
python3 -c "import random, string; random.seed(7); print('github_token = \"ghp_' + ''.join(random.choice(string.ascii_letters + string.digits) for _ in range(36)) + '\"')" > probe.txt
git add probe.txt && git commit -m "probe: fabricated credential"
git switch stage-01-foundation
mise exec -- just secrets; echo "exit $?"          # expected: github-pat in probe.txt, exit 1
git branch -D probe-secret
mise exec -- just secrets; echo "exit $?"          # expected: no leaks found, exit 0
```

The scan reads every ref, so it finds the token from another branch. The branch is local and is
deleted here; it is never pushed. Log the row.

- [ ] **Step 6: Probe `fmt` and CSharpier's check**

In `src/Jmap.Core/Placeholder.cs`, break the property over two lines with extra spaces:
`public static string AssemblyName     =>` and, on the next line, ` "Jmap.Core";`.

Run: `mise exec -- just build 2>&1 | grep -oE 'Placeholder.cs : error : .*' | cut -c1-60; mise exec -- just fmt >/dev/null && git status --short src`
Expected: `Placeholder.cs : error : Was not formatted.`; after `fmt`, no change is listed under
`src`: the file is back as committed. Log the row "a C# file laid out differently from CSharpier's
output".

- [ ] **Step 7: Commit**

```bash
git add mise.toml justfile docs/ANALYZER-CONFIG.md
git commit   # subject: "ci: add the justfile that holds every check"
```

The body notes that `workflows`, `mirror` and `ci` need the workflow, which the next commit adds.

- [ ] **Step 8: Probe `secrets` in a shallow clone (Review Focus 3)**

The clone needs the committed `justfile`, so this follows the commit:

```bash
work="$(mktemp -d)"
git clone --depth 1 "file://${PWD}" "${work}/shallow"
(cd "${work}/shallow" && mise trust && mise exec -- just secrets; echo "exit $?")
rm -rf "${work}"
```

Expected: `secrets: this is a shallow clone; the scan needs the whole history`, exit 1. Log the
row and fold it into the commit of Step 7 (`git commit --amend --no-edit`).

---

### Task 7: The CI workflow

**Files:**
- Create: `.github/workflows/ci.yml`, `.github/actionlint.yaml`
- Modify: `docs/ANALYZER-CONFIG.md`
- Probes (never committed): edits to `ci.yml` and `justfile`; an untracked file

**Interfaces:**
- Consumes: the recipes of Task 6 and the lists `_checks` and `_gate`.
- Produces: the jobs `checks`, `dotnet` (six runners) and `required`; `just ci` passing on the
  host.

- [ ] **Step 1: Write `.github/actionlint.yaml`**

```yaml
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Aryan Ameri

# actionlint 1.7.12's built-in runner list predates ubuntu-26.04, which is a GitHub-hosted
# runner, not a self-hosted one. These two labels are all this file may hold: the developer
# granted this one case on 2026-12-05.
self-hosted-runner:
  labels:
    - ubuntu-26.04
    - ubuntu-26.04-arm
```

- [ ] **Step 2: Write `.github/workflows/ci.yml`**

Each `mise-sha256` is the SHA-256 of the `mise` binary inside the v2026.12.1 release archive for
that platform (`mise/bin/mise`, or `mise/bin/mise.exe`), computed from archives that matched the
release's `SHASUMS256.txt`.

```yaml
# SPDX-License-Identifier: MPL-2.0
# Copyright (c) 2026 Aryan Ameri

name: CI

# No path filters: `required` must report on every change. A stage's branch is pushed only as its
# pull request, so these two triggers cover every push without running one twice.
on:
  pull_request:
  push:
    branches: [main]

# A newer push to a pull request supersedes its run; each commit on main keeps its own.
concurrency:
  group: ci-${{ github.event_name == 'pull_request' && github.ref || github.sha }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

permissions: {}

defaults:
  run:
    shell: bash

# `just mirror` requires every recipe of `just ci` to be a step here: the repository checks in
# `checks`, the .NET gate in `dotnet`.
jobs:
  checks:
    name: checks
    runs-on: ubuntu-26.04
    timeout-minutes: 15
    permissions:
      contents: read # check out the repository
    steps:
      - name: Check out the whole history
        uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          fetch-depth: 0
          persist-credentials: false

      - name: Install the tools mise.toml pins
        uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          version: 2026.12.1
          sha256: 54d8ad3a649752eebefb30d4e9bc6febc9f158fc6f472ff51a38e6a777c3a610

      - name: Check licence and copyright information
        run: just reuse

      - name: Lint and audit the workflows
        env:
          GH_TOKEN: ${{ github.token }}
        run: just workflows

      - name: Scan the history for secrets
        run: just secrets

      - name: Check global.json names the SDK mise.toml pins
        run: just versions

      - name: Check this workflow runs every recipe of just ci
        run: just mirror

      - name: Check the recipes left the worktree unchanged
        run: git diff --exit-code && test -z "$(git status --porcelain --untracked-files=all)"

  dotnet:
    name: dotnet (${{ matrix.platform }})
    runs-on: ${{ matrix.runner }}
    timeout-minutes: 30
    permissions:
      contents: read # check out the repository
    strategy:
      # One platform failing does not cancel the others, so a failure shows which it affects.
      fail-fast: false
      matrix:
        include:
          - platform: linux-x64
            runner: ubuntu-26.04
            mise-sha256: 54d8ad3a649752eebefb30d4e9bc6febc9f158fc6f472ff51a38e6a777c3a610
          - platform: linux-arm64
            runner: ubuntu-26.04-arm
            mise-sha256: a82a02048e4802535fa703a2d197885f64a840c97bb5592ca81a1a020a9e864f
          - platform: win-x64
            runner: windows-2025
            mise-sha256: c2827fe3958e945835c239ba2175c47281afec995c9c396c62580c575d86ac38
          - platform: win-arm64
            runner: windows-11-arm
            mise-sha256: cc707891ee46f3a2d8cd1b349ac48018c777290e27714456db07cf8abb78bb45
          - platform: osx-x64
            runner: macos-26-intel
            mise-sha256: 4f78396de8ec510ea63bddda771071fe33a09d126363256930ab7c7c1f4c634c
          - platform: osx-arm64
            runner: macos-26
            mise-sha256: 02d17fa1533dab5ecc6d81f61542c25a5a48185d7ac1f8d82e8a9be2334b8f05
    env:
      # Only dotnet and just are installed here; the recipes' `mise exec` must not fetch the rest.
      MISE_AUTO_INSTALL: "false"
    steps:
      - name: Check out the repository
        uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false

      - name: Install dotnet and just as mise.toml pins them
        uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          version: 2026.12.1
          sha256: ${{ matrix.mise-sha256 }}
          install_args: dotnet aqua:casey/just

      - name: Restore in locked mode
        run: just restore

      - name: Report the size of the package cache
        run: du -sh ~/.nuget/packages

      - name: Build
        run: just build

      - name: Test on the JIT
        run: just test

      - name: Publish and run the AOT smoke app
        run: just aot-smoke

      - name: Publish and run the tests as native executables
        run: just aot-test

      - name: Check the recipes left the worktree unchanged
        run: git diff --exit-code && test -z "$(git status --porcelain --untracked-files=all)"

  # The one check a branch rule needs to name, so the job list can change without touching the
  # rule. GitHub counts a skipped required check as passing, so this always runs and treats a
  # skipped or cancelled job as a failure.
  required:
    name: required
    needs: [checks, dotnet]
    if: always()
    runs-on: ubuntu-26.04
    timeout-minutes: 5
    permissions: {}
    steps:
      - name: Fail unless every needed job succeeded
        env:
          RESULTS: ${{ join(needs.*.result, ' ') }}
        run: |
          for result in ${RESULTS}; do
            if [[ "${result}" != success ]]; then
              echo "a required job ended ${result}" >&2
              exit 1
            fi
          done
```

- [ ] **Step 3: Run `workflows` and `mirror`**

Run: `mise exec -- just workflows mirror; echo "exit $?"`
Expected: `actionlint` prints nothing; zizmor prints `No findings to report.`; pinact prints
nothing; `exit 0`. A zizmor or actionlint finding is fixed in the workflow. One that cannot be
fixed there is reported to the developer, not ignored.

- [ ] **Step 4: Probe `workflows` with an action referenced by tag**

In `ci.yml`, change the first `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1`
to `actions/checkout@v7`.

Run: `mise exec -- just workflows; echo "exit $?"`
Expected: exit 1, with a finding that names the unpinned action. Discard with
`git checkout -- .github/workflows/ci.yml`. Log the row with the tool that reported it.

- [ ] **Step 5: Probe `mirror`, twice (Review Focus 5)**

First, in the `justfile`, append ` fmt` to the `_gate` line.
Run: `mise exec -- just mirror; echo "exit $?"`
Expected: `mirror: .github/workflows/ci.yml: the job dotnet has no step 'run: just fmt'`, exit 1.
Discard: `git checkout -- justfile`.

Second, in `ci.yml`, move the two lines of the `Build` step (`- name: Build` and
`run: just build`) from the job `dotnet` to the end of the job `checks`.
Run: `mise exec -- just mirror; echo "exit $?"`
Expected: `… the job dotnet has no step 'run: just build'`, exit 1.
Discard: `git checkout -- .github/workflows/ci.yml`. Log both rows.

- [ ] **Step 6: Run `just ci`, clean and with an untracked file (Review Focus 4)**

Run: `time mise exec -- just ci; echo "exit $?"`
Expected: `exit 0`. Note the elapsed time for the log.

Then with an untracked file that has no header, and with one that has:

```bash
echo probe > probe-untracked.txt
mise exec -- just ci; echo "exit $?"      # expected: reuse names the file, exit 1
rm probe-untracked.txt
printf '# SPDX-License-Identifier: MPL-2.0\n# Copyright (c) 2026 Aryan Ameri\n' > probe.toml
mise exec -- just ci; echo "exit $?"      # expected: exit 0
rm probe.toml
```

An untracked file is held to the header rule. A worktree that was dirty before the checks, and
that they left alone, passes. Log both rows.

- [ ] **Step 7: Probe the worktree check**

In the `justfile`, add a second line to the `restore` recipe: `    echo "# probe" >> mise.toml`.
Run: `mise exec -- just ci; echo "exit $?"`
Expected: `ci: a check changed the worktree:` followed by the status, exit 1.
Discard: `git checkout -- justfile mise.toml`. Log the row.

- [ ] **Step 8: Commit**

```bash
git add .github docs/ANALYZER-CONFIG.md
git status --short   # empty
git commit   # subject: "ci: run the gate on six native runners"
```

---

### Task 8: The standing rules in `AGENTS.md`

**Files:**
- Modify: `AGENTS.md` (`CLAUDE.md` is a symlink to it)

**Interfaces:**
- Consumes: `just ci`, `just fmt`, the header rule, `REUSE.toml`.
- Produces: the rules every later stage's agent reads first.

- [ ] **Step 1: Insert the new sections**

Between the opening paragraph and `## Branches and pull requests`, insert:

````markdown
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
````

- [ ] **Step 2: Check and commit**

Run: `mise exec -- just reuse && awk 'length > 100' AGENTS.md | wc -l && readlink CLAUDE.md`
Expected: REUSE compliant; `0`; `AGENTS.md`.

```bash
git add AGENTS.md
git commit   # subject: "docs: add the standing rules for agents"
```

---

### Task 9: `docs/ANALYZER-CONFIG.md` rewritten in place

**Files:**
- Modify: `docs/ANALYZER-CONFIG.md`
- Delete: `docs/tools/count-analyzer-rules.cs`

**Interfaces:**
- Consumes: the repository as Tasks 1 to 8 left it; the rows already in *The repository gate*.
- Produces: the document Task 10 and Task 12 append their rows to.

The document states the configuration as it is now. A statement that no longer holds is removed,
not amended (§12). Keep the measured facts about analyzer behaviour, the exclusions and their
reasons, the rule counts and the corrections.

- [ ] **Step 1: Remove the counting program**

Run: `git rm docs/tools/count-analyzer-rules.cs`
Expected: `docs/tools/` no longer exists.

- [ ] **Step 2: Rewrite these parts**

| Part | Becomes |
| --- | --- |
| Opening and status | The configuration lives in the repository root and governs `Jmap.Core`, `Jmap.Mail` and `Jmap.Client`. The rules were first measured on a sample library on 2026-12-01; the repository was measured by stage 1 on the host, and on six platforms in CI (Task 12 fills that sentence in). No pointer to `.scratch/measure/`. |
| Decisions: Platforms | The six platforms, each proven on its own GitHub runner (the table of §7), development on the macOS host. |
| Decisions: new rows | Licence headers (`IDE0073` and REUSE); layer direction and runtime dependencies (`LAYER001`, `DEPEND001`); in-source suppression (`S1309` and the two banned attributes). |
| The files | Every file of the *File structure* table above with what it does: the three projects, the three test projects, the smoke app rooting all three, `nuget.config`, the per-assembly `BannedSymbols.txt`, the guards in `Directory.Build.targets`, `justfile`, `ci.yml`, `mise.toml`, `.gitattributes`. Lock files: one per project, seven sections each, generated on the host. |
| `Directory.Build.props` list | `RuntimeIdentifiers` names the six platforms. |
| Exclusions: `S1451` | Reason: `IDE0073` enforces the header. |
| New section: Licence headers | The two-line header; `file_header_template` and `IDE0073` for C#; REUSE for the rest; what `REUSE.toml` annotates and why (the API lock rejects a comment line). |
| New section: Banned symbols | The common list and the two it gained; each assembly's own list with the reason from §6.2; namespace-wide entries reach nested namespaces. |
| New section: Reference guards | The layer table, `LAYER001`, `DEPEND001`, what "shipped" means, and that a locked restore reports `NU1004` before either guard is reached. |
| How much of each package is on | The counts stay. They were read from each analyzer assembly's `SupportedDiagnostics` and `IsEnabledByDefault`. No program is named or linked. |
| What was confirmed working | The suppression item: `S1309` reports `#pragma warning disable` and `[SuppressMessage]`; `RS0030` reports both suppression attributes. |
| Native AOT | The two checks are `just aot-smoke` and `just aot-test`; neither names a platform. Each platform is verified on its own runner. Lock files hold six platforms and are generated on the host. The toolchain and timings per runner are left for Task 12. Remove "inside the Linux devcontainer", "Restore inside Linux only", and the emulation and container statements. |
| Pitfalls | Remove pitfall 13. Add: a lock-file mismatch (`NU1004`) hides the reference guards until the lock files are regenerated; a `#pragma` cannot hide reflection for a probe, because `S1309` fails the build first. |
| Verification log, first table | Its preface says these rows were measured on the sample library. Remove the rows that describe the Linux container, x64 emulation, the cross-architecture publish and the locked restore failing on the macOS host. The row "Rule counts per package" says how the counts were read and names no program. |
| Not verified | Remove "A native x64 machine" once Task 12 has proven it; until then leave it. |

- [ ] **Step 3: Check nothing stale remains**

Run: `grep -n -i -E 'devcontainer|count-analyzer|docs/tools|tools/|Linux only|\.scratch/measure|emulat|linux-x64;linux-arm64' docs/ANALYZER-CONFIG.md; mise exec -- just reuse | tail -1`
Expected: no line from `grep`; REUSE compliant. Then read the document top to bottom once against
the repository: every file it names exists, and every command it gives runs.

- [ ] **Step 4: Commit**

```bash
git add -A docs
git commit   # subject: "docs: describe the configuration as the repository now holds it"
```

---

### Task 10: The remaining planted violations

**Files:**
- Modify: `docs/ANALYZER-CONFIG.md` (rows only)
- Probes (never committed): as each row says

**Interfaces:**
- Consumes: `just ci` and every gate.
- Produces: a row in *The repository gate* for every line of the table in §13.

Tasks 3 to 7 planted and logged: the per-assembly bans, both guards, the project file without a
header, the unformatted file, the fabricated credential, `versions`, `mirror`, the action by tag
and the worktree check. This task plants the rest. For each: plant, run the command, compare with
the expectation, discard (`git checkout -- .` and remove any new file), and write the row.

- [ ] **Step 1: Plant each violation in turn**

| Plant | Command | Expect |
| --- | --- | --- |
| In `src/Jmap.Core/Placeholder.cs`, a documented member `public static bool Same(string left, string right) => left == right;` | `just build` | `MA0006` |
| In `src/Jmap.Client/Placeholder.cs`, a documented member `public static DateTime Now() => DateTime.UtcNow;` | `just build` | `RS0030` naming `DateTime.UtcNow` |
| `[System.Diagnostics.CodeAnalysis.SuppressMessage("Design", "CA1000", Justification = "probe")]` on `Jmap.Core.Placeholder` | `just build` | `RS0030` and `S1309` |
| `#pragma warning disable CA1000` as the first line under the header of `src/Jmap.Core/Placeholder.cs` | `just build` | `S1309` |
| `#nullable disable` in the same place | `just build` | `NULL001` |
| The two header lines removed from `src/Jmap.Mail/Placeholder.cs` | `just build` | `IDE0073` |
| A documented member `public static int Answer => 0;` added to `Jmap.Core.Placeholder` and not entered in the API lock | `just build` | `RS0016` |
| In `Directory.Packages.props`, TUnit's version changed to another published version, lock files untouched | `just restore` | `NU1004` |
| The hidden reflection of Step 2 | `just build`, then `just aot-smoke` | the build passes; the publish fails with `IL2026` and `IL3050` |
| In `tests/Jmap.Core.Tests/PlaceholderTests.cs`, `IsEqualTo(Placeholder.AssemblyName)` changed to `IsEqualTo("wrong")` | `just build test`, then `just aot-test` | both fail, one failed test each |

Run each command as `mise exec -- just …`. An expectation names the rule that must appear; other
errors beside it (for example `RS0016` on a new public member) do not matter.

- [ ] **Step 2: The hidden reflection**

`#pragma` cannot hide reflection any more (`S1309`). Switch the build-time analyzers off for one
project instead: in `src/Jmap.Mail/Jmap.Mail.csproj`, set `IsAotCompatible` to `false`. Add
`src/Jmap.Mail/Probe.cs`:

```csharp
// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

using System.Text.Json;

namespace Jmap.Mail;

/// <summary>Probe.</summary>
public static class Probe
{
    /// <summary>Probe.</summary>
    /// <param name="value">Probe.</param>
    public static string Describe(object value) => JsonSerializer.Serialize(value);
}
```

Append to `src/Jmap.Mail/PublicAPI.Unshipped.txt`:

```text
Jmap.Mail.Probe
static Jmap.Mail.Probe.Describe(object! value) -> string!
```

Run: `mise exec -- just restore build test; echo "exit $?"; mise exec -- just aot-smoke 2>&1 | grep -oE '(AOT|Trim) analysis error IL[0-9]+' | sort -u`
Expected: `exit 0`; then `AOT analysis error IL3050` and `Trim analysis error IL2026`. No test
reaches the code, so only the smoke app, which roots the library, catches it.

Keep these three edits for Task 12 on a local branch, which is never pushed:

```bash
git switch -c probe-reflection
git add src/Jmap.Mail
git commit   # subject: "probe: hide reflection from the build-time analyzers"
git switch stage-01-foundation
git status --short   # empty
```

The commit carries the two trailers, because Task 12 pushes it once: its body says it is pushed
to show CI failing on all six platforms and is then dropped.

- [ ] **Step 3: Check the log is complete**

Compare *The repository gate* with the table in §13, line by line: nineteen planted violations,
each with a row. Then:

Run: `git status --short; mise exec -- just ci; echo "exit $?"`
Expected: only `docs/ANALYZER-CONFIG.md` modified; `exit 0`.

- [ ] **Step 4: Commit**

```bash
git add docs/ANALYZER-CONFIG.md
git commit   # subject: "docs: log each gate catching its planted violation"
```

---

### Task 11: Close the host side

**Files:** none changed, unless the check finds a fault.

**Interfaces:**
- Consumes: the branch as Tasks 1 to 10 left it.
- Produces: evidence 1 of §13, and a branch ready to push.

- [ ] **Step 1: Run `just ci` from a clean clone**

```bash
work="$(mktemp -d)"
git clone --branch stage-01-foundation "file://${PWD}" "${work}/clean"
(cd "${work}/clean" && mise trust && mise exec -- just ci; echo "exit $?"; git status --short)
rm -rf "${work}"
```

Expected: `exit 0`, and no output from `git status`. A failure here that does not happen in the
working repository means a file was not committed: find it, commit it, and repeat.

- [ ] **Step 2: Read the branch against the spec**

Go through §2 (goals, anti-goals), §4 (layout), §5 (the six changes and no others: compare each
promoted file with its original using `diff .scratch/measure/<file> <file>`), §12 and §13. Every
difference from the spec is either fixed or reported.

- [ ] **Step 3: Report to the developer**

Report what was built, the result of Step 1, the measurements that differed from this plan, and
that the branch is ready. Ask, through the question tool, for the word to push. Do not push.

---

### Task 12: The pull request, CI on six platforms, and the CI probe

**Starts only on the developer's word** (§16). That word covers: pushing `main`, pushing the stage
branch, opening the pull request, and the one force-push of Step 4. The merge needs its own word.

**Files:**
- Modify: `docs/ANALYZER-CONFIG.md`; `.github/workflows/ci.yml` and the `justfile` only where a
  runner requires it

**Interfaces:**
- Consumes: the local branch `probe-reflection` from Task 10.
- Produces: evidence 2 of §13, the CI answers of §14, and a pull request ready to merge.

- [ ] **Step 1: Push the base and the branch, and open the pull request**

```bash
git push origin main
git push -u origin stage-01-foundation
gh pr create --base main --head stage-01-foundation --title "Stage 1: Foundation" \
  --body "Stage 1 of the umbrella specification. SPEC: docs/superpowers/specs/2026-12-05-stage-01-foundation-design.md. PLAN: docs/superpowers/plans/2026-12-05-stage-01-foundation.md."
gh pr checks --watch
```

`main` is pushed as it stood before the stage. Expected: `checks`, six `dotnet` jobs and
`required`.

- [ ] **Step 2: Fix what a runner does differently, in the pull request**

The workflow was written from documentation, so a first run may fail. Each failure is diagnosed
from its log (`gh run view --log-failed`) and fixed by a commit on the branch, pushed to the same
pull request. These are decided in advance:

| If | Then |
| --- | --- |
| mise cannot install the SDK on a runner | That matrix entry gains `sdk: setup-dotnet` and its `install_args` drops `dotnet`. A step `uses: actions/setup-dotnet@0f4a354dd5547a28c70b7853dbd95d5b67886e73 # v6.1.0` with `global-json-file: global.json` and `if: matrix.sdk == 'setup-dotnet'` runs before the recipes (§11). |
| The `Restore in locked mode` step takes over three minutes on any runner | Add `actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9 # v6.1.0` before it, with `path: ~/.nuget/packages` and `key: nuget-${{ matrix.platform }}-${{ hashFiles('**/packages.lock.json', 'global.json') }}` (§14). Otherwise CI restores fresh. |
| A locked restore fails on a runner with `NU1004` | Stop and report: the host-generated lock files do not hold on that platform (§7). |
| A runner cannot AOT-publish and no step in the job can install its toolchain | Stop and report (§15). |
| zizmor, actionlint or pinact reports something the workflow needs | Stop and report (§15). |
| Any fix would weaken, skip or emulate a check | Stop and report. |

After every change to `ci.yml` or the `justfile`, run `mise exec -- just ci` on the host before
pushing.

- [ ] **Step 3: Show CI failing on the hidden reflection**

Once the pull request is green, and with `git status --short` empty:

```bash
git cherry-pick probe-reflection
mise exec -- just restore build test; echo "exit $?"     # expected: exit 0
git push
gh pr checks --watch
```

Expected: all six `dotnet` jobs fail at `Publish and run the AOT smoke app` with `IL2026` and
`IL3050`; `checks` passes; `required` fails. Note the run's URL.

- [ ] **Step 4: Drop the probe from the branch**

```bash
git status --short          # must be empty: the reset below discards uncommitted work
git reset --hard HEAD~1
git log -1 --format=%s      # the commit before the probe
git push --force-with-lease
```

This is the stage's only force-push, on the stage's own branch, and it removes exactly the probe
commit.

- [ ] **Step 5: Record the CI measurements**

Add a row to *The repository gate* for the probe of Step 3, with its run's URL, and one for each
CI question of §14, naming the green run (`gh run view --json url,headSha`):

| Question | Read from |
| --- | --- |
| Locked restore of the host-generated lock files on six runners | the `Restore in locked mode` step of each job |
| AOT publish and run with the toolchain each runner ships | the two AOT steps; name the compiler and linker the log shows |
| mise installs the pinned SDK and `just` | the install step; or the fallback taken |
| The recipes run under the Windows runners' bash | the two Windows jobs |
| A Windows checkout passes CSharpier's check | the `Build` step of the two Windows jobs |
| Clean restore time and size | the restore step's duration and the `du` step's output, per runner |

Fill in what Task 9 left open: the status sentence, the toolchain and timings per runner, and
remove "A native x64 machine" from *Not verified*.

- [ ] **Step 6: Commit, push, and see it green**

Commit the document (subject: `docs: record the six-platform CI measurements`), push, and watch.
Expected: `checks`, six `dotnet` jobs and `required` all pass on the final commit.

- [ ] **Step 7: Report, and merge only on the developer's word**

Report the four items of §13 with their evidence. Ask, through the question tool, whether to merge
and by which method. Do not merge before the answer. After the merge, delete the local branch
`probe-reflection` (`git branch -D probe-reflection`).

---

## Decisions this plan makes

The spec left these to the PLAN (§17). Each is the planner's call, for the developer to check.

| Topic | Decision |
| --- | --- |
| Placeholder | `public static class Placeholder` with `public static string AssemblyName`, in each assembly's root namespace |
| Build configuration | `Release` for every recipe. `test` reuses `build`'s output (`--no-build`); the publishes reuse the restore (`--no-restore`). |
| Publish directory | `artifacts/aot/<project>/`, ignored by git, so no recipe names a platform |
| Guard codes | `LAYER001` and `DEPEND001`, worded as in Task 4 |
| `versions` | reads `mise.toml` with `sed` and `global.json` with `jq` |
| `mirror` | reads the private lists `_checks` and `_gate` from `just --dump` with `jq`, and requires a step `run: just <recipe>` in the job `checks` or `dotnet` |
| GitHub token for `workflows` | `GH_TOKEN` or `GITHUB_TOKEN`; on a machine without either, the token `gh` holds; otherwise the recipe fails. It never runs without one, so it is not weaker on the host. |
| `secrets` | refuses a shallow clone |
| Triggers | `pull_request` on any branch and `push` on `main`. A stage branch is pushed only as its pull request, so every push runs once. |
| Concurrency | one group per pull request, newer runs cancel older; one group per commit on `main` |
| mise in CI | version 2026.12.1, the host's, with the binary's SHA-256 per platform |
| Tools installed in CI | everything in `mise.toml` in `checks`; `dotnet` and `just` in the platform jobs, with `MISE_AUTO_INSTALL=false` |
| Package cache in CI | none, unless a restore takes over three minutes (Task 12) |
| Hidden-reflection probe | `IsAotCompatible` set to `false` in `Jmap.Mail`, because a `#pragma` now fails the build |
