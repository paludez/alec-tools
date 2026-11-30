"""Move to Layer: a popup at the cursor with the layer tree, like Blender's M. A fast side tool, not a layer manager.

Left click on a layer (or Enter) moves the selection there and closes; with nothing selected it makes the layer current.
Left click on the eye hides or shows the layer, right click makes the layer current; the popup stays open.
+ New Layer / + New Sublayer open a name box in the tree: Enter creates the layer, Esc drops the box.
A click on a column head sorts by it, a second click reverses the order.
A click outside, Esc or the macro again closes the popup.
The scene changes go through tools/scene/moveToLayer.ms, loaded by the macro before this file.
"""

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets
from qtmax import GetQMaxMainWindow

import AlecTools_caddy

COL_HIDE, COL_NAME, COL_MARK = range(3)
VISIBLE_ICON, HIDDEN_ICON = ":/Icons/StateSets/Visible_24.png", ":/Icons/StateSets/hidden_24.png"
MARK = "●"
WIDTH, MAX_HEIGHT = 340, 520
# the popup's height without the tree's rows: the two button rows, the column heads and the margins
CHROME_HEIGHT = 126
# what is kept for the scene (lib/settings.ms): the collapsed layers, one name per line, and the sort as "column,descending,names descending"
COLLAPSED_SECTION, SORT_SECTION = "Move to Layer collapsed", "Move to Layer sort"
COLORS = AlecTools_caddy.COLORS
# the caddies' look (lib/AlecTools_caddy.py), and the layer tree in the same colors
STYLE = AlecTools_caddy.STYLE + """
QTreeWidget {{ background: {chip}; alternate-background-color: {panel}; color: {muted}; border: none; border-radius: 3px; outline: none; }}
QTreeWidget::item {{ padding: 1px 0px; }}
QTreeWidget::item:hover {{ background: {chip_hover}; }}
QTreeWidget::item:selected {{ background: {accent}; }}
QHeaderView::section {{ background: {title_band}; color: {muted}; border: none; padding: 2px 4px; }}
""".format(**COLORS)
BAD_NAME_STYLE = "QLineEdit {{ color: {error}; }}".format(**COLORS)


def layer_name(layer):
    return str(layer.name)


def child_layers(layer):
    return [layer.getChild(i) for i in range(1, layer.getNumChildren() + 1)]


def top_layers():
    layers = [rt.LayerManager.getLayer(i) for i in range(rt.LayerManager.count)]
    return [l for l in layers if l.getParent() is None]


def color_icon(c):
    pix = QtGui.QPixmap(12, 12)
    pix.fill(QtGui.QColor(int(c.r), int(c.g), int(c.b)))
    return QtGui.QIcon(pix)


def small_button(text, tip, action):
    button = QtWidgets.QPushButton(text)
    button.setToolTip(tip)
    # the keyboard stays on the tree or on the name box
    button.setFocusPolicy(QtCore.Qt.NoFocus)
    button.clicked.connect(action)
    return button


def button_row(*buttons):
    row = QtWidgets.QHBoxLayout()
    row.setSpacing(4)
    for button in buttons:
        row.addWidget(button)
    return row


# the box a new layer's name is typed in, shown in the tree where the layer will be.
# done(box, accepted) is sent queued: what answers it removes the box, which must not happen inside the box's own event
class NameBox(QtWidgets.QLineEdit):
    done = QtCore.Signal(object, bool)

    def __init__(self):
        super().__init__()
        self.textEdited.connect(lambda: self.setStyleSheet(""))

    def mark_bad(self):
        self.setStyleSheet(BAD_NAME_STYLE)

    # Esc is taken here, so it drops the box and not the popup
    def keyPressEvent(self, event):
        key = event.key()
        if key == QtCore.Qt.Key_Escape:
            self.done.emit(self, False)
        elif key in (QtCore.Qt.Key_Return, QtCore.Qt.Key_Enter):
            self.done.emit(self, True)
        else:
            super().keyPressEvent(event)

    def focusOutEvent(self, event):
        super().focusOutEvent(event)
        self.done.emit(self, False)


