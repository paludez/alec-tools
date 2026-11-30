"""SME Wire for the Slate Material Editor, the mouse and menu side of tools/material/smeWire.ms.
The node under the mouse: the editor has no call for it, but a left click posted to the graph window (the real mouse does not move) makes
the editor select it. Its inputs are then offered in a menu at the mouse.
The wire: started from the output socket of the selected node, so that it follows the mouse and the next click drops it, as if the left
button were held down on the socket.
The editor has no call that starts a connection, so the real mouse does it: the cursor goes to the socket, the left button goes down
(mouse_event), the cursor goes back where it was. Windows keeps the button down until the user's own click ends it: the wire is dropped on
the socket under the cursor at the release. Esc or a right click drops it on its own node instead (nothing is connected).
The socket is found on the screen: the view has no readable pan or zoom, but the selected node is drawn with a white border. Its right
edge is a vertical white line with the node on its left; the output sockets are the tabs that stick out of it, and the top one is used
(a map with several outputs has one tab for each, an OSL map has its tab at the bottom). Only that edge and the tab have to be in the
window, so the view is never moved.
"""

import ctypes
import ctypes.wintypes as wt
import re
import time

from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

import AlecTools_caddy
import smeCursor

user32 = ctypes.windll.user32
user32.WindowFromPoint.argtypes = [wt.POINT]
user32.WindowFromPoint.restype = wt.HWND

# the selected node is outlined by a thin, anti-aliased white line: a pixel is part of it from 0x64 on (each channel) with the channels
# this close together (the header of a material is blue and bright too), and the outline's right edge is a vertical run of at least
# MIN_RUN such pixels, at most THIN pixels wide (a preview is a block)
BRIGHT = 0x64
NEUTRAL = 24
MIN_RUN = 20
THIN = 8
# anything brighter than this is not the view's background (about 55): a node's body is 83, a socket tab about as much
BACKGROUND = 62
# the sides of the edge are read this many pixels away from the line. On this part of its rows the node is on the left and nothing
# bright on the right; on this part the left is brighter than the right by STEP (never so for a letter or a left edge)
GAP = 3
SIDE_PART = 0.7
STEP_PART = 0.15
STEP = 12
# an output socket is a tab on the right edge, about 16 view units tall and 10 wide. It is looked for in the columns this many pixels
# right of the edge; a tab is one whose height fits the column (between these many times its distance from the edge), and the press
# goes this part of the tab's height right of the edge
TAB_COLUMNS = (2, 3, 4, 6, 8, 12, 16, 24, 32)
TAB_HEIGHT = (1.8, 8.4)
TAB_PRESS = 0.33
# the wire is dropped this many pixels inside the node to cancel it
INSIDE = 20
# the posted left click, and how long (seconds) the editor gets to select the node under it
WM_LBUTTONDOWN = 0x0201
WM_LBUTTONUP = 0x0202
MK_LBUTTON = 0x0001
CLICK_WAIT = 0.1
# SendInput flags: an absolute move over the whole desktop, left button down / up
MOVE_ABSOLUTE = 0x8001 | 0x4000
LEFT_DOWN = 0x0002
LEFT_UP = 0x0004
# the virtual keys: the left button and the ones that cancel
SM_VIRTUAL = (76, 77, 78, 79)
VK_LBUTTON = 0x01
VK_RBUTTON = 0x02
VK_ESCAPE = 0x1B
# the watch timer's tick (ms) and how long a wire may stay open (seconds)
TICK_MS = 20
LIMIT = 120.0

# one bright pixel
IS_BRIGHT = bytes(1 if value >= BRIGHT else 0 for value in range(256))
# a column of the bright pixels' mask: MIN_RUN or more, one under the other
RUN = re.compile(rb"\x01{%d,}" % MIN_RUN)

_watch = None
_menu = None


