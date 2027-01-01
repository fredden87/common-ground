class_name ViewGroups
extends RefCounted
## Scene-tree groups through which the sky talks to the world views, so neither side needs to
## know the other. WorldLook calls them.

const NIGHT_LISTENERS: StringName = &"night_listeners"  ## get set_night(amount)
const FAR_LISTENERS: StringName = &"far_view_listeners" ## get set_far_view(on)
