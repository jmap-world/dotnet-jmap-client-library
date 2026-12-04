# Compiler and analyzer configuration

The compiler and analyzer configuration for the C# 15 JMAP client library, measured rather than
assumed. Every claim below was observed on a build. The *Verification log* says how.

The configuration lives in the repository root and governs the three assemblies `Jmap.Core`,
`Jmap.Mail` and `Jmap.Client`, their test projects and the AOT smoke app. Those files are the
configuration; this document explains them and does not repeat them.

**Status:** the rules were first measured on a sample library of C# 15 and JMAP-shaped code on
2026-12-01. The repository was measured on the macOS host (osx-arm64) on 2026-12-05: `just ci`
passes, with locked restore, the build (0 warnings, 0 errors), the tests on the JIT, the AOT smoke
app and the native test runs. CI passed the same gate on the six native runners on 2026-12-05.

---

## Decisions

| Topic | Decision |
|---|---|
| Target | `net11.0` only. Unions and `closed` are free to use in the public API. |
| Error model | Faults throw one `JmapException` that carries a closed `JmapError`. JMAP method errors and SetErrors are unions inside the response. Single-call convenience methods throw. |
| Conflicts | **The language wins, and you grant each exclusion.** A rule that misfires on idiomatic C# 15 or a chosen API shape is excluded as narrowly as possible, never by an agent. An analyzer that crashes on idiomatic code is dropped. |
| Layout | CSharpier owns layout. `IDE0055` is off; `Roslynator.Formatting.Analyzers` is not referenced. |
| Packages | NetAnalyzers, Meziantou, Roslynator, Sonar, VS.Threading, BannedApiAnalyzers, PublicApiAnalyzers and Nullable.Extended, plus the trimming and AOT analyzers. IDisposableAnalyzers is not adopted. |
| Coverage | Every rule of every adopted package is at error, Sonar's off-by-default rules included (listed by name), apart from the exclusions below. |
| XML docs | `CS1591`, `RCS1140`, `RCS1141` and `RCS1142` on for the library: a summary, params, typeparams and thrown exceptions on every public member. Tests carry no docs. |
| Null guards | `CA1062` on. Clearing a JMAP property is a named update case, never a passed null. |
| Tests | TUnit, with internal test classes and internal test methods. |
| JMAP-specific checks | Deferred. No in-repo analyzer yet. |
| SDK pin | Exact (`rollForward: disable`). |
| Native AOT | Enforced by publishing, not just analysed. A smoke app that roots all three libraries is published with the AOT compiler, and each TUnit suite is published as a native executable and run. Each library also verifies that every dependency is AOT- and trim-compatible. |
| Platforms | `linux-x64`, `linux-arm64`, `win-x64`, `win-arm64`, `osx-x64` and `osx-arm64`, each proven on its own native GitHub runner (`ubuntu-26.04`, `ubuntu-26.04-arm`, `windows-2025`, `windows-11-arm`, `macos-26-intel`, `macos-26`). Native AOT does not cross-compile, so no machine proves another's platform. Development happens on the macOS host (`osx-arm64`). |
| Licence headers | Every code file that can hold a comment starts with the two-line MPL-2.0 header. `IDE0073` enforces it on C# files and `reuse lint` on the rest. |
| Layers and dependencies | `LAYER001` fails a project reference the layer table does not allow. `DEPEND001` fails a package reference of a shipped assembly without `PrivateAssets="all"`. |
| In-source suppression | `S1309` reports `#pragma warning disable` and `[SuppressMessage]`; `RS0030` reports both suppression attributes, which are banned. |
| Deprecations and graph drift | `CS0618` (use of an `[Obsolete]` API) and `NU1603` (a transitive package resolved above any requested version) are errors, unlike carscale's research. With an exact SDK pin and lock files, they appear only on a deliberate bump. |

## Versions

Each package is at its latest stable release as of 2026-12-01.

| Component | Version |
|---|---|
| .NET SDK | 11.0.100 (GA, 10 Nov 2026). The compiler is Roslyn 5.12.0-1.26529.118. |
| Language | C# 15 (`LangVersion 15.0`; `net11.0`'s default, pinned) |
| NetAnalyzers | in the SDK, `AnalysisLevel latest-all` |
| Meziantou.Analyzer | 3.0.344 |
| Roslynator.Analyzers | 5.0.1 |
| SonarAnalyzer.CSharp | 10.37.0.15768 |
| Microsoft.VisualStudio.Threading.Analyzers | 18.12.1 |
| Microsoft.CodeAnalysis.BannedApiAnalyzers | 5.6.0 |
| Microsoft.CodeAnalysis.PublicApiAnalyzers | 5.6.0 (the newer 5.11 is prerelease only) |
| Nullable.Extended.Analyzer | 1.19.0 |
| CSharpier.MsBuild | 1.4.2 |
| TUnit | 1.90.1 |

## The files

