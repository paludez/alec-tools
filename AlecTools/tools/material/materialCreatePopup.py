"""Material Create (Material Create macro): a small panel at the mouse with four columns, Presets, Materials, Maps and Combine & utility, one
button per row; the table of buttons and the logic are in tools/material/materialCreate.ms (AlecCreate_columns). For V-Ray GPU only: with no
V-Ray the macro only says so. Over a viewport only Presets and Materials are shown and the material goes to the selected objects. Over the
Slate Material Editor a button makes the node at the mouse (a placeholder from the editor's own right click menu gives the position); what
takes the selected nodes (see AlecCreate_compose in materialCreate.ms) goes next to them instead, and its button is highlighted, says what it
takes in its text (CompTex ← 2 maps) and the whole sentence in its tip. A preset is made once and found again by its name. Alt+click over a
viewport also opens Slate on the new material. A click anywhere else, Esc or the macro run again closes it.
"""

import os

import pymxs
from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets
from qtmax import GetQMaxMainWindow

import AlecTools_caddy
import smeCursor

SECTION = "Material Create"
# the columns shown over a viewport
VIEWPORT_COLUMNS = 2
FILE_FILTER = "Images (*.png *.jpg *.jpeg *.tif *.tiff *.exr *.hdr *.tga *.bmp *.tx);;All files (*)"
FILE_TIP = "Pick textures: they make a VRayMtl, each going to the slot its file name says (albedo, roughness, normal, ...)"
FILE_FILL_TIP = "Pick textures: they go into the empty slots of the selected VRayMtl, no new material is made"
BITMAP_TIP = "Pick textures: a node for each file"
PRESET_TIP = "A VRayMtl named as the button; made once, then the same material is used again\nCtrl+click: a new copy"
REUSE_LABEL = " (reuse)"
NEW_LABEL = " (new)"  # a reused preset's label while Ctrl is held
REUSE_TIP ="Uses the material of this name that is already there\nCtrl+click: a new copy (White matte 2, ...)"
SWAP_TIP = "Swaps the two inputs of the selected CompTex or Mix"
SWAP_OFF_TIP = "Select a CompTex or Mix in the Slate Material Editor, then open the popup over it"
NO_SELECTION = "Select objects first"
ALT_HINT = "Alt+click: also open in Slate"
SHIFT_HINT = "Shift+click: pick from the map folders"
# the folder textures were last picked from, for this Max session
last_pick = {"folder": ""}
# a button that takes the selected nodes; the title when nothing is selected
STYLE = ("QPushButton#composes {{ color: {result}; }} QLabel#nothing {{ color: {error}; }} QLabel#keys {{ color: {muted}; }}"
         .format(**AlecTools_caddy.COLORS))
# the shortcuts line under the buttons
KEYS_TEXT = "Ctrl+click preset: new copy    Shift+click files: map folders"
KEYS_VIEWPORT = "    Alt+click: also open in Slate"
HELP = "\n".join([
    "Over a viewport: Presets and Materials assign a material to the selected objects",
    "    (geometry, renderable shapes, the members of a selected group).",
    "Alt+click over a viewport: also opens Slate on the material, selected and zoomed to",
    "    (its view, or the view \"Alec Tools\").",
    "Over the Slate Material Editor: the node is made where the mouse was.",
    "Presets: VRayMtls named as the button; one already there (scene or Slate) is used",
    "    again, marked (reuse); one already in the open view is just selected.",
    "Ctrl+click a preset: always a new copy, named White matte 2, 3, ...",
    "Yellow buttons use what is selected in Slate: the selected maps or materials become",
    "    the new node's inputs (← 2 maps), or it goes into the selected material's",
    "    empty slot (→ VRayMtl); hover one for what it does.",
    "VRayBitmap: pick files, a node for each file.",
    "VRayMtl from Files: pick textures, a new VRayMtl gets each one in the slot",
    "    its file name says (albedo, roughness, normal, ...);",
    "    yellow: they fill the empty slots of the selected VRayMtl instead.",
    "The file dialog opens where textures were last picked from;",
    "    Shift+click: a menu of the map folders (toolbar editor) first.",
    "Swap order: swaps the two inputs of the selected CompTex or Mix.",
    "Grey buttons: not installed, or nothing to use them on; hover for why.",
    "Esc, a click elsewhere, or the macro again: closes it.",
])


# true when the mouse is over the Slate Material Editor
def over_sme():
    return smeCursor.in_sme(QtWidgets.QApplication.widgetAt(QtGui.QCursor.pos()))


# the words a button that takes the selected nodes adds to its text: " ← 2 maps", " → VRayMtl", " ← map → VRayMtl"
def compose_label(takes, into):
    return (" ← " + takes if takes else "") + (" → " + into if into else "")


