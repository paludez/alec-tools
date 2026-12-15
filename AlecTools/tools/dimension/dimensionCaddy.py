"""Dimension caddy (Linear, Angle, Radius, Baseline), opened by AlecDimension_run (tools/dimension/dimension.ms). With no edit
session it is the create caddy of the command: its choices are kept for this scene; changing one starts the command again; OK keeps
the dimension being placed, Cancel drops it, both end the command. With a session it edits the selected dimensions: every change
goes to MAXScript and shows live; OK keeps it in one undo step (AlecDimension_editAccept), Reset shows the old values again
(AlecDimension_editReset), Cancel or closing puts them back (AlecDimension_editEnd).
"""

import json

from pymxs import runtime as rt
from PySide6 import QtWidgets

import AlecTools_caddy
import dimensionStyleRows

TITLES = {"linear": "Dimension - Linear", "angle": "Dimension - Angle", "radius": "Dimension - Radius",
          "baseline": "Dimension - Baseline"}

# (label, number AlecDimension_createReset takes), in the order of the buttons
PLANES = [("Grid / UCS", 1), ("Face", 2), ("Facing view", 3), ("3 points", 4)]
DIRECTIONS = [("Aligned", 1), ("X", 2), ("Y", 3)]
PICKS = [("3 points", 1), ("2 lines", 2)]
ROUND = [("Radius", 1), ("Diameter", 2)]
LOOKS = [("Level marks", 1), ("Stacked", 2)]
# the dimKind of each look of a baseline
LOOK_KINDS = {1: "ordinate", 2: "baseline"}

# the 3 choices AlecDimension_createReset takes, per command: (label, items, buttons per line), None for an unused one
CHOICES = {
    "linear": (("Plane", PLANES, 2), ("Direction", DIRECTIONS, 3), None),
    "angle": (("Pick", PICKS, 2), ("Plane", [("From points", 0)] + PLANES, 2), None),
    "radius": (("Measure", ROUND, 2), None, None),
    "baseline": (("Plane", PLANES, 2), ("Direction", DIRECTIONS, 3), ("Look", LOOKS, 2)),
}

CREATE_END = [
    "Style: the style of the new dimensions (Dimension - Styles makes and changes styles).",
    "Reset: the options and the style back to their defaults.",
    "OK, Enter, a right click: keep the dimension being placed and end the command.",
    "Cancel, Esc, or the button / shortcut again: drop it and end the command.",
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
        "Direction: Aligned = along the two points; X / Y = along the plane's X / Y axis.",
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
    "baseline": "\n".join([
        "Clicks: the 0 point, the first point, then where the base line goes.",
        "    Every further click adds a point measured from 0.",
        "Plane: points are snapped in 3D and moved onto it.",
    ] + PLANE_HELP + [
        "Direction: Aligned = along the 0 point and the first point; X / Y = the plane's X / Y axis.",
        "Look: Level marks = one base line, a level mark and the signed distance at every point;",
        "    Stacked = a dimension line from 0 to every point, each one a step further out.",
    ] + CREATE_END),
}

# the button of the edit caddy that places the line, arc or leader: (row label, button text, tip)
PLACE = {
    "linear": ("Line", "Offset", "click where the dimension line goes"),
    "angle": ("Arc", "Radius and angle", "click the arc's place: its radius and which angle"),
    "radius": ("Leader", "Direction and text", "click the leader's direction and the text's place"),
    "baseline": ("Line", "Base line", "click where the base line goes"),
}
# a baseline has no re-pick: its points are many
REPICK = {"linear": "click two new points", "angle": "click the vertex and a point on each side",
          "radius": "click 3 points of the circle"}


# the Look choice of a dimension kind
def look_id(kind):
    return 2 if kind == "baseline" else 1