| File | What it does |
|---|---|
| `mise.toml` | Pins every tool: the .NET SDK, `just`, `jq`, REUSE, actionlint, zizmor, pinact and betterleaks. It is the one place a tool version is written. |
| `global.json` | Pins SDK 11.0.100 exactly (`rollForward: disable`), and selects Microsoft.Testing.Platform for `dotnet test`. `just versions` keeps it equal to `mise.toml`. |
| `nuget.config` | Clears inherited package sources and maps every package to nuget.org, so a machine's own NuGet configuration cannot change what restores. |
| `.gitattributes` | LF line endings on every platform, so a Windows checkout builds the same bytes. |
| `Directory.Build.props` | Compiler, analyzer, audit and restore settings. See below. |
| `Directory.Build.targets` | Adds the common `BannedSymbols.txt` and each project's own, holds the layer table and the two reference guards, and imports the nullable guard. |
| `Directory.Packages.props` | Central package management. Every analyzer, and CSharpier.MsBuild, is a `GlobalPackageReference`, so each project gets it with `PrivateAssets=all` and with no compile or runtime assets. PublicApiAnalyzers and TUnit are versioned here and referenced per project. |
| `.editorconfig` | `dotnet_analyzer_diagnostic.severity = error`, `roslynator_analyzers.enabled_by_default = true`, the style and naming rules, the licence header template, the exclusions (each with its reason), and 140 Sonar rules turned on by name. |
| `BannedSymbols.txt` | Bans: reading the clock directly, picking a `TimeProvider`, `Guid.NewGuid`, `Random`, constructing `HttpClient`, reading environment variables, `Console`, and the two suppression attributes. Each entry carries its reason. |
| `src/Jmap.*/BannedSymbols.txt` | Each assembly's own bans. See *Banned symbols*. |
| `Nullable.Guard.targets` | `NULL001` fails the build on `#nullable disable` or `restore`, or on `#pragma warning disable CS86xx`. |
| `Jmap.slnx` | The three libraries, their three test projects and the smoke app. |
| `src/Jmap.Core/`, `src/Jmap.Mail/`, `src/Jmap.Client/` | The three shipped assemblies. Each project sets `IsAotCompatible` (turns on the trimming, AOT and single-file analyzers); `VerifyReferenceAotCompatibility` and `VerifyReferenceTrimCompatibility`, so a dependency not built as AOT- and trim-compatible fails the build (`IL3058`, `IL2125`); and references PublicApiAnalyzers. Each holds a placeholder type until stage 2 declares the API. |
| `src/Jmap.*/PublicAPI.*.txt` | The public-API lock of each assembly. |
| `tests/Jmap.Core.Tests/`, `tests/Jmap.Mail.Tests/`, `tests/Jmap.Client.Tests/` | One TUnit project per assembly, with `PublishAot`: each suite also publishes as a native executable, and the AOT analyzers cover the test code. |
| `tests/Jmap.AotSmoke/` | A small program with `PublishAot` and a `TrimmerRootAssembly` for each of the three libraries. Publishing it makes the AOT compiler analyse every member of all three. |
| `tests/.editorconfig` | The four test-only exclusions. |
| `**/packages.lock.json` | Lock files, one per project, each with seven sections: the framework and the six platforms. They are generated on the macOS host. |
| `justfile` | Every check as a recipe. `just ci` runs them all; see *The gate*. |
| `.github/workflows/ci.yml` | Runs the same recipes: the repository checks once on Linux, the .NET gate on each of the six runners. |
| `.github/actionlint.yaml` | Declares the two `ubuntu-26.04` runner labels actionlint does not yet know, and nothing else. |
| `REUSE.toml` | Licences the files that cannot hold a header. See *Licence headers*. |

`Directory.Build.props` sets:
- the language: `net11.0`, `LangVersion 15.0`, `Nullable`, `ImplicitUsings`;
- `RuntimeIdentifiers` naming the six platforms, so every restore locks all six;
- compiler strictness: `Features=strict`, `WarningLevel 9999`;
- warnings as errors: `TreatWarningsAsErrors`, `CodeAnalysisTreatWarningsAsErrors` and
  `MSBuildTreatWarningsAsErrors`;
- `CheckForOverflowUnderflow`;
- the analyzers: `AnalysisLevel latest-all`, `EnforceCodeStyleInBuild`,
  `MeziantouAnalysisMode all-errors`;
- `GenerateDocumentationFile`, and `CSharpier_Check`, so an unformatted file fails the build;
- the NuGet audit: `all` packages, every severity, with only `NU1900`/`NU1905` (feed unreachable)
  left as warnings;
- lock files, restored in locked mode under `ContinuousIntegrationBuild`.

## Exclusions

These are all the rules switched off, each granted individually. The reasons are repeated beside
each entry in `.editorconfig`.

| Rule | Where | Why |
|---|---|---|
| `IDE0055` | everywhere | CSharpier owns layout. |
| `CS8524`, `IDE0072` | everywhere | Both demand a discard arm, and a discard arm silences `CS8509` for good. A new enum member, closed-hierarchy case or union case must break the build at every switch that misses it. |
| `MA0174` | everywhere | Contradicts `MA0175`. Records are spelled `record`. |
| `MA0211` | everywhere | Contradicts `MA0177`. A summary that fits on one line is written on one line. |
| `MA0157` | everywhere | Contradicts `MA0156`. Methods returning `IAsyncEnumerable<T>` carry `Async`, as the BCL's do. |
| `MA0214` | everywhere | Contradicts `MA0215`/`VSTHRD202`, and blocks the validating wrapper `S4457` requires. A method with nothing to do after the await returns the task. Returning one from inside a `using` or `try` is still an error, through `MA0100` and `RCS1229`. |
| `CA1508` | everywhere | Reports both arms of an exhaustive union switch as dead code. Sonar's `S2583`/`S2589` still report conditions that are always true or false. |
| `RCS1124` | everywhere | Its fix, inlining the typed local that gives a collection expression its type when returned as a union, fails with `CS9174`. |
| `RCS1263` | everywhere | Roslynator does not see a union's type parameters. The compiler's `CS1711` still catches a `<typeparam>` that names nothing. |
| `CA1815` | everywhere | A union lowers to a struct with no equality members; unions are matched, not compared. |
| `RCS1134` | everywhere | Calls a labelled `continue` redundant, and its fix deletes it. |
| `CA1034` | everywhere | The cases of a closed hierarchy are nested: `JmapError.Transport`. |
| `CA1032`, `S4027` | everywhere | The standard exception constructors would build a `JmapException` without a `JmapError`. |
| `CA1043`, `S3876` | everywhere | Lookups are keyed by the `Id` newtype. |
| `MA0181` | everywhere | A cast is how an enum becomes its number. |
| `MA0219` | everywhere | `lang` is not a standard XML documentation attribute. |
| `RCS1181` | everywhere | `//` explains why; `///` says what a consumer needs. The rule also breaks `NX0001`'s `// !` justification. |
| `S2360` | everywhere | `CancellationToken cancellationToken = default` is the .NET convention. `RS0026`/`RS0027` still police optional parameters across overloads. |
| `S1451` | everywhere | `IDE0073` enforces the licence header, through `file_header_template`. |
| `MA0137`, `S4261` | tests | Test methods are named after a behaviour; nothing awaits them by name. |
| `CS1591` | tests | Tests carry no XML docs. The doc file is still generated so `IDE0005` runs. |
| `IDE0058` | tests | An awaited TUnit assertion returns the asserted value; discarding it is how every assertion reads. |

