# Umbrella specification

**Status:** proposed on 2026-12-05. Stage names are provisional.

This document divides the construction of the library into 24 stages. It fixes each stage's
purpose, boundary, order and closing evidence, and the rules every stage inherits. It does not
design any stage: each stage gets a SPEC and a PLAN of its own (§8).

Two documents are authoritative and are not repeated here:

- [`ARCHITECTURE.md`](../../../ARCHITECTURE.md): the design. Section references such as "§12" below
  point into it unless they name this document.
- [`docs/ANALYZER-CONFIG.md`](../../ANALYZER-CONFIG.md): the measured compiler, analyzer, API-lock
  and Native AOT configuration.

## 1. Intent

A JMAP client library for .NET 11 in C# 15 that any .NET application can use, from a command-line
tool to an Avalonia desktop mail client. It implements all of JMAP Core [RFC 8620] and JMAP Mail
[RFC 8621], works with the current releases of Stalwart, Apache James and Cyrus, compiles under
Native AOT, and offers its consumers a modern, idiomatic API.

The work is large and will be carried out stage by stage, mostly by coding agents. The umbrella
exists so that each stage is small enough for one SPEC and one PLAN, depends only on stages already
closed, and closes on evidence rather than on the existence of code.

## 2. Goals, non-goals and anti-goals

### Goals

- Every section of RFC 8620 and RFC 8621 that binds a client is implemented, and so is each part of
  another RFC those two rely on (§5 of this document maps sections to stages).
- The three servers are read and written correctly, each at its latest stable release.
- The public API follows current .NET design practice and uses what C# 15 and .NET 11 provide:
  unions, `closed` hierarchies, extension members, static abstract interface members,
  `TimeProvider`, source generation, the in-box `System.Text.Json`, `ActivitySource` and `Meter`.
- Every assembly publishes and runs under Native AOT on Linux, Windows and macOS, each on x64 and
  arm64.
- The architecture is followed as written.
- The analyzer configuration passes as measured.
- The umbrella ends with packages on NuGet at version 1.0.

### Non-goals

- JMAP extensions other than Mail: Blob management [RFC 9404], Quotas [RFC 9425], MDN [RFC 9007],
  S/MIME [RFC 9219], Calendars. The extension contract (§5 of the architecture) keeps them possible.
- A local cache or offline store, other mail protocols, UI types, credential storage.
- A devcontainer. Development happens on the macOS host; every platform is proven in CI.
- A performance benchmark suite as a gate.

### Anti-goals

Each of these makes a stage a failure even when its code works:

- an analyzer rule excluded, relaxed or silenced without the developer's approval of that one case;
- a third-party package adopted without the developer's approval of that one package;
- a stage closed on code that exists but without its evidence;
- a stage that leaves `just ci` failing;
- a convenience that performs I/O of its own, or a retry the caller did not ask for;
- a public API change that does not appear in the API lock files;
- the design of an existing JMAP client reproduced in place of the architecture.

## 3. Decisions