# a left click on the graph where the mouse is, posted to its window: the editor selects the node there, or nothing on an empty spot.
# False when the mouse is not over the graph (or another window covers it there), then nothing is clicked
def click_under_mouse():
    dock = smeCursor.sme_dock()
    hwnd = smeCursor.graph_window(dock) if dock else None
    here = QtGui.QCursor.pos()
    point = smeCursor.client_point(hwnd, here) if hwnd else None
    if point is None or user32.WindowFromPoint(smeCursor.native_point(here)) != hwnd:
        return False
    position = (point[1] << 16) | (point[0] & 0xFFFF)
    user32.PostMessageW(hwnd, WM_LBUTTONDOWN, MK_LBUTTON, position)
    user32.PostMessageW(hwnd, WM_LBUTTONUP, 0, position)
    end = time.monotonic() + CLICK_WAIT
    while time.monotonic() < end:
        QtWidgets.QApplication.processEvents()
        time.sleep(0.01)
    return True


# a menu at the mouse with the target's inputs (names; used is true for each one that holds something, shown ticked): the chosen one
# gets the source, by AlecSmeWire_connect of tools/material/smeWire.ms
def offer(source, target, names, used):
    global _menu
    _menu = QtWidgets.QMenu()
    for index, name in enumerate(names):
        action = _menu.addAction(str(name).strip() or "Input %d" % (index + 1))
        action.setCheckable(True)
        action.setChecked(bool(used[index]))
        action.triggered.connect(lambda _=False, slot=index + 1: rt.AlecSmeWire_connect(source, target, slot))
    _menu.popup(QtGui.QCursor.pos())


# the graph's image in native pixels, and the window rectangle on the screen
def grab_graph(hwnd):
    rect = wt.RECT()
    user32.GetWindowRect(hwnd, ctypes.byref(rect))
    screen = QtGui.QGuiApplication.primaryScreen()
    ratio = screen.devicePixelRatio()
    pixmap = screen.grabWindow(0, int(rect.left / ratio), int(rect.top / ratio), int((rect.right - rect.left) / ratio), int((rect.bottom - rect.top) / ratio))
    return pixmap.toImage().convertToFormat(QtGui.QImage.Format_RGB32), rect


# the pixels of an image: its bytes (blue, green, red, alpha) and one byte per pixel that is 1 where all three channels are bright
class Pixels:
    def __init__(self, image):
        self.width, self.height = image.width(), image.height()
        self.data = bytes(image.constBits())
        self.stride = image.bytesPerLine()
        rows = b"".join(self.data[y * self.stride:y * self.stride + self.width * 4] for y in range(self.height))
        planes = [int.from_bytes(rows[channel::4].translate(IS_BRIGHT), "big") for channel in range(3)]
        self.mask = (planes[0] & planes[1] & planes[2]).to_bytes(self.width * self.height, "big")

    def color(self, x, y):
        return self.data[y * self.stride + x * 4:y * self.stride + x * 4 + 3]

    def bright(self, x, y):
        return self.mask[y * self.width + x] == 1

    # bright with the channels close together: the white of the outline, not the blue of a header
    def white(self, x, y):
        color = self.color(x, y)
        return self.bright(x, y) and max(color) - min(color) <= NEUTRAL


# the columns (first, last) of the white line through the pixel, None when it is wider than a line
def line_span(pixels, x, y):
    first = last = x
    while first > 0 and x - first <= THIN and pixels.white(first - 1, y):
        first -= 1
    while last < pixels.width - 1 and last - x <= THIN and pixels.white(last + 1, y):
        last += 1
    return (first, last) if last - first < THIN else None


# true when the line in the columns first..last is the right edge of an outline between the rows top and bottom
def is_right_edge(pixels, first, last, top, bottom):
    inside, outside = first - GAP, last + GAP
    if inside < 0 or outside >= pixels.width:
        return False
    sided = stepped = 0
    for y in range(top, bottom + 1):
        if max(pixels.color(inside, y)) > BACKGROUND and not pixels.bright(outside, y):
            sided += 1
            if max(pixels.color(inside, y)) - max(pixels.color(outside, y)) >= STEP:
                stepped += 1
    rows = bottom - top + 1
    return sided >= SIDE_PART * rows and stepped >= STEP_PART * rows


# the right edges of the outlines of the image, as {column of the line's right side: (top, bottom)}
def right_edges(pixels):
    edges = {}
    for x in range(pixels.width):
        for found in RUN.finditer(pixels.mask[x::pixels.width]):
            top, bottom = found.start(), found.end() - 1
            middle = (top + bottom) // 2
            span = line_span(pixels, x, middle) if pixels.white(x, middle) else None
            if span and is_right_edge(pixels, span[0], span[1], top, bottom):
                old = edges.get(span[1], (top, bottom))
                edges[span[1]] = (min(top, old[0]), max(bottom, old[1]))
    return edges