class MoveToLayerPopup(QtWidgets.QFrame):
    # what AlecTools_caddy.ToggleKey reads of a caddy
    section = "Move to Layer"
    OWN_KEYS = ""

    def __init__(self, parent):
        super().__init__(parent, QtCore.Qt.Popup)
        # drawn as a caddy; AlecTools_closeCaddy closes it too
        self.setObjectName(AlecTools_caddy.OBJECT_NAME)
        self.setStyleSheet(STYLE)
        self.setAttribute(QtCore.Qt.WA_DeleteOnClose)
        # the click that closes it (on its toolbar button, say) does nothing else, so the button does not open it again
        self.setAttribute(QtCore.Qt.WA_NoMouseReplay)
        self.layers = []
        self.selection_layers = {layer_name(n.layer) for n in rt.selection}
        # the name box while a new layer is named: (its tree item, the box, the parent layer or None)
        self.naming = None
        # the macro's shortcut closes the popup; None while the name box must not get it (see watch_shortcut)
        self.toggle_key = None
        # the popup made the active window, so the keys typed go to the name box. From a timer:
        # it happens in Max's own event loop, after the code that opened the popup has returned
        self.activate_timer = QtCore.QTimer(self, singleShot=True, interval=0)
        self.activate_timer.timeout.connect(self.activateWindow)
        # the column sorted by and its direction; the names keep their own direction under the other columns
        column, descending, name_descending = str(rt.AlecTools_recallSettings(SORT_SECTION, "%d,0,0" % COL_NAME)).split(",")
        self.sort_column, self.descending, self.name_descending = int(column), descending == "1", name_descending == "1"

        self.tree = QtWidgets.QTreeWidget(columnCount=3)
        self.tree.setHeaderLabels(["", "Layer", MARK])
        self.tree.headerItem().setIcon(COL_HIDE, QtGui.QIcon(VISIBLE_ICON))
        self.tree.headerItem().setToolTip(COL_MARK, "Layers that hold selected objects")
        self.tree.setTreePosition(COL_NAME)
        self.tree.setIndentation(16)
        self.tree.setAlternatingRowColors(True)
        self.tree.itemClicked.connect(self.item_clicked)
        self.tree.installEventFilter(self)
        self.tree.viewport().installEventFilter(self)
        header = self.tree.header()
        header.setStretchLastSection(False)
        header.setSectionResizeMode(COL_HIDE, QtWidgets.QHeaderView.ResizeToContents)
        header.setSectionResizeMode(COL_NAME, QtWidgets.QHeaderView.Stretch)
        header.setSectionResizeMode(COL_MARK, QtWidgets.QHeaderView.ResizeToContents)
        header.setSectionsClickable(True)
        header.setSortIndicatorShown(True)
        header.setSortIndicator(self.sort_column, QtCore.Qt.DescendingOrder if self.descending else QtCore.Qt.AscendingOrder)
        header.sortIndicatorChanged.connect(self.sort_changed)

        layout = QtWidgets.QVBoxLayout(self)
        layout.setContentsMargins(4, 4, 4, 4)
        layout.setSpacing(4)
        layout.addLayout(button_row(
            small_button("+ New Layer", "A new layer at the top level", lambda: self.start_naming(None)),
            small_button("+ New Sublayer", "A new layer under the current layer", lambda: self.start_naming(rt.LayerManager.current))))
        layout.addLayout(button_row(
            small_button("Collapse All", "Collapse all layers", self.tree.collapseAll),
            small_button("Expand All", "Expand all layers", self.tree.expandAll)))
        layout.addLayout(button_row(
            small_button("Collapse Current", "Collapse the current layer (its parent when it has no sublayers)", self.collapse_current),
            small_button("Expand Current", "Expand the current layer and all its sublayers", self.expand_current)))
        layout.addWidget(self.tree)

        self.fill_tree(set(str(rt.AlecTools_recallSettings(COLLAPSED_SECTION, "")).split("\n")))
        self.show_layer(layer_name(rt.LayerManager.current))

    # --- the tree

    def sorted_layers(self, layers):
        by_name = sorted(layers, key=lambda l: layer_name(l).lower(), reverse=self.name_descending)
        if self.sort_column == COL_NAME:
            return by_name
        if self.sort_column == COL_HIDE:
            return sorted(by_name, key=lambda l: bool(l.isHidden) != self.descending)
        return sorted(by_name, key=lambda l: (layer_name(l) not in self.selection_layers) != self.descending)

    # collapsed: the names of the layers shown collapsed
    def fill_tree(self, collapsed):
        self.tree.clear()
        self.layers = []
        self.naming = None
        for layer in self.sorted_layers(top_layers()):
            self.add_item(self.tree.invisibleRootItem(), layer)
        for item in self.layer_items():
            item.setExpanded(item.text(COL_NAME) not in collapsed)

    def add_item(self, parent_item, layer):
        item = QtWidgets.QTreeWidgetItem(parent_item)
        item.setData(COL_NAME, QtCore.Qt.UserRole, len(self.layers))
        self.layers.append(layer)
        item.setText(COL_NAME, layer_name(layer))
        item.setIcon(COL_NAME, color_icon(layer.wireColor))
        item.setText(COL_MARK, MARK if layer_name(layer) in self.selection_layers else "")
        item.setForeground(COL_MARK, QtGui.QColor(COLORS["accent"]))
        self.update_item(item)
        for child in self.sorted_layers(child_layers(layer)):
            self.add_item(item, child)

    # every item but the name box's
    def layer_items(self):
        it = QtWidgets.QTreeWidgetItemIterator(self.tree)
        while it.value():
            if it.value().data(COL_NAME, QtCore.Qt.UserRole) is not None:
                yield it.value()
            it += 1

    # the layer of an item, None for the name box's
    def layer_of(self, item):
        index = item.data(COL_NAME, QtCore.Qt.UserRole)
        return None if index is None else self.layers[index]

    def item_named(self, name):
        return next((item for item in self.layer_items() if item.text(COL_NAME).lower() == name.lower()), None)

    def current_item(self):
        return self.item_named(layer_name(rt.LayerManager.current))

    def collapsed_names(self):
        return {item.text(COL_NAME) for item in self.layer_items() if item.childCount() and not item.isExpanded()}

    # the eye, and the name: bold white for the current layer, dark for a hidden one
    def update_item(self, item):
        layer = self.layer_of(item)
        item.setIcon(COL_HIDE, QtGui.QIcon(HIDDEN_ICON if layer.isHidden else VISIBLE_ICON))
        font = item.font(COL_NAME)
        font.setBold(bool(layer.current))
        item.setFont(COL_NAME, font)
        color = "value" if layer.current else "disabled" if layer.isHidden else "muted"
        item.setForeground(COL_NAME, QtGui.QColor(COLORS[color]))

    def update_items(self):
        for item in self.layer_items():
            self.update_item(item)

    # the layer's item made visible (its parents expanded), highlighted and scrolled to
    def show_layer(self, name):
        item = self.item_named(name)
        if item is None:
            return
        parent = item.parent()
        while parent:
            parent.setExpanded(True)
            parent = parent.parent()
        self.tree.setCurrentItem(item)
        self.tree.scrollToItem(item)

    def sort_changed(self, column, order):
        self.sort_column, self.descending = column, order == QtCore.Qt.DescendingOrder
        if column == COL_NAME:
            self.name_descending = self.descending
        self.fill_tree(self.collapsed_names())

    def collapse_current(self):
        item = self.current_item()
        if item and not item.childCount():
            item = item.parent()
        if item:
            item.setExpanded(False)

    def expand_current(self):
        item = self.current_item()
        if item is None:
            return
        self.show_layer(item.text(COL_NAME))
        stack = [item]
        while stack:
            branch = stack.pop()
            branch.setExpanded(True)
            stack += [branch.child(i) for i in range(branch.childCount())]

    # --- clicks and keys

    def item_clicked(self, item, col):
        layer = self.layer_of(item)
        if layer is None:
            return
        if col == COL_HIDE:
            rt.AlecMoveToLayer_toggleHidden(layer)
            self.update_items()
            rt.redrawViews()
        else:
            self.pick(layer)

    def right_clicked(self, pos):
        item = self.tree.itemAt(pos)
        layer = self.layer_of(item) if item else None
        if layer is not None:
            rt.AlecMoveToLayer_makeCurrent(layer)
            self.update_items()

    def pick(self, layer):
        self.close()
        if rt.selection.count == 0:
            rt.AlecMoveToLayer_makeCurrent(layer)
            rt.displayTempPrompt("Move to Layer: current layer set to " + layer_name(layer), 3000)
        else:
            count = rt.AlecMoveToLayer_move(rt.selection, layer)
            rt.displayTempPrompt("Move to Layer: %d objects moved to %s" % (count, layer_name(layer)), 3000)
        rt.redrawViews()

    # Enter on the tree is a left click on the highlighted layer; a right button pressed on a row is taken here
    # (a popup's tree gets no context menu request)
    def eventFilter(self, obj, event):
        if obj is self.tree.viewport() and event.type() == QtCore.QEvent.MouseButtonPress and event.button() == QtCore.Qt.RightButton:
            self.right_clicked(event.position().toPoint())
            return True
        if obj is self.tree and event.type() == QtCore.QEvent.KeyPress and event.key() in (QtCore.Qt.Key_Return, QtCore.Qt.Key_Enter):
            item = self.tree.currentItem()
            layer = self.layer_of(item) if item else None
            if layer is not None:
                self.pick(layer)
            return True
        return super().eventFilter(obj, event)

    # --- a new layer

    # the name box as the first row under the parent layer (at the top of the tree for parent_layer None):
    # the sorted place is known only once the name is typed
    def start_naming(self, parent_layer):
        self.end_naming()
        parent_item = self.tree.invisibleRootItem() if parent_layer is None else self.item_named(layer_name(parent_layer))
        item = QtWidgets.QTreeWidgetItem()
        parent_item.insertChild(0, item)
        parent_item.setExpanded(True)
        box = NameBox()
        box.done.connect(self.name_done, QtCore.Qt.QueuedConnection)
        if self.toggle_key:
            box.installEventFilter(self.toggle_key)
        self.tree.setItemWidget(item, COL_NAME, box)
        self.naming = (item, box, parent_layer)
        self.tree.scrollToItem(item)
        self.activate_timer.start()
        box.setFocus()

    # the tree is filled again, not the box's row removed: removing a row after the tree was cleared
    # with a box in it throws in Max 2027 until Qt has handled its events
    def end_naming(self):
        if self.naming:
            highlighted = self.tree.currentItem()
            name = highlighted.text(COL_NAME) if highlighted else ""
            self.fill_tree(self.collapsed_names())
            self.show_layer(name)
            self.tree.setFocus()

    # an empty or taken name creates nothing and leaves the box open, in red
    def name_done(self, box, accepted):
        if not self.naming or box is not self.naming[1]:
            return
        if not accepted:
            self.end_naming()
            return
        layer = rt.AlecMoveToLayer_create(box.text().strip(), self.naming[2])
        if layer is None:
            box.mark_bad()
            return
        self.fill_tree(self.collapsed_names())
        self.show_layer(layer_name(layer))
        self.tree.setFocus()

    # --- opening and closing

    # the popup holds the keyboard, so the macro's shortcut never reaches Max: the same keys pressed on it close it (lib ToggleKey).
    # A plain letter or digit is not taken from the name box: there it is typed
    def cancel(self):
        self.close()

    def watch_shortcut(self):
        toggle_key = AlecTools_caddy.ToggleKey(self)
        keys, modifiers = toggle_key.own[0]
        if not keys:
            return
        for widget in [self] + self.findChildren(QtWidgets.QWidget):
            widget.installEventFilter(toggle_key)
        typed = modifiers & ~QtCore.Qt.ShiftModifier == QtCore.Qt.NoModifier and any(0x30 <= vk <= 0x5A for vk in keys)
        if not typed:
            self.toggle_key = toggle_key

    # the layers not inside a collapsed one
    def visible_rows(self):
        def shown(item):
            parent = item.parent()
            return parent is None or (parent.isExpanded() and shown(parent))
        return sum(1 for item in self.layer_items() if shown(item))

    def show_at_cursor(self):
        self.watch_shortcut()
        # one row more than the layers shown, for the name box
        height = min(MAX_HEIGHT, CHROME_HEIGHT + (self.visible_rows() + 1) * self.tree.sizeHintForRow(0))
        self.resize(WIDTH, height)
        pos = QtGui.QCursor.pos()
        # no screen under the cursor (between monitors): the main one
        screen = QtGui.QGuiApplication.screenAt(pos) or QtGui.QGuiApplication.primaryScreen()
        area = screen.availableGeometry()
        x = max(area.left(), min(pos.x() - 20, area.right() - WIDTH))
        y = max(area.top(), min(pos.y() - 20, area.bottom() - height))
        self.move(x, y)
        self.show()
        self.activate_timer.start()
        self.tree.setFocus()

    def closeEvent(self, event):
        rt.AlecTools_rememberSettings(COLLAPSED_SECTION, "\n".join(sorted(self.collapsed_names())))
        rt.AlecTools_rememberSettings(SORT_SECTION, "%d,%d,%d" % (self.sort_column, self.descending, self.name_descending))
        super().closeEvent(event)


popup = MoveToLayerPopup(GetQMaxMainWindow())
popup.show_at_cursor()