def edit_help(command):
    return "\n".join([
        "Changes show live on the selected dimensions; the values shown are the first one's.",
        "Style: the style they follow (Dimension - Styles makes and changes styles).",
        "Text: replaces the value; <> in it stands for the value. Several lines are allowed.",
        "Prefix, Suffix: written before and after the text.",
        "Rotate: turns the text in the plane; Flip: read from the other side; Tilt: about the line.",
    ] + ([
        "Look: level marks or stacked lines.",
    ] if command == "baseline" else []) + [
        "{}: {}.".format(PLACE[command][1], PLACE[command][2]),
    ] + ([
        "Re-pick points: {} (one dimension selected).".format(REPICK[command]),
    ] if command in REPICK else []) + [
        "Face view: Flip and Tilt so the text faces the active view (a camera's too).",
        "Match style: click another dimension; its style, overrides and text turn are copied.",
        "Clear overrides: the dimensions follow their style again.",
        "Save to style: the first one's overrides go into its style (all its dimensions follow);",
        "    the edited ones of it are left with none.",
        "New style from this: the first one's look becomes a new style, given to all of them.",
        "    Both styles are written at OK, Cancel drops them.",
    ] + ([
        "Continue: click an end; the changes are kept and new dimensions go on along the line from it.",
    ] if command == "linear" else []) + [
        "Style values: changing one overrides the style on these dimensions, its name turns orange;",
        "    a right click on an orange name follows the style again.",
        "Values: type a value or arithmetic + Enter, middle drag = ladder, right click = reset.",
        "Reset: every value back to what it was when the caddy opened.",
        "OK, Enter, or a left click in a viewport: keeps the changes, one undo step.",
        "Cancel, Esc, a right click, or the button / shortcut again: puts the old values back.",
    ])


class DimensionCreateCaddy(AlecTools_caddy.Caddy):
    # the creating tool keeps the keyboard in the viewport
    ENTER_WATCH = True

    def __init__(self, command):
        self.command = command
        super().__init__(str(rt.AlecDimension_section), TITLES[command], "OK: keep the dimension being placed and end",
                         "Cancel: drop the dimension being placed and end")

    def defaults(self):
        return list(rt.AlecDimension_defaults(rt.Name(self.command)))

    def build(self):
        self.setStyleSheet(AlecTools_caddy.STYLE + dimensionStyleRows.EXTRA_STYLE)
        self.style = dimensionStyleRows.style_combo(list(rt.AlecDimension_styleNames()), str(rt.AlecDimension_currentStyle()),
                                                    rt.AlecDimension_chooseStyle)
        self.add_row("Style", self.style)
        saved = list(rt.AlecDimension_choices(rt.Name(self.command)))
        self.choices = [None if spec is None else self.add_choice(spec[0], spec[1], value, spec[2], self.store)
                        for spec, value in zip(CHOICES[self.command], saved)]
        self.result = self.add_result()
        self.add_reset("Reset: the options and the style back to their defaults", self.reset)
        self.add_help(CREATE_HELP[self.command])

    # the choices are kept and the command starts again
    def store(self):
        a, b, c = [default if group is None else group.checkedId() for group, default in zip(self.choices, self.defaults())]
        rt.execute('AlecTools_rememberSettings "{}" #({}, {}, {})'.format(TITLES[self.command], a, b, c))
        rt.AlecDimension_restart(a, b, c)

    def reset(self):
        for group, default in zip(self.choices, self.defaults()):
            if group is not None:
                group.button(default).setChecked(True)
        self.style.setCurrentText("Standard")
        rt.AlecDimension_chooseStyle("Standard")
        self.store()

    def ok(self):
        rt.AlecDimension_createFinish()
        self.close()

    def closed(self):
        rt.AlecDimension_createEnd()


