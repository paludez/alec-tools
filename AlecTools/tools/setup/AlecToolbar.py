"""Alec Tools toolbar: a dockable QToolBar on the Max main window, one button per macro. Its fields come from the modules in
FIELD_MODULES, the editor is in AlecToolbarEditor.py.
tools/setup/toolbar.py creates it (AlecTools_load, at every start and reload); an existing one (found by objectName) is replaced, so a
reload does not duplicate it. tools/setup/toolbarEditor.py (the Edit Toolbar macro) opens the editor.

What is on it, in which order, and how the option marks and separators look is kept in AlecTools.toolbar.json in the user scripts
folder (missing keys take the defaults below). The dock edge is saved in AlecTools.ini ([Toolbar] area) when the toolbar is moved.
"""

import glob
import importlib
import json
import os
import re

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets
from qtmax import GetQMaxMainWindow

import AlecToolbarFields
import AlecTools_caddy
import timelineFields

# the modules of the toolbar's fields, each with: FIELDS ({entry name: {"title": ...}}), SCRIPT (the .ms with their logic, for
# AlecTools_path), OUTSIDE_TOOLBAR (True: refreshed from the main window, else only from the toolbar), make(name, config) (the
# entry's widget, margins set), reset_fields(widget) (a right click; True when it reset one) and refresh_fields(parent).
# A new field module only joins this list (reloaded in order: AlecToolbarFields first, the others import it)
FIELD_MODULES = [importlib.reload(module) for module in (AlecToolbarFields, timelineFields)]

CATEGORY = "Alec Tools"
OBJECT_NAME = "AlecToolsToolbar"
SECTION = "Toolbar"
SEPARATOR = "|"  # a separator in a toolbar saved before groups had names, turned into a group at load
GROUP_NAME = "Group"  # the name of a new group
CRAMPED_TEXT = "not centered: too little room"  # the centered group's title while it cannot be in the middle


# a group header: the buttons after it, up to the next one, are its group; on the toolbar it is a separator (none at the start).
# center: the one group kept in the middle of the toolbar, the other groups packed on both sides of it
def group(name=GROUP_NAME, color="", center=False):
    return {"group": name, "color": color, "center": center}


def is_group(entry):
    return isinstance(entry, dict)


DEFAULTS = {
    # group headers and macro names in order
    "buttons": [
        group("Settings"),
        "ConvertersMenu", "SettingsMenu", "ReloadAlecTools",
        group("Pivot"),
        "UsePivotPointCenter", "UseSelectionCenter", "UseTransformCoordinateCenter",
        group("Transform"),
        "MoveBar", "RotateBar", "ScaleBar", "Distribute", "AlignFaces",
        group("Create"),
        "CreatePolyline", "CreateBox", "CreateCylinder", "BBox",
        group("Model"),
        "Unsubdivide",
        group("Measure"),
        "Measure", "MeasureGap", "MeasureClearance", "MeasureAngle", "MeasureBBox",
        group("Dimension"),
        "DimensionLinear", "DimensionBaseline", "DimensionAngle", "DimensionRadius",
        group("Material"),
        "CreatePopup", "SME_GetFromSelection", "MatchMaterial", "SelectSameMaterial", "SmeWire",
        group("Layer"),
        "MoveToLayer",
        group("Timeline", center=True),
        "TimelineStart", "TimelineStartBack", "TimelineStartAtCursor", "TimelineStartZero", "TimelineEndAtCursor",
        "TimelineEndForward", "TimelineEnd", "TimelineFps",
        group("Size"),
        "Size",
    ],
    "markSize": 8,
    "markColor": "#ff007f",
    "separatorColor": "#242424",
    "separatorWidth": 2,
    "separatorMargin": 2,
    # pixels of vertical drag per step of a field's ladder
    "ladderPixels": AlecTools_caddy.LADDER_PIXELS,
    # the colors of the World and Local rows' icons, so they are told apart at a glance
    "worldColor": "#00aaff",
    "localColor": "#55ff7f",
    # the snap mark of the viewport tools (read by AlecTools_caddy.snap_size / snap_color)
    "snapSize": AlecTools_caddy.SNAP_SIZE,
    "snapColor": AlecTools_caddy.SNAP_COLOR,
    # the mini help on the tools' caddies (read by AlecTools_caddy.help_shown)
    "showHelp": True,
    # folders texture dialogs start in: with several, a menu asks which (read by AlecTools_caddy.map_folders)
    "mapFolders": [],
    # the background behind every group of buttons ("": none); a group's own "color" wins
    "groupBackground": "",
}

