-- SME Wire: the screen search for the output socket, on drawn images (no editor needed). The wire itself needs the real mouse over a
-- visible editor and is a hand check, and so is the node under the mouse. The inputs, the connecting and the menu are run in a view.

fileIn (AlecTools_path "tools/material/smeWire.ms")

global SW_failed = #()
global SW_result = undefined

fn SW_check label ok =
(
	if ok then format "PASS %\n" label
	else (format "FAIL %\n" label; append SW_failed label)
)

python.Execute "
import importlib, smeWire
from pymxs import runtime as rt
importlib.reload(smeWire)
from PySide6 import QtGui


# a 500 x 400 view: nodes are (left, top, right, bottom), a grey body with a white outline when selected is true; tabs are socket tabs
# (left, top, width, height); blocks are filled (left, top, right, bottom, red, green, blue), drawn over the nodes
def sw_image(nodes, tabs, blocks, selected, faint):
    image = QtGui.QImage(500, 400, QtGui.QImage.Format_RGB32)
    image.fill(QtGui.QColor(55, 55, 55))
    painter = QtGui.QPainter(image)
    for left, top, right, bottom in nodes:
        painter.fillRect(left, top, right - left + 1, bottom - top + 1, QtGui.QColor(83, 83, 83))
    for left, top, right, bottom, red, green, blue in blocks:
        painter.fillRect(left, top, right - left + 1, bottom - top + 1, QtGui.QColor(red, green, blue))
    if selected:
        painter.setPen(QtGui.QColor(152, 152, 152) if faint else QtGui.QColor(240, 240, 240))
        for left, top, right, bottom in nodes:
            painter.drawRect(left, top, right - left, bottom - top)
    for left, top, width, height in tabs:
        painter.fillRect(left, top, width, height, QtGui.QColor(75, 75, 75))
    painter.end()
    return image


# the socket found on a drawn image (a list of x, y, or None) goes to the MAXScript global SW_result
def sw_socket(nodes, tabs, blocks=(), selected=True, faint=False):
    found = smeWire.find_socket(sw_image(nodes, tabs, blocks, selected, faint))
    rt.SW_result = None if found is None else [found[0][0], found[0][1]]
"

fn SW_socket call =
(
	SW_result = undefined
	python.Execute call
	SW_result
)

fn SW_at found x y = found != undefined and abs (found[1] - x) < 3 and abs (found[2] - y) < 3

-- the inputs of a node, connecting into one, and the menu that offers them
fn SW_connections =
(
	if not sme.isOpen() do sme.Open()
	local index = sme.CreateView "SW_test"
	local view = sme.GetView index
	local pos = [100, 100]
	local map = Checker()
	local mapNode = view.CreateNode map &pos
	pos = [500, 100]
	local mtl = OpenPBR_Material()
	view.CreateNode mtl &pos

	local names = AlecSmeWire_inputs map mtl
	SW_check "inputs: a map gets the map slots" (names.count == getNumSubTexmaps mtl and names[2] == "Base Color")
	SW_check "inputs: a material gets no sub-material slot of OpenPBR" ((AlecSmeWire_inputs mtl (OpenPBR_Material())).count == 0)

	AlecSmeWire_connect map mtl 2
	SW_check "connect: the map is in the slot" (getSubTexmap mtl 2 == map)
	local used = AlecSmeWire_used map mtl
	SW_check "used: only the connected slot" (used[2] and not used[1])
	SW_check "loop: the material already holds the map" (refs.DependencyLoopTest mtl map)

	-- a map with several outputs goes in through a node for its first output
	local uber = osl_UberBitmap2b()
	AlecSmeWire_connect uber mtl 4
	local held = getSubTexmap mtl 4
	SW_check "connect: several outputs through the first" (classOf held == MultiOutputChannelTexmapToTexmap and held.sourceMap == uber and held.outputChannelIndex == 1)

	-- a material goes into sub-material slots
	local multi = Multimaterial numsubs:3
	SW_check "inputs: a material gets the sub-material slots" ((AlecSmeWire_inputs mtl multi).count == 3)
	AlecSmeWire_connect mtl multi 2
	SW_check "connect: the material is the sub-material" (getSubMtl multi 2 == mtl)

	-- the menu: one entry for each input, the used ones ticked, and choosing one connects
	local wire = python.import "smeWire"
	local target = OpenPBR_Material()
	target.base_color_map = Checker()
	wire.offer map target (AlecSmeWire_inputs map target) (AlecSmeWire_used map target)
	python.Execute "
import smeWire
from pymxs import runtime as rt
actions = smeWire._menu.actions()
rt.SW_result = [len(actions), actions[1].text(), actions[1].isChecked(), actions[0].isChecked()]
actions[0].trigger()
smeWire._menu.close()
"
	SW_check "menu: one entry for each input" (SW_result[1] == getNumSubTexmaps target and SW_result[2] == "Base Color")
	SW_check "menu: a used input is ticked" (SW_result[3] and not SW_result[4])
	SW_check "menu: the chosen input gets the map" (getSubTexmap target 1 == map)

	sme.DeleteView index false
)