| Topic | Decision |
| --- | --- |
| Scope | All of RFC 8620 and RFC 8621, plus JMAP over WebSocket [RFC 8887], a hosting and dependency-injection package, the JMAP-specific analyzer rules, and NuGet packaging through 1.0 |
| Stage cut | A walking skeleton first; then `Jmap.Core` one layer at a time; then `Jmap.Mail` one entity at a time |
| Platforms | `linux-x64`, `linux-arm64`, `win-x64`, `win-arm64`, `osx-x64` and `osx-arm64`, all locked |
| Development platform | The macOS host (`osx-arm64`), natively |
| Platform evidence | On every push, CI builds, tests and AOT-publishes on all six platforms in parallel, each on GitHub's native runner for it, with no emulation |
| Runtime dependencies | `Jmap.Core`, `Jmap.Mail` and `Jmap.Client` have none. Third-party packages are for tests, tooling and the hosting package. |
| Delivery | One pull request per stage. An agent commits locally on the stage's branch and pushes once, when the stage's work is complete. A CI failure is fixed by updating the pull request, which is merged when CI is green. |
| Slow suites | The live-server suite and fuzzing run from their own `just` recipes and on-request workflows, never in `just ci` |
| Analyzer exclusions | Granted only by the developer, one case at a time (§4 of this document, rule 2) |
| Third-party packages | Adopted only with the developer's direct and explicit approval, one package at a time (rule 3) |
| Server limitations | A server is excused from a live test only by a recorded limitation: its own answer, kept in the corpus (rule 7) |
| Discovery | `JmapClient` is built from the session resource's URL. Discovery from a domain offers both ways of RFC 8620 §2.2: `/.well-known/jmap` and DNS SRV. |
| Compiler-hosted code | Analyzer and generator projects target `netstandard2.0`, as the compiler requires. Their tests, and the compile-failure tests, host the compiler in-process in test projects that run under the JIT only. |
| API sign-off | Closing stage 4 settles the consumer surface (§2). The extension contract and the interpreter contract stay provisional until stages 9 to 11 close. |
| Licence headers | Every code file carries an inline SPDX header. Documents under `docs/superpowers/` carry none. |

## 4. Rules every stage inherits

1. **The gate.** `just ci` passes on the macOS host, and CI passes on all six platforms. The .NET
   gate runs on each platform: a locked restore, a build with no warnings, the tests, the AOT
   smoke publish and run for every shipped assembly, and the test suite published and run as a
   native executable. The repository checks, which do not vary by platform, run once in CI and in
   `just ci`. One exemption is granted: a test project that hosts the C# compiler in-process, to
   test an analyzer, a source generator or a compile failure, runs under the JIT only. Every other
   rule applies to it.
2. **No rule is relaxed by an agent.** Code is reshaped to satisfy a rule. An agent never adds an
   `.editorconfig` severity, a `NoWarn`, a `WarningsNotAsErrors`, a `#pragma` or a
   `[SuppressMessage]`, and never removes or weakens an analyzer or a compiler setting. When a rule
   cannot be satisfied by reshaping code, the agent stops and reports the rule, the code, why
   reshaping fails, and the narrowest exclusion that would work. The developer decides. A granted
   exclusion is recorded with its reason in `.editorconfig` and in the exclusions table of
   `docs/ANALYZER-CONFIG.md`.
3. **No third-party package is adopted by an agent.** The base class library is preferred wherever
   it does the job. Where a package would do better, the stage SPEC proposes it with measurements:
   that it builds clean under the analyzer configuration, is AOT- and trim-compatible where it
   reaches a shipped or published assembly, and is maintained. The developer approves each package
   directly and explicitly, one at a time, before it is referenced anywhere; approving a SPEC does
   not approve the packages it names. Licences are the developer's concern and are not assessed by
   an agent. An approved package's version goes in `Directory.Packages.props` and the lock files
   are regenerated.
4. **The architecture is followed, and changed only in the open.** A stage that finds the design
   must change proposes the change to the developer first. `ARCHITECTURE.md` is then rewritten in
   place so that it states the current design and nothing else.
5. **The public API is locked.** Every change to a public member appears in a `PublicAPI.*.txt`
   diff and is reviewed with the stage.
6. **A stage closes on evidence.** Its rows of §12 pass. A new gate is shown to catch a planted
   failure before it is relied on. A stage that adds a decoder or an encoder adds, for its own
   types, the totality and round-trip properties, the fuzz target and the RFC examples.
7. **The wire is checked against real servers.** A stage that adds or changes anything sent or
   received adds live tests against all three servers and recorded payloads from each, and enters
   every tolerance in the deviations register (§6 of the architecture). A server is excused from a
   live test only by a recorded limitation: its own answer to the request, kept in the corpus.
   "All three servers" in a closing condition is read this way. A behaviour no live server can be
   made to produce is evidenced by a replayed or constructed response.
