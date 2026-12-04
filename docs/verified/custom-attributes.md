# Custom attributes, save and merge

Checked 2026-11-30.

- `custAttributes.add node def` puts the attribute on the base object (`custAttributes.count` counts there by default). `copy` gives the clone its own values, `instance` shares them. Replacing `node.baseObject` loses it.
- With `baseObject:false` it sits on the node and survives a base object swap, but `copy` loses it.
- Values survive save and load (`#point3Tab`, a 47000 character `#string`). A definition with the same `attribID`, a higher `version` and a new parameter, defined before loading, gives old instances the new parameter at its default.
- `callbacks.addScript #filePostMerge` fires once per `mergeMaxFile`, after the merged nodes are in (`getLastMergedNodes()` gives them; `callbacks.notificationParam()` was 0); nodes can be deleted inside it. Merged nodes keep their layer and frozen state.