fn SW_run =
(
	-- zoom 1: a tab 10 x 16 at the middle of the right edge
	SW_check "one node: socket on its tab" (SW_at (SW_socket "sw_socket([(50, 60, 250, 160)], [(251, 100, 10, 16)])") 256 108)

	-- zoom 2
	SW_check "zoom 2: socket on its tab" (SW_at (SW_socket "sw_socket([(20, 40, 420, 240)], [(421, 124, 20, 32)])") 431 140)

	-- zoomed out: a faint outline (152 grey) and a tab of 4 x 5 pixels at the bottom, as an OSL map has it
	SW_check "zoomed out: small tab at the bottom" (SW_at (SW_socket "sw_socket([(100, 100, 160, 180)], [(161, 170, 4, 5)], faint=True)") 162 172)

	-- several outputs: the top one
	SW_check "several tabs: the top one" (SW_at (SW_socket "sw_socket([(50, 60, 250, 360)], [(251, 200, 10, 16), (251, 240, 10, 16), (251, 280, 10, 16)])") 256 208)

	-- outputs along most of the edge
	SW_check "tabs along the edge: the top one" (SW_at (SW_socket "sw_socket([(50, 60, 250, 200)], [(251, 100, 10, 16), (251, 120, 10, 16), (251, 140, 10, 16), (251, 160, 10, 16), (251, 180, 10, 16)])") 256 108)

	-- every slot hidden: no tab, nothing to start from
	SW_check "no tab: nothing found" ((SW_socket "sw_socket([(50, 60, 250, 160)], [])") == undefined)

	-- two selected nodes: the one drawn furthest right is used
	SW_check "two nodes: the right one" (SW_at (SW_socket "sw_socket([(20, 40, 140, 100), (300, 200, 420, 260)], [(141, 62, 10, 16), (421, 222, 10, 16)])") 426 230)

	-- a node taller and wider than the window: only its right edge and tab are in it
	SW_check "node partly in the window" (SW_at (SW_socket "sw_socket([(-100, -50, 300, 450)], [(301, 200, 10, 16)])") 306 208)

	-- a selected material: its blue header is bright too
	SW_check "blue header in the node" (SW_at (SW_socket "sw_socket([(50, 60, 250, 260)], [(251, 152, 10, 16)], [(51, 61, 249, 95, 100, 135, 206)])") 256 160)

	-- a material that is not selected, further right: its header and its preview are no edge
	SW_check "header and preview further right" (SW_at (SW_socket "sw_socket([(50, 60, 250, 160)], [(251, 100, 10, 16)], [(300, 100, 460, 140, 100, 135, 206), (300, 100, 340, 140, 200, 200, 200)])") 256 108)

	-- nothing selected: no outline
	SW_check "no outline: nothing found" ((SW_socket "sw_socket([(50, 60, 250, 160)], [(251, 100, 10, 16)], selected=False)") == undefined)

	-- the right edge at the border of the window: the socket is not in the image
	SW_check "socket outside the image: nothing found" ((SW_socket "sw_socket([(297, 60, 498, 160)], [])") == undefined)

	SW_connections()

	format "FAILED: %\n" SW_failed.count
	for label in SW_failed do format "FAIL %\n" label
)

SW_run()
