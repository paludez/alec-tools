"""Dimension - Settings caddy, opened by AlecDimensionSettings_run (tools/dimension/dimensionSettings.ms). It changes a copy of the
scene's styles held in MAXScript; the dimensions picked in a viewport show it live. OK (a right click, Enter) writes it and rebuilds
the dimensions whose style changed (AlecDimensionSettings_apply), Cancel (Esc) or closing drops it.
"""

import json

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

import AlecTools_caddy
import dimensionStyleRows

SECTION = "DimensionSettings"
TITLE = "Dimension - Settings"
WATCH_MS = 50

HELP = "\n".join([
    "Style: the style whose values are shown below; the one shown at OK is used by new dimensions.",
    "New: a copy of it under a new name; Rename; Delete (its dimensions go to Standard).",
    "    Standard cannot be renamed or deleted.",
    "Save as default: every style here becomes what a new scene starts with.",
    "Geometry, Text: the values of the style; Tick thickness is used by Tick ends only;",
    "    Unit gap: the space between the number and its unit.",
    "Values: type a value or arithmetic + Enter, middle drag = ladder.",
    "Left click on a dimension in a viewport: it shows the changes live, its style here;",
    "    Ctrl + click adds or takes one away, a click on nothing clears them.",
    "Right click (viewport or caddy), Enter: OK, keeps the changes and rebuilds the",
    "    dimensions they touch, one undo step.",
    "Esc, or the button / shortcut again: Cancel, drops the changes.",
])


