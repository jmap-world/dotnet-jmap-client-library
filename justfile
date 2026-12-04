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
# --full-history keeps git from skipping commits, which a path filter otherwise turns on.

# Fail on a secret anywhere in the history of every ref
[script("mise", "exec", "--", "bash", "-euo", "pipefail")]
secrets:
    if [[ "$(git rev-parse --is-shallow-repository)" != false ]]; then
      echo "secrets: this is a shallow clone; the scan needs the whole history" >&2
      exit 1
    fi
    betterleaks git --ignore-gitleaks-allow --redact --verbose --no-color --no-banner \
      --log-opts="--full-history --all -- . :(exclude)docs/rfcs" .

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