class DimensionEditCaddy(AlecTools_caddy.Caddy):
    ENTER_WATCH = True
    # it has text boxes: the macro's shortcut pressed while typing still closes it
    KEY_TOGGLES = True

    def __init__(self, command):
        self.command = command
        super().__init__(str(rt.AlecDimension_section), TITLES[command], "OK: keep the changes", "Cancel: put the old values back")

    def build(self):
        self.setStyleSheet(AlecTools_caddy.STYLE + dimensionStyleRows.EXTRA_STYLE)
        info = self.info()
        self.style = dimensionStyleRows.style_combo(info["styleNames"].split("|"), info["styleName"], self.choose_style)
        self.add_row("Style", self.style)
        if self.command == "baseline":
            self.look = self.add_choice("Look", LOOKS, look_id(info["dimKind"]), 2,
                                        lambda: rt.AlecDimension_editSet("kind", LOOK_KINDS[self.look.checkedId()]))
        self.text = QtWidgets.QPlainTextEdit(info["textOverride"])
        self.text.setPlaceholderText("<> = the value")
        self.text.setTabChangesFocus(True)
        self.text.setFixedHeight(46)
        self.text.textChanged.connect(lambda: rt.AlecDimension_editSet("textOverride", self.text.toPlainText()))
        self.add_row("Text", self.text)
        self.lines = {}
        for name, label in (("prefix", "Prefix"), ("suffix", "Suffix")):
            line = QtWidgets.QLineEdit(info[name])
            line.textEdited.connect(lambda value, n=name: rt.AlecDimension_editSet(n, value))
            self.add_row(label, line)
            self.lines[name] = line
        self.rotate = self.add_value("Rotate", info["textRotate"], 1, " deg", lambda: self.set_value("textRotate", self.rotate),
                                     on_reset=lambda: self.reset_value("textRotate", self.rotate, 0.0))
        self.flip = self.add_toggle("", "Flip text", info["textFlip"],
                                    lambda: rt.AlecDimension_editSet("textFlip", self.flip.isChecked()))
        self.tilt = self.add_value("Tilt", info["textTilt"], 1, " deg", lambda: self.set_value("textTilt", self.tilt),
                                   on_reset=lambda: self.reset_value("textTilt", self.tilt, 0.0))
        label, text, tip = PLACE[self.command]
        self.add_button(label, text, tip.capitalize(), lambda: rt.AlecDimension_editPick(rt.Name("moveOffset")))
        if self.command in REPICK:
            repick = self.add_button("Points", "Re-pick points", REPICK[self.command].capitalize() + " (one dimension)",
                                     lambda: rt.AlecDimension_editPick(rt.Name("repick")))
            repick.setEnabled(info["count"] == 1)
        self.add_button("View", "Face view", "Turn the text to face the active view", self.face_view)
        self.add_button("Match", "Match style", "Click a dimension to copy its style, overrides and text turn",
                        lambda: rt.AlecDimension_editPick(rt.Name("match")))
        self.clear_button = self.add_button("", "Clear overrides", "The dimensions follow their style again",
                                            self.clear_overrides)
        self.add_button("", "Save to style", "The first dimension's overrides go into its style", self.save_to_style)
        self.add_button("", "New style from this", "The first dimension's look becomes a new style", self.new_style)
        if self.command == "linear":
            self.add_button("Chain", "Continue", "Click an end: keep the changes and go on dimensioning from it",
                            lambda: rt.AlecDimension_editPick(rt.Name("continue")))
        self.styles_button = self.add_button("", "Style values ▸", "The style values, each one can override the style here",
                                             self.show_styles)
        self.styles = self.style_grid()
        self.body.addWidget(self.styles)
        self.styles.hide()
        self.add_reset("Reset: every value back to what it was when the caddy opened", self.reset)
        self.add_help(edit_help(self.command))
        self.refresh()

    def info(self):
        return json.loads(str(rt.AlecDimension_editInfo()))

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

    def clear_overrides(self):
        rt.AlecDimension_editClearOverrides()
        self.refresh()

    def save_to_style(self):
        rt.AlecDimension_editSaveToStyle()
        self.refresh()

    def new_style(self):
        names = [self.style.itemText(i) for i in range(self.style.count())]
        name = dimensionStyleRows.ask_name(self, "New style from this", "", names)
        if name:
            rt.AlecDimension_editNewStyle(name)
            self.refresh()

    def choose_style(self, name):
        rt.AlecDimension_editSet("styleName", name)
        self.refresh()

    def show_styles(self):
        shown = self.styles.isHidden()
        self.styles.setVisible(shown)
        self.styles_button.setText("Style values ▾" if shown else "Style values ▸")
        self.layout().activate()
        self.adjustSize()

    def reset(self):
        rt.AlecDimension_editReset()
        self.refresh()

    def face_view(self):
        rt.AlecDimension_editFaceView()
        self.refresh()

    # the rows follow the dimension: its style, texts, text turn, the style values in use and which of them are overridden
    def refresh(self):
        info = self.info()
        names = info["styleNames"].split("|")
        if names != [self.style.itemText(i) for i in range(self.style.count())]:
            self.style.clear()
            self.style.addItems(names)
        self.style.setCurrentText(info["styleName"])
        if self.text.toPlainText() != info["textOverride"]:
            AlecTools_caddy.set_quietly(self.text, self.text.setPlainText, info["textOverride"])
        for name, line in self.lines.items():
            line.setText(info[name])
        if self.command == "baseline":
            self.look.button(look_id(info["dimKind"])).setChecked(True)
        self.rotate.show_value(info["textRotate"])
        self.flip.setChecked(info["textFlip"])
        self.tilt.show_value(info["textTilt"])
        dimensionStyleRows.show_values(self.style_rows, info["style"], info["on"].split(","))

    def ok(self):
        rt.AlecDimension_editAccept()
        self.close()

    def closed(self):
        rt.AlecDimension_editEnd()


# MAXScript's name keeps the spelling Max met first
command = str(rt.AlecDimension_kind).lower()
caddy_class = DimensionCreateCaddy if rt.AlecDimension_session is None else DimensionEditCaddy
AlecTools_caddy.show(caddy_class(command))
