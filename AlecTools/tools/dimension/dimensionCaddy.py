"""Dimension caddy (Linear, Angle, Radius), opened by AlecDimension_run (tools/dimension/dimension.ms). With no edit session it is
the create caddy of the command: its choices are kept for this scene; changing one starts the command again. With a session it
edits the selected dimensions: every change goes to MAXScript and shows live; OK keeps it in one undo step
(AlecDimension_editAccept), Cancel or closing puts the old values back (AlecDimension_editEnd).
"""

import json

from pymxs import runtime as rt
from PySide6 import QtWidgets

import AlecTools_caddy
import dimensionStyleRows

TITLES = {"linear": "Dimension - Linear", "angle": "Dimension - Angle", "radius": "Dimension - Radius"}

# (label, number AlecDimension_createReset takes), in the order of the buttons
PLANES = [("Grid / UCS", 1), ("Face", 2), ("Facing view", 3), ("3 points", 4)]
DIRECTIONS = [("Aligned", 1), ("Horizontal", 2), ("Vertical", 3)]
PICKS = [("3 points", 1), ("2 lines", 2)]
ROUND = [("Radius", 1), ("Diameter", 2)]
# the 2 choices AlecDimension_createReset takes, per command: (label, items, buttons per line), None for no second one
CHOICES = {
    "linear": (("Plane", PLANES, 2), ("Direction", DIRECTIONS, 3)),
    "angle": (("Pick", PICKS, 2), ("Plane", [("From points", 0)] + PLANES, 2)),
    "radius": (("Measure", ROUND, 2), None),
}

CREATE_END = [
    "Style: the style of the new dimensions (Dimension - Settings makes and changes styles).",
    "Reset: the options and the style back to their defaults.",
    "OK, Enter, Cancel, Esc, a right click, or the button / shortcut again: end the command.",
    "With dimensions selected the button edits them instead.",
]
PLANE_HELP = [
    "    Grid / UCS = the create tools' UCS or Max's grid, through the first point;",
    "    Face = click a face first; Facing view = square to the view, through the first point;",
    "    3 points = click 3 points of the plane first.",
]
CREATE_HELP = {
    "linear": "\n".join([
        "Clicks: the first point, the second point, then where the dimension line goes.",
        "    Every further click continues from the last point on the same line.",
        "Plane: points are snapped in 3D and moved onto it.",
    ] + PLANE_HELP + [
        "Direction: Aligned = along the two points; Horizontal / Vertical = along the plane's axes.",
    ] + CREATE_END),
    "angle": "\n".join([
        "Pick: 3 points = the vertex, then a point on each side; 2 lines = 2 points on each line.",
        "    The last click sets the arc's radius, and which angle by where it is: between the sides,",
        "    beside them (one side extended backwards), or opposite them (the outside angle).",
        "Plane: From points = the plane of the sides; else the points are moved onto the plane.",
    ] + PLANE_HELP + CREATE_END),
    "radius": "\n".join([
        "Clicks: 3 points of the circle, then the leader's direction and the text's place,",
        "    inside or outside the circle.",
        "Measure: the radius or the diameter.",
    ] + CREATE_END),
}

# the button of the edit caddy that places the line, arc or leader: (row label, button text, tip)
PLACE = {
    "linear": ("Line", "Offset", "click where the dimension line goes"),
    "angle": ("Arc", "Radius and angle", "click the arc's place: its radius and which angle"),
    "radius": ("Leader", "Direction and text", "click the leader's direction and the text's place"),
}
REPICK = {"linear": "click two new points", "angle": "click the vertex and a point on each side",
          "radius": "click 3 points of the circle"}


