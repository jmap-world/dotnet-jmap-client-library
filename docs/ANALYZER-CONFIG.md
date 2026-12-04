# Compiler and analyzer configuration

The compiler and analyzer configuration for the C# 15 JMAP client library, measured rather than
assumed. Every claim below was observed on a build. The *Verification log* says how.

The configuration lives as real files in a measurement solution at
[`.scratch/measure/`](../.scratch/measure/). The solution has a library of C# 15 and JMAP-shaped
samples and a TUnit test project. Those files are the configuration; this document explains them
and does not repeat them.

**Status, measured 2026-12-01:** every decision is made. In a linux-arm64 container:
- locked restore, the build (0 warnings, 0 errors) and the tests (6 of 6) pass;
- the AOT smoke app publishes and runs;
- the test suite publishes as a native executable and passes 6 of 6.

The same sequence also passes as linux-x64 under emulation.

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
| Native AOT | Enforced by publishing, not just analysed. A smoke app that roots the whole library is published with the AOT compiler, and the TUnit suite is published as a native executable and run. The library also verifies that every dependency is AOT- and trim-compatible. |
| Platforms | `linux-x64` and `linux-arm64`. Development happens in a Linux devcontainer, and Native AOT does not cross-compile between operating systems. |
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
| `global.json` | Pins SDK 11.0.100 exactly (`rollForward: disable`), and selects Microsoft.Testing.Platform for `dotnet test`. |
| `Directory.Build.props` | Compiler, analyzer, audit and restore settings. See below. |
| `Directory.Build.targets` | Adds `BannedSymbols.txt` and imports the nullable guard. |
| `Directory.Packages.props` | Central package management. Every analyzer, and CSharpier.MsBuild, is a `GlobalPackageReference`, so each project gets it with `PrivateAssets=all` and with no compile or runtime assets. PublicApiAnalyzers and TUnit are versioned here and referenced per project. |
| `.editorconfig` | `dotnet_analyzer_diagnostic.severity = error`, `roslynator_analyzers.enabled_by_default = true`, the style and naming rules, the exclusions (each with its reason), and 140 Sonar rules turned on by name. |
| `BannedSymbols.txt` | Bans: reading the clock directly, picking a `TimeProvider`, `Guid.NewGuid`, `Random`, constructing `HttpClient`, reading environment variables, and `Console`. Each entry carries its reason. |
| `Nullable.Guard.targets` | `NULL001` fails the build on `#nullable disable` or `restore`, or on `#pragma warning disable CS86xx`. |
| `src/Jmap/Jmap.csproj` | `IsAotCompatible` (turns on the trimming, AOT and single-file analyzers); `VerifyReferenceAotCompatibility` and `VerifyReferenceTrimCompatibility`, so a dependency not built as AOT- and trim-compatible fails the build (`IL3058`, `IL2125`); and PublicApiAnalyzers. |
| `src/Jmap/PublicAPI.*.txt` | The public-API lock, the .NET counterpart of jmap-client's `public-api.txt`. |
| `tests/Jmap.Tests/Jmap.Tests.csproj` | `PublishAot`: the suite also publishes as a native executable, and the AOT analyzers cover the test code. |
| `tests/Jmap.AotSmoke/` | A two-line program with `PublishAot` and `<TrimmerRootAssembly Include="Jmap" />`. Publishing it makes the AOT compiler analyse every member of the library. |
| `tests/.editorconfig` | The four test-only exclusions. |
| `**/packages.lock.json` | Lock files, one per project, each with a section for each of the two Linux platforms. Generate them inside Linux; see *Native AOT*. |

`Directory.Build.props` sets:
- the language: `net11.0`, `LangVersion 15.0`, `Nullable`, `ImplicitUsings`;
- `RuntimeIdentifiers` `linux-x64;linux-arm64`, so every restore locks both platforms;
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
| `S1451` | everywhere | Licence headers are not decided. REUSE is the tool if they are wanted. |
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

---

## How much of each package is on

Rule counts were read from each analyzer assembly's `SupportedDiagnostics` by a small file-based
C# program that loads the DLL.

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
regenerated on every Sonar upgrade, or a new off-by-default rule is silently absent. The counting
program is [`tools/count-analyzer-rules.cs`](tools/count-analyzer-rules.cs).

## What the configuration makes code look like

These rules fired on drafts of the samples. In each case the code was wrong, so the code was fixed
and no rule was excluded. They are the best preview of what agents will be pushed to write.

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
  unions produce a lot of API surface: 284 lines for the samples.
- **Locked restore works.** A changed package version fails with `NU1004` under
  `ContinuousIntegrationBuild=true`.
- **In-source suppressions are build errors.** Sonar's `S1309`, one of the off-by-default rules now
  named, reports every `#pragma warning disable` as an error, so "never silence a rule in code" is
  enforced mechanically, not by convention. (`[SuppressMessage]` attributes, the other in-source
  route, were not probed.)

## Native AOT

