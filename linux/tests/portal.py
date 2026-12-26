"""Run in a private dbus-run-session to test the Qt GlobalShortcuts wire format."""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

ROOT = "/org/freedesktop/portal/desktop"
SERVICE = "org.freedesktop.portal.Desktop"
INTERFACE = "org.freedesktop.portal.GlobalShortcuts"
SESSION = ROOT + "/session/test"


class Request(dbus.service.Object):
    @dbus.service.signal("org.freedesktop.portal.Request", signature="ua{sv}")
    def Response(self, code, values):
        pass


class Portal(dbus.service.Object):
    bound = False

    def respond(self, sender, options, values):
        handle = ROOT + "/request/" + sender[1:].replace(".", "_") + "/" + options["handle_token"]
        obj = Request(self.connection, handle)
        GLib.idle_add(obj.Response, 0, values)
        return handle

    @dbus.service.method(INTERFACE, in_signature="a{sv}", out_signature="o", sender_keyword="sender")
    def CreateSession(self, options, sender):
        return self.respond(sender, options, {"session_handle": SESSION})

    @dbus.service.method(INTERFACE, in_signature="oa(sa{sv})sa{sv}", out_signature="o", sender_keyword="sender")
    def BindShortcuts(self, session, bindings, parent, options, sender):
        assert session == SESSION
        assert [key for key, _ in bindings] == list("123456789")
        for key, props in bindings:
            assert props["preferred_trigger"] == "CTRL+ALT+" + key
        self.bound = True
        GLib.timeout_add(500, loop.quit)
        return self.respond(sender, options, {"shortcuts": bindings})


if __name__ == "__main__":
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    service = dbus.service.BusName(SERVICE, bus, do_not_queue=True)
    portal = Portal(service, ROOT)
    loop = GLib.MainLoop()
    GLib.timeout_add_seconds(10, loop.quit)
    with tempfile.TemporaryDirectory() as folder:
        config = Path(folder) / "VitalyArt" / "Display Studio.conf"
        config.parent.mkdir()
        config.write_text("[General]\nshortcuts=true\n")
        env = dict(os.environ, XDG_CONFIG_HOME=folder, XDG_RUNTIME_DIR=folder,
                   QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software")
        with subprocess.Popen([sys.argv[1], "--demo"], env=env) as app:
            try:
                loop.run()
                assert portal.bound and app.poll() is None, "Shortcut binding did not complete"
                print("GlobalShortcuts session and nine bindings OK")
            finally:
                app.terminate()
