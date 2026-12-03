# Architecture

**Status:** proposed on 2026-12-03. Nothing is built yet; type, member and assembly names are
provisional. The compiler, analyzer, API-lock and Native AOT configuration relied on here is
measured in [`docs/ANALYZER-CONFIG.md`](docs/ANALYZER-CONFIG.md).

A JMAP client is a translator with a network connection: typed intent becomes request JSON, response
JSON becomes typed facts, and the I/O between is one small loop. One rule drives the design:

> Everything a consumer can ask of a server is an immutable value. One interpreter performs every
> effect.

## 1. Scope

| Aspect | Decision |
| --- | --- |
| Implements | JMAP Core [RFC 8620] and JMAP Mail [RFC 8621]. Further capabilities plug in without changing the core. |
| Platform | `net11.0`, C# 15, Native AOT and trimming, no runtime package dependencies |
| Consumers | .NET command-line tools and desktop applications |
| Out of scope | A local cache or offline store, other mail protocols, UI types, credential storage |

## 2. Consumer surface

A consumer needs only five things: the client, the session, an entity's call constructors, its
standard shapes, and results.

- **A convenience is a constructor of values:** a standard shape, a filter helper, a named update, a
  conversation. None performs I/O and all go through the same `JmapClient` members, so there is one
  implementation and one failure model (§11).
- **Values compose unchanged.** A call sent alone is the same value that goes into a batch.
- **The protocol sets the round trips.** A reference replaces a whole argument and cannot reach
  inside a filter [RFC 8620 §3.7], so finding a mailbox by role and querying it are two requests.

## 3. Principles

| # | Principle | Source | Applied in |
| --- | --- | --- | --- |
| P1 | A layer removes a concept from every layer above it, and uses only the layers below it | [Dijkstra68], [Parnas79] | §4 |
| P2 | A module hides one design decision | [Parnas72] | §4, §5 |
| P3 | A value that exists is valid; illegal states have no representation | [Hoare72], [Minsky10], [King19] | §6, §7 |
| P4 | Input is recognised in full before anything acts on it | [Sassaman13] | §8 |
| P5 | Logic is pure and describes; effects sit at the edge and interpret | [Moseley06], [Bernhardt12], [Benfield16] | §9, §10 |
| P6 | Every fact has one authoritative place | [Hunt99] | §7 |
| P7 | Accept liberally, send strictly, and record every tolerance | [RFC 1122], [RFC 9413] | §6, §8 |
| P8 | A violated precondition is the caller's bug; every other failure is a result | [Meyer92] | §11 |
| P9 | Only the endpoint can decide whether an operation may be repeated | [Saltzer84] | §10 |
| P10 | Closing a set of cases is a promise about the future | [Wadler98] | §13 |
| P11 | An API is easy to use correctly and hard to use incorrectly | [Bloch06] | §2, §9 |

## 4. Layers

A layer is defined by the concept it removes from the layers above, not by the kind of code it holds
(P1), and is verified against the contracts of the layers below without reading them.

| Layer | Removes from the layers above | Holds on exit | Effects |
| --- | --- | --- | --- |
| 1. Vocabulary | Invalid values | Every value that exists satisfies its RFC definition | None |
| 2. Codec | JSON | Bytes become values or a located error, never an exception. Values become bytes deterministically. | None |
| 3. Protocol | The request envelope: call ids, method names, capability URIs, reference paths, server limits | A planned request is well formed and within the session's limits. Every call has a typed result. | None |
| 4. Exchange | HTTP, session freshness, time, concurrency | A send ends in a response, a classified fault or cancellation, with its resources released | All |

The consumer's program is the layer above Exchange. Two rules make the boundaries checkable:

- **Only Exchange has effects.** Layers 1 to 3 never mention `Task`, `System.Net`, `System.IO`, the
  clock, randomness or the environment.
- **Nothing above Codec speaks JSON.** Exchange takes request bytes from Protocol, hands it response
  bytes, and never mentions `System.Text.Json`.

## 5. Assemblies

