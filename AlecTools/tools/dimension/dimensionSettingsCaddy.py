"""Dimension - Styles caddy, opened by AlecDimensionSettings_run (tools/dimension/dimensionSettings.ms). It changes a style copy held
in MAXScript; every dimension of a changed style shows it live. OK (Enter) writes it and rebuilds the
dimensions it touches (AlecDimensionSettings_apply), Reset makes the copy again, Cancel (Esc) or closing drops it. The viewports
select as usual meanwhile.
"""

import json

from pymxs import runtime as rt
from PySide6 import QtWidgets

import AlecTools_caddy
import dimensionStyleRows

SECTION = "DimensionSettings"
TITLE = "Dimension - Styles"

HELP = "\n".join([
    "Style: the style whose values are shown below; the one shown at OK is used by new dimensions.",
    "New: a copy of it under a new name; Rename; Delete (its dimensions go to Standard).",
    "    Standard cannot be renamed or deleted.",
    "Save as default: every style here becomes what a new scene starts with (written at once).",
    "Geometry, Text: the values of the style, shown live on every dimension of it; Tick thickness is",
    "    used by Tick ends only; Unit gap: the space between the number and its unit.",
    "Values: type a value or arithmetic + Enter, middle drag = ladder.",
    "Apply to selected / Apply to all: the dimensions get this style, their overrides cleared.",
    "Clear overrides: this style's dimensions follow it again.",
    "Select dimensions: selects this style's dimensions (the selection stays).",
    "Reset: every style back to how it was when the caddy opened.",
    "The viewports select as usual while it is open (Apply to selected, Select dimensions).",
    "OK, Enter: keeps the changes, one undo step.",
    "Cancel, Esc in the caddy, the button / shortcut again: puts everything back.",
])


class DimensionSettingsCaddy(AlecTools_caddy.Caddy):
    # it has text boxes: the macro's shortcut pressed while typing still closes it
    KEY_TOGGLES = True

    def __init__(self):
        found = rt.AlecDimensionSettings_selectedStyle()
        # the style of the first selected dimension, else the one new dimensions use
        self.current = str(found) if found is not None else str(rt.AlecTools_recallSettings("Dimension style", "Standard"))
        super().__init__(SECTION, TITLE, "OK: keep the changes", "Cancel: put everything back")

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
            self.buttons[name] = AlecTools_caddy.button(name, tip, slot)
            row.addWidget(self.buttons[name])
        self.add_row("Style", row)
        self.used = QtWidgets.QLabel()
        self.used.setStyleSheet("color: {};".format(AlecTools_caddy.COLORS["muted"]))
        self.add_row("", self.used)
        self.add_button("", "Save as default", "Every style here becomes what a new scene starts with", self.save_default)
        self.body.addWidget(dimensionStyleRows.separator())
        holder, self.style_rows = dimensionStyleRows.style_grid(self, None, self.set_value, False)
        self.body.addWidget(holder)
        self.body.addWidget(dimensionStyleRows.separator())
        self.add_pair(("Apply to selected", "The selected dimensions get this style, their overrides cleared", self.apply_selected),
                      ("Apply to all", "Every dimension gets this style, their overrides cleared", self.apply_all))
        self.add_pair(("Clear overrides", "This style's dimensions follow it again", self.clear_overrides),
                      ("Select dimensions", "Select this style's dimensions", self.select_dimensions))
        self.result = self.add_result()
        self.add_reset("Reset: every style back to how it was when the caddy opened", self.reset)
        self.add_help(HELP)
        self.fill()

    # two buttons side by side on a row of their own: (text, tip, slot) each
    def add_pair(self, *specs):
        self.add_row("", AlecTools_caddy.chip_grid([AlecTools_caddy.button(*spec) for spec in specs], 2))

    def names(self):
        return [str(n) for n in rt.AlecDimensionSettings_names()]

    # the list of styles, the values of the current one and how many dimensions use it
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
        self.used.setText("used by {}".format(int(rt.AlecDimensionSettings_usedBy(self.current))))
        self.show_values()

    def show_values(self):
        values = json.loads(str(rt.AlecDimensionSettings_values(self.current)))
        dimensionStyleRows.show_values(self.style_rows, values)

    def choose(self, name):
        self.current = name
        self.fill()

    def set_value(self, key, enabled, value):
        rt.AlecDimensionSettings_set(self.current, key, value)
        self.show_values()

    def say(self, text):
        self.result.setText(text)

    def ask_name(self, title, start):
        return dimensionStyleRows.ask_name(self, title, start, self.names(), self.say)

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
            if QtWidgets.QMessageBox.question(self, TITLE, text) != QtWidgets.QMessageBox.Yes:
                return
        rt.AlecDimensionSettings_delete(self.current)
        self.current = "Standard"
        self.fill()

    def apply_selected(self):
        count = int(rt.AlecDimensionSettings_applySelected(self.current))
        self.say('{} selected dimension(s) get "{}"'.format(count, self.current) if count else "No dimension selected")
        self.fill()

    def apply_all(self):
        count = len(rt.AlecDimension_dimensions())
        text = 'Give all {} dimension(s) the style "{}" and clear their overrides?'.format(count, self.current)
        if count and QtWidgets.QMessageBox.question(self, TITLE, text) == QtWidgets.QMessageBox.Yes:
            self.apply_all_now()

    # Apply to all once confirmed
    def apply_all_now(self):
        count = int(rt.AlecDimensionSettings_applyAll(self.current))
        self.say('All {} dimension(s) get "{}"'.format(count, self.current))
        self.fill()

    def clear_overrides(self):
        count = int(rt.AlecDimensionSettings_clearOverrides(self.current))
        self.say("Overrides cleared on {} dimension(s)".format(count))

    def select_dimensions(self):
        self.say("{} dimension(s) selected".format(int(rt.AlecDimensionSettings_select(self.current))))

    def save_default(self):
        styles = json.loads(str(rt.AlecDimensionSettings_json()))
        with open(str(rt.AlecDimension_defaultsFile), "w", encoding="utf-8") as f:
            json.dump(styles, f, indent=2, ensure_ascii=False, sort_keys=True)
        self.say("{} style(s) saved as the default of new scenes".format(len(styles)))

    def reset(self):
        rt.AlecDimensionSettings_reset()
        self.fill()

    def ok(self):
        rt.AlecDimensionSettings_apply()
        rt.AlecTools_rememberSettings("Dimension style", self.current)
        self.close()

    def closed(self):
        rt.AlecDimensionSettings_end()


AlecTools_caddy.show(DimensionSettingsCaddy())
