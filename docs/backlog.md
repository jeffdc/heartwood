# Backlog

Known bugs and ideas that no pull request has taken up yet.

- **Expert can't find references here, so AGENTS.md doesn't tell agents to use it.** Checked 2026-12-19 with Expert 0.2.0 (`4be5290`), through Claude Code and omp. In `guardrails/` every references request fails with an `ArgumentError` from `XPExpert.Search.Indexer.ModuleRegistry.beam_path/2` (its ETS table doesn't exist), even in one session held open for four minutes and with `guardrails/` as the root: the log stops after the Sqlite backend starts, where `ui/` goes on to start the search store and the index. The cause isn't known. In `ui/`, Claude Code finds a plain function's caller but none of the `<.component>` tags; omp found no caller, and starts Expert only when given a file's path. Check again on a newer Expert, and once both packages work add to AGENTS.md: "For definitions, references and callers, use your language-server tool (Expert) rather than grep."
