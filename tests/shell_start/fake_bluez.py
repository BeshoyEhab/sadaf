#!/usr/bin/env python3
"""Plays the Bluetooth service on the test's own system bus.

One adapter, one saved device, and one that is found while searching. "busctl call org.bluez / org.sadaf.Test Do s
<what>" makes something happen: "scan ok|fail", "connect ok|fail", "pair ok|fail", "adapter gone|back", "search stops"."""
from gi.repository import Gio, GLib

ADAPTER, SAVED, NEW = "/org/bluez/hci0", "/org/bluez/hci0/dev_01", "/org/bluez/hci0/dev_02"
XML = Gio.DBusNodeInfo.new_for_xml("""<node>
<interface name="org.freedesktop.DBus.ObjectManager">
  <method name="GetManagedObjects"><arg type="a{oa{sa{sv}}}" direction="out"/></method>
  <signal name="InterfacesAdded"><arg type="o"/><arg type="a{sa{sv}}"/></signal>
  <signal name="InterfacesRemoved"><arg type="o"/><arg type="as"/></signal></interface>
<interface name="org.sadaf.Test"><method name="Do"><arg type="s" direction="in"/></method></interface>
<interface name="org.bluez.Adapter1">
  <method name="StartDiscovery"/><method name="StopDiscovery"/><method name="RemoveDevice"><arg type="o" direction="in"/></method>
  <property name="Address" type="s" access="read"/><property name="Name" type="s" access="read"/>
  <property name="Alias" type="s" access="readwrite"/><property name="Powered" type="b" access="readwrite"/>
  <property name="PowerState" type="s" access="read"/><property name="Discovering" type="b" access="read"/>
  <property name="Discoverable" type="b" access="readwrite"/><property name="DiscoverableTimeout" type="u" access="readwrite"/>
  <property name="Pairable" type="b" access="readwrite"/><property name="PairableTimeout" type="u" access="readwrite"/></interface>
<interface name="org.bluez.Device1">
  <method name="Connect"/><method name="Disconnect"/><method name="Pair"/><method name="CancelPairing"/>
  <property name="Address" type="s" access="read"/><property name="Name" type="s" access="read"/>
  <property name="Alias" type="s" access="readwrite"/><property name="Icon" type="s" access="read"/>
  <property name="Paired" type="b" access="read"/><property name="Bonded" type="b" access="read"/>
  <property name="Connected" type="b" access="read"/><property name="Trusted" type="b" access="readwrite"/>
  <property name="Blocked" type="b" access="readwrite"/><property name="WakeAllowed" type="b" access="readwrite"/>
  <property name="Adapter" type="o" access="read"/></interface></node>""")
TYPES = {i.name: {p.name: p.signature for p in i.properties} for i in XML.interfaces}


def device(address, name, paired):
    return {"Address": address, "Name": name, "Alias": name, "Icon": "audio-headset", "Paired": paired, "Bonded": paired,
            "Connected": False, "Trusted": paired, "Blocked": False, "WakeAllowed": False, "Adapter": ADAPTER}


THINGS = {
    ADAPTER: ("org.bluez.Adapter1", {
        "Address": "00:00:00:00:00:01", "Name": "test", "Alias": "test", "Powered": True, "PowerState": "on",
        "Discovering": False, "Discoverable": False, "DiscoverableTimeout": 0, "Pairable": True, "PairableTimeout": 0}),
    SAVED: ("org.bluez.Device1", device("00:00:00:00:00:02", "Test headphones", True)),
    NEW: ("org.bluez.Device1", device("00:00:00:00:00:03", "Test speaker", False)),
}
SHOWN, WORKS, BUS = {}, {"scan": True, "connect": True, "pair": True}, None


def variants(path):
    kind, values = THINGS[path]
    return {kind: {k: GLib.Variant(TYPES[kind][k], v) for k, v in values.items()}}


def change(path, **values):
    kind, now = THINGS[path]
    now.update(values)
    BUS.emit_signal(None, path, "org.freedesktop.DBus.Properties", "PropertiesChanged", GLib.Variant(
        "(sa{sv}as)", (kind, {k: GLib.Variant(TYPES[kind][k], v) for k, v in values.items()}, [])))


def show(path):
    if path not in SHOWN:
        SHOWN[path] = BUS.register_object(path, XML.lookup_interface(THINGS[path][0]), call, get, put)
        BUS.emit_signal(None, "/", "org.freedesktop.DBus.ObjectManager", "InterfacesAdded",
                        GLib.Variant("(oa{sa{sv}})", (path, variants(path))))


def hide(path):
    if path in SHOWN:
        BUS.unregister_object(SHOWN.pop(path))
        BUS.emit_signal(None, "/", "org.freedesktop.DBus.ObjectManager", "InterfacesRemoved",
                        GLib.Variant("(oas)", (path, [THINGS[path][0]])))


def get(_bus, _sender, path, kind, name):
    return GLib.Variant(TYPES[kind][name], THINGS[path][1][name])


def put(_bus, _sender, path, _kind, name, value):
    change(path, **{name: value.unpack()})
    return True


def later(what, *args, **values):
    GLib.timeout_add(400, lambda: what(*args, **values) and False)


def happen(what):
    thing, how = what.split()
    if thing in WORKS:
        WORKS[thing] = how == "ok"
    elif thing == "search":
        change(ADAPTER, Discovering=False)
    elif how == "gone":
        for path in NEW, SAVED, ADAPTER:
            hide(path)
    else:
        show(ADAPTER)
        show(SAVED)


def call(_bus, _sender, path, _kind, method, args, answer):
    def fail(why):
        later(answer.return_dbus_error, "org.bluez.Error.Failed", why)

    if method == "GetManagedObjects":
        return answer.return_value(GLib.Variant("(a{oa{sa{sv}}})", ({p: variants(p) for p in SHOWN},)))
    if method == "Do":
        happen(args.unpack()[0])
    elif method == "StartDiscovery":
        if not WORKS["scan"]:
            return fail("org.bluez.Error.Failed")
        change(ADAPTER, Discovering=True)
        later(show, NEW)
    elif method == "StopDiscovery":
        change(ADAPTER, Discovering=False)
    elif method == "RemoveDevice":
        hide(args.unpack()[0])
    elif method == "Connect":
        if not WORKS["connect"]:
            return fail("br-connection-page-timeout")
        later(change, path, Connected=True)
    elif method == "Disconnect":
        change(path, Connected=False)
    elif method == "Pair":
        if not WORKS["pair"]:
            return fail("Authentication Failed")
        later(change, path, Paired=True, Bonded=True)
    return later(answer.return_value, None) if method in ("Connect", "Pair") else answer.return_value(None)


def ready(bus, _name):
    global BUS
    BUS = bus
    for kind in "org.freedesktop.DBus.ObjectManager", "org.sadaf.Test":
        bus.register_object("/", XML.lookup_interface(kind), call, None, None)
    show(ADAPTER)
    show(SAVED)


Gio.bus_own_name(Gio.BusType.SYSTEM, "org.bluez", Gio.BusNameOwnerFlags.NONE, ready, None, None)
GLib.MainLoop().run()