# the editor's right click menu makes a placeholder node at the point, with undo off: the nodes before it and whether it was made
def make_placeholder(cursor):
    before = rt.AlecCreate_nodeRefs()
    with pymxs.undo(False):
        placed = any(smeCursor.create_at(path, cursor) for path in smeCursor.PLACEHOLDERS)
    return before, placed


# where the mouse was in the editor's view (the placeholder is taken out again), None when the menu could not be used there
def mouse_spot(cursor):
    before, placed = make_placeholder(cursor)
    return rt.AlecCreate_takePlaceholder(before) if placed else None


# the folder a texture dialog starts in: the last one textures were picked from, else the first map folder set in the toolbar editor
def last_folder():
    folders = AlecTools_caddy.map_folders()
    return last_pick["folder"] or (folders[0] if folders else "")


# Shift+click: a menu at the mouse with the map folders set in the toolbar editor; the last folder with none set, None when left without a choice
def menu_folder():
    folders = AlecTools_caddy.map_folders()
    if not folders:
        return last_folder()
    menu = QtWidgets.QMenu(GetQMaxMainWindow())
    for folder in folders:
        menu.addAction(folder)
    chosen = menu.exec(QtGui.QCursor.pos())
    return chosen.text() if chosen else None


# the textures chosen in the Windows file dialog; their folder is the next dialog's start
def pick_textures(title, shift):
    folder = menu_folder() if shift else last_folder()
    if folder is None:
        return []
    files = QtWidgets.QFileDialog.getOpenFileNames(GetQMaxMainWindow(), title, folder, FILE_FILTER)[0]
    if files:
        last_pick["folder"] = os.path.dirname(files[0])
    return files


class CreatePopup(AlecTools_caddy.Caddy):
    CLICK_AWAY = True

    def __init__(self, in_sme):
        self.in_sme = in_sme
        self.cursor = QtGui.QCursor.pos()
        self.targets = 0 if in_sme else len(rt.AlecCreate_assignTargets())
        self.reused = []  # #(button, preset name) of the presets already there
        self.ctrl = False
        super().__init__(SECTION, SECTION, "", "", bare=True)
        # the floating Slate Material Editor is a window of its own and would cover a panel that belongs to the Max window
        self.setWindowFlag(QtCore.Qt.WindowStaysOnTopHint, True)
        # the popup does not get the keys, so a Python-only timer reads Ctrl and swaps (reuse) for (new) while it is held
        self.ctrl_timer = QtCore.QTimer(self)
        self.ctrl_timer.timeout.connect(self.check_ctrl)
        self.ctrl_timer.start(AlecTools_caddy.KEY_MS)

    # Ctrl went down or up: the reused presets say what a click does now
    def check_ctrl(self):
        ctrl = bool(QtWidgets.QApplication.queryKeyboardModifiers() & QtCore.Qt.ControlModifier)
        if ctrl != self.ctrl:
            self.ctrl = ctrl
            for button, name in self.reused:
                button.setText(name + (NEW_LABEL if ctrl else REUSE_LABEL))

    def title_text(self):
        if self.in_sme:
            return "New node at the mouse"
        if not self.targets:
            return NO_SELECTION
        return "Assign to {} object{}".format(self.targets, "" if self.targets == 1 else "s")

    def build(self):
        self.setStyleSheet(self.styleSheet() + STYLE)
        columns = list(rt.AlecCreate_columns())
        if not self.in_sme:
            columns = columns[:VIEWPORT_COLUMNS]
        title = QtWidgets.QLabel(self.title_text())
        title.setObjectName("result" if self.in_sme or self.targets else "nothing")
        self.rows.addWidget(title, 0, 0, 1, len(columns))
        icon = self.help_icon(HELP)
        if icon is not None:
            self.rows.addWidget(icon, 0, len(columns) - 1, QtCore.Qt.AlignRight | QtCore.Qt.AlignVCenter)
        for col, (heading_text, entries) in enumerate(columns):
            heading = QtWidgets.QLabel(heading_text)
            heading.setObjectName("section")
            self.rows.addWidget(heading, 1, col)
            for row, (text, what, class_name) in enumerate(entries):
                self.rows.addWidget(self.button(text, what, class_name), row + 2, col)
        keys = QtWidgets.QLabel(KEYS_TEXT + ("" if self.in_sme else KEYS_VIEWPORT))
        keys.setObjectName("keys")
        self.rows.addWidget(keys, self.rows.rowCount(), 0, 1, len(columns))
        self.rows.setRowStretch(self.rows.rowCount(), 1)

    # why a button cannot be used here, "" when it can
    def why_off(self, what, class_name):
        if what == "swap":
            return "" if self.in_sme and rt.AlecCreate_canSwap() else SWAP_OFF_TIP
        if not rt.AlecCreate_installed(rt.AlecCreate_kindOf(what), class_name):
            return class_name + " is not installed"
        if not self.in_sme and not self.targets:
            return NO_SELECTION
        return ""

    # what a usable button does: the words added to its text ("" for none), its tip, and whether it takes the selected nodes (then it is
    # highlighted)
    def action(self, text, what, class_name):
        if what == "preset":
            reused = rt.AlecCreate_findMaterial(text) is not None
            return (REUSE_LABEL, REUSE_TIP, False) if reused else ("", PRESET_TIP, False)
        if what == "swap":
            return "", SWAP_TIP, False
        if what == "files":
            fills = self.in_sme and rt.AlecCreate_filesTarget() is not None
            return (" → fill VRayMtl", FILE_FILL_TIP, True) if fills else ("", FILE_TIP, False)
        takes, into, tip = list(rt.AlecCreate_compose(class_name)) if self.in_sme else ("", "", "")
        if tip:
            return compose_label(takes, into), tip, True
        return "", (BITMAP_TIP if what == "bitmaps" else ""), False

    def button(self, text, what, class_name):
        button = QtWidgets.QPushButton(text)
        reason = self.why_off(what, class_name)
        button.setEnabled(not reason)
        if reason:
            button.setToolTip(reason)
        else:
            label, tip, composes = self.action(text, what, class_name)
            button.setText(text + label)
            if label == REUSE_LABEL:
                self.reused.append((button, text))
            hints = (SHIFT_HINT,) if what in ("files", "bitmaps") else ()
            hints += () if self.in_sme else (ALT_HINT,)
            button.setToolTip("\n".join(t for t in (tip,) + hints if t))
            if composes:
                button.setObjectName("composes")
        button.clicked.connect(lambda c=0, t=text, w=what, n=class_name: self.press(t, w, n))
        return button

    # the popup closes first, so what the button does runs with nothing of it left. Alt+click over a viewport also shows the material in Slate
    def press(self, text, what, class_name):
        in_sme, cursor = self.in_sme, self.cursor
        keys = QtWidgets.QApplication.keyboardModifiers()
        alt, shift = bool(keys & QtCore.Qt.AltModifier), bool(keys & QtCore.Qt.ShiftModifier)
        ctrl = bool(keys & QtCore.Qt.ControlModifier)
        self.close()
        item = None
        if what == "preset":
            item = preset(text, in_sme, cursor, ctrl)
        elif what == "files":
            item = from_files(in_sme, cursor, shift)
        elif what == "bitmaps":
            add_bitmaps(cursor, shift)
        elif what == "swap":
            rt.AlecCreate_swapInputs()
        else:
            item = add(rt.AlecCreate_kindOf(what), class_name, in_sme, cursor)
        if alt and not in_sme and item is not None:
            rt.AlecCreate_showInSlate(item)