# buttons shown pressed while getCoordCenter() returns this value, as the macros' own isChecked
COORD_CENTER = {
    "UsePivotPointCenter": "local",
    "UseSelectionCenter": "selection",
    "UseTransformCoordinateCenter": "system",
}

# buttons shown pressed while their caddy is open: {macro name: (section, variant or None)}, read from the macro files by build
CADDY_MACROS = {}
CADDY_CALL_RE = re.compile(r'AlecTools_(runCaddyTool|toggleTool|switchTool|toggleModeTool)\s+"([^"]+)"(.*)')
TYPE_RE = re.compile(r'typeName:\\"(\w+)\\"')

# macros that open their caddy when they read AlecTools_wantsOptions(): right click on their button
WITH_OPTIONS = {"UniversalConverter", "MapConverter", "LightConverter"}

# entries that are one button opening a drop-down list of macros; an item that opens its caddy on a right click opens it here too
MENUS = {
    # an item that is a dict is a submenu, one with no items yet is shown disabled; with "section" its items are listed in place
    # under its title
    "ConvertersMenu": {"title": "Converters", "icon": "CreateTransitionFromTo_32.png", "items": [
        {"title": "Materials", "items": ["UniversalConverter"]},
        {"title": "Maps", "items": ["MapConverter"]},
        {"title": "Lights", "items": ["LightConverter"]},
        {"title": "USD", "items": ["UsdMaterialX"]},
    ]},
    "SettingsMenu": {"title": "Settings", "icon": "Configuration_24.png", "items": [
        {"title": "Alec Tools", "section": True, "items": ["EditToolbar", "OverlaySettings", "IconBrowser"]},
        {"title": "Tools", "section": True, "items": ["DimensionSettings"]},
        {"title": "Max", "section": True, "items": ["MaxSettings"]},
    ]},
}


AREAS = {
    "top": QtCore.Qt.TopToolBarArea,
    "bottom": QtCore.Qt.BottomToolBarArea,
    "left": QtCore.Qt.LeftToolBarArea,
    "right": QtCore.Qt.RightToolBarArea,
}

MACRO_RE = re.compile(r"^macroScript\s+(\w+)(.*?)^\(", re.M | re.S)
FIELD_RE = r'^{}:"([^"]*)"'


# settings

def config_file():
    return AlecTools_caddy.toolbar_config_file()


def default_names():
    return [name for name in DEFAULTS["buttons"] if not is_group(name)]


def menu_macros(items):
    names = []
    for item in items:
        names += menu_macros(item["items"]) if isinstance(item, dict) else [item]
    return names


# a saved toolbar keeps its buttons, but a default added since it was saved ("known" lists the defaults it has seen) comes at the
# end, with the separators it has in the defaults, and one that is no default any more goes, so an update changes a toolbar the user already edited too
def load_config():
    config = json.loads(json.dumps(DEFAULTS))
    converted = False
    if os.path.isfile(config_file()):
        with open(config_file(), encoding="utf-8") as f:
            saved = json.load(f)
        config.update(saved)
        if not any(is_group(n) for key in ("buttons", "right") for n in saved.get(key, [])):
            colors = config.pop("groupColors", {})
            info = macro_info()
            for key in [k for k in ("buttons", "right") if k in saved]:
                config[key] = named_groups(config[key], colors, info)
            converted = True
        if "right" in config:
            config["buttons"] = without_right(config["buttons"], config.pop("right"))
            converted = True
        gone = [n for n in config.get("known", []) if n not in default_names()]
        config["buttons"] = [n for n in config["buttons"] if n not in gone]
        known = config.get("known", config["buttons"])
        new = [name for name in default_names() if name not in known]
        # a menu that is new goes to the start and takes the place of its items, if the saved toolbar has them as buttons of their own
        menus = [n for n in new if n in MENUS]
        for menu in menus:
            config["buttons"] = [n for n in config["buttons"] if n not in menu_macros(MENUS[menu]["items"])]
        if menus:
            config["buttons"] = [dict(DEFAULTS["buttons"][0])] + menus + config["buttons"]
        config["buttons"] += with_groups([n for n in place_new(config["buttons"], new) if n not in MENUS])
    one_center(config["buttons"])
    if converted:
        save_config(config)
    return config