8. **New language and platform features are verified, not assumed.** C# 15 and .NET 11 are recent:
   a stage that leans on a feature confirms its behaviour against current documentation and a
   build.
9. **SPEC before PLAN, PLAN before code.** A stage starts when the stages it needs have closed.
10. **One pull request per stage.** A stage's SPEC, PLAN and work are committed locally on its own
    branch. Nothing is pushed until the work is complete and `just ci` passes on the host; the
    branch is then pushed once and opened as the stage's pull request. A CI failure is fixed by
    updating that pull request. It is merged when CI is green, and the stage closes with it.

## 5. Stage map

| # | Stage | Needs | Evidence rows of §12 it owns |
| --- | --- | --- | --- |
| 1 | Foundation | — | Layer direction between assemblies; banned symbols; Native AOT; public-API lock |
| 2 | Consumer examples | 1 | The API serves its consumers (compiling) |
| 3 | Live servers | 1 | Real servers are read correctly (the harness and the corpus) |
| 4 | Walking skeleton | 2, 3 | The API serves its consumers (running) |
| 5 | In-repo analyzer | 4 | Layer direction inside a pure assembly |
| 6 | Verification toolkit | 4 | The mechanisms for totality, round trips, well-formed plans, illegal states |
| 7 | Core vocabulary | 5, 6 | Illegal states do not compile |
| 8 | Core codec | 7 | Decoding is total; encoding and decoding agree |
| 9 | Properties and shapes | 8 | Illegal states do not compile (shapes and updates) |
| 10 | Calls and standard methods | 9 | Closed sets are handled exhaustively |
| 11 | Session, planning and reading | 10 | A planned request is well formed |
| 12 | Exchange | 11 | Exchange is resource-safe and cancellable |
| 13 | Blobs | 12 | As 12, for streams |
| 14 | Push | 12 | As 12, for long-lived streams |
| 15 | Conversations | 12 | Properties over a reference model of each conversation |
| 16 | Mail: Mailbox | 12 | Real servers are read correctly (Mailbox) |
| 17 | Mail: Email read and Thread | 16 | The same (Email, Thread) |
| 18 | Mail: Email query | 17 | The same (queries, snippets) |
| 19 | Mail: Email write | 13, 17 | The same (writes) |
| 20 | Mail: sending and vacation | 19 | The same (Identity, EmailSubmission, VacationResponse) |
| 21 | Compatibility pass | 13–15, 18, 20 | Real servers are read correctly (complete) |
| 22 | WebSocket | 14 | As 12, for the second interpreter |
| 23 | Hosting | 12 | Native AOT for the hosting package |
| 24 | Packaging and 1.0 | 21–23 | Public API changes are deliberate (package validation) |

**RFC coverage.** Every section that binds a client is owned by the stages named.

| RFC 8620 | Stage |
| --- | --- |
| §1.2–1.4 data types | 7 |
| §2 session resource | 11 |
| §2 `maxConcurrentRequests`; `maxConcurrentUpload` and `maxSizeUpload` | 12; 13 |
| §2.2 service autodiscovery | 12 |
| §3.1 making an API request | 12 |
| §3.2–3.5 invocation, request, response | 8, 10, 11 |
| §3.6.1 request-level errors | 8, 12 |
| §3.6.2 method-level errors | 10 |
| §3.7 references | 10, 11 |
| §4 `Core/echo` | 10 |
| §5.1–5.6 standard methods | 10 |
| §6 binary data | 13 |
| §7 push | 14 |
| §8.1–8.5 security: transport, authentication, discovery, parsing, denial of service | 8, 12 |
| §8.6–8.7 security: push server, push encryption | 14 |

