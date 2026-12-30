#!/usr/bin/env python3
"""Two programs with a tray icon on the test's own message bus: a short menu and a long one."""
import os

from gi.repository import Gio, GLib

MENUS = {"short": ["Open", "Quit"], "long": ["Show the window", "Mute", "Settings", "Help", "Report a problem", "Quit"]}
XML = Gio.DBusNodeInfo.new_for_xml("""<node>
<interface name="org.kde.StatusNotifierItem">
  <property name="Id" type="s" access="read"/><property name="Title" type="s" access="read"/>
  <property name="Category" type="s" access="read"/><property name="Status" type="s" access="read"/>
  <property name="IconName" type="s" access="read"/><property name="Menu" type="o" access="read"/>
  <property name="ItemIsMenu" type="b" access="read"/></interface>
<interface name="com.canonical.dbusmenu">
  <method name="GetLayout"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/>
    <arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/></method>
  <method name="AboutToShow"><arg type="i" direction="in"/><arg type="b" direction="out"/></method>
  <method name="Event"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/></method>
  <property name="Version" type="u" access="read"/><property name="Status" type="s" access="read"/>
  <property name="TextDirection" type="s" access="read"/><property name="IconThemePath" type="as" access="read"/></interface></node>""")
bus = Gio.DBusConnection.new_for_address_sync(
    os.environ["DBUS_SESSION_BUS_ADDRESS"],
    Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION, None, None)


def put_there(name, texts):
    values = {
        # Two icons of one app have the same id
        "Id": GLib.Variant("s", "same"), "Title": GLib.Variant("s", name), "Category": GLib.Variant("s", "ApplicationStatus"),
        "IconName": GLib.Variant("s", "folder"), "Menu": GLib.Variant("o", f"/{name}/menu"), "ItemIsMenu": GLib.Variant("b", False)}
    menu = {"Version": GLib.Variant("u", 3), "Status": GLib.Variant("s", "normal"), "TextDirection": GLib.Variant("s", "ltr"),
            "IconThemePath": GLib.Variant("as", [])}

    def get(_bus, _sender, _path, kind, prop):
        if kind.endswith("Item"):
            return GLib.Variant("s", "Active") if prop == "Status" else values[prop]
        return menu[prop]

    def call(_bus, _sender, _path, _kind, method, _args, answer):
        if method == "GetLayout":
            rows = [GLib.Variant("(ia{sv}av)", (i + 1, {"label": GLib.Variant("s", t)}, [])) for i, t in enumerate(texts)]
            top = (0, {"children-display": GLib.Variant("s", "submenu")}, rows)
            answer.return_value(GLib.Variant("(u(ia{sv}av))", (1, top)))
        else:
            answer.return_value(GLib.Variant("(b)", (False,)) if method == "AboutToShow" else None)

    bus.register_object(f"/{name}", XML.lookup_interface("org.kde.StatusNotifierItem"), call, get, None)
    bus.register_object(f"/{name}/menu", XML.lookup_interface("com.canonical.dbusmenu"), call, get, None)


def tell(*_):  # The shell listens now
    for name in MENUS:
        bus.call("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
                 "RegisterStatusNotifierItem", GLib.Variant("(s)", (f"/{name}",)), None, 0, 2000, None, None)


for name, texts in MENUS.items():
    put_there(name, texts)
Gio.bus_watch_name_on_connection(bus, "org.kde.StatusNotifierWatcher", Gio.BusNameWatcherFlags.NONE, tell, None)
GLib.MainLoop().run()