# a toolbar saved with a right end ("right", before groups could be centered): its entries go to the end, and the Timeline
# group, if there is one and no group is centered yet, is centered, so they stay at the right
def without_right(buttons, right):
    buttons = [n for n in buttons if is_group(n) or n not in right] + right
    if not any(is_group(n) and n.get("center") for n in buttons):
        for header in [n for n in buttons if is_group(n) and n["group"] == "Timeline"][:1]:
            header["center"] = True
    return buttons


# only the first centered group stays centered (a new default's group may come centered from the defaults)
def one_center(names):
    centered = [n for n in names if is_group(n) and n.get("center")]
    for header in centered[1:]:
        header["center"] = False


# a toolbar saved before groups had names: each run of buttons between separators becomes a group with the name the toolbar
# showed for it then (the "Group" most of its buttons' "Group - Name" have) and the color it had by that name
def named_groups(names, colors, info):
    out, run = [], []
    for name in names + [SEPARATOR]:
        if name != SEPARATOR:
            run.append(name)
        elif run:
            title = title_of([entry_text(n, info) for n in run])
            out += [group(title, colors.get(title, ""))] + run
            run = []
    return out


# the "Group - Name" text of a toolbar entry: a field's title, a menu's title or a macro's buttonText
def entry_text(name, info):
    if name in MENUS:
        return MENUS[name]["title"]
    return FIELD_TITLES.get(name) or info.get(name, (name, None))[0]


# the "Group" most of these "Group - Name" texts have
def title_of(texts):
    names = [text.split(" - ")[0] for text in texts]
    return max(names, key=names.count)


# puts each new default next to the default before or after it, when the saved toolbar has that one; returns the others
def place_new(buttons, new):
    rest = []
    defaults = DEFAULTS["buttons"]
    for name in [n for n in defaults if n in new and n not in MENUS]:
        i = defaults.index(name)
        before = defaults[i - 1] if i > 0 else None
        after = defaults[i + 1] if i + 1 < len(defaults) else None
        if not is_group(before) and before in buttons:
            buttons.insert(buttons.index(before) + 1, name)
        elif not is_group(after) and after in buttons:
            buttons.insert(buttons.index(after), name)
        else:
            rest.append(name)
    return rest + [n for n in new if n in MENUS]


# names in the defaults' order, each run of them led by a copy of the header of its group there
def with_groups(names):
    out = []
    header = None
    for name in DEFAULTS["buttons"]:
        if is_group(name):
            header = name
        elif name in names:
            out += [dict(header), name] if header else [name]
            header = None
    return out


def save_config(config):
    config["known"] = default_names()
    with open(config_file(), "w", encoding="utf-8") as f:
        json.dump(config, f, indent=2)


# {macro name: (buttonText, iconName or None)} read from the macro files
def macro_info():
    info = {}
    for path in glob.glob(os.path.join(rt.AlecTools_path("macros"), "*.mcr")):
        with open(path, encoding="utf-8") as f:
            for name, header in MACRO_RE.findall(f.read()):
                text = re.search(FIELD_RE.format("buttonText"), header, re.M)
                icon = re.search(FIELD_RE.format("iconName"), header, re.M)
                info[name] = (text.group(1) if text else name, icon.group(1) if icon else None)
    return info


# the macros that open a caddy; the variant tells apart macros of one caddy: the create type (typeName) or the Transform Bar mode
def caddy_macros():
    found = {}
    for path in glob.glob(os.path.join(rt.AlecTools_path("macros"), "*.mcr")):
        with open(path, encoding="utf-8") as f:
            for block in re.split(r"(?m)^(?=macroScript\s)", f.read()):
                name = re.match(r"macroScript\s+(\w+)", block)
                call = CADDY_CALL_RE.search(block)
                if name and call:
                    kind, section, rest = call.groups()
                    typed = TYPE_RE.search(rest)
                    mode = re.findall(r'"([^"]*)"', rest)[-1] if kind == "toggleModeTool" else None
                    found[name.group(1)] = (section, typed.group(1) if typed else mode)
    return found


# dock edge