| RFC 8621 | Stage |
| --- | --- |
| §1.3 capabilities, §1.6 ids | 16 |
| §1.5 push, with the `EmailDelivery` type | 16 |
| §2 Mailboxes | 16 |
| §3 Threads | 17 |
| §4.1–4.3 Email properties, get, changes | 17 |
| §4.4–4.5 Email query, queryChanges | 18 |
| §4.6–4.9 Email set, copy, import, parse | 19 |
| §5 search snippets | 18 |
| §6 Identities | 20 |
| §7 Email submission | 20 |
| §8 vacation response | 20 |
| §9.1–9.3 security: body parts and display | 17 |
| §9.4, §9.6 security: submission, permission to send | 20 |
| §9.5 security: partial account access | 16 |

Supporting RFCs are implemented only as far as these stages need them: dates [RFC 3339], URI
templates [RFC 6570], JSON Pointer [RFC 6901], I-JSON [RFC 7493], problem details [RFC 7807], HTTP
semantics [RFC 9110], message and MIME structure as JMAP exposes it [RFC 5322, RFC 2045–2047],
the SMTP envelope and its parameters [RFC 5321 and the extensions a server advertises], collation
identifiers [RFC 4790], Web Push keys [RFC 8030, RFC 8291] and WebSocket [RFC 6455].

## 6. Stages

Each entry says what the stage is for, what it delivers, where it stops, and when it closes. "Closes
when" adds to rule 1; it never replaces it.

### 6.1 Foundation

- **For:** a repository in which every later stage can run the whole gate from its first commit.
- **Delivers:**
  - the measured configuration files from `.scratch/measure/`, promoted to the repository root;
  - a solution with `Jmap.Core`, `Jmap.Mail` and `Jmap.Client`, a test project for each, and an AOT
    smoke app that roots all three, each holding only the minimum that builds;
  - project references that enforce the layer direction between assemblies;
  - a banned-symbol list per assembly, with namespace-wide bans measured;
  - API lock files per assembly;
  - the four platforms beyond the two measured ones added to the locked platforms and measured;
  - `mise.toml` as the one source of tool versions, with `global.json` held in step;
  - a `justfile` whose `ci` recipe is mirrored job for job by the CI workflow;
  - REUSE compliance, with an inline SPDX header on every code file and a check that fails on one
    without;
  - agent instructions (`AGENTS.md`, `CLAUDE.md`), Markdown and workflow linting, and a secrets
    scan;
  - the RFC texts under `docs/rfcs/`.
- **Stops at:** no library behaviour. The sample code in `.scratch/measure/` is measurement
  material and is not carried over.
- **Closes when:** `docs/ANALYZER-CONFIG.md` describes six platforms and three assemblies as
  measured; `just ci` is green on the host and CI is green on all six platforms; a planted
  violation of each kind (analyzer rule, banned symbol, unformatted file, unlocked package,
  undeclared public member, reflection reached by the AOT compiler) fails the gate.

### 6.2 Consumer examples

- **For:** fixing what the library must feel like before any of it is built (§14, step 1).
- **Delivers:** the three examples as projects that compile against the public API alone: the
  twenty newest inbox subjects, a message sent whose draft could not be filed, and a catch-up from a
  saved state. With them, the declarations of every public type and member they touch, recorded in
  the API lock files.
- **Stops at:** nothing runs. Declarations carry no behaviour beyond what the gate demands.
- **Closes when:** the examples build under the gate, and the developer has read them and accepts
  them as the target.

### 6.3 Live servers

- **For:** real servers to test against, and a corpus of what they actually send.
- **Delivers:** Stalwart, Apache James and Cyrus under Docker at pinned releases, with seeded
  accounts and mail; `just` recipes to start, stop, reset and inspect each; a corpus of recorded
  payloads with the server and release each came from; the deviations register, as a document
  whose entries point at the payloads that motivate them; an on-request workflow that starts the
  servers.
- **Stops at:** no library code. The servers are exercised with plain HTTP. The servers run on
  Linux and on the macOS host; the live suite is not part of the six-platform gate.
