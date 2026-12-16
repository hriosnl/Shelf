# Local Markdown tracker

Use `.scratch/<feature-slug>/` for each feature.

- Save the spec as `spec.md`.
- Save each ticket as `issues/<NN>-<slug>.md`. Start at `01` and number blockers first.
- Put `Status:` and `Blocked by:` near the top. List blockers by ticket number or write `None`.
- Append discussion under `## Comments`.

To publish, create the corresponding local file. To fetch a ticket, read its path or find its number within the feature.

## Wayfinding

Use `map.md` for the effort and one file per question in `issues/`.
Record `Type:` as `research`, `prototype`, `grilling`, or `task`.
Pick the lowest-numbered unclaimed ticket whose blockers are all resolved.
Set `Status: claimed` before work. Append the answer under `## Answer`,
set `Status: resolved`, then add a summary and link under `## Decisions so far` in `map.md`.