def saved_area():
    name = rt.getINISetting(rt.AlecTools_iniFile(), SECTION, "area")
    return AREAS.get(name, QtCore.Qt.BottomToolBarArea)


def save_area(bar):
    area = GetQMaxMainWindow().toolBarArea(bar)
    for name, value in AREAS.items():
        if value == area:
            rt.setINISetting(rt.AlecTools_iniFile(), SECTION, "area", name)


# saves the dock edge whenever the toolbar is moved while docked. Keeps nothing on self: Python may drop this
# wrapper while Qt (its parent is the toolbar) keeps the filter, and Python attributes go with the wrapper
class AreaWatcher(QtCore.QObject):
    def eventFilter(self, obj, event):
        if event.type() == QtCore.QEvent.Move and not obj.isFloating():
            save_area(obj)
        # Use Center has no Max event: Max's own flyout or a shortcut may have changed it, so it is read when the mouse comes
        elif event.type() == QtCore.QEvent.Enter:
            refresh_checked(obj)
        return False


# buttons

def add_button(bar, name, info):
    text, icon = info.get(name, (name, None))
    action = bar.addAction(text)
    action.setToolTip(text + ("\nRight click: options" if name in WITH_OPTIONS else ""))
    if icon:
        action.setIcon(QtGui.QIcon(icon))
    action.triggered.connect(lambda checked=False, n=name: run(bar, n))
    action.setData(name)
    action.setCheckable(name in COORD_CENTER or name in CADDY_MACROS)


# the path of a Max icon by its file name: the resource folders are not known, so ":/Icons" is searched
def resource_icon(file_name):
    found = QtCore.QDirIterator(":/Icons", [file_name], QtCore.QDir.Files, QtCore.QDirIterator.Subdirectories)
    return QtGui.QIcon(found.next()) if found.hasNext() else QtGui.QIcon()


def fill_menu(bar, menu, items, info):
    for item in items:
        if isinstance(item, dict) and item.get("section"):
            add_section(menu, item["title"])
            fill_menu(bar, menu, item["items"], info)
            continue
        if isinstance(item, dict):
            sub = QtWidgets.QMenu(item["title"], menu)
            menu.addMenu(sub)
            sub.setEnabled(bool(item["items"]))
            fill_menu(bar, sub, item["items"], info)
            continue
        text, icon = info.get(item, (item, None))
        action = menu.addAction(QtGui.QIcon(icon) if icon else QtGui.QIcon(), text)
        action.triggered.connect(lambda checked=False, n=item: run_with_options(n) if n in WITH_OPTIONS else run(bar, n))


# a title over the items that follow, a line before it when items come above
def add_section(menu, title):
    if menu.actions():
        menu.addSeparator()
    menu.addAction(title).setEnabled(False)


def add_menu(bar, name, info):
    spec = MENUS[name]
    menu = QtWidgets.QMenu(bar)
    fill_menu(bar, menu, spec["items"], info)
    action = bar.addAction(spec["title"])
    action.setMenu(menu)
    action.setToolTip(spec["title"])
    action.setIcon(resource_icon(spec["icon"]))
    action.setData(name)
    bar.widgetForAction(action).setPopupMode(QtWidgets.QToolButton.InstantPopup)


def run(bar, name):
    rt.macros.run(CATEGORY, name)
    refresh_checked(bar)


def run_with_options(name):
    rt.AlecTools_optionsClick = True
    rt.macros.run(CATEGORY, name)


# a triangle in the bottom-right corner of a button that has options, like the flyout mark on Max's own buttons.
# It covers the button, lets the mouse through and follows its size
class OptionsMark(QtWidgets.QWidget):
    def __init__(self, button, size, color):
        super().__init__(button)
        self.size = size
        self.color = QtGui.QColor(color)
        self.setAttribute(QtCore.Qt.WA_TransparentForMouseEvents)
        button.installEventFilter(self)
        self.resize(button.size())

    def eventFilter(self, obj, event):
        if event.type() == QtCore.QEvent.Resize:
            self.resize(obj.size())
        return False

    def paintEvent(self, event):
        corner = self.rect().adjusted(0, 0, -1, -1).bottomRight()
        p = QtGui.QPainter(self)
        p.setRenderHint(QtGui.QPainter.Antialiasing)
        p.setPen(QtGui.QPen(QtGui.QColor("#1e1e1e"), 1))
        p.setBrush(self.color)
        p.drawPolygon(QtGui.QPolygon([corner, corner - QtCore.QPoint(self.size, 0), corner - QtCore.QPoint(0, self.size)]))