Also off, without an entry:
- **`RS0051`–`RS0061`** ship off and stay off. They are internal-API tracking and would need
  `InternalAPI.*.txt` files.
- **IDisposableAnalyzers and `Roslynator.Formatting.Analyzers`** are not referenced.

Kept on where an exclusion was possible, with the code shaped to satisfy the rule:

| Rule | What the code does instead |
|---|---|
| `CA1308`, `S4040` | `MailboxRole` checks that a role is lowercase, as RFC 8621 sends it, and throws `ArgumentException` otherwise. It never lowercases a caller's input. |
| `IDE0058` (library) | `_ = activity?.SetTag(…)` at the few call sites that drop a fluent result. |
| `S4457` | Each public async method is a synchronous validating wrapper over a private `…CoreAsync`. |
| `S1200` | `JmapClient` is a facade over internal `JmapTransport`, `EmailQueryRequest`, `QueryResponseReader` and `SessionReader`. |
| `S3059` | Members of internal types are `internal`. That includes test methods; TUnit discovers internal test classes and methods. |
| `S4017`, `S4018` | The two contradict each other on a generic helper that reads a JSON list. Passing the `JsonTypeInfo<List<T>>` in trips `S4017`; looking it up inside makes `T` non-inferable and trips `S4018`. Both are kept: each route is a typed `Endpoint<T>` that carries its contract (a C# 11 `required` init property), and the fetch is an extension method that infers `T` from the endpoint. Found while rewriting tarnook's `LocationService`. |
| `S3060`, `MA0038` | A closed hierarchy's routing switch lives in an extension member that switches on the value from outside, not in a `this switch` inside the base type. `[LoggerMessage]` methods are `static` and take the `ILogger` as a parameter, which also removes the logger field `S1312` would object to. |

## Licence headers

Every file that can hold a comment starts with these two lines, in its own comment syntax, below
any line that must come first (an XML declaration):

```text
SPDX-License-Identifier: MPL-2.0
Copyright (c) 2026 Aryan Ameri
```

- C# files: `file_header_template` in `.editorconfig` declares the header, and `IDE0073` fails the
  build on a file that does not start with it.
- Every other file: `reuse lint` (`just reuse`) fails on a file with no licence or copyright
  information.
- `REUSE.toml` names only what cannot hold a comment: `global.json`, `.claude/settings.json`, the
  lock files and the `PublicAPI.*.txt` files. The API lock reads any extra line as a symbol
  (`RS0017`), so it cannot carry a header. `BannedSymbols.txt` accepts `//` lines and carries one.
- Markdown is CC-BY-4.0 and the documents under `docs/superpowers/` are CC0-1.0, by annotation
  with override precedence: documents quote the header, which would otherwise be read as their
  licence.
- `docs/rfcs/` holds the RFC texts, unchanged, under `LicenseRef-IETF-Trust`.

## Banned symbols

The common `BannedSymbols.txt` applies to every project. Each shipped assembly adds its own list
beside it:

| Assembly | Banned | Why |
|---|---|---|
| `Jmap.Core`, `Jmap.Mail` | the namespaces `System.Threading.Tasks`, `System.Net`, `System.IO`; the type `System.Environment` | Layers 1 to 3 have no effects. |
| `Jmap.Client` | the namespace `System.Text.Json` | Nothing above Codec speaks JSON; Exchange passes bytes. |

A namespace-wide entry (`N:`) reaches nested namespaces: `System.Net.Http.HttpMethod` reports
`System.Net`. The implicit usings do not trip it. A banned type named only in a signature is not
reported; see *Not enforced*.

## Reference guards

`Directory.Build.targets` declares the project references each shipped project may hold, outside
the project files, so a project cannot grant itself one. A shipped project is one under `src/`.

| Project | May reference |
|---|---|
| `Jmap.Core` | nothing |
| `Jmap.Mail` | `Jmap.Core` |
| `Jmap.Client` | `Jmap.Core` |

- `LAYER001` fails the build on any other project reference. A shipped project the table does not
  name may reference nothing.
- `DEPEND001` fails the build on a package reference of a shipped project without
  `PrivateAssets="all"`, which would become a runtime dependency of every consumer. The comparison
  ignores case.
- A new reference also changes the lock files, so a locked restore reports `NU1004` before either
  guard is reached. Regenerate the lock files to see the guard.

## The gate

`just ci` runs every check and then fails if one of them changed the worktree. It compares the
worktree's state before and after, so it can run on a worktree that is already dirty.

| Recipe | What it checks | Where CI runs it |
|---|---|---|
| `reuse` | licence and copyright information on every file | `checks` |
| `workflows` | actionlint, zizmor's auditor persona and pinact's pinning check, with a GitHub token | `checks` |
| `secrets` | betterleaks over the history of every ref, `docs/rfcs` excepted; refuses a shallow clone | `checks` |
| `versions` | `global.json` names the SDK `mise.toml` pins | `checks` |
| `mirror` | the workflow runs each of these recipes as a step of the right job | `checks` |
| `restore` | locked restore | each of the six runners |
| `build` | the build, warnings as errors, CSharpier's check included | each of the six runners |
| `test` | the tests on the JIT | each of the six runners |
| `aot-smoke` | publishes the smoke app with the AOT compiler and runs it | each of the six runners |
| `aot-test` | publishes each test project as a native executable and runs it | each of the six runners |

`just fmt` formats the C# files and is outside the gate.

---

## How much of each package is on

Rule counts were read from each analyzer assembly's `SupportedDiagnostics` and
`IsEnabledByDefault`.

| Package | Rules | Off by default | What turns those on | Verified by |
|---|---|---|---|---|
| Meziantou (MA) | 242 | 61 | `MeziantouAnalysisMode=all-errors` | `MA0181` (off by default) fired |
| Roslynator (RCS) | 219 | 37 | `roslynator_analyzers.enabled_by_default` | `RCS1161`, `RCS1181` (off by default) fired |
| NetAnalyzers (CA) | in SDK | — | `AnalysisLevel latest-all` | `CA1308` (off by default) fired |
| Sonar (S) | 468 | 144 | 140 named in `.editorconfig`; the other 4 are excluded | `S1067`, `S3776` and `S134` fired once named |
| VS.Threading (VSTHRD) | 28 | 0 | — | — |
| Nullable.Extended (NX) | 4 | 0 | — | `NX0001` fired on `!` |
| TUnit | 52 | 0 | — | — |
| Banned/Public API (RS) | 26 | 11 | not turned on (internal-API tracking) | — |

`dotnet_analyzer_diagnostic.severity = error` raises the severity of rules that are already on. It
does not turn on a rule that ships off. Sonar has no switch of its own, so its list must be
regenerated on every Sonar upgrade, or a new off-by-default rule is silently absent.

## What the configuration makes code look like

These rules fired on drafts of the sample library's code. In each case the code was wrong, so the
code was fixed and no rule was excluded. They are the best preview of what agents will be pushed to
write.

- **One type per file** (`MA0048`), with nested types exempt.
- **Documentation:** `<param>` on positional records (`RCS1141`), and `<exception cref="…">` on
  public members that throw (`RCS1140`).
- **`var` only where the type is apparent** (`IDE0007`/`IDE0008`), dotnet/runtime's convention.
- **Argument validation before anything asynchronous.**
  - Iterators: `MA0050`, `RCS1227` and `S4456` all ask for a validating wrapper plus a core
    iterator.
  - Async methods: `S4457` asks the same of every public async method.
- **Strings are compared with `string.Equals(a, b, StringComparison.Ordinal)`.** `MA0006`
  forbids `==` on strings, `MA0148` asks for a pattern, and `MA0127` forbids an `is` pattern on
  strings. Only an explicit ordinal comparison satisfies all three, and it is also right for JMAP,
  where method names are case-sensitive.
- **Source-generated JSON respects nullable annotations and required constructor parameters**
  (`MA0222`/`MA0223`). Leniency for server deviations belongs in the model's types, not in the
  serializer.
- **Culture is explicit** (`MA0076`, `CA1305`). One consequence for the API: `CA1305` flags
  consumers' calls to `Id.Parse(string)` because `Id` also has the `IParsable` overload with an
  `IFormatProvider`.
- **Other small fixes:**
  - C# 14's `field` keyword instead of a hand-written backing field (`IDE0032`, `IDE0025`);
  - `[NotNullWhen(true)]` on `Equals(object?)` (`MA0186`);
  - `FromString` beside an implicit conversion (`CA2225`);
  - explicit enum values (`RCS1161`);
  - static lambdas (`MA0217`);
  - `is 0` instead of `== 0` (`MA0148`).
- **Async misuse is reported, usually two or three times:**
  - `.Result` raises `VSTHRD002`, `MA0045` and `MA0032`;
  - a missing `ConfigureAwait` raises `CA2007`, `VSTHRD111` and `MA0004`;
  - a wrong or missing `Async` suffix raises `VSTHRD200`, `MA0137`/`MA0138`, `RCS1047` and
    `S4261`.

## What was confirmed working

- **Sonar no longer crashes on union bodies.** 10.33's `AD0001` is gone in 10.37, for pattern
  variables in both a union property and a union method. The carscale rule "unions are
  declaration-only" is not needed.
- **The carscale extension-member misfires are gone.** `MA0038`/`MA0041` are quiet on C# 14
  extension members, and `CA1515` does not fire on extension blocks.
- **Meziantou understands collection-expression arguments.** `MA0002` fires on
  `HashSet<string> s = ["a"]` and stays quiet on `[with(StringComparer.Ordinal)]`.
- **AOT, banned APIs and the guards:**
  - `IL2026`/`IL3050` fire on reflection-based JSON;
  - `RS0030` fires on `DateTime.UtcNow` and `new HttpClient()`;
  - `NX0001` fires on a bare `!`;
  - `NULL001` fires on `#nullable disable`.
- **CSharpier handles the C# 15 syntax.** It formats `union`, `closed`, extension blocks,
  extension indexers and labelled statements, and its output raises no style rule. The
  `when_on_single_line` expression-body settings accept its multi-line wrapping.
- **PublicApiAnalyzers tracks extension blocks** and the members unions generate. Records and
  unions produce a lot of API surface: 284 lines for the sample library.
- **Locked restore works.** A changed package version fails with `NU1004` under
  `ContinuousIntegrationBuild=true`.
- **In-source suppressions are build errors.** Sonar's `S1309`, one of the off-by-default rules now
  named, reports every `#pragma warning disable` and every `[SuppressMessage]` as an error. It does
  not report `[UnconditionalSuppressMessage]`; `RS0030` reports both attributes, which are banned.
  "Never silence a rule in code" is enforced mechanically, not by convention.

## Native AOT

`IsAotCompatible` only turns on the build-time analyzers. Microsoft's guidance, and the measurement,
agree that the only proof is the AOT compiler itself (`ilc`), which runs only on publish.
Enforcement therefore has two parts. They catch different things.

| Check | Recipe | What it catches |
|---|---|---|
| Smoke app | `just aot-smoke`: publishes `tests/Jmap.AotSmoke` to `artifacts/aot/` and runs it | `TrimmerRootAssembly` makes the AOT compiler analyse **every member of the three libraries**, reached or not. |
| Native test suites | `just aot-test`: publishes each test project to `artifacts/aot/` and runs it | Proves **behaviour** under Native AOT, as a consumer's AOT app would run it. Analyses only code the tests reach. |

Measured on the sample library with reflection hidden from the build-time analyzers by a `#pragma`
(the AOT compiler does not read pragmas):
- **the smoke publish failed** with `IL2026` and `IL3050` as errors, because
  `TreatWarningsAsErrors` reaches the AOT compiler;
- **the native test publish passed**, because no test reached that code.

Hence both. In this repository a `#pragma` fails the build first (`S1309`), so the probe hides the
reflection by setting `IsAotCompatible` to `false` in one project instead.

**What runs where:** neither recipe names a platform, so each compiles for the machine it runs on.
Native AOT does not cross-compile, so each of the six platforms is verified on its own CI runner,
and the macOS host verifies `osx-arm64`.

**Toolchain:** a C compiler and linker. Each runner image ships one that the AOT compiler finds
without setup, so the workflow installs only the SDK and `just`. On macOS the Xcode command-line
tools suffice. The `xcode-select: … requires Xcode` line they print, the linker's notes about
debug-map objects, and the alignment notes on `osx-x64` about the runtime's own native libraries
are harmless.

**Timings** (CI, 2026-12-05, clean runners, no package cache):

| Runner | Install SDK and `just` | Locked restore | Build | Tests (JIT) | Smoke publish and run | Native test publish and run | Package cache |
|---|---|---|---|---|---|---|---|
| `linux-x64` | 14 s | 24 s | 11 s | 3 s | 7 s | 101 s | 2.4 GB |
| `linux-arm64` | 13 s | 15 s | 11 s | 2 s | 8 s | 98 s | 2.4 GB |
| `win-x64` | 32 s | 90 s | 12 s | 4 s | 13 s | 107 s | 2.7 GB |
| `win-arm64` | 110 s | 65 s | 10 s | 3 s | 15 s | 111 s | 2.7 GB |
| `osx-x64` | 40 s | 25 s | 18 s | 3 s | 19 s | 125 s | 2.4 GB |
| `osx-arm64` | 29 s | 27 s | 13 s | 2 s | 10 s | 148 s | 2.4 GB |

No restore comes near three minutes, so CI keeps no package cache and restores fresh.

**Lock files:** each project locks seven sections, the framework and the six platforms, so a locked
restore succeeds on any of them. They are generated on the macOS host. A fresh machine downloads
the AOT compiler packages for every platform the lock files name.

## Not enforced

| Gap | Detail |
|---|---|
| `CA1062` on extension-block receivers | A classic `this Session session` extension method is reported when it dereferences `session`. The same dereference inside `extension(Session session) { … }` is not. Receivers in extension blocks get no null-guard enforcement; agents must write `ArgumentNullException.ThrowIfNull(receiver)` by convention. |
| `<param>` on a union crashes the compiler | A `<param>` tag in a `union` declaration's XML doc makes the C# 15 GA compiler fail with `CS1569: Error writing to XML documentation file: Object reference not set`. No rule asks for one; an agent writing one by hand hits this. |
| `this.` qualification | `dotnet_style_qualification_for_* = false:error` is in `.editorconfig`, but `IDE0003` does not fire during a command-line build, even with `dotnet_diagnostic.IDE0003.severity = error` and on a minimal `this._field`. The editor shows it; the build does not enforce it. |
| A banned type named only in a signature | BannedApiAnalyzers reports a banned symbol where code uses it or an attribute applies it. A return type, parameter type or property type that is never used in a body is not reported: `Task RunAsync(Stream stream, …)` on an interface in `Jmap.Core` builds. The in-repo analyzer of stage 5 closes this. |
| Every public throw is a `JmapException` | Part of the deferred JMAP-specific analyzer. |
| Raw `JsonElement` only in sanctioned escape hatches | The same. |

## Pitfalls

Each of these fails silently or misleads.

1. **The global severity switch does not turn on rules that ship off.** Sonar's must be listed by
   name, and the list goes stale with every Sonar upgrade.
2. **An `.editorconfig` entry outside a section is ignored**, silently. A `tests/.editorconfig`
   written without its `[*.cs]` header did nothing.
3. **`GenerateDocumentationFile=false` fails the build** while `IDE0005` is enabled and warnings
   are errors (`EnableGenerateDocumentationFile`).
4. **`NULL001` stops the build before compilation**, so a nullable opt-out hides every other
   diagnostic until it is removed.
5. **A failing project hides the projects that depend on it.** The test project's findings only
   appeared once the library built.
6. **The console reports every diagnostic twice.** Count from the binary log
   (`dotnet build -bl:…`, then the binlog tools' deduplicated list).
7. **`MeziantouAnalysisMode=all-errors` enables both sides of four contradictory pairs**, so it
   cannot build clean by itself.
8. **A decision can expose a new conflict.** Keeping `S4457` collided with keeping `MA0214`, and
   enabling Sonar's off-by-default rules brought in `S4261` (the twin of an excluded test rule) and
   `S3059`. Rebuild after each decision, not once at the end.
9. **A trailing comment after an `.editorconfig` value** (`= none   # …`) is outside the
   EditorConfig spec. Roslyn honours the value anyway (measured). The committed file keeps comments
   on their own lines.
10. **`mise install dotnet@11.0.100` overwrote the shared `dotnet` launcher in place, and macOS
    then killed every `dotnet` call** (exit 137, no output). This is the same failure the carscale
    research hit on preview 7. Giving the binary a new inode (copy, remove, move back) fixed it,
    and a second `mise install` registered the version.
11. **Applying analyzer fixes in bulk is not formatting.** `dotnet format` and an IDE's "fix all"
    apply analyzer code fixes; layout goes through CSharpier only.
12. **`IsAotCompatible` is not AOT verification.** Reflection hidden from the analyzers passed the
    build and failed only at an AOT publish. A publish that roots the library is the check.
13. **A file-local type can't appear in the signature of any member of a non-file type**, private
    ones included (`CS9051`). Helpers that take or return file-local types live in file-local
    classes too, and the public type calls into them from method bodies.
14. **A lock-file mismatch hides the reference guards.** A new reference changes the lock files,
    so a locked restore fails with `NU1004` before `LAYER001` or `DEPEND001` can run. Regenerate the
    lock files with `--force-evaluate` to see the guard.
15. **A `#pragma` cannot hide reflection for a probe.** `S1309` fails the build first. Setting
    `IsAotCompatible` to `false` in one project hides it from the build-time analyzers instead.
16. **A build entered through a symlinked path loses `.editorconfig`.** On macOS, `mktemp -d`
    returns a path under `/var`, a symlink to `/private/var`. A clone there, built from that path,
    reported `MA0211`, which `.editorconfig` turns off; built from its real path, it passed. Build
    from a path without a symlink in it.

## Verification log

These rows were measured on the sample library of 2026-12-01, on osx-arm64 with SDK 11.0.100,
except where a row says Linux. The Linux rows used the `mcr.microsoft.com/dotnet/sdk:11.0-aot`
image (SDK 11.0.100).

| Claim | How | Result |
|---|---|---|
| The AOT compiler catches what the analyzers miss | reflection behind `#pragma warning disable IL2026, IL3050`; smoke publish on macOS and on linux-arm64 | publish failed: `IL2026`, `IL3050` as errors |
| The native test run does not | the same probe; native test publish | passed (code not reached) |
| In-source suppression | `#pragma warning disable` in library code | `S1309` |
| `this.` qualification | `this._seed` in a minimal file, with and without `IDE0003` named | silent both ways |
| The config on existing code | tarnook's `workforce-api-client` `LocationService.cs`, `ServiceBase.cs`, `ILocationService.cs`, unchanged, private dependencies stubbed | 350 distinct findings across 41 rules, among them a duplicated branch condition (`S1862`), disabled TLS validation (`S4830`, `MA0039`), undisposed requests (`CA2000`) and non-AOT-compatible dependencies (`IL3058`, `IL2125`) |
| Final build (macOS) | `dotnet build -bl` of the sample library | exit 0, 0 warnings, 0 errors |
| Final tests (macOS) | `dotnet test` of the sample library | 6 total, 6 succeeded |
| Locked restore | `dotnet restore --locked-mode`; then a changed TUnit version under `ContinuousIntegrationBuild=true` | exit 0; then `NU1004` |
| CI-mode build | `dotnet build -p:ContinuousIntegrationBuild=true` | exit 0 |
| Rule counts per package | each analyzer assembly loaded and its `SupportedDiagnostics` and `IsEnabledByDefault` read | the coverage table above |
| The global switch misses Sonar's off-by-default rules | a 5-operator expression; then `S1067` named | silent; then fired |
| Sonar complexity once named | a method with cognitive complexity 25 | `S3776` (limit 15) and `S134` |
| Sonar union-body crash gone | pattern variables in a union property and in a union method | no `AD0001` |
| `CA1508` on union switches | the `MethodOutcome` switch | both arms "always true" |
| `RCS1124`'s fix breaks the build | inlined the local | `CS9174` |
| `RCS1263` on union type parameters | `<typeparam name="T">` on a generic union | "could not be found" |
| `MA0214` against `MA0215`/`VSTHRD202` | a pass-through method, without and with `async` | `MA0214`; then `MA0215` and `VSTHRD202` |
| `S4457`'s wrapper against `MA0214` | a split `GetSessionAsync` | `MA0214` on the wrapper |
| Return inside `using`/`try` still caught without `MA0214` | probe methods | `MA0100` (`using`), `RCS1229` (both) |
| `CA1062` misses extension receivers | an unvalidated receiver, classic form and extension-block form | classic: `CA1062`; block: silent |
| `<param>` on a union crashes the compiler | added, then removed | `CS1569`; then clean |
| `RCS1134` on a labelled continue | `continue outer;` at the end of an inner loop | `RCS1134`; no `S3626` |
| `MA0002` and collection-expression arguments | with and without `with(StringComparer.Ordinal)` | silent; fires |
| AOT analyzers live | reflection-based `JsonSerializer.Serialize` | `IL2026`, `IL3050` |
| Banned APIs | `DateTime.UtcNow`, `new HttpClient()` | `RS0030` ×2 |
| Guards | bare `!`; `#nullable disable` | `NX0001`; `NULL001` |
| CSharpier handles C# 15 | format, then check-mode build | the check passes on union, closed and extension syntax |
| TUnit runs internal tests | internal classes and internal methods | 6 of 6 ran |
| `IDE0005` with no doc file | `GenerateDocumentationFile=false` in tests | `EnableGenerateDocumentationFile` as an error |
| Trailing editorconfig comment | `= none   # …` on `MA0174` | the rule stopped firing |

### The repository gate

Measured in this repository on the macOS host (osx-arm64, SDK 11.0.100), except rows that name CI.
A planted violation was made in the worktree, observed and discarded.

| Claim | How | Result |
|---|---|---|
| Which rule reports `[SuppressMessage]` before the ban | `[SuppressMessage]` on a class and `[UnconditionalSuppressMessage]` on a method in `Jmap.Core`, with only the common list as measured; `dotnet build src/Jmap.Core/Jmap.Core.csproj` | `S1309` on `[SuppressMessage]`; nothing on `[UnconditionalSuppressMessage]`, `Task`, `System.Net`, `System.IO` or `Environment` |
| The two suppression attributes are banned | the same probe, with the two `T:` entries in the common list | `RS0030` on both attributes; `S1309` as before |
| Each assembly's own list applies beside the common one | the same probe, with `src/Jmap.Core/BannedSymbols.txt` | `RS0030` on `Task`, `System.Net`, `System.IO` and `Environment` |
| A namespace-wide entry reaches nested namespaces | `System.Net.Http.HttpMethod.Get` in the same probe, against `N:System.Net` | `RS0030` naming `System.Net` |
| A banned type named only in a signature | an interface in `Jmap.Core` returning `Task`, taking a `Stream`, with an `IPAddress` property | no `RS0030` (only `RS0016` for the new API); recorded under *Not enforced* |
| `Jmap.Client`'s own list | `JsonElement.ValueKind` in `Jmap.Client`; `dotnet build src/Jmap.Client/Jmap.Client.csproj` | `RS0030` naming `System.Text.Json` |
| The common list reaches `Jmap.Client` | `DateTime.UtcNow` in the same probe | `RS0030` naming `DateTime.UtcNow` |
| A reference against the layer direction | `Jmap.Mail` references `Jmap.Client`; locked restore, then lock files regenerated with `--force-evaluate` and a build | before the guard: `NU1004` from the locked restore, then the build succeeds; with the guard: `LAYER001` |
| A runtime dependency of a shipped assembly | `PrivateAssets="all"` removed from `Jmap.Core`'s PublicApiAnalyzers reference; lock files regenerated; build | `DEPEND001` naming the package |
| A shipped project the layer table does not name | `src/Jmap.Probe/` referencing `Jmap.Core`; build of that project | `LAYER001`: an unnamed project may reference nothing |
| `PrivateAssets` is compared without case | `PrivateAssets="All"` in `Jmap.Core`; locked restore and build | no error; build succeeds |
| A shipped project that grants itself references | `src/Jmap.Probe/` setting `AllowedProjectReferences` to `Jmap.Core;Jmap.Client` in its own file and referencing both; build of that project | before the guard cleared the property: build succeeds; after: `LAYER001` |
| A code file without the header | the two header lines removed from `tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`; `reuse lint` with the old globs, then with the rewritten `REUSE.toml` | compliant, because a glob covered it; then that file, and no other, under "missing copyright and licensing information" |
| Documents that quote the header | `reuse spdx` for `AGENTS.md` and the stage 1 plan | `CC-BY-4.0` and `CC0-1.0`: the annotations override the quoted lines |
| A comment line in the API lock | `; probe`, `// probe` and `# probe` in turn as line 2 of `src/Jmap.Core/PublicAPI.Unshipped.txt`; build | `RS0017` each time: the line is read as a symbol, so the API lock files stay in `REUSE.toml` |
| A comment line in a banned list | the four `BannedSymbols.txt` files open with two `//` header lines | accepted: their bans fire (above) |
| The .NET gate as recipes | `just reuse restore build test aot-smoke aot-test` | exit 0; 0 warnings; 3 tests on the JIT; the smoke app exits 0; 1 test in each native run |
| `global.json` names another SDK than `mise.toml` | `11.0.101` in `global.json`; `just versions` | `versions: mise.toml pins dotnet '11.0.100' and global.json names '11.0.101'`, exit 1 |
| A secret on another branch | a fabricated `ghp_` token committed on a local branch `probe-secret`; `just secrets` from `stage-01-foundation` | `github-pat` in `probe.txt` at that commit, exit 1; after the branch is deleted, no leaks, exit 0 |
| A shallow clone | `git clone --depth 1` of the branch; `just secrets` in it | `secrets: this is a shallow clone; the scan needs the whole history`, exit 1 |
| A secret added and removed on a merged branch | a scratch repository: a `ghp_` token added and removed on a branch, merged with `--no-ff` after `main` moved, the branch deleted; `just secrets` | with the path filter alone, 2 of 5 commits scanned and no leaks; with `--full-history`, `github-pat` in `probe.txt`, exit 1 |
| The workflow passes its own checks | `just workflows mirror` | actionlint and pinact silent; zizmor "No findings to report"; exit 0 |
| An action referenced by tag | the first `actions/checkout` changed to `@v7`; `just workflows` | zizmor `unpinned-uses` (high) on that line, exit 1 |
| A gate recipe the workflow does not run | `fmt` added to `_gate`; `just mirror` | `mirror: .github/workflows/ci.yml: the job dotnet has no step 'run: just fmt'`, exit 1 |
| A gate step in the wrong job | the `Build` step moved from `dotnet` to `checks`; `just mirror` | `… the job dotnet has no step 'run: just build'`, exit 1 |
| Everything on the host | `just ci` | exit 0 in 37 s, worktree unchanged |
| An untracked file without the header | `probe-untracked.txt` present; `just ci` | `reuse` names the file, exit 1 |
| A worktree dirty before the checks | an untracked `probe.toml` with the header; `just ci` | exit 0: the state is compared, not required clean |
| A check that changes the worktree | the `restore` recipe also appends a line to `mise.toml`; `just ci` | `ci: a check changed the worktree:` and the status, exit 1 |
| An analyzer violation in a library | `left == right` on two strings in `Jmap.Core.Placeholder`; `just build` | `MA0006` |
| The clock read directly in `Jmap.Client` | `DateTime.UtcNow` in `Jmap.Client.Placeholder`; `just build` | `RS0030` naming `DateTime.UtcNow`, from the common list |
| `[SuppressMessage]` in a library | on `Jmap.Core.Placeholder`; `just build` | `RS0030` and `S1309` |
| `#pragma warning disable` in a library | `#pragma warning disable CA1000` under the header of `Jmap.Core`'s `Placeholder.cs`; `just build` | `S1309` |
| `#nullable disable` | in the same place; `just build` | `NULL001` |
| A C# file without the header | the two header lines removed from `Jmap.Mail`'s `Placeholder.cs`; `just build` | `IDE0073` |
| A public member not in the API lock | `public static int Answer => 0;` on `Jmap.Core.Placeholder`; `just build` | `RS0016` |
| A package version changed without new lock files | TUnit 1.90.1 changed to 1.90.2 in `Directory.Packages.props`; `just restore` | `NU1004` in each of the three test projects |
| Reflection hidden from the build-time analyzers | `IsAotCompatible` set to `false` in `Jmap.Mail`, `JsonSerializer.Serialize(object)` in a public method, its API entries, the lock files regenerated; `just restore build test`, then `just aot-smoke` | the build and the tests pass; the publish fails with `AOT analysis error IL3050` and `Trim analysis error IL2026` |
| A failing assertion | `IsEqualTo("wrong")` in `Jmap.Core.Tests`; `just build test`, then `just aot-test` | 1 of 3 failed on the JIT, exit 2; 1 of 1 failed in the native run of `Jmap.Core.Tests`, exit 2 |
| `just ci` from a clean clone | `git clone --branch stage-01-foundation` into a directory with no symlink in its path; `just ci` | exit 0; `git status` empty afterwards |
| A clone under a symlinked path | the same clone under `mktemp -d` (`/var/…`); `just ci` | `MA0211` in `Jmap.Core`, which `.editorconfig` turns off; the same build from the real path (`/private/var/…`) succeeds |
| CI: locked restore on six runners | the host-generated lock files; [green run](https://github.com/jmap-world/dotnet-jmap-client-library/actions/runs/47374948254) | passed on all six |
| CI: AOT publish and run with each runner's toolchain | `just aot-smoke` and `just aot-test`, same run | passed on all six, with nothing installed beyond the SDK and `just` |
| CI: mise installs the pinned SDK and `just` | `jdx/mise-action` with `install_args: dotnet aqua:casey/just`, same run | installed on all six; no fallback was needed |
| CI: the recipes under the Windows runners' bash | `win-x64` and `win-arm64`, same run | every recipe passed |
| CI: a Windows checkout passes CSharpier's check | the `Build` step of the two Windows jobs, same run | passed |
| CI: clean restore time and size | the restore step and `du -sh ~/.nuget/packages` per runner, same run | 15–90 s; 2.4 GB on Linux and macOS, 2.7 GB on Windows (the *Timings* table) |
| CI: reflection hidden from the build-time analyzers | the probe of the host row above, pushed once to the pull request; [run](https://github.com/jmap-world/dotnet-jmap-client-library/actions/runs/47379073696) | all six `dotnet` jobs failed at "Publish and run the AOT smoke app" with `IL3050` and `IL2026`; `checks` passed; `required` failed. The commit was then dropped. |
| A C# file laid out differently from CSharpier's output | the property in `src/Jmap.Core/Placeholder.cs` broken over two lines with extra spaces; `just build`, then `just fmt` | `Placeholder.cs : error : Was not formatted.`; after `fmt` the file is back as committed |

### Not verified

- **The `SonarLint.xml` parameter mechanism.** Unused: `S1451` is excluded and `S1200` is kept at
  its default.
- **`CheckForOverflowUnderflow`'s runtime effect.** It has no build-time signature.

### Corrections made during the work

- **Lock files.** An option description claimed that without lock files, transitive versions shift
  when a dependency publishes a new version. NuGet resolves the lowest version a range allows, so
  they don't by themselves. Lock files add content-hash verification and make any graph change a
  reviewable diff.
- **`S3966`.** It was cited as one of Sonar's off-by-default rules. It is on by default.
