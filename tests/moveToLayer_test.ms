-- Move to Layer: the scene side (move with groups, hide, current, create) and the popup driven from code
-- (name box, sorting, collapsed layers and sort remembered). Real clicks and keys on the popup need the user's hands.

global MTL_fails = #()
global MTL_value = undefined
fn MTL_py code = (MTL_value = undefined; python.Execute code; MTL_value)
fn MTL_check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append MTL_fails label)

python.Execute "import AlecTools_caddy\nfrom PySide6 import QtCore, QtWidgets"
python.Execute @"
def mtl_popup():
    for w in AlecTools_caddy.GetQMaxMainWindow().findChildren(QtWidgets.QFrame, 'AlecToolsCaddy'):
        if type(w).__name__ == 'MoveToLayerPopup' and w.isVisible():
            return w

def mtl_top_names():
    p = mtl_popup()
    return [p.tree.topLevelItem(i).text(1) for i in range(p.tree.topLevelItemCount())]

# types a name in the open name box and accepts it
def mtl_name(text):
    p = mtl_popup()
    box = p.naming[1]
    box.setText(text)
    p.name_done(box, True)
"

fileIn (AlecTools_path "tools/scene/moveToLayer.ms")

-- the scene side
global MTL_a = AlecMoveToLayer_create "MTL_A" undefined
MTL_check "create makes a top layer" (MTL_a != undefined and MTL_a.getParent() == undefined)
MTL_check "create refuses a taken name, any case" ((AlecMoveToLayer_create "mtl_a" undefined) == undefined)
global MTL_layerCount = LayerManager.count
MTL_check "create refuses an empty name" ((AlecMoveToLayer_create "" undefined) == undefined and LayerManager.count == MTL_layerCount)
global MTL_b = AlecMoveToLayer_create "MTL_B" MTL_a
MTL_check "create makes a sublayer" (MTL_b != undefined and (MTL_b.getParent()).name == "MTL_A")
max undo
MTL_check "create is one undo step" ((LayerManager.getLayerFromName "MTL_B") == undefined)
MTL_b = AlecMoveToLayer_create "MTL_B" MTL_a