# the socket tabs on the edge whose line ends in the column right, as (x, y) of where to press each, from the top down
def socket_tabs(pixels, right, top, bottom):
    for column in TAB_COLUMNS:
        x = right + column
        if x >= pixels.width:
            return []
        tabs = []
        start = None
        for y in range(top, bottom + 2):
            lit = y <= bottom and max(pixels.color(x, y)) > BACKGROUND
            if lit and start is None:
                start = y
            elif not lit and start is not None:
                if TAB_HEIGHT[0] * column <= y - start <= TAB_HEIGHT[1] * column:
                    tabs.append((int(right + TAB_PRESS * (y - start)) + 1, (start + y - 1) / 2))
                start = None
        if tabs:
            return tabs
    return []


# ((x, y) of the top output socket, (x, y) of a point on its node), in window pixels, of the outlined node whose right edge is furthest
# right. None when no such edge is in the image or it shows no output socket
def find_socket(image):
    pixels = Pixels(image)
    edges = right_edges(pixels)
    if not edges:
        return None
    right = max(edges)
    top, bottom = edges[right]
    tabs = socket_tabs(pixels, right, top, bottom)
    return (tabs[0], (max(0, right - INSIDE), (top + bottom) / 2)) if tabs else None


class MouseInput(ctypes.Structure):
    _fields_ = [("dx", wt.LONG), ("dy", wt.LONG), ("data", wt.DWORD), ("flags", wt.DWORD), ("time", wt.DWORD), ("extra", ctypes.c_size_t)]


class Input(ctypes.Structure):
    _fields_ = [("type", wt.DWORD), ("mouse", MouseInput)]


# the cursor goes to the screen point and the button goes down or up, sent as one batch: a hand that keeps moving the real mouse cannot
# slip in between and put the press beside the socket
def move_and_press(point, button):
    left, top, width, height = (user32.GetSystemMetrics(i) for i in SM_VIRTUAL)
    x = int((point[0] - left) * 65536 / width) + 1
    y = int((point[1] - top) * 65536 / height) + 1
    events = (Input * 2)(Input(0, MouseInput(x, y, 0, MOVE_ABSOLUTE, 0, 0)), Input(0, MouseInput(0, 0, 0, button, 0, 0)))
    user32.SendInput(2, events, ctypes.sizeof(Input))


def cursor_pos():
    point = wt.POINT()
    user32.GetCursorPos(ctypes.byref(point))
    return point.x, point.y


# while the wire is held: the user's release drops it (the button is up again), Esc or a right click drops it on its own node
class Watch:
    def __init__(self, own_node):
        self.own_node = own_node
        self.started = time.monotonic()
        self.timer = QtCore.QTimer()
        self.timer.setInterval(TICK_MS)
        self.timer.timeout.connect(self.tick)
        self.timer.start()

    def tick(self):
        if not AlecTools_caddy.button_down(VK_LBUTTON):
            self.timer.stop()
        elif AlecTools_caddy.button_down(VK_ESCAPE) or AlecTools_caddy.button_down(VK_RBUTTON) or time.monotonic() - self.started > LIMIT:
            self.timer.stop()
            here = cursor_pos()
            move_and_press(self.own_node, LEFT_UP)
            QtWidgets.QApplication.processEvents()
            user32.SetCursorPos(*here)


# True when the wire was started from the selected node of the active view
def start():
    global _watch
    dock = smeCursor.sme_dock()
    hwnd = smeCursor.graph_window(dock) if dock else None
    if hwnd is None:
        return False
    image, rect = grab_graph(hwnd)
    found = find_socket(image)
    if found is None:
        return False
    socket, own_node = found
    back = cursor_pos()
    move_and_press((rect.left + int(socket[0]), rect.top + int(socket[1])), LEFT_DOWN)
    QtWidgets.QApplication.processEvents()
    time.sleep(0.05)
    user32.SetCursorPos(*back)
    _watch = Watch((rect.left + int(own_node[0]), rect.top + int(own_node[1])))
    return True
