# Qt and Python

- PySide6 6.8.3 and `qtmax.GetQMaxMainWindow()` are available.
- Max turns its shortcuts off while a widget given to `qtmax.DisableMaxAcceleratorsOnFocus(widget, True)` (or a child) has the focus, and on again at focus-out. QLineEdit, QSpinBox, QDoubleSpinBox, QComboBox, QTextEdit and a few others get it on their own. It needs real focus: a QFrame with `grabKeyboard` gets no focus-in, so Max shortcuts (X, Y, Z, `-`) still ran. Letter keys on a panel go through a focused QLineEdit (`tools/transform/typeTransformCaddy.py`).
- A Python method named `move` on a QWidget subclass hides `QWidget.move(x, y)`: the shared caddy placement then stops with "takes 2 positional arguments but 3 were given".
- `(python.import "AlecTools_caddy").show_pick_tag text` calls the Python function with a MAXScript string, quotes included, once lib/ is on `sys.path`. A pymxs list reaches a MAXScript function as an array.
- `getMAXWindowPos()` is in physical pixels, Qt's geometry in logical ones (equal at scale 1.0).
- A Python float reaches MAXScript as a Double, written `1.0d0` by `as string`: turn it into a Float before writing it to text such as JSON (2026-11-30).
