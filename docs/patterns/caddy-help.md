# Caddy help

- Every caddy has a mini help: `add_help(HELP)` puts a small info icon right after the title in the title band (top right corner on a bare caddy; `help_icon(HELP)` to place it in a row instead), with the help as its tooltip; a click shows the tooltip.
- `HELP` is a module constant, `"\n".join([...])` of short lines (at most about 90 characters): one line per row or button saying what it does (`Name: ...`, the name turns bold; a continuation line is indented with four spaces), then what the mouse and keys do on the boxes (type a value or arithmetic + Enter, middle drag = ladder, right click = reset) and what OK / Enter, Cancel / Esc and the macro again do. Only what the code really does.
- Buttons and choices whose meaning is not obvious also get their own `setToolTip`.