def edit_help(command):
    return "\n".join([
        "Changes show live on the selected dimensions; the values shown are the first one's.",
        "Style: the style they follow (Dimension - Settings makes and changes styles).",
        "Line / End / Text size: multipliers on the style's sizes.",
        "Text: replaces the value; <> in it stands for the value. Several lines are allowed.",
        "Prefix, Suffix: written before and after the text.",
        "Rotate: turns the text in the plane; Flip: read from the other side; Tilt: about the line.",
        "{}: {}.".format(PLACE[command][1], PLACE[command][2]),
        "Re-pick points: {} (one dimension selected).".format(REPICK[command]),
        "Face view: Flip and Tilt so the text faces the active view (a camera's too).",
        "Match style: click another dimension; its style, overrides, sizes and text turn are copied.",
    ] + ([
        "Continue: click an end; the changes are kept and new dimensions go on along the line from it.",
    ] if command == "linear" else []) + [
        "Style values: a pressed name overrides the style on these dimensions; release it to follow",
        "    the style again. Changing a value presses its name.",
        "Values: type a value or arithmetic + Enter, middle drag = ladder, right click = reset.",
        "OK, Enter, or a left click in a viewport: keeps the changes, one undo step.",
        "Cancel, Esc, a right click, or the button / shortcut again: puts the old values back.",
    ])


class DimensionCreateCaddy(AlecTools_caddy.Caddy):
    # the creating tool keeps the keyboard in the viewport
    ENTER_WATCH = True

    def __init__(self, command):
        self.command = command
        super().__init__(str(rt.AlecDimension_section), TITLES[command], "OK: end the command", "Cancel")

    def defaults(self):
        return list(rt.AlecDimension_defaults(rt.Name(self.command)))

    def build(self):
        self.setStyleSheet(AlecTools_caddy.STYLE + dimensionStyleRows.EXTRA_STYLE)
        self.style = dimensionStyleRows.style_combo(list(rt.AlecDimension_styleNames()), str(rt.AlecDimension_currentStyle()),
                                                    rt.AlecDimension_chooseStyle)
        self.add_row("Style", self.style)
        saved = list(rt.AlecTools_recallSettings(TITLES[self.command], rt.AlecDimension_defaults(rt.Name(self.command))))
        self.choices = [None if spec is None else self.add_choice(spec[0], spec[1], value, spec[2], self.store)
                        for spec, value in zip(CHOICES[self.command], saved)]
        self.result = self.add_result()
        self.add_footer_button("reset", "Reset", "Back to the defaults", self.reset)
        self.add_help(CREATE_HELP[self.command])

    # the choices are kept and the command starts again
    def store(self):
        a, b = [default if group is None else group.checkedId() for group, default in zip(self.choices, self.defaults())]
        rt.execute('AlecTools_rememberSettings "{}" #({}, {})'.format(TITLES[self.command], a, b))
        rt.AlecDimension_restart(a, b)

    def reset(self):
        for group, default in zip(self.choices, self.defaults()):
            if group is not None:
                group.button(default).setChecked(True)
        self.style.setCurrentText("Standard")
        rt.AlecDimension_chooseStyle("Standard")
        self.store()

    def ok(self):
        self.close()

    def closed(self):
        rt.AlecDimension_createEnd()