# the buttons a right click runs with their options get a corner mark
def add_option_marks(bar, config):
    for action in bar.actions():
        if action.data() in WITH_OPTIONS:
            OptionsMark(bar.widgetForAction(action), config["markSize"], config["markColor"])


def right_click(bar, widget):
    if any(module.reset_fields(widget) for module in FIELD_MODULES):
        return
    for action in bar.actions():
        if action.data() in WITH_OPTIONS and bar.widgetForAction(action) is widget:
            run_with_options(action.data())


# on the toolbar a right click also runs a button that has options with them; anything else does nothing
class ToolbarClicks(AlecToolbarFields.RightClicks):
    def root(self, obj):
        bar = AlecToolbarFields.ancestor(obj, QtWidgets.QToolBar)
        return bar if bar is not None and bar.objectName() == OBJECT_NAME else None

    def click(self, root, obj):
        right_click(root, obj)


# the variant of the open caddy: the Transform Bar's mode, a create tool's type, else None
def open_variant(section):
    if section == "Transform Bar":
        return str(rt.AlecTransformBar_mode).lstrip("#").lower()
    shape = rt.AlecTools_createShape  # set before its caddy shows; left over after, harmless for a caddy without variants
    return str(shape.name) if shape is not None else None


# a macro with a variant is pressed for its own; one without, for any variant no other macro of its caddy claims
def caddy_pressed(name, section, variant):
    own_section, own = CADDY_MACROS[name]
    if own_section != section:
        return False
    if own is not None:
        return own == variant
    return not any(s == section and v is not None and v == variant for s, v in CADDY_MACROS.values())


def refresh_checked(bar):
    center = str(rt.getCoordCenter())
    section = str(rt.AlecTools_caddyOpen)
    variant = open_variant(section)
    for action in bar.actions():
        name = action.data()
        if name in COORD_CENTER:
            action.setChecked(COORD_CENTER[name] == center)
        elif name in CADDY_MACROS:
            action.setChecked(caddy_pressed(name, section, variant))


# what a caddy calls when it opens or closes, and a create type or Transform Bar mode changes
def refresh_buttons():
    bar = GetQMaxMainWindow().findChild(QtWidgets.QToolBar, OBJECT_NAME)
    if bar is not None:
        refresh_checked(bar)


# what tools/setup/toolbarEvents.ms calls when Max reports a change (selection, transform, geometry, units)
def refresh_all():
    window = GetQMaxMainWindow()
    bar = window.findChild(QtWidgets.QToolBar, OBJECT_NAME)
    if bar is not None:
        refresh_checked(bar)
    for module in FIELD_MODULES:
        parent = window if module.OUTSIDE_TOOLBAR else bar
        if parent is not None:
            module.refresh_fields(parent)


# Max's theme draws toolbar separators almost invisible; buttons and separators leave room for the group titles under them
def separator_style(config):
    return ("QToolBar::separator {{ background: {}; width: {w}px; height: {w}px; margin: 4px {m}px {bottom}px {m}px; }}"
            " QToolBar > QToolButton {{ margin-bottom: {t}px; }}"
            # idle buttons let a group's background through; hovered, pressed or checked they keep Max's look
            " QToolBar > QToolButton:!hover:!pressed:!checked {{ background: transparent; }}").format(
        config["separatorColor"], w=config["separatorWidth"], m=config["separatorMargin"], bottom=4 + TITLE_HEIGHT, t=TITLE_HEIGHT)


# group titles: each group's name from its header, under its buttons
TITLE_HEIGHT = AlecToolbarFields.TITLE_HEIGHT  # pixels under the buttons; the buttons, fields and separators leave it free


# the toolbar entries that are fields, not buttons: {name: title}
FIELD_TITLES = {name: spec["title"] for module in FIELD_MODULES for name, spec in module.FIELDS.items()}


