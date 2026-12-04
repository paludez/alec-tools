# MAXScript language

- Names ignore case: `local box = Box()` makes `Box()` a call of the undefined local ("Call needs function or class, got: undefined"). `name as string` gives the spelling Max met first in the session, not the one written (`#refraction as string` gave "Refraction"): put `toLower` on a name turned into text that is shown or compared.
- A struct and a function whose names differ only in case are the same global: the later one replaces the earlier (`struct AlecDimension_Sizes` then `fn AlecDimension_sizes` gave "AlecDimension_Sizes wanted 2, got 0", 2026-11-30).
- `where`, `at` and `by` are keywords (no variables of those names). `convert` and `container` are read-only system names: a local `fn convert` stops with "Cannot assign to read-only variable". `sign` is not a function.
- `off` and `by` are keywords too (`fn f til off` stops with "expected ="). A `fn` needs a name: `global f = fn = (...)` is a syntax error. A one-line `case` with an inline `default:` used as the value of a label of another `case` stops with "at keyword parameter, expected <factor>" at the outer `default:`; use `if ... else if` or a small function.
- `someFn().count` is a syntax error ("at ., expected <factor>"); write `(someFn()).count`.
- `copy` of an array gives `OK` (also `copy #(1, 2)`); `deepCopy` gives a real array. Build a new array instead (`a + #()`, `a + #(x)`), or use `deepCopy`.
- `node.children as array` stops with "Unable to convert: #children() to type: Array"; collect them with `for c in node.children collect c`.
- A parenthesized block is compiled before a `fileIn` inside it runs, so a function defined by that `fileIn` must be called with `execute "fn()"` from the same block.
- A global name used in a function binds to the global that existed when the function was compiled. After `globalVars.remove` (the purge) and a new definition, that function still sees the removed one (undefined). The core therefore calls lib functions by name: `(globalVars.get #name)()`.
- `undo ("a" + b) on (...)` stops with "undo-context requires BooleanClass": a parenthesized label is read as the on / off. A variable as the label works (`undo label on`), as does `undo label:x on` (2026-11-28).
- lib/*.ms load in name order after a purge: a function in a lib file that calls a struct defined in a later lib file (`AlecTools_Overlay()`) failed with "Call needs function or class, got: undefined" although the struct existed afterwards; `lib/shapes.ms` is named to load after `overlay.ms`, `nodes.ms` and `settings.ms` (2026-11-28).
- A `for ... collect` that uses a function parameter, written inside a nested `( )` block with its own `local`, stopped with "Bad free thunk local member index when accessing local: s"; the same collect in a small function of its own worked (2026-11-29).
- `theHold.getUndoNames()` is empty in an MCP call (undo is off there), so undo steps cannot be checked through MCP.
- `move` and `value` are read-only names for a function (`value` as a parameter is fine); a parameter or function called `move` stops with "Cannot assign to read-only variable: move". A parameter called `name` shadows the class, so `name as name` fails (2026-11-30).