`IsAotCompatible` only turns on the build-time analyzers. Microsoft's guidance, and the measurement,
agree that the only proof is the AOT compiler itself (`ilc`), which runs only on publish.
Enforcement therefore has two parts. They catch different things.

| Check | Command (inside the Linux devcontainer) | What it catches |
|---|---|---|
| Smoke app | `dotnet publish tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj -c Release -r <rid>`, then run the binary | `TrimmerRootAssembly` makes the AOT compiler analyse **every member of the library**, reached or not. |
| Native test suite | `dotnet publish tests/Jmap.Tests/Jmap.Tests.csproj -c Release -r <rid>`, then run `bin/Release/net11.0/<rid>/publish/Jmap.Tests` | Proves **behaviour** under Native AOT: source-generated JSON, unions and feature switches run as a consumer's AOT app would run them. Analyses only code the tests reach. |

Measured with reflection hidden from the build-time analyzers by a `#pragma` (the AOT compiler
does not read pragmas):
- **the smoke publish failed** with `IL2026` and `IL3050` as errors, because
  `TreatWarningsAsErrors` reaches the AOT compiler;
- **the native test publish passed**, because no test reached that code.

Hence both. The `<rid>` is `linux-arm64` or `linux-x64`.

**What runs where:**
- Native AOT compiles for the operating system it runs on; it can't publish Linux binaries from
  macOS or Windows.
- The .NET 11 AOT SDK image links with gcc, which can't cross-compile between architectures
  either. A `linux-x64` publish from an arm64 container failed (`gcc: unrecognized command-line
  option '--target=x86_64-linux-gnu'`).
- So each architecture verifies on its own machine: an arm64 devcontainer on Apple silicon checks
  `linux-arm64`, and x64 CI checks `linux-x64`. Both were measured; x64 ran under emulation.

**Toolchain:** a C compiler and linker plus zlib. Microsoft's `mcr.microsoft.com/dotnet/sdk:11.0-aot`
image (SDK 11.0.100, Ubuntu 26.04) ships gcc and zlib and needs nothing added. On macOS the Xcode
command-line tools suffice. The `xcode-select: … requires Xcode` line they print is harmless.

**Lock files:**
- Each of the three projects locks a section for each of the two platforms. A fresh machine
  downloads both platforms' AOT compiler packages (about 170 MB each).
- **Restore inside Linux only.** For an app with `PublishAot` and no platform set, the SDK picks
  the platform it is running on. On the Mac host that is `osx-arm64`, which is not locked, so a
  locked restore fails with `NU1004` and an unlocked one would add an `osx-arm64` section.
  `UseCurrentRuntimeIdentifier=false` does not change this (measured).
- Inside a Linux container the host platform is one of the two locked, and the lock files above
  were generated there. A locked restore on the other architecture succeeded against them.

**Timings** (linux-arm64 container, warm package cache):

| Step | Time |
|---|---|
| Locked restore | 1 s |
| Build | 2 s |
| Tests (JIT) | 1 s |
| Smoke publish | 3 s |
| Native test publish | 15 s |
| Native test run | under 1 s |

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
13. **Restoring on the macOS host breaks the Linux lock files.** The `PublishAot` smoke app's
    platform defaults to the host's; restore inside the devcontainer.
14. **A file-local type can't appear in the signature of any member of a non-file type**, private
    ones included (`CS9051`). Helpers that take or return file-local types live in file-local
    classes too, and the public type calls into them from method bodies.

## Verification log

Runs were on osx-arm64 with SDK 11.0.100, except where a row says Linux. The Linux rows used the
`mcr.microsoft.com/dotnet/sdk:11.0-aot` image (SDK 11.0.100) under OrbStack, on a clean copy.