# (header, its shown actions) for each group with a shown entry; groups is the [(header, entry names)] build made. The actions
# are looked up on the bar each time: a replaced toolbar still paints once after its actions are deleted
def shown_groups(bar, groups):
    live = {a.data(): a for a in bar.actions() if a.data() and bar.widgetForAction(a).isVisible()}
    found = [(header, [live[n] for n in names if n in live]) for header, names in groups]
    return [(header, actions) for header, actions in found if actions]


# a layer the size of the toolbar that lets the mouse through, over or under the buttons
class BarOverlay(QtWidgets.QWidget):
    on_top = True  # over the buttons, else under them

    def __init__(self, bar):
        super().__init__(bar)
        self.setAttribute(QtCore.Qt.WA_TransparentForMouseEvents)
        bar.installEventFilter(self)

    def eventFilter(self, obj, event):
        if event.type() in (QtCore.QEvent.Resize, QtCore.QEvent.LayoutRequest, QtCore.QEvent.Show):
            self.resize(obj.size())
            if self.on_top:
                self.raise_()
            else:
                self.lower()
            self.update()
        return False


# a group's background color, under its buttons and title: its own (its header's "color") or the one of every group
class GroupBackgrounds(BarOverlay):
    on_top = False

    def __init__(self, bar, config, groups):
        self.groups = groups
        self.default = config["groupBackground"]
        super().__init__(bar)
        self.lower()

    def paintEvent(self, event):
        bar = self.parent()
        p = QtGui.QPainter(self)
        p.setRenderHint(QtGui.QPainter.Antialiasing)
        p.setPen(QtCore.Qt.NoPen)
        for header, actions in shown_groups(bar, self.groups):
            color = header["color"] or self.default
            if not color:
                continue
            area = bar.widgetForAction(actions[0]).geometry().united(bar.widgetForAction(actions[-1]).geometry())
            if bar.orientation() == QtCore.Qt.Horizontal:
                area = QtCore.QRect(area.left() + 1, 0, area.width() - 2, self.height() - 1)
            else:
                area = QtCore.QRect(0, area.top() + 1, self.width() - 1, area.height() - 2)
            p.setBrush(QtGui.QColor(color))
            p.drawRoundedRect(area, 4, 4)