| Assembly | Holds | References | Effects |
| --- | --- | --- | --- |
| `Jmap.Core` | Vocabulary, Codec and Protocol for RFC 8620 | The base class library | None |
| `Jmap.Mail` | Vocabulary, Codec and Protocol for RFC 8621 | `Jmap.Core` | None |
| `Jmap.Client` | Exchange | `Jmap.Core` | All |

- **Three assemblies, not one per layer.** `internal` is C#'s only compiler-enforced wall and also
  guards the constructors Codec needs and consumers must not reach (§6). Assemblies are therefore
  spent where the kind of guarantee changes: pure against effectful, core against data model. Inside
  a pure assembly an in-repo analyzer enforces Vocabulary → Codec → Protocol.
- **`Jmap.Core` has three public faces in separate namespaces:** the consumer surface (§2); the
  extension contract for data models (entity interfaces, properties, decoders and encoders, the call
  base type); the interpreter contract for Exchange (§9.2).
- **`Jmap.Mail` has no privileged access.** It uses the extension contract alone, as a third-party
  capability would; no `InternalsVisibleTo` exists between shipped assemblies.
- **`Jmap.Client` does not reference `Jmap.Mail`:** no effectful code is specific to a data model.
- **The shape generator** (§7) ships as an analyzer in the `Jmap.Core` package and emits only calls
  to the extension contract.
- **Dependency-injection and hosting integration** is an optional package outside the layers.

## 6. Vocabulary

- **One type per RFC data type that carries meaning:** `Id`, `UtcDate`, `UnsignedInt`
  [RFC 8620 §1.2–1.4], `State`, capability URIs, keywords. Nothing returned or stored is a bare
  `string` or `long`. A parameter may be a primitive where its name carries the meaning (a query's
  `limit`); it is validated on entry.
- **Construction is the only proof of validity** [Hoare72]. Constructors are private; values come
  from a parser or from Codec.
- **A type with an invariant is a sealed class**, because a struct's `default` bypasses every
  constructor; structs are used only where the all-zero value is valid. A `union` is a struct whose
  default holds no case, so unions are produced only by the library and never left
  default-initialised in a field or array.
- **Provenance decides strictness (P7).** A client-originated value is checked against the RFC in
  full; a server-sent value only for what later code relies on, through a path only Codec can reach.
  Each tolerance is entered in a deviations register with the payload that motivated it [RFC 9413].
- **Absent, null and false** never share a representation.
- **Values are immutable and compare by value**, including their collections, which are
  library-owned immutable types with structural equality.

## 7. Properties and shapes

A JMAP object is rarely read whole: `/get` names the properties it wants and `/set` the ones it
changes. The unit of modelling is therefore the property, not the record.

- **A property is a value.** `Property<TEntity, TValue>` holds a wire name, a decoder and
  nullability. It is declared once (P6); the `properties` argument, decoding, update paths and the
  mapping of `invalidProperties` errors back to properties derive from it.
- **A shape is a projection** [Codd70]: `Shape<TEntity, TResult>` is a list of properties and a
  function building a `TResult` from their values. `/get` takes a shape and returns it, so requested
  properties and result type cannot disagree, and no result member is optional merely because it
  might not have been requested.
- **A shape is supplied or derived.** Each entity ships standard shapes for ordinary use, such as
  `Email.Shapes.Summary`. For a consumer's own record marked with the `JmapShape<TEntity>`
  attribute, a source generator derives the property list and decoder and checks them at compile
  time.
- **A computed property is a property with arguments**, such as a named header in a chosen parsed
  form [RFC 8621 §4.1.2–4.1.3].
- **A property bag holds what is sparse by nature.** `PropertyBag<TEntity>` carries the server-set
  properties a `/set` echoes and is read by property.
- **An update is built from a settable property:** `Set`, `Clear` (nullable properties only), `Add`
  and `Remove` by key (map-valued ones). Clearing is never a passed null. Entities add named verbs
  over these, such as `MoveToTopLevel`. That no update path may be a prefix of another
  [RFC 8620 §5.3] is checked once, for every entity.

## 8. Codec

