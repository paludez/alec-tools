"""Alec Tools toolbar: the Timeline fields, the start and end frame of the animation range and the frame rate, around the
Timeline buttons. Each is one box to type in (+ - * /), with the middle drag ladder and a right click reset. Their logic is in
tools/timeline/timeline.ms. A toolbar field module (see AlecToolbar.FIELD_MODULES)."""

from PySide6 import QtWidgets
from pymxs import runtime as rt

import AlecToolbarFields
import AlecTools_caddy

SCRIPT = "tools/timeline/timeline.ms"  # fileIn'd by the toolbar when one of FIELDS is on it
OUTSIDE_TOOLBAR = False  # only on the toolbar: refreshed from it
TIP = "Type a value or + - * / and Enter, middle drag: ladder, right click: {}"
# toolbar entries that are one box each; "title" is the name in the editor and gives the group title under them
FIELDS = {
    "TimelineStart": {"title": "Timeline - Start", "get": "AlecTimeline_start", "set": "AlecTimeline_setStartFrame", "reset": 0,
                      "minimum": -1e6, "tip": "Start frame of the animation range."},
    "TimelineEnd": {"title": "Timeline - End", "get": "AlecTimeline_end", "set": "AlecTimeline_setEndFrame", "reset": 100,
                    "minimum": -1e6, "tip": "End frame of the animation range."},
    "TimelineFps": {"title": "Timeline - FPS", "label": "FPS", "get": "AlecTimeline_fps", "set": "AlecTimeline_setFps", "reset": 30,
                    "minimum": 1, "tip": "Frames per second."},
}
FIELD_WIDTH = 46
# the toolbar's box look, half see-through, so a group's background shows in it
FIELD_STYLE = AlecTools_caddy.INPUT_STYLE + """
QLineEdit {{ background: rgba(58, 58, 58, 128); border: 1px solid transparent; padding: 0px 4px; }}
QLineEdit:focus {{ border-color: {accent}; }}
""".format(**AlecTools_caddy.COLORS)


# a box, with its name in front when it has one (a middle drag or right click on the name works as on the box)
class TimelineField(QtWidgets.QWidget):
    def __init__(self, name):
        super().__init__()
        self.spec = FIELDS[name]
        self.setToolTip(self.spec["tip"] + "\n" + TIP.format(self.spec["reset"]))
        self.setSizePolicy(QtWidgets.QSizePolicy.Fixed, QtWidgets.QSizePolicy.Fixed)
        layout = QtWidgets.QHBoxLayout(self)
        layout.setContentsMargins(4, 0, 4, 0)
        layout.setSpacing(4)
        self.box = AlecTools_caddy.ValueField(self.read(), 0, self.spec["minimum"], self.changed, self.reset)
        self.box.setFixedWidth(FIELD_WIDTH)
        self.box.setStyleSheet(FIELD_STYLE)
        if "label" in self.spec:
            layout.addWidget(AlecTools_caddy.ValueLabel(self.spec["label"], self.box))
        layout.addWidget(self.box)

    def read(self):
        return float(getattr(rt, self.spec["get"])())

    # also each step of a drag: Max follows it at once
    def changed(self):
        getattr(rt, self.spec["set"])(round(self.box.value))
        self.box.show_value(self.read())

    def reset(self):
        self.box.enter(self.spec["reset"])

    # a box being typed in or dragged is left alone
    def refresh(self):
        if not (self.box.hasFocus() or self.box.drag.active()):
            self.box.show_value(self.read())


# a toolbar entry's box, with room above it for a group's background
def make(name, config):
    field = TimelineField(name)
    field.setContentsMargins(0, 4, 0, AlecToolbarFields.TITLE_HEIGHT)
    return field


# a right click on a Timeline field resets it; True when it was one
def reset_fields(widget):
    field = AlecToolbarFields.ancestor(widget, TimelineField)
    if field is None:
        return False
    field.box.clearFocus()
    field.reset()
    return True


def refresh_fields(parent):
    for field in parent.findChildren(TimelineField):
        field.refresh()