- **Closes when:** from a clean machine, one recipe brings up all three servers and each returns a
  session resource to a seeded account; the corpus is in the repository.

### 6.4 Walking skeleton

- **For:** proving the architecture end to end before any layer is widened (§14, step 3).
- **Delivers:** the narrowest path through all four layers and all three assemblies on which the
  three examples run: enough vocabulary, codec, properties, calls, planning, reading, session
  handling and sending, and enough of Mailbox, Email and EmailSubmission. It also fixes the
  namespace layout, including which layer holds properties and shapes.
- **Stops at:** breadth. Whatever an example does not need is left out. Skeleton code has no
  protected status: later stages replace it freely, and the extension and interpreter contracts
  it publishes are first drafts.
- **Closes when:** all three examples run against all three servers; every gate that exists holds;
  the developer signs off the consumer surface shown by the examples and the lock files (§14,
  step 4).

### 6.5 In-repo analyzer

- **For:** the guarantees the compiler and the adopted analyzers cannot give.
- **Delivers:** an analyzer project used by the build and not shipped, with rules for: layer
  direction inside a pure assembly (Vocabulary → Codec → Protocol); every public throw being a
  `JmapException` or an argument guard; `JsonElement` appearing in public members only inside the
  extension contract. The SPEC decides which of the gaps listed under *Not enforced* in
  `docs/ANALYZER-CONFIG.md` it also closes, and whatever stage 1 found banned-symbol lists unable
  to express. The analyzer project is the first to target `netstandard2.0`; the stage measures the
  configuration for that target and records it in `docs/ANALYZER-CONFIG.md`.
- **Stops at:** rules about JMAP semantics that a test expresses better.
- **Closes when:** each rule has tests for code it must report and code it must leave alone, in a
  test project that hosts the compiler (rule 1); the skeleton builds clean under all of them.

### 6.6 Verification toolkit

- **For:** the test mechanisms §12 names, built once and proven before the layers rely on them.
- **Delivers:** property-based testing; coverage-guided fuzzing with its own recipe and on-request
  workflow; compile-failure tests, in a test project that hosts the compiler (rule 1); golden
  request bytes; every JSON example in RFC 8620 and RFC 8621 extracted as test data; a way to
  replay the recorded payload corpus. Each mechanism is chosen and measured in the SPEC.
- **Stops at:** the mechanisms and one real use of each on skeleton code. Coverage belongs to the
  stages that follow.
- **Closes when:** each mechanism catches a planted defect of the kind it exists for.

### 6.7 Core vocabulary

- **For:** Layer 1 of `Jmap.Core`, complete (§6).
- **Delivers:** a type for every RFC 8620 data type that carries meaning; the open registries
  (capabilities, method error types, set error types) with the raw value kept; library-owned
  immutable collections with structural equality; distinct representations for absent, null and
  value; strict construction for client-originated values and the Codec-only path for server-sent
  ones.
- **Stops at:** JSON, and anything specific to Mail.
- **Closes when:** properties hold for every parser and constructor, and compile-failure tests show
  that an invalid value cannot be built from outside.

### 6.8 Core codec

- **For:** Layer 2 of `Jmap.Core`, complete (§8).
- **Delivers:** decoders and encoders as explicit values; `DecodeError` with a JSON Pointer path and
  a closed kind, every error in a unit reported; deterministic encoding; `RawJson`; size and depth
  bounds; codecs for the request and response envelope, invocations, and request-level errors.
- **Stops at:** deciding anything about a request. Codec turns bytes into values and back.
- **Closes when:** property tests and fuzzing show any bytes in, a value or a located error out;
  round-trip properties hold; the envelope of every RFC 8620 §3 example decodes and re-encodes.

### 6.9 Properties and shapes

- **For:** the unit of modelling for every entity (§7), and the extension contract a data model is
  written against.