# paints the titles in the room under the buttons
class GroupTitles(BarOverlay):
    # centered: the CenterSpacer, or None when no group is centered
    def __init__(self, bar, groups, centered):
        self.groups = groups
        self.centered = centered
        super().__init__(bar)

    def paintEvent(self, event):
        bar = self.parent()
        if bar.orientation() != QtCore.Qt.Horizontal:
            return
        p = QtGui.QPainter(self)
        font = p.font()
        font.setPixelSize(TITLE_HEIGHT - 2)
        p.setFont(font)
        for header, actions in shown_groups(bar, self.groups):
            first = bar.widgetForAction(actions[0]).geometry()
            last = bar.widgetForAction(actions[-1]).geometry()
            cramped = header.get("center") and self.centered is not None and self.centered.cramped
            text = CRAMPED_TEXT if cramped else header["group"]
            p.setPen(QtGui.QColor("#e06c6c" if cramped else "#9a9a9a"))
            width = max(last.right() - first.left(), p.fontMetrics().horizontalAdvance(text))  # a one-button group's title may run wider
            center = (first.left() + last.right()) // 2
            p.drawText(QtCore.QRect(center - width // 2, self.height() - TITLE_HEIGHT - 1, width, TITLE_HEIGHT), QtCore.Qt.AlignCenter, text)


# the space at the start of a toolbar with a centered group: its length keeps that group in the middle, the other groups packed
# on both sides of it, and the stretch at the end takes what is left. cramped: True while there is too little room for the
# middle (the group then goes as near to it as it can)
class CenterSpacer(QtWidgets.QWidget):
    def __init__(self, bar):
        super().__init__()
        self.names = []  # the centered group's entries, set once they are all added
        self.after = None  # the stretch at the end, added last
        self.cramped = False
        self.setFixedSize(0, 0)
        bar.installEventFilter(self)

    def eventFilter(self, obj, event):
        if event.type() in (QtCore.QEvent.Resize, QtCore.QEvent.LayoutRequest, QtCore.QEvent.Show):
            self.place(obj)
        return False

    def place(self, bar):
        widgets = [bar.widgetForAction(a) for a in bar.actions() if a.data() in self.names]
        widgets = [w for w in widgets if w.isVisible()]
        if not widgets or self.after is None:
            return
        horizontal = bar.orientation() == QtCore.Qt.Horizontal
        if horizontal:
            start, end, length = widgets[0].geometry().left(), widgets[-1].geometry().right(), self.width()
            free, middle = length + self.after.width(), bar.width() // 2
        else:
            start, end, length = widgets[0].geometry().top(), widgets[-1].geometry().bottom(), self.height()
            free, middle = length + self.after.height(), bar.height() // 2
        wanted = length + middle - (start + end) // 2
        fit = max(0, min(wanted, free))
        self.cramped = abs(fit - wanted) > 1
        if fit != length:
            self.setFixedSize(fit, 0) if horizontal else self.setFixedSize(0, fit)


def add_stretch(bar):
    widget = QtWidgets.QWidget()
    widget.setSizePolicy(QtWidgets.QSizePolicy.Expanding, QtWidgets.QSizePolicy.Expanding)
    bar.addWidget(widget)
    return widget


def build(window, config):
    bar = QtWidgets.QToolBar("Alec Tools", window)
    bar.setObjectName(OBJECT_NAME)
    size = window.style().pixelMetric(QtWidgets.QStyle.PM_ToolBarIconSize)  # the size Max's own toolbars use
    bar.setIconSize(QtCore.QSize(size, size))
    bar.setToolButtonStyle(QtCore.Qt.ToolButtonFollowStyle)
    bar.setStyleSheet(separator_style(config))
    info = macro_info()
    CADDY_MACROS.clear()
    CADDY_MACROS.update(caddy_macros())
    names = [n for n in config["buttons"] if not is_group(n)]
    for module in FIELD_MODULES:
        if any(name in module.FIELDS for name in names):
            rt.fileIn(rt.AlecTools_path(module.SCRIPT))
    groups = []  # [(header, its entries' names)]
    spacer = None  # with a centered group: the CenterSpacer at the start, the other groups packed around that group
    if any(is_group(n) and n.get("center") for n in config["buttons"]):
        spacer = CenterSpacer(bar)
        bar.addWidget(spacer)
    for name in config["buttons"]:
        if not is_group(name):
            add_entry(bar, name, config, info)
            if groups:
                groups[-1][1].append(name)
            continue
        # a separator between groups, none at the start
        if bar.actions() and bar.actions()[-1].data():
            bar.addSeparator()
        groups.append((name, []))
    if spacer is not None:
        spacer.names = next(entries for header, entries in groups if header.get("center"))
        spacer.after = add_stretch(bar)
    # a macro without an icon shows its text
    for action in bar.actions():
        if action.icon().isNull() and action.data() and action.data() not in FIELD_TITLES:
            bar.widgetForAction(action).setToolButtonStyle(QtCore.Qt.ToolButtonTextOnly)
    add_option_marks(bar, config)
    GroupBackgrounds(bar, config, groups)
    GroupTitles(bar, groups, spacer)
    # on the toolbar's own widgets only: a filter on the whole application runs Python for every event in Max
    clicks = ToolbarClicks(bar)
    for widget in [bar] + bar.findChildren(QtWidgets.QWidget):
        widget.installEventFilter(clicks)
    refresh_checked(bar)
    return bar


# one toolbar entry that is not a group header: a field, a menu or a macro's button
def add_entry(bar, name, config, info):
    module = next((m for m in FIELD_MODULES if name in m.FIELDS), None)
    if module is not None:
        bar.addWidget(module.make(name, config)).setData(name)
    elif name in MENUS:
        add_menu(bar, name, info)
    elif name in info:
        add_button(bar, name, info)


def create(config=None):
    window = GetQMaxMainWindow()
    old = window.findChild(QtWidgets.QToolBar, OBJECT_NAME)
    area = window.toolBarArea(old) if old else QtCore.Qt.NoToolBarArea
    if area == QtCore.Qt.NoToolBarArea:  # none yet, or one a failed build left undocked
        area = saved_area()
    if old:
        window.removeToolBar(old)
        old.setParent(None)
        old.deleteLater()
    bar = build(window, config or load_config())
    window.addToolBar(area, bar)
    bar.installEventFilter(AreaWatcher(bar))
    bar.show()
    rt.fileIn(rt.AlecTools_path("tools/setup/toolbarEvents.ms"))
    rt.AlecToolbar_watch()