- **Decoders and encoders are explicit values** over the low-level types of `System.Text.Json`:
  `JsonElement` to read, `Utf8JsonWriter` to write. No reflection, and no serializer attribute on a
  vocabulary type.
- **Decoding is total (P4).** Any byte sequence yields a value or a `DecodeError` (a JSON Pointer
  path and a closed error kind, without the rejected input) and never throws. Every error in a unit
  is reported, not only the first.
- **Encoding cannot fail and is deterministic:** fixed member order; absent arguments omitted, not
  written as null [RFC 8620 §3.5].
- **Unknown members are kept** as `RawJson`, an opaque value owning its UTF-8 bytes, on the types
  servers extend: session, capabilities, errors. `RawJson` is also the only escape hatch for vendor
  methods. Outside the extension contract no public member takes or returns `JsonElement`.
- **Decoding is bounded** by a maximum size and a maximum nesting depth.

## 9. Protocol

### 9.1 Calls

A method call is an immutable value, `JmapCall<TResponse>`. Constructing one performs nothing, and
its identity is its object identity, as with a LINQ query [Meijer06].

- **A reference is a typed member of the call it comes from**, such as the ids of a query call. The
  call's type fixes the path and result type [Leijen99]; a consumer never writes a path. An argument
  the RFC allows to be a reference [RFC 8620 §3.7] is a union of the direct value and the reference.
  References to objects created earlier in the same request (`#id`) [RFC 8620 §5.3] work the same
  way.
- **A batch is the dependency closure of the calls sent** [Marlow14]. A reference can only point at
  an existing call, so the graph is acyclic by construction and a dangling reference cannot be
  written. Calls run in the order given.
- **Only read-only dependencies are included implicitly.** Each call type declares whether it is
  read-only. An unlisted read-only dependency runs immediately before its first dependent, so a
  `/get` whose ids refer to a `/query` goes out as one request holding both. A dependency with side
  effects must be listed, so every write in a request is one the caller wrote down. Omitting one, or
  listing a call after its dependent, is a caller bug.
- **A call's response holds everything returned under its call id.** A method may answer with more
  than one response [RFC 8620 §3.2]: `EmailSubmission/set` is followed by an implicit `Email/set`
  [RFC 8621 §7.5]. That secondary result is a member of the first call's response: the result, a
  method error, or `NotReported` when the server sends none.
- **Standard methods are generic over what an entity supports.** Through static abstract interface
  members [Wadler89] an entity type declares its name, its capability, and which of `/get`,
  `/changes`, `/set`, `/copy`, `/query` and `/queryChanges` [RFC 8620 §5] it has. Calling a method
  an entity lacks does not compile, and the core never enumerates entities or method names.

### 9.2 Planning and reading

Two pure functions bracket every exchange. They form the interpreter contract; a consumer never
calls them.

- **`Plan(session, calls)`** yields request bytes or a fault. It assigns call ids by position,
  derives `using` from the calls, checks that session and account advertise each capability, checks
  `maxCallsInRequest`, `maxObjectsInGet`, `maxObjectsInSet` and `maxSizeRequest` [RFC 8620 §2], and
  records whether every call is read-only. Client-minted ids come from per-request counters, so the
  same calls always plan to the same bytes.
- **`Read(plan, bytes)`** yields a `JmapResponse`: responses grouped by call id, each call given a
  `MethodOutcome<T>` or a fault contained to that call (§11).

### 9.3 Session

`Session` is an immutable snapshot of the session resource [RFC 8620 §2]: accounts, capabilities,
limits, URL templates and state. Its lookups are pure functions. `PrimaryAccountFor<TEntity>`
returns the account named as primary for the entity's capability, or nothing when none is named. URL
templates are expanded, and staleness is a response whose `sessionState` differs from the snapshot
[RFC 8620 §3.4].

### 9.4 Conversations

Work spanning several requests is a pure state machine [Benfield16]: given the last response, it
returns the next calls or the final result. Paging a query and catching up from a saved state are
conversations. Every call in one is read-only.

A catch-up, or sync, is built from an account, a saved state and a shape.