class DimensionEditCaddy(AlecTools_caddy.Caddy):
    ENTER_WATCH = True
    # it has text boxes: the macro's shortcut pressed while typing still closes it
    KEY_TOGGLES = True

    def __init__(self, command):
        self.command = command
        super().__init__(str(rt.AlecDimension_section), TITLES[command], "OK: keep the changes", "Cancel")

    def build(self):
        self.setStyleSheet(AlecTools_caddy.STYLE + dimensionStyleRows.EXTRA_STYLE)
        info = self.info()
        self.style = dimensionStyleRows.style_combo(list(rt.AlecDimension_styleNames()), info["styleName"], self.choose_style)
        self.add_row("Style", self.style)
        self.multipliers = {
            "lineMult": self.add_multiplier("Line size", "lineMult", info),
            "endMult": self.add_multiplier("End size", "endMult", info),
            "textMult": self.add_multiplier("Text size", "textMult", info),
        }
        self.text = QtWidgets.QPlainTextEdit(info["textOverride"])
        self.text.setPlaceholderText("<> = the value")
        self.text.setTabChangesFocus(True)
        self.text.setFixedHeight(46)
        self.text.textChanged.connect(lambda: rt.AlecDimension_editSet("textOverride", self.text.toPlainText()))
        self.add_row("Text", self.text)
        for name, label in (("prefix", "Prefix"), ("suffix", "Suffix")):
            line = QtWidgets.QLineEdit(info[name])
            line.textEdited.connect(lambda value, n=name: rt.AlecDimension_editSet(n, value))
            self.add_row(label, line)
        self.rotate = self.add_value("Rotate", info["textRotate"], 1, " deg", lambda: self.set_value("textRotate", self.rotate),
                                     on_reset=lambda: self.reset_value("textRotate", self.rotate, 0.0))
        self.flip = self.add_toggle("", "Flip text", info["textFlip"],
                                    lambda: rt.AlecDimension_editSet("textFlip", self.flip.isChecked()))
        self.tilt = self.add_value("Tilt", info["textTilt"], 1, " deg", lambda: self.set_value("textTilt", self.tilt),
                                   on_reset=lambda: self.reset_value("textTilt", self.tilt, 0.0))
        label, text, tip = PLACE[self.command]
        self.add_button(label, text, tip.capitalize(), lambda: rt.AlecDimension_editPick(rt.Name("moveOffset")))
        repick = self.add_button("Points", "Re-pick points", REPICK[self.command].capitalize() + " (one dimension)",
                                 lambda: rt.AlecDimension_editPick(rt.Name("repick")))
        repick.setEnabled(info["count"] == 1)
        self.add_button("View", "Face view", "Turn the text to face the active view", self.face_view)
        self.add_button("Match", "Match style", "Click a dimension to copy its style, overrides, sizes and text turn",
                        lambda: rt.AlecDimension_editPick(rt.Name("match")))
        if self.command == "linear":
            self.add_button("Chain", "Continue", "Click an end: keep the changes and go on dimensioning from it",
                            lambda: rt.AlecDimension_editPick(rt.Name("continue")))
        self.styles_button = self.add_toggle("", "Style values ▸", False, self.show_styles)
        self.styles = self.style_grid()
        self.body.addWidget(self.styles)
        self.styles.hide()
        self.add_help(edit_help(self.command))
        self.refresh()

    def info(self):
        return json.loads(str(rt.AlecDimension_editInfo()))

    def add_multiplier(self, label, name, info):
        field = self.add_value(label, info[name], 2, " x", lambda: self.set_value(name, field), minimum=0.01,
                               on_reset=lambda: self.reset_value(name, field, 1.0))
        return field

    def set_value(self, name, field):
        rt.AlecDimension_editSet(name, float(field.value))

    def reset_value(self, name, field, value):
        field.show_value(value)
        self.set_value(name, field)

    def style_grid(self):
        holder, self.style_rows = dimensionStyleRows.style_grid(self, self.command, self.override, True)
        return holder

    def override(self, key, enabled, value):
        rt.AlecDimension_editOverride(key, enabled, value)
        self.refresh()

    def choose_style(self, name):
        rt.AlecDimension_editSet("styleName", name)
        self.refresh()

    def show_styles(self):
        shown = self.styles_button.isChecked()
        self.styles.setVisible(shown)
        self.styles_button.setText("Style values ▾" if shown else "Style values ▸")
        self.layout().activate()
        self.adjustSize()

    def face_view(self):
        rt.AlecDimension_editFaceView()
        self.refresh()

    # the rows follow the dimension: its style, text turn, the style values in use and which of them are overridden
    def refresh(self):
        info = self.info()
        self.style.setCurrentText(info["styleName"])
        self.rotate.show_value(info["textRotate"])
        self.flip.setChecked(info["textFlip"])
        self.tilt.show_value(info["textTilt"])
        for name, field in self.multipliers.items():
            field.show_value(info[name])
        on = info["on"].split(",")
        for row in self.style_rows:
            row.show(info["style"][row.key], row.key in on)

    def ok(self):
        rt.AlecDimension_editAccept()
        self.close()

    def closed(self):
        rt.AlecDimension_editEnd()


# MAXScript's name keeps the spelling Max met first
command = str(rt.AlecDimension_kind).lower()
caddy_class = DimensionCreateCaddy if rt.AlecDimension_session is None else DimensionEditCaddy
AlecTools_caddy.show(caddy_class(command))