- **Delivers:** `Property`, `Shape`, `PropertyBag`; updates built from settable properties, with
  the prefix rule of RFC 8620 §5.3 checked once for every entity; the entity interfaces; the shape
  source generator, shipped as an analyzer with `Jmap.Core` and targeting `netstandard2.0`.
- **Stops at:** real entities. The stage is proven on entities defined in its tests.
- **Closes when:** a requested property list and its result type cannot disagree (compile-failure
  tests); the generator's output is locked by tests that host the compiler (rule 1) and its errors
  are reported at compile time; the generator works in an AOT-published consumer.

### 6.10 Calls and standard methods

- **For:** the first half of Layer 3: what a consumer can ask (§9.1).
- **Delivers:** `JmapCall<TResponse>`; typed result references and references to objects created in
  the same request; `/get`, `/changes`, `/set`, `/copy`, `/query` and `/queryChanges`, generic over
  what an entity declares; filters and comparators; `Core/echo`; `MethodError` and `SetError` as
  data; secondary results; the read-only declaration of each call type.
- **Stops at:** assembling a request. A call is a value; nothing here plans or sends.
- **Closes when:** calling a method an entity lacks does not compile; every closed set is matched
  without a discard arm; the arguments and responses of the RFC 8620 §5 examples are reproduced.

### 6.11 Session, planning and reading

- **For:** the second half of Layer 3: the two pure functions that bracket every exchange (§9.2,
  §9.3).
- **Delivers:** `Session` with its lookups, limits and URL templates; `Plan`, with call ids,
  `using`, capability and limit checks, the dependency closure of a batch, and deterministic
  client-minted ids; `Read`, with responses grouped by call id and failures contained to the
  smallest enclosing unit (§11). A plan does not depend on its transport: a second envelope can be
  written around the same planned request.
- **Stops at:** effects. `Jmap.Core` still mentions no `Task`, network or clock.
- **Closes when:** properties over generated call graphs agree with a reference model of RFC 8620
  §3; the same calls always plan to the same bytes; the complete requests and responses of the
  RFC 8620 §3.7 and §5 examples are planned and read, equal to the RFC's once call ids and creation
  ids are mapped; a planted unreadable call does not hide its neighbours' outcomes.

### 6.12 Exchange

- **For:** Layer 4: the one type with effects (§10).
- **Delivers:** `JmapClient` with `GetSessionAsync` and both `SendAsync` forms; discovery of the
  session resource's URL from a domain, through `/.well-known/jmap` and through DNS SRV (RFC 8620
  §2.2); the shared, single-flight session refresh; classification of HTTP results; the one
  function that turns a fault into a `JmapException`; cancellation; response size caps; the
  session's `maxConcurrentRequests`; the read-only mark on each request; telemetry through
  `ActivitySource` and `Meter`. Its SPEC rewrites §10 of the architecture to include discovery.
- **Stops at:** blobs, push and conversations, which are stages 13 to 15. No retries.
- **Closes when:** fault injection through a fake `HttpMessageHandler` and `TimeProvider` shows
  every send ends in a response, a classified fault or cancellation with its resources released;
  the banned-symbol list shows Exchange speaks no JSON; telemetry never carries a body or a token.

### 6.13 Blobs

- **For:** binary data (RFC 8620 §6).
- **Delivers:** `UploadAsync` and `DownloadAsync` over the caller's `Stream`, never buffered whole;
  `Blob/copy`; the upload and download URL templates; `maxSizeUpload` and `maxConcurrentUpload`.
- **Closes when:** a blob larger than any buffer round-trips against all three servers with bounded
  memory, and cancellation mid-stream releases the connection.

### 6.14 Push

- **For:** learning of changes without polling (RFC 8620 §7).
- **Delivers:** `ListenAsync` over the event-source connection, with `StateChange`, pings,
  `closeafter` and resumption; `PushSubscription/get` and `/set`; decoders for the `StateChange` and
  `PushVerification` objects a push endpoint receives.
