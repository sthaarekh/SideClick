# dmgbuild settings. Coordinates are in Finder points from the top left.
format = "UDZO"
compression_level = 9
files = [defines["app"]]
symlinks = {"Applications": "/Applications"}
background = defines["background"]
window_rect = ((220, 160), (584, 300))
icon_locations = {"SideClick.app": (124, 170), "Applications": (460, 170)}
icon_size = 96
text_size = 14
default_view = "icon-view"
show_toolbar = show_status_bar = show_sidebar = show_pathbar = False
