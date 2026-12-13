"""Settings - Overlays (in the toolbar's Settings menu): a caddy with the looks of the text the tools draw in the viewports.
Text box padding: how far the black box behind it reaches past the text, in pixels (AlecTools_labelOutline, lib/overlay.ms). A change shows at once in the sample and
in the viewports; OK keeps it in AlecTools.ini ([Preferences], read at every load by lib/prefs.ms), Cancel puts the old one back.
The macro run again closes it, also while typing (KEY_TOGGLES).
"""

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

import AlecTools_caddy

SECTION = "Overlays"
OUTLINE_KEY = "labelOutline"
OUTLINE_DEFAULT = 4
OUTLINE_MAX = 10
SAMPLE_TEXT = "123.45 cm"
HELP = "\n".join([
    "Text box padding: how far the black box behind the numbers and labels",
    "    the tools draw in the viewports reaches past the text, in pixels.",
    "A change shows at once; OK keeps it for every tool and the next sessions.",
    "Reset: back to {} px. Cancel, Esc or the macro again: the old value.".format(OUTLINE_DEFAULT),
])


# the text as the viewports draw it (AlecTools_drawLabel): on a black box w pixels larger on each side
class Sample(QtWidgets.QWidget):
    def __init__(self, outline):
        super().__init__()
        self.outline = outline
        self.setMinimumSize(140, 40)

    def set_outline(self, outline):
        self.outline = outline
        self.update()

    def paintEvent(self, event):
        p = QtGui.QPainter(self)
        p.fillRect(self.rect(), QtGui.QColor("#7a7a7a"))
        text = p.fontMetrics().boundingRect(SAMPLE_TEXT)
        text.moveCenter(self.rect().center())
        w = self.outline
        p.fillRect(text.adjusted(-w, -w, w, w), QtGui.QColor("black"))
        p.setPen(QtGui.QColor("white"))
        p.drawText(text, QtCore.Qt.AlignCenter, SAMPLE_TEXT)


class OverlaySettingsCaddy(AlecTools_caddy.Caddy):
    KEY_TOGGLES = True

    def __init__(self):
        self.old = int(rt.AlecTools_labelOutline)
        self.kept = False
        super().__init__(SECTION, "Settings - Overlays", "Keep the changes", "Put the old values back")

    def build(self):
        self.add_reset("Back to the defaults", lambda: self.set_outline(OUTLINE_DEFAULT))
        self.outline = self.add_value("Text box padding (px)", self.old, 0, "", self.outline_changed, minimum=0)
        self.sample = Sample(self.old)
        self.add_row("", self.sample)
        self.add_help(HELP)

    def outline_changed(self):
        self.set_outline(min(OUTLINE_MAX, int(self.outline.value)))

    def set_outline(self, value):
        self.outline.show_value(value)
        self.sample.set_outline(value)
        rt.AlecTools_labelOutline = value
        rt.redrawViews()

    def ok(self):
        rt.setINISetting(rt.AlecTools_iniFile(), rt.AlecTools_prefsSection(), OUTLINE_KEY, str(int(rt.AlecTools_labelOutline)))
        self.kept = True
        self.close()

    def closed(self):
        if not self.kept:
            rt.AlecTools_labelOutline = self.old
            rt.redrawViews()


if str(rt.AlecTools_caddyOpen) == SECTION:
    AlecTools_caddy.close_all()
else:
    AlecTools_caddy.show(OverlaySettingsCaddy())
