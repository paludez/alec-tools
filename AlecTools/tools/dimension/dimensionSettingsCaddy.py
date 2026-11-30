"""Dimension - Settings caddy, opened by AlecDimensionSettings_run (tools/dimension/dimensionSettings.ms). It changes a copy of the
scene's styles held in MAXScript; OK writes it and rebuilds the dimensions whose style changed (AlecDimensionSettings_apply), Cancel
or closing drops it.
"""

import json
import os

from pymxs import runtime as rt
from PySide6 import QtWidgets

import AlecTools_caddy
import dimensionStyleRows

SECTION = "DimensionSettings"
TITLE = "Dimension - Settings"
PRESET_NAME = "AlecTools.dimstyles.json"

HELP = "\n".join([
    "Style: the style whose values are shown below.",
    "New: a copy of it under a new name; Rename; Delete (its dimensions go to Standard).",
    "    Standard cannot be renamed or deleted.",
    "Values: type a value or arithmetic + Enter, middle drag = ladder.",
    "Preset: Save writes every style to " + PRESET_NAME + " in the user scripts folder;",
    "    Load adds its styles (one of the same name is replaced).",
    "OK, Enter: keeps the changes and rebuilds the dimensions they touch, one undo step.",
    "Cancel, Esc, a right click, or the button / shortcut again: drops the changes.",
])


def preset_path():
    return os.path.join(str(rt.getDir(rt.Name("userScripts"))), PRESET_NAME)


class DimensionSettingsCaddy(AlecTools_caddy.Caddy):
    # it has text boxes: the macro's shortcut pressed while typing still closes it
    KEY_TOGGLES = True

    def __init__(self):
        self.current = "Standard"
        self.accepted = False
        # where Save and Load go (a test points it elsewhere)
        self.preset = preset_path()
        super().__init__(SECTION, TITLE, "OK: keep the changes and rebuild the dimensions", "Cancel: drop the changes")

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
        holder, self.style_rows = dimensionStyleRows.style_grid(self, None, self.set_value, False)
        self.body.addWidget(holder)
        presets = QtWidgets.QHBoxLayout()
        presets.setSpacing(AlecTools_caddy.CHIP_GAP)
        for name, tip, slot in (("Save preset", "Every style into " + PRESET_NAME, self.save_preset),
                                ("Load preset", "The styles of " + PRESET_NAME + " into this scene", self.load_preset)):
            b = QtWidgets.QPushButton(name)
            b.setToolTip(tip)
            b.clicked.connect(lambda c, f=slot: f())
            presets.addWidget(b)
        holder_row = QtWidgets.QWidget()
        holder_row.setLayout(presets)
        self.body.addWidget(holder_row)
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
        for row in self.style_rows:
            row.show(values[row.key])

    def choose(self, name):
        self.current = name
        self.fill()

    def set_value(self, key, enabled, value):
        rt.AlecDimensionSettings_set(self.current, key, value)
        self.fill()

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
        self.fill()

    def save_preset(self):
        styles = json.loads(str(rt.AlecDimensionSettings_json()))
        with open(self.preset, "w", encoding="utf-8") as f:
            json.dump(styles, f, indent=2, ensure_ascii=False, sort_keys=True)
        self.say("Saved {} style(s) to {}".format(len(styles), PRESET_NAME))

    def load_preset(self):
        if not os.path.isfile(self.preset):
            self.say("No preset yet: Save one first")
            return
        with open(self.preset, encoding="utf-8") as f:
            styles = json.load(f)
        styles = {k: v for k, v in styles.items() if isinstance(v, dict)}
        rt.AlecDimensionSettings_load(json.dumps(styles, ensure_ascii=False))
        self.fill()
        self.say("Loaded {} style(s) from {}".format(len(styles), PRESET_NAME))

    def ok(self):
        self.accepted = True
        rt.AlecDimensionSettings_apply()
        self.close()

    def closed(self):
        if not self.accepted:
            rt.AlecDimensionSettings_close()


AlecTools_caddy.show(DimensionSettingsCaddy())