- **Stops at:** receiving or decrypting Web Push messages, which is the application's endpoint.
- **Closes when:** a change made on each server arrives as a `StateChange`; a dropped connection is
  reported and resumable; cancellation ends the stream cleanly.

### 6.15 Conversations

- **For:** work that spans several requests (§9.4).
- **Delivers:** the conversation contract and `RunAsync`; paging a query; catch-up from a saved
  state, yielding `SyncEvent<TResult>` with resets and checkpoints.
- **Stops at:** storing anything. The consumer owns persistence.
- **Closes when:** properties over a reference model show that a consumer stopped at any point
  resumes from its last checkpoint without loss or duplication; every call a conversation makes is
  read-only.

### 6.16 Mail: Mailbox

- **For:** the first entity of `Jmap.Mail`, and proof that a data model needs only the extension
  contract.
- **Delivers:** the Mail capability objects of session and account; keywords and mailbox roles as
  open value types; the type names push reports for Mail, `EmailDelivery` among them; Mailbox with
  its rights, every method of RFC 8621 §2, standard shapes and named updates.
- **Closes when:** `Jmap.Mail` builds with no access to `Jmap.Core` internals; the Mailbox examples
  of the RFC round-trip; live tests pass on all three servers.

### 6.17 Mail: Email read and Thread

- **For:** reading mail (RFC 8621 §3, §4.1–4.3).
- **Delivers:** Email's metadata properties; header properties in every parsed form, as computed
  properties; body structure, body values and the fetch arguments that govern them; `Email/get`,
  `Email/changes`; Thread; standard shapes such as a summary and a full message.
- **Stops at:** querying and writing.
- **Closes when:** recorded messages from all three servers, including malformed and unusual ones,
  decode to values or located errors; live tests pass.

### 6.18 Mail: Email query

- **For:** finding mail (RFC 8621 §4.4–4.5, §5).
- **Delivers:** every filter condition and sort property; the sort options an account advertises,
  readable from the session; thread collapsing; `Email/query`, `Email/queryChanges`;
  `SearchSnippet/get`; filter helpers. Planning does not reject a filter or sort: the server's
  method error is the outcome.
- **Closes when:** each filter condition and sort is exercised on every server that supports it,
  and an unsupported one is reported as the method error the server gives.

### 6.19 Mail: Email write

- **For:** changing and creating mail (RFC 8621 §4.6–4.9).
- **Delivers:** `Email/set` with creation that satisfies the body-structure constraints by
  construction, keyword and mailbox updates, and destruction; `Email/copy`; `Email/import`;
  `Email/parse`.
- **Closes when:** an invalid creation cannot be constructed; each item's outcome, the item or its
  `SetError`, is reported in full on partial success; live tests pass.

### 6.20 Mail: sending and vacation

- **For:** the rest of RFC 8621 (§6–8).
- **Delivers:** Identity; EmailSubmission with its envelope, the submission extensions a server
  advertises, `onSuccessUpdateEmail` and `onSuccessDestroyEmail`, and the implicit `Email/set` as a
  secondary result; VacationResponse.
- **Closes when:** the second consumer example holds in every variant (draft filed, `SetError`,
  `MethodError`, `NotReported`), from live servers where one can be made to produce the variant and
  from replayed or constructed responses otherwise; a message sent through each server arrives;
  live tests pass.

### 6.21 Compatibility pass

- **For:** one deliberate sweep of the whole library against the latest servers.
- **Delivers:** the full live suite on the newest stable release of each server; a refreshed
  payload corpus; a complete deviations register; a record of what each server does not support.
- **Closes when:** every live test passes or is tied to a recorded server limitation, and all three
  examples run on all three servers.

### 6.22 WebSocket