| Claim | How | Result |
|---|---|---|
| Final sequence, Linux arm64 | locked restore, build, test, smoke publish and run, native test publish and run | all exit 0; 6 of 6 tests both ways; lock files unchanged |
| Final sequence, Linux x64 (emulated) | the same, starting from the arm64-generated lock files | all exit 0; 6 of 6 natively |
| The AOT compiler catches what the analyzers miss | reflection behind `#pragma warning disable IL2026, IL3050`; smoke publish on macOS and on linux-arm64 | publish failed: `IL2026`, `IL3050` as errors |
| The native test run does not | the same probe; native test publish | passed (code not reached) |
| No cross-architecture publish in the AOT image | `-r linux-x64` from an arm64 container | gcc rejects `--target=x86_64-linux-gnu` |
| Locked restore on the macOS host | `dotnet restore --locked-mode` with Linux lock files | `NU1004` (the smoke app's host platform); unchanged with `UseCurrentRuntimeIdentifier=false` |
| In-source suppression | `#pragma warning disable` in library code | `S1309` |
| `this.` qualification | `this._seed` in a minimal file, with and without `IDE0003` named | silent both ways |
| The config on existing code | tarnook's `workforce-api-client` `LocationService.cs`, `ServiceBase.cs`, `ILocationService.cs`, unchanged, private dependencies stubbed | 350 distinct findings across 41 rules, among them a duplicated branch condition (`S1862`), disabled TLS validation (`S4830`, `MA0039`), undisposed requests (`CA2000`) and non-AOT-compatible dependencies (`IL3058`, `IL2125`) |
| Final build (macOS) | `dotnet build Measure.slnx -bl` | exit 0, 0 warnings, 0 errors |
| Final tests (macOS) | `dotnet test --solution Measure.slnx` | 6 total, 6 succeeded |
| Locked restore | `dotnet restore --locked-mode`; then a changed TUnit version under `ContinuousIntegrationBuild=true` | exit 0; then `NU1004` |
| CI-mode build | `dotnet build -p:ContinuousIntegrationBuild=true` | exit 0 |
| Rule counts per package | [`tools/count-analyzer-rules.cs`](tools/count-analyzer-rules.cs), a file-based C# app that loads each analyzer DLL and reads `SupportedDiagnostics` and `IsEnabledByDefault`. Run it as `LIST=S dotnet run count-analyzer-rules.cs -- <path to SonarAnalyzer.CSharp.dll>` to list Sonar's off-by-default ids. | the coverage table above |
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
| A code file without the header | the two header lines removed from `tests/Jmap.AotSmoke/Jmap.AotSmoke.csproj`; `reuse lint` with the old globs, then with the rewritten `REUSE.toml` | compliant, because a glob covered it; then that file, and no other, under "missing copyright and licensing information" |
| Documents that quote the header | `reuse spdx` for `AGENTS.md` and the stage 1 plan | `CC-BY-4.0` and `CC0-1.0`: the annotations override the quoted lines |
| A comment line in the API lock | `; probe`, `// probe` and `# probe` in turn as line 2 of `src/Jmap.Core/PublicAPI.Unshipped.txt`; build | `RS0017` each time: the line is read as a symbol, so the API lock files stay in `REUSE.toml` |
| A comment line in a banned list | the four `BannedSymbols.txt` files open with two `//` header lines | accepted: their bans fire (above) |
| The .NET gate as recipes | `just reuse restore build test aot-smoke aot-test` | exit 0; 0 warnings; 3 tests on the JIT; the smoke app exits 0; 1 test in each native run |
| `global.json` names another SDK than `mise.toml` | `11.0.101` in `global.json`; `just versions` | `versions: mise.toml pins dotnet '11.0.100' and global.json names '11.0.101'`, exit 1 |
| A secret on another branch | a fabricated `ghp_` token committed on a local branch `probe-secret`; `just secrets` from `stage-01-foundation` | `github-pat` in `probe.txt` at that commit, exit 1; after the branch is deleted, no leaks, exit 0 |
| A shallow clone | `git clone --depth 1` of the branch; `just secrets` in it | `secrets: this is a shallow clone; the scan needs the whole history`, exit 1 |
| The workflow passes its own checks | `just workflows mirror` | actionlint and pinact silent; zizmor "No findings to report"; exit 0 |
| An action referenced by tag | the first `actions/checkout` changed to `@v7`; `just workflows` | zizmor `unpinned-uses` (high) on that line, exit 1 |
| A gate recipe the workflow does not run | `fmt` added to `_gate`; `just mirror` | `mirror: .github/workflows/ci.yml: the job dotnet has no step 'run: just fmt'`, exit 1 |
| A gate step in the wrong job | the `Build` step moved from `dotnet` to `checks`; `just mirror` | `… the job dotnet has no step 'run: just build'`, exit 1 |
| Everything on the host | `just ci` | exit 0 in 37 s, worktree unchanged |
| An untracked file without the header | `probe-untracked.txt` present; `just ci` | `reuse` names the file, exit 1 |
| A worktree dirty before the checks | an untracked `probe.toml` with the header; `just ci` | exit 0: the state is compared, not required clean |
| A check that changes the worktree | the `restore` recipe also appends a line to `mise.toml`; `just ci` | `ci: a check changed the worktree:` and the status, exit 1 |
| A C# file laid out differently from CSharpier's output | the property in `src/Jmap.Core/Placeholder.cs` broken over two lines with extra spaces; `just build`, then `just fmt` | `Placeholder.cs : error : Was not formatted.`; after `fmt` the file is back as committed |

### Not verified

- **The `SonarLint.xml` parameter mechanism.** Unused: `S1451` is excluded and `S1200` is kept at
  its default.
- **A native x64 machine.** x64 ran under emulation only.
- **`CheckForOverflowUnderflow`'s runtime effect.** It has no build-time signature.

### Corrections made during the work

- **Lock files.** An option description claimed that without lock files, transitive versions shift
  when a dependency publishes a new version. NuGet resolves the lowest version a range allows, so
  they don't by themselves. Lock files add content-hash verification and make any graph change a
  reviewable diff.
- **`S3966`.** It was cited as one of Sonar's off-by-default rules. It is on by default.
