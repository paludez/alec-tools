"""MapConverter caddy (Shift + click on the button, or a toolbar right click), opened by AlecMapConverter_run (tools/convert/mapConverter.ms).
No preview: OK converts with the chosen settings (AlecMapConverter_apply, which keeps them for this scene), Cancel closes
without converting.
"""

from pymxs import runtime as rt

import AlecTools_caddy

INPUTS = [("Selected objects", 1), ("Scene", 2), ("Editor slots", 3)]
TARGETS = [("Bitmap", 1), ("VRayBitmap", 2), ("UberBitmap", 3)]
VRAY = 2
HELP = "\n".join([
    "Maps of: the materials of the selected objects, the whole scene,",
    "    or the Material Editor slots.",
    "Convert to: Bitmap (3ds Max), VRayBitmap or UberBitmap (OSL). The bitmaps of the other",
    "    two kinds are converted; every other map is left as it is.",
    "Kept: file, color space, map channel, tiling, offset, rotation, tile / mirror,",
    "    real-world size; between Bitmap and VRayBitmap also the whole Coordinates and Output",
    "    rollouts, cropping and channel outputs.",
    "Everything that used the old map gets the new one, in one undo step.",
    "OK, or Enter: converts and keeps these settings for this scene.",
    "    What did not map is listed in the Listener.",
    "Cancel, Esc, or the button / shortcut again: closes without converting.",
    "A plain click on the button converts with the last settings.",
])


class MapConverterCaddy(AlecTools_caddy.Caddy):
    def __init__(self):
        super().__init__("MapConverter", "Map Converter", "OK: convert the maps", "Cancel")

    def build(self):
        s = rt.AlecMapConverter_lastSettings()
        self.input = self.add_choice("Maps of", INPUTS, s.input, 3, lambda: None)
        self.target = self.add_choice("Convert to", TARGETS, s.target, 3, lambda: None)
        self.target.button(VRAY).setEnabled(bool(rt.AlecTools_hasVRay()))
        self.add_help(HELP)

    def ok(self):
        rt.AlecMapConverter_apply(self.input.checkedId(), self.target.checkedId())
        self.close()


AlecTools_caddy.show(MapConverterCaddy())
