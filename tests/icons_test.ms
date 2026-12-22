-- Every macro has an icon that loads and is not empty, none used twice, and ours are still there after a second reload.
global T_icons_check = "
import glob, re
from pymxs import runtime as rt
from PySide6 import QtGui

def drawn(path):
    image = QtGui.QIcon(path).pixmap(24, 24).toImage()
    return any(image.pixelColor(x, y).alpha() for x in range(image.width()) for y in range(image.height()))

macros = {}
for path in glob.glob(rt.AlecTools_path('macros') + '/*.mcr'):
    with open(path, encoding='utf-8') as f:
        for name, header in re.findall(r'macroScript (\\w+)([^(]*)\\(', f.read()):
            icon = re.search(r'iconName:.([^\\x22]+)', header)
            macros[name] = icon.group(1) if icon else ''
icons = list(macros.values())
rt.T_icons_missing = ' '.join(n for n, i in macros.items() if not i)
rt.T_icons_empty = ' '.join(n for n, i in macros.items() if i and not drawn(i))
rt.T_icons_twice = ' '.join(sorted({n for n, i in macros.items() if icons.count(i) > 1}))
rt.T_icons_ours = sum(i.startswith(':/AlecTools/') for i in icons)
rt.T_icons_total = len(icons)
"
global T_icons_missing, T_icons_empty, T_icons_twice, T_icons_ours, T_icons_total
global T_icons_round = fn round pass =
(
	python.Execute T_icons_check
	T_check (pass + "macros found: " + T_icons_total as string) (T_icons_total > 40)
	T_check (pass + "no icon: " + T_icons_missing) (T_icons_missing == "")
	T_check (pass + "icon empty or not found: " + T_icons_empty) (T_icons_empty == "")
	T_check (pass + "icon used twice: " + T_icons_twice) (T_icons_twice == "")
	T_check (pass + "our own icons: " + T_icons_ours as string) (T_icons_ours == 23)
)
T_icons_round "first load, "
AlecTools_reload()
T_icons_round "after a reload, "
T_end()