- **For:** JMAP over WebSocket [RFC 8887] as a second interpreter of the same plans (§10).
- **Delivers:** requests and responses over one connection, request-level errors, and push over the
  same connection; in `Jmap.Core`, the codecs for the WebSocket messages, written around the same
  planned request.
- **Stops at:** any change to how calls are planned or responses read. A second protocol
  implementation is a failure.
- **Closes when:** the live suite for sends and push passes over WebSocket on every server that
  offers it, and the fault-injection evidence of stage 12 holds for the socket.

### 6.23 Hosting

- **For:** consumers built on the generic host.
- **Delivers:** a fourth, optional package that registers the client with dependency injection and
  `IHttpClientFactory`, binds its options, and documents how a resilience handler reads the
  read-only mark.
- **Stops at:** `Jmap.Core`, `Jmap.Mail` and `Jmap.Client`, which gain no dependency.
- **Closes when:** a hosted sample publishes and runs under Native AOT.

### 6.24 Packaging and 1.0

- **For:** shippable packages and a frozen API (§13, §14 step 4).
- **Delivers:** package metadata and readmes; SourceLink and deterministic builds; package
  validation against a baseline; the shape generator packed with `Jmap.Core`; a release workflow;
  a review of the public API from the consumer's side; the unshipped API entries moved to shipped.
- **Closes when:** a fresh application that references only the packed packages builds, publishes
  under Native AOT and runs the three examples; the developer approves the API; 1.0 is published.

## 7. Order

Stages run in number order by default. Where a stage needs only earlier stages that have closed
(§5), it may run beside another:

- 2 beside 3;
- 5 beside 6;
- 13, 14 and 15 beside each other, and beside the Mail stages from 16 on;
- 22 and 23 at any time after the stages they need.

Until stage 4 closes, the examples and the API change together. After it, a change to the consumer
surface needs the developer's approval; the extension contract and the interpreter contract are
reshaped by stages 9 to 11 and settle when those close. From stage 7 on, a layer is complete when
its evidence passes, not when its code exists (§14, step 5).

## 8. Stage documents

| Document | Path | Holds |
| --- | --- | --- |
| SPEC | `docs/superpowers/specs/YYYY-MM-DD-stage-NN-<name>-design.md` | The stage's design |
| PLAN | `docs/superpowers/plans/YYYY-MM-DD-stage-NN-<name>.md` | The stage's tasks |

Both are committed. A stage SPEC states:

- the RFC sections it implements, read from `docs/rfcs/`;
- the public API it adds, as it will appear in the lock files;
- the evidence that closes it, and the planted failures that prove each new gate;
- every package it proposes for the developer's approval, with its measurements (rule 3);
- every rule conflict it foresees, for the developer's decision (rule 2);
- what each of the three servers is known to do differently.

## 9. Inputs

| Input | Where |
| --- | --- |
| Measured configuration | `.scratch/measure/` (not tracked) |
| RFC texts | `~/projects/jmap-client/docs/rfcs/` |
| Three-server Docker setup and seed scripts | `~/projects/jmap-client/.devcontainer/` |
| Recorded server payloads | `~/projects/jmap-client/tests/testdata/captured/` |
| Known server deviations | `~/projects/jmap-client/docs/design/known-server-deviations.md` |

These are taken as language-neutral material: files to copy and adapt, and facts about servers. No
design is taken from them.

## 10. Left to the stage SPECs

- How a declared but unbuilt API satisfies the gate (stage 2).
- Which layer holds properties and shapes, proposed as a change to the architecture (stage 4).
- The property-testing and fuzzing mechanisms (stage 6).
- How a DNS SRV record is looked up: a base-class-library API if .NET 11 has one, else a package
  the developer approves or a query written in the library (stage 12).
- Whether Exchange queues to honour the concurrency limits or reports them, proposed as a change
  to the architecture (stages 12 and 13).
- Final names of types, members, namespaces, assemblies and packages (each stage; frozen at 24).
- Pre-release versions before 1.0 (stage 24).
