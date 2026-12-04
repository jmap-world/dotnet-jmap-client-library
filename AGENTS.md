# Agent instructions

These rules apply to every change in this repository, whether a person or a coding agent makes it.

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