global MTL_b1 = box name:"MTL_b1"
global MTL_b2 = box name:"MTL_b2" pos:[50, 0, 0]
global MTL_b3 = box name:"MTL_b3" pos:[100, 0, 0]
global MTL_head = group #(MTL_b1, MTL_b2) name:"MTL_group"
MTL_check "a member of a closed group moves the whole group" ((AlecMoveToLayer_move #(MTL_b1) MTL_a) == 3 and MTL_head.layer.name == "MTL_A" and MTL_b2.layer.name == "MTL_A")
max undo
MTL_check "move is one undo step" (MTL_b1.layer.name == "0" and MTL_b2.layer.name == "0" and MTL_head.layer.name == "0")

AlecMoveToLayer_toggleHidden MTL_a
MTL_check "hide hides the layer and its sublayer" (MTL_a.isHidden and MTL_b.isHidden)
AlecMoveToLayer_toggleHidden MTL_a
MTL_check "hide again shows them" (not MTL_a.isHidden and not MTL_b.isHidden)
AlecMoveToLayer_makeCurrent MTL_b
MTL_check "makeCurrent sets the current layer" (LayerManager.current.name == "MTL_B")

-- the popup
clearSelection()
AlecMoveToLayer_run()
MTL_check "popup opens" ((MTL_py "rt.MTL_value = mtl_popup() is not None") == true)
MTL_check "three columns: eye, name, mark" ((MTL_py "rt.MTL_value = mtl_popup().tree.columnCount()") == 3)
MTL_check "no search box" ((MTL_py "rt.MTL_value = len(mtl_popup().findChildren(QtWidgets.QLineEdit))") == 0)
MTL_check "the current layer is bold and highlighted" ((MTL_py "p = mtl_popup(); i = p.current_item(); rt.MTL_value = i.text(1) == 'MTL_B' and i.font(1).bold() and p.tree.currentItem() is i") == true)
MTL_check "another layer is not bold" ((MTL_py "rt.MTL_value = mtl_popup().item_named('MTL_A').font(1).bold()") == false)

MTL_py "mtl_popup().start_naming(None)"
MTL_check "New Layer shows a name box at the top of the tree" ((MTL_py "p = mtl_popup(); rt.MTL_value = p.naming is not None and p.tree.topLevelItem(0) is p.naming[0] and len(p.findChildren(QtWidgets.QLineEdit)) == 1") == true)
MTL_py "mtl_name('MTL_A')"
MTL_check "a taken name creates nothing and keeps the box" ((MTL_py "rt.MTL_value = mtl_popup().naming is not None") == true)
MTL_py "mtl_name('MTL_C')"
global MTL_c = LayerManager.getLayerFromName "MTL_C"
MTL_check "a new name creates a top layer" (MTL_c != undefined and MTL_c.getParent() == undefined)
MTL_check "the popup stays open, the box is gone, the new layer is highlighted" ((MTL_py "p = mtl_popup(); rt.MTL_value = p is not None and p.naming is None and p.tree.currentItem().text(1) == 'MTL_C'") == true)

MTL_py "p = mtl_popup(); p.start_naming(rt.LayerManager.current)"
MTL_check "New Sublayer shows the box under the current layer" ((MTL_py "p = mtl_popup(); rt.MTL_value = p.naming[0].parent() is p.current_item()") == true)
MTL_py "p = mtl_popup(); p.name_done(p.naming[1], False)"
MTL_check "cancel drops the box only" ((MTL_py "p = mtl_popup(); rt.MTL_value = p is not None and p.naming is None") == true)
MTL_py "p = mtl_popup(); p.start_naming(rt.LayerManager.current)"
MTL_py "mtl_name('MTL_D')"
global MTL_d = LayerManager.getLayerFromName "MTL_D"
MTL_check "a sublayer goes under the current layer" (MTL_d != undefined and (MTL_d.getParent()).name == "MTL_B")

MTL_check "sorted by name" ((MTL_py "rt.MTL_value = '|'.join(mtl_top_names())") == "0|MTL_A|MTL_C")
MTL_py "mtl_popup().tree.header().setSortIndicator(1, QtCore.Qt.DescendingOrder)"
MTL_check "name head reverses the order" ((MTL_py "rt.MTL_value = '|'.join(mtl_top_names())") == "MTL_C|MTL_A|0")
MTL_c.isHidden = true
MTL_py "mtl_popup().tree.header().setSortIndicator(0, QtCore.Qt.DescendingOrder)"
MTL_check "eye head puts hidden layers first, names keep their direction" ((MTL_py "rt.MTL_value = '|'.join(mtl_top_names())") == "MTL_C|MTL_A|0")
MTL_c.isHidden = false

MTL_py "p = mtl_popup(); p.right_clicked(p.tree.visualItemRect(p.item_named('MTL_A')).center())"
MTL_check "right click makes the layer current, popup stays" (LayerManager.current.name == "MTL_A" and (MTL_py "p = mtl_popup(); rt.MTL_value = p is not None and p.item_named('MTL_A').font(1).bold() and not p.item_named('MTL_B').font(1).bold()") == true)
MTL_py "p = mtl_popup(); p.item_clicked(p.item_named('MTL_C'), 0)"
MTL_check "eye click hides, popup stays" (MTL_c.isHidden and (MTL_py "rt.MTL_value = mtl_popup() is not None") == true)
MTL_c.isHidden = false

MTL_py "p = mtl_popup(); p.expand_current(); rt.MTL_value = True"
MTL_check "expand current opens the current layer" ((MTL_py "rt.MTL_value = mtl_popup().item_named('MTL_A').isExpanded()") == true)
MTL_py "mtl_popup().collapse_current()"
MTL_check "collapse current closes it" ((MTL_py "rt.MTL_value = mtl_popup().item_named('MTL_A').isExpanded()") == false)
MTL_py "mtl_popup().close()"
AlecMoveToLayer_run()
MTL_check "collapsed layers are remembered" ((MTL_py "rt.MTL_value = mtl_popup().item_named('MTL_A').isExpanded()") == false)
MTL_check "the sort is remembered" ((MTL_py "p = mtl_popup(); rt.MTL_value = p.sort_column == 0 and p.descending") == true)

MTL_py "p = mtl_popup(); p.item_clicked(p.item_named('MTL_C'), 1)"
MTL_check "left click with nothing selected sets the current layer and closes" (LayerManager.current.name == "MTL_C" and (MTL_py "rt.MTL_value = mtl_popup() is None") == true)
select MTL_b3
AlecMoveToLayer_run()
MTL_check "the selection's layer is marked" ((MTL_py "p = mtl_popup(); rt.MTL_value = p.item_named('0').text(2) != '' and p.item_named('MTL_A').text(2) == ''") == true)
MTL_py "p = mtl_popup(); p.item_clicked(p.item_named('MTL_A'), 1)"
MTL_check "left click moves the selection and closes" (MTL_b3.layer.name == "MTL_A" and (MTL_py "rt.MTL_value = mtl_popup() is None") == true)

delete #(MTL_head, MTL_b1, MTL_b2, MTL_b3)
format "% failures\n" MTL_fails.count
for f in MTL_fails do format "FAIL %\n" f