# over a viewport to the selected objects, giving the material; over the editor selected when it is in the view, else a node where the
# mouse was
def preset(name, in_sme, cursor, fresh):
    if not in_sme:
        return rt.AlecCreate_assign(rt.AlecCreate_preset(name, fresh=fresh))
    if fresh or not rt.AlecCreate_selectPreset(name):
        rt.AlecCreate_presetToSme(name, mouse_spot(cursor), fresh=fresh)
    return None


# over the editor the selected VRayMtl takes the files, or a new one goes where the mouse was when the popup opened. Gives the material,
# None when the dialog was cancelled
def from_files(in_sme, cursor, shift):
    files = pick_textures("Create VRayMtl from textures", shift)
    if not files:
        return None
    new_at_mouse = in_sme and rt.AlecCreate_filesTarget() is None
    return rt.AlecCreate_fromFiles(files, in_sme, mouse_spot(cursor) if new_at_mouse else None)


# a cancelled dialog makes nothing. The node goes where the mouse was when the popup opened, or next to what it takes
def add_bitmaps(cursor, shift):
    files = pick_textures("Create VRayBitmap", shift)
    if files:
        rt.AlecCreate_addBitmaps(files, None if rt.AlecCreate_composes("VRayBitmap") else mouse_spot(cursor))


# over the editor the node is made where the mouse was, as one undo step; what takes the selected nodes goes next to them instead, and when
# the menu does not work the node is put next to the selection. Over a viewport gives the material
def add(kind, class_name, in_sme, cursor):
    if not in_sme or rt.AlecCreate_composes(class_name):
        return rt.AlecCreate_add(kind, class_name, in_sme)
    before, placed = make_placeholder(cursor)
    if not (placed and rt.AlecCreate_replacePlaceholder(before, kind, class_name)):
        rt.AlecCreate_add(kind, class_name, True)
        rt.AlecTools_say("Material - Create", "the mouse was not on an empty spot of the view, the node is next to the selection", error=True)
    return None


def run():
    in_sme = over_sme()
    AlecTools_caddy.close_all()
    if not rt.AlecTools_hasVRay():
        rt.AlecTools_say("Material - Create", "needs V-Ray (it makes V-Ray GPU materials)", error=True)
        return
    rt.fileIn(rt.AlecTools_path("tools/material/materialCreate.ms"))
    AlecTools_caddy.show(CreatePopup(in_sme))


run()
