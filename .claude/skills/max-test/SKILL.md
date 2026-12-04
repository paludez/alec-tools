---
name: max-test
description: Run an Alec Tools test (tests/*_test.ms) inside 3ds Max through 3dsmax-mcp and get back only the failures. Use whenever a Max test or a quick MAXScript check has to run.
---

# Run a Max test

1. Call `mcp__3dsmax-mcp__run_python` once, with `where: "server"`:

   ```python
   code = 'fileIn @"D:\\P R O I E C T E\\AI\\3DS MAX\\.claude\\skills\\max-test\\run_test.ms"\n(globalVars.get #AlecTest_run) @"<absolute path of the test file>"'
   print(mx.tools.execute_maxscript(code=code, quiet=False))
   ```

   The same way for any other MAXScript (probes): `mx.tools.execute_maxscript(code=...)`. Keep `globalVars.get`: a plain `AlecTest_run` in the same call is compiled before `fileIn` defines it and fails with "got: undefined". Use the real absolute path of this skill folder if the repo lives elsewhere.

   `AlecTest_run` refuses (`REFUSED`) when the open scene has unsaved changes: stop and ask the user to save, never work around it. Otherwise it saves a copy of the scene to the temp folder, resets to an empty scene, runs the test and resets again. It never uses Hold. A `SCENE was ...` line means the user's file was closed: tell them its path and the copy's path. Never run test code straight in the user's scene.

2. The result is only what is not a `PASS` line: the failure count, the `FAIL <label>` lines, any other printed text, and `EXCEPTION ...` if the test threw. `AlecTest_run` already calls `AlecTools_reload()` first.

3. Do not write another log reader, do not re-read the whole log, do not print PASS lines.

## Run budget

One test run per task, at the end, after the user's yes (CLAUDE.md "Testing"). A probe batch before writing only for a missing fact (`max-dev` § 3). Rerun only the failing file, at most twice, then stop and report. No run for docs, renames, text or macro edits. See `max-dev` § 5.

## Writing a test

- File in `tests/<tool>_test.ms`, short (10-20 checks for a new tool). It creates and deletes its own objects and never saves the scene.
- `AlecTest_run` loads `tests/testLib.ms` first, so a test just uses `T_check label ok` and `T_near a b tol:`, and ends with `T_end()` (prints the failure count, then one `FAIL <label>` per failure).
- Other helpers are `global X = fn ...` (MCP runs code in global scope).
- Cover both Editable Poly and Edit Poly (and mesh/spline equivalents) where the tool touches them.

For a quick check without a test file, write the snippet to the scratchpad as a `.ms` file and pass that path to `AlecTest_run`.

## 3dsmax-mcp

2.0.1 with the `code` tool profile (`tool_profile` in `%LOCALAPPDATA%/3dsmax-mcp/mcp_config.ini`, backup in `mcp_config.ini.bak`): only `run_python` is listed, every other tool is `mx.tools.<name>(...)` inside it (it keeps the tool list short on every turn). `where: "server"` makes each call its own step, as a direct tool call would be. No safe mode: both run inside Max unguarded. Not Autodesk's own MCP server (2027.3 Tech Preview): it blocks .NET, `macroScript` and INI writes, which Alec Tools needs.