- **It yields a closed set of events**, `SyncEvent<TResult>`: object created, object updated, id
  destroyed, reset, checkpoint. It drains `/changes` until `hasMoreChanges` is false.
- **A reset says the local copy is stale.** It follows `cannotCalculateChanges` [RFC 8620 §5.2],
  after which the conversation lists the collection afresh.
- **A checkpoint carries the state to persist** once every earlier event has been applied, so a
  consumer that stops part-way resumes from its last checkpoint without loss.

## 10. Exchange

`JmapClient` is the only type with effects: asynchronous, thread-safe, long-lived, and built from
the session resource's URL, a consumer-owned `HttpClient` and a `TimeProvider`.

| Member | Does |
| --- | --- |
| `GetSessionAsync` | Returns the current `Session`, fetching it when there is none |
| `SendAsync(call)` | Sends one call with its read-only dependencies and returns its response |
| `SendAsync(calls)` | Sends a batch and returns a `JmapResponse` of per-call outcomes |
| `RunAsync(conversation)` | Drives a conversation and streams its results as `IAsyncEnumerable<T>` |
| `UploadAsync`, `DownloadAsync` | Stream a blob from or to the caller's `Stream` [RFC 8620 §6] |
| `ListenAsync` | Streams `StateChange` push events [RFC 8620 §7.3] |

A send validates its arguments synchronously, obtains the session, plans, posts, classifies the HTTP
result, reads, and notes a changed `sessionState`. Every decision in that sequence is a pure
function in Protocol; Exchange moves bytes and time.

- **No hidden retries (P9).** Only the caller knows whether a request may be repeated, and a
  repeated `/set` can send a message twice. From the plan, Exchange marks each `HttpRequestMessage`
  read-only or not, so the consumer's resilience handler can decide.
- **The session** is fetched once, shared, and refreshed by a single in-flight request when a
  response reports a new `sessionState`.
- **Authentication, proxies, TLS and wire logging** belong to the consumer's `HttpClient` pipeline;
  the library holds no credentials.
- **Cancellation** is honoured by every member and surfaces as `OperationCanceledException`,
  unwrapped.
- **Memory is bounded:** API responses are capped, and blobs are streamed, never buffered whole.
- **Telemetry** uses the in-box `ActivitySource` and `Meter`: one activity per exchange, tagged with
  method names, sizes and outcome. Bodies, tokens and rejected input are never recorded.
- **JMAP over WebSocket** [RFC 8887] is a second interpreter of the same plans, not a second
  protocol implementation.

## 11. Failure model

| Channel | Meaning | Form |
| --- | --- | --- |
| Caller bug | A precondition was violated (P8) | `ArgumentException` and its relatives, thrown synchronously before any I/O |
| Fault | The exchange did not complete, or cannot be trusted | One `JmapException` carrying a closed `JmapError` |
| Outcome | The server answered, and reports an error for this call or item | `MethodError` and `SetError` as data in the result [RFC 8620 §3.6.2, §5.3] |
| Cancellation | The caller withdrew | `OperationCanceledException` |

`JmapError` has seven cases: `Transport`, `HttpStatus`, `RequestRejected` [RFC 8620 §3.6.1],
`MalformedResponse`, `CapabilityMissing`, `LimitExceeded` and `MethodFailed`.

- **Below Exchange a fault is a value.** One function in Exchange turns it into a `JmapException`;
  nowhere else does the library throw anything but an argument guard.
- **A failure is contained in the smallest protocol unit that encloses it** [Nygard07]: an object in
  a result list, else a method call, else the request. A result lists the objects it could not read
  beside those it could, and looking up a call that could not be read throws for that call alone, so
  one unreadable call never hides that another call's `/set` was applied.
- **A batch returns outcomes as data.** A `JmapResponse` is indexed by call and gives a
  `MethodOutcome<T>`: the call's response or its `MethodError`, matched exhaustively.
