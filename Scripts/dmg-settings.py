from pathlib import Path

stage = Path(defines["stage"])
app = stage / "DockPin.app"
format = "UDZO"
filesystem = "HFS+"
files = [str(app)]
symlinks = {"Applications": "/Applications"}
icon = str(app / "Contents/Resources/DockPin.icns")
background = str(stage / "install.png")
window_rect = ((210, 160), (600, 352))
show_toolbar = show_status_bar = show_tab_view = show_pathbar = show_sidebar = False
default_view = "icon-view"
icon_size = 110
text_size = 13
icon_locations = {"DockPin.app": (148, 179), "Applications": (452, 179)}
