"""Unsubdivide caddy, opened by AlecUnsubdivide_run (tools/model/unsubdivide.ms) once the mesh was read and the 1-level
preview is up. Every change goes to AlecUnsubdivide_change, which rebuilds the preview; OK puts the cage on the node in one
undo step (AlecUnsubdivide_accept), Cancel or closing deletes the preview and shows the original (AlecUnsubdivide_end).
"""

from pymxs import runtime as rt

import AlecTools_caddy

HELP = "\n".join([
    "The result shows live in the viewports while the caddy is open; the original is hidden meanwhile.",
    "Levels: how many TurboSmooth levels are taken off, 1 up to what the mesh holds (\"of N\").",
    "    Type a value + Enter; middle drag on the box or its name: up / down changes it;",
    "    right click: back to 1.",
    "Add TurboSmooth: a TurboSmooth with Iterations = Levels on top of the low-poly cage.",
    "Keep maps: every map channel (UVs, vertex colors, illumination, alpha) carried over; each low-poly corner",
    "    takes the value its old vertex had, seams stay.",
    "Swap reading: a closed mesh reads two ways (old vertices and face midpoints swap places, e.g. a cube or an",
    "    octahedron); the one closer to the original is picked first, this switches to the other.",
    "Show original: a see-through gray wire copy of the original, to compare; gone when the caddy closes.",
    "Broken spots: places that do not follow the pattern (a cut, a weld, a deleted edge) are closed with one polygon",
    "    from the low-poly vertices around them.",
    "The line at the bottom: faces before -> after, the largest distance of the result from the original",
    "    (broken spots left out), and how many broken spots were closed.",
    "Reset: Levels 1, Add TurboSmooth on, Keep maps on, Show original off, the reading picked first.",
    "OK, Enter with no value being typed, or a left click in a viewport: the node gets the cage, one undo step;",
    "    the polygons that close broken spots are selected in its Editable Poly.",
    "Cancel, Esc, a right click, or the button / shortcut again: the original stays untouched.",
])


def spaced(n):
    return "{:,}".format(int(n)).replace(",", " ")


class UnsubdivideCaddy(AlecTools_caddy.Caddy):
    ENTER_WATCH = True
    # it has a value box: the macro's shortcut pressed while typing still closes it
    KEY_TOGGLES = True

    def __init__(self):
        super().__init__("Unsubdivide", "Model - Unsubdivide", "OK: the node gets the cage", "Cancel: keep the original")

    def build(self):
        sess = rt.AlecUnsubdivide_active
        self.levels = self.add_value("Levels", sess.levels, 0, "of {}".format(int(sess.maxLevels)), self.store, minimum=1,
                                     on_reset=self.reset_levels)
        self.turbo = self.add_toggle("", "Add TurboSmooth", sess.settings.addTurboSmooth, self.store)
        self.turbo.setToolTip("A TurboSmooth with Iterations = Levels on top of the low-poly cage")
        self.maps = self.add_toggle("", "Keep maps", sess.settings.keepMaps, self.store)
        self.maps.setToolTip("Every map channel (UVs, vertex colors) carried over: each low-poly corner keeps its old value")
        self.swap = self.add_toggle("", "Swap reading", bool(sess.swapped), self.store)
        self.swap.setEnabled(bool(sess.canSwap))
        self.swap.setToolTip("The other way to read the mesh: old vertices and face midpoints swapped"
                             if sess.canSwap else "This mesh reads only one way")
        self.ghost = self.add_toggle("", "Show original", sess.settings.showOriginal, self.store)
        self.ghost.setToolTip("A see-through gray wire copy of the original, gone when the caddy closes")
        self.result = self.add_result()
        self.add_reset("Reset: Levels 1, Add TurboSmooth on, Keep maps on, Show original off, the reading picked first",
                       self.reset)
        self.add_help(HELP)
        self.show_readout()

    def show_readout(self):
        before, after, deviation, broken = list(rt.AlecUnsubdivide_readout())
        text = "{} → {} faces · max deviation {:.3f} {}".format(
            spaced(before), spaced(after), deviation, AlecTools_caddy.unit_suffix().strip())
        if broken:
            text += " · {} broken spot{}".format(broken, "" if broken == 1 else "s")
        self.result.setText(text)

    def store(self):
        rt.AlecUnsubdivide_change(int(round(self.levels.value)), self.turbo.isChecked(), self.maps.isChecked(), self.ghost.isChecked(),
                                  self.swap.isChecked())
        self.show_max_levels()
        self.show_readout()

    # "of N" and the Levels value after the reading changed what the mesh allows
    def show_max_levels(self):
        sess = rt.AlecUnsubdivide_active
        self.levels.suffix_label.setText("of {}".format(int(sess.maxLevels)))
        self.levels.show_value(sess.levels)

    def reset_levels(self):
        self.levels.show_value(1)
        self.store()

    def reset(self):
        d = rt.AlecUnsubdivide_Settings()
        self.levels.show_value(1)
        AlecTools_caddy.set_quietly(self.turbo, self.turbo.setChecked, d.addTurboSmooth)
        AlecTools_caddy.set_quietly(self.maps, self.maps.setChecked, d.keepMaps)
        AlecTools_caddy.set_quietly(self.ghost, self.ghost.setChecked, d.showOriginal)
        AlecTools_caddy.set_quietly(self.swap, self.swap.setChecked, bool(rt.AlecUnsubdivide_active.autoSwapped))
        self.store()

    def ok(self):
        rt.AlecUnsubdivide_accept()
        self.close()

    def closed(self):
        rt.AlecTools_clickEnd()
        rt.AlecUnsubdivide_end()


AlecTools_caddy.show(UnsubdivideCaddy())