- **One call returns or throws.** `SendAsync(call)` is `SendAsync(calls)` plus an unwrap and nothing
  else: it returns the call's response, or throws `MethodFailed` when the call or one of its
  dependencies has a method error. `MethodFailed` carries the whole `JmapResponse` and names the
  first call that failed. Implicit dependencies are read-only (§9.1), so the call itself is the only
  write such a send can contain, and a throw cannot hide a write the caller did not name.
- **A secondary result is never thrown:** its call succeeded, and the response must reach the caller
  to say so.
- **A method error does not mean nothing happened.** `serverPartialFail` reports that some changes
  were made [RFC 8620 §3.6.2]. The error type is always preserved, and nothing in the library treats
  a method error as proof that state is unchanged.
- **Partial success is told in full.** Each level has its own place in the result, matched
  exhaustively: the call, each created, updated or destroyed item (the item or its `SetError`), and
  the secondary result. A message sent although filing its draft failed is thus a created submission
  whose secondary `Email/set` result holds a `SetError` for the draft, a `MethodError`, or
  `NotReported`.
- **Error text is safe to log:** it never contains rejected input, a body or a credential.

## 12. Verification

The compiler proves what it can; every other guarantee has a named substitute. The mechanisms behind
the exhaustiveness, banned-symbol, API-lock and Native AOT rows are measured in
`docs/ANALYZER-CONFIG.md`; the rest are to be built.

| Guarantee | Evidence |
| --- | --- |
| Layer direction between assemblies | Project references |
| Layer direction inside a pure assembly | In-repo analyzer |
| Layers 1 to 3 have no effects; Exchange speaks no JSON | Banned-symbol lists per assembly. Namespace-wide bans are measured before they are relied on. |
| Closed sets are handled exhaustively | `closed`, `union`, a non-exhaustive switch as an error, no discard arms |
| Decoding is total | Property-based tests [Claessen00] and coverage-guided fuzzing [Miller90]: any bytes in, a value out |
| Encoding and decoding agree | Round-trip properties, golden request bytes, and every JSON example in the RFCs |
| A planned request is well formed | Properties over generated call graphs, checked against a reference model of RFC 8620 §3 |
| Real servers are read correctly | Recorded payloads from Stalwart, Apache James and Cyrus, and live tests against all three |
| Illegal states do not compile | Compile-failure tests |
| The API serves its consumers | The three consumer examples (§14), compiled and run against the public API alone |
| Public API changes are deliberate | Public-API lock files, and package validation against the last release |
| Native AOT works | Publishing a smoke app that roots each assembly, and the test suite as a native executable |
| Exchange is resource-safe and cancellable | Fault injection through a fake `HttpMessageHandler` and `TimeProvider` |

## 13. Evolution

- **Adding a case to a public closed set breaks consumers (P10):** exhaustive switches stop
  compiling, and binaries already compiled throw `SwitchExpressionException`.
- **`closed` and `union` are used only where the protocol's structure fixes the set:** outcome or
  error, reported or not, value or reference, absent or null or value, filter operator or condition,
  sync events. `JmapError` is closed by decision; its cases are fixed at 1.0.
- **A registry the outside world extends is an open value type** with known members and the raw
  value kept: capabilities, mailbox roles, keywords, method error types, set error types.
- **After 1.0 the public API changes by addition only.** A new capability is a new assembly on the
  extension contract.

## 14. Construction order

1. **Write three consumer examples first**, as code that must compile against the intended API: the
   easy read (the twenty newest inbox subjects), the awkward write (a message sent whose draft could
   not be filed) and the catch-up from a saved state. They test, in turn, whether the library is
   pleasant, whether its results tell the truth, and whether a long-lived consumer can rely on it.
2. **Track the public API from the first commit.** Lock files make every change a visible,
   deliberate diff; they do not freeze it.
3. **Build a walking skeleton** [Cockburn04] through all four layers, wide enough to run the three
   examples against real servers, and hold it to every gate in §12 that exists.
4. **Settle the API when the skeleton runs all three examples.** Until then examples and API change
   together. It is frozen at 1.0.
5. **Widen from the bottom up** [Dijkstra68]. A layer is complete when its evidence in §12 passes,
   not when its code exists.
