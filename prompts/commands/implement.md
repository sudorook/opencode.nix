Implement the approved plan exactly as written.

The plan: if "$ARGUMENTS" names a plan file, read that file. If "$ARGUMENTS"
is empty, read the most recent `.plans/` path named in this conversation. If
there is none, use the plan from the preceding conversation. A plan file is
authoritative, even if the conversation has been compacted.

Apply the steps in order. Do not add, reorder, merge, or "improve" them. Touch
only files the plan names.

After applying all steps, run the plan's verification commands. Keep their
output short: filter compiler output to errors and warnings, and never dump a
full build log. If a failure is fixable within the files the plan names, fix it.
Otherwise stop.

Stop and ask rather than guessing when:

- a step is ambiguous
- a file differs from what the plan assumed
- verification fails in a way the plan didn't anticipate
- a fix requires a file the plan didn't name

When you stop, report: the step number, what the plan assumed, what you found,
and what you need to proceed.

When you finish, report: steps completed, files changed, verification result.
Nothing else.