class DimensionSettingsCaddy(AlecTools_caddy.Caddy):
    # it has text boxes: the macro's shortcut pressed while typing still closes it
    KEY_TOGGLES = True
    # a right click is OK here (see mousePressEvent)
    RIGHT_CLICK_CANCELS = False

    def __init__(self):
        shown = list(rt.AlecDimensionSettings_alive())
        found = rt.AlecDimensionSettings_styleFor(shown[0]) if shown else None
        # the style of the first picked dimension, else the one new dimensions use
        self.current = str(found) if found is not None else str(rt.AlecTools_recallSettings("Dimension style", "Standard"))
        self.accepted = False
        self.starting = False
        super().__init__(SECTION, TITLE, "", "", buttons=False)

    def build(self):
        self.setStyleSheet(AlecTools_caddy.STYLE + dimensionStyleRows.EXTRA_STYLE)
        row = QtWidgets.QHBoxLayout()
        row.setSpacing(AlecTools_caddy.CHIP_GAP)
        self.combo = QtWidgets.QComboBox()
        self.combo.setMinimumWidth(140)
        self.combo.textActivated.connect(self.choose)
        row.addWidget(self.combo, 1)
        self.buttons = {}
        for name, tip, slot in (("New", "A copy of this style under a new name", self.new_style),
                                ("Rename", "Rename this style", self.rename_style),
                                ("Delete", "Delete this style; its dimensions go to Standard", self.delete_style)):
            b = QtWidgets.QPushButton(name)
            b.setToolTip(tip)
            b.clicked.connect(lambda c, f=slot: f())
            row.addWidget(b)
            self.buttons[name] = b
        self.add_row("Style", row)
        self.add_button("", "Save as default", "Every style here becomes what a new scene starts with", self.save_default)
        self.body.addWidget(dimensionStyleRows.separator())
        holder, self.style_rows = dimensionStyleRows.style_grid(self, None, self.set_value, False)
        self.body.addWidget(holder)
        self.result = self.add_result()
        self.add_help(HELP)
        self.fill()

    def names(self):
        return [str(n) for n in rt.AlecDimensionSettings_names()]

    # the list of styles and the values of the current one
    def fill(self):
        names = self.names()
        if self.current not in names:
            self.current = "Standard"
        # textActivated comes only from the user: filling it runs nothing
        self.combo.clear()
        self.combo.addItems(names)
        self.combo.setCurrentText(self.current)
        standard = self.current == "Standard"
        self.buttons["Rename"].setEnabled(not standard)
        self.buttons["Delete"].setEnabled(not standard)
        values = json.loads(str(rt.AlecDimensionSettings_values(self.current)))
        dimensionStyleRows.show_values(self.style_rows, values)

    # the copy changed: the picked dimensions show it
    def changed(self):
        rt.AlecDimensionSettings_preview()
        self.fill()

    def choose(self, name):
        self.current = name
        self.fill()

    # called from MAXScript: a dimension was clicked in a viewport, its style is shown
    def show_style(self, name):
        self.choose(name)

    def set_value(self, key, enabled, value):
        rt.AlecDimensionSettings_set(self.current, key, value)
        self.changed()

    def say(self, text):
        self.result.setText(text)

    # a new name typed in a dialog: None when cancelled, empty or taken
    def ask_name(self, title, start):
        name, ok = QtWidgets.QInputDialog.getText(self, title, "Style name:", text=start)
        name = name.strip()
        if not ok or not name:
            return None
        if name in self.names():
            self.say('"{}" exists already'.format(name))
            return None
        return name

    def new_style(self):
        name = self.ask_name("New style", self.current + " copy")
        if name:
            rt.AlecDimensionSettings_add(name, self.current)
            self.current = name
            self.fill()

    def rename_style(self):
        name = self.ask_name("Rename style", self.current)
        if name:
            rt.AlecDimensionSettings_rename(self.current, name)
            self.current = name
            self.fill()

    def delete_style(self):
        used = int(rt.AlecDimensionSettings_usedBy(self.current))
        if used:
            text = '{} dimension(s) use "{}". Delete it and move them to Standard?'.format(used, self.current)
            answer = QtWidgets.QMessageBox.question(self, TITLE, text)
            if answer != QtWidgets.QMessageBox.Yes:
                return
        rt.AlecDimensionSettings_delete(self.current)
        self.current = "Standard"
        self.changed()

    def save_default(self):
        styles = json.loads(str(rt.AlecDimensionSettings_json()))
        with open(str(rt.AlecDimension_defaultsFile), "w", encoding="utf-8") as f:
            json.dump(styles, f, indent=2, ensure_ascii=False, sort_keys=True)
        self.say("{} style(s) saved as the default of new scenes".format(len(styles)))

    def ok(self):
        self.accepted = True
        rt.AlecDimensionSettings_apply()
        rt.AlecTools_rememberSettings("Dimension style", self.current)
        self.close()

    # the viewport tool holds the mouse: it is stopped while the mouse is on the caddy or a dialog or list of it is open, and started
    # again once the mouse is out with its buttons up
    def showEvent(self, event):
        super().showEvent(event)
        self.tool_timer = QtCore.QTimer(self)
        self.tool_timer.timeout.connect(self.watch_tool)
        self.tool_timer.start(WATCH_MS)

    def watch_tool(self):
        if self.starting:
            return
        app = QtWidgets.QApplication
        if (self.frameGeometry().contains(QtGui.QCursor.pos()) or app.activeModalWidget() is not None
                or app.activePopupWidget() is not None):
            rt.AlecDimensionSettings_pause()
        elif not rt.AlecDimensionSettings_toolOn and rt.AlecDimensionSettings_running and not (
                AlecTools_caddy.button_down(AlecTools_caddy.VK_LBUTTON) or AlecTools_caddy.button_down(AlecTools_caddy.VK_RBUTTON)):
            # from its own call: the tool runs until it stops, and the watch goes on meanwhile
            self.starting = True
            QtCore.QTimer.singleShot(0, self.start_tool)

    def start_tool(self):
        self.starting = False
        if self.isVisible():
            rt.AlecDimensionSettings_startTool()

    # a right click on an empty part of the caddy is OK (a box keeps its own right click)
    def mousePressEvent(self, event):
        if event.button() == QtCore.Qt.RightButton:
            self.ok()
            return
        super().mousePressEvent(event)

    def closed(self):
        self.tool_timer.stop()
        if not self.accepted:
            rt.AlecDimensionSettings_close()
        rt.AlecDimensionSettings_end()


AlecTools_caddy.show(DimensionSettingsCaddy())
