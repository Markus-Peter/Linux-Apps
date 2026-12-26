#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Markus Peter
# A real test of plugd: real nftables, real cgroups, real traffic – in its own network and mount namespace, so
# nothing on this computer changes. Needs root, nft, curl, dbus-daemon, python3-gobject.
#   cargo build --release --manifest-path engine/Cargo.toml && sudo unshare -m -n python3 tests/engine-test.py
# PLUGD=<file> tests another engine.
import json, os, signal, subprocess, sys, tempfile, time
from gi.repository import Gio, GLib
HERE = os.path.dirname(os.path.abspath(__file__))
PLUGD = [os.environ.get("PLUGD", HERE + "/../engine/target/release/plugd")]
sh = lambda c: subprocess.run(c, shell=True, check=True, capture_output=True, text=True).stdout
fails = 0
def check(what, ok, extra=""):
    global fails
    fails += not ok
    print(("ok   " if ok else "FAIL ") + what, extra if not ok else "", flush=True)

sh("mount --make-rprivate / && mount -t cgroup2 none /sys/fs/cgroup")
T = tempfile.mkdtemp()
root = "/sys/fs/cgroup"
SL = root + "/user.slice/user-1000.slice/user@1000.service/app.slice"
os.makedirs(SL, exist_ok=True)
left = [e.path for e in os.scandir(SL) if e.is_dir()]                # units of an earlier run would count as "already open"
for e in left: os.rmdir(e)
print("removed from an earlier run:", len(left))
# the "internet": 203.0.113.0/24 behind a veth, the LAN: 192.168.7.0/24
srv = subprocess.Popen(["unshare", "-n", "sleep", "600"]); time.sleep(.3)
sh(f"ip link add v0 type veth peer name v1 netns {srv.pid}; ip addr add 203.0.113.1/24 dev v0; ip addr add 192.168.7.1/24 dev v0; ip link set v0 up; ip link set lo up")
V6 = subprocess.run("ip -6 addr add 2001:db8::1/64 dev v0 nodad", shell=True, capture_output=True).returncode == 0   # some kernels have no IPv6
ns = f"nsenter -t {srv.pid} -n "
sh(ns + "ip addr add 203.0.113.9/24 dev v1; " + ns + "ip addr add 192.168.7.9/24 dev v1; " + ns + "ip link set v1 up; " + ns + "ip link set lo up")
if V6: sh(ns + "ip -6 addr add 2001:db8::9/64 dev v1 nodad")
else: print("skip IPv6: this kernel has none")
open(T + "/big", "wb").write(b"x" * 500000); open(T + "/huge", "wb").truncate(80_000_000)
web = subprocess.Popen((ns + f"python3 -m http.server 80 --bind {"::" if V6 else "0.0.0.0"} --directory {T}").split(), stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
lo = subprocess.Popen(f"python3 -m http.server 8080 --bind 127.0.0.1 --directory {T}".split(), stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
# a private "system bus" with a stand-in polkit that says yes and writes down what was asked
open(T + "/bus.conf", "w").write(f'<busconfig><type>system</type><listen>unix:path={T}/bus</listen><policy context="default"><allow user="*"/><allow own="*"/><allow send_type="method_call"/><allow send_destination="*"/><allow receive_sender="*"/></policy></busconfig>')
bus = subprocess.Popen(["dbus-daemon", f"--config-file={T}/bus.conf", "--nofork"]); time.sleep(.5)
os.environ["DBUS_SYSTEM_BUS_ADDRESS"] = f"unix:path={T}/bus"
os.environ["STATE_DIRECTORY"] = T + "/state"
pk = subprocess.Popen([sys.executable, "-c", f'''
from gi.repository import Gio, GLib
import os
x="""<node><interface name="org.freedesktop.PolicyKit1.Authority"><method name="CheckAuthorization"><arg type="(sa{{sv}})" direction="in"/><arg type="s" direction="in"/><arg type="a{{ss}}" direction="in"/><arg type="u" direction="in"/><arg type="s" direction="in"/><arg type="(bba{{ss}})" direction="out"/></method></interface></node>"""
b=Gio.bus_get_sync(Gio.BusType.SYSTEM)
def c(bus,s,p,i,m,a,inv):
    act=a.unpack()[1]; open("{T}/asked","a").write(act.rsplit(".",1)[1]+"\\n")
    inv.return_value(GLib.Variant("((bba{{ss}}))",((not os.path.exists("{T}/no"),False,{{}}),)))
b.register_object("/org/freedesktop/PolicyKit1/Authority",Gio.DBusNodeInfo.new_for_xml(x).interfaces[0],c,None,None)
Gio.bus_own_name_on_connection(b,"org.freedesktop.PolicyKit1",0,None,None)
GLib.MainLoop().run()'''])
# a stand-in for systemd-resolved's cache
os.makedirs(T + "/bin"); open(T + "/bin/resolvectl", "w").write(f"#!/bin/sh\ncat {T}/cache\n"); os.chmod(T + "/bin/resolvectl", 0o755)
os.environ["PATH"] = T + "/bin:" + os.environ["PATH"]; open(T + "/cache", "w").write("wrong.example IN A 203.0.113.9\n")
# installed before PLUG is switched on
os.makedirs("/usr/local/share/applications", exist_ok=True); sh("mount -t tmpfs none /usr/local/share/applications")
open("/usr/local/share/applications/org.known.App.desktop", "w").write("[Desktop Entry]\nName=Known\n")
D = "/usr/local/share/applications/"
open(D + "vendor-claude.desktop", "w").write("[Desktop Entry]\nName=Claude\nIcon=claude\nStartupWMClass=com.vendor.Claude\n")   # runs under another name
open(D + "org.leaving.App.desktop", "w").write("[Desktop Entry]\nName=Leaving\n"); open(D + "org.shop.desktop", "w").write("[Desktop Entry]\nName=Shop\n"); open(D + "org.shop.notifier.desktop", "w").write("[Desktop Entry]\nName=Shop\nNoDisplay=true\n")
FW = "table inet other { chain c { type filter hook output priority 0; counter; }; }"
sh(f"nft '{FW}'")

def unit(name):
    os.makedirs(f"{SL}/{name}", exist_ok=True); return f"{SL}/{name}"
def run(name, cmd):
    """a command inside the app's unit → (exit code, output, seconds)"""
    t = time.time()
    r = subprocess.run(["bash", "-c", f'echo $$ > "$0/cgroup.procs"; {cmd}', unit(name)], capture_output=True, text=True)
    return r.returncode, r.stdout, time.time() - t
get = lambda u, a="": f"curl -g -s -o /dev/null -m 5 {a} -w '%{{http_code}}' http://{u}/big"
KN, KN2, NEW = "app-org.known.App@aa11.service", "app-gnome-org.known.App-4242.scope", "app-flatpak-org.new.App-777.scope"
unit(KN); unit("xdg-portal.service"); unit("app-org.open.Already-5.scope")
err = open(T + "/err", "w")
def engine():
    p = subprocess.Popen(PLUGD, stderr=err); time.sleep(2); return p
d = engine()
conn = Gio.bus_get_sync(Gio.BusType.SYSTEM)
def call(m, sig, *a):

    v = conn.call_sync("io.github.markuspeter.Plug1", "/io/github/markuspeter/Plug1", "io.github.markuspeter.Plug1", m, GLib.Variant(sig, a), None, 0, 20000, None).unpack()
    return v[0] if v else None
def status(app=""): 
    call("Status", "(ss)", "today", app); time.sleep(2.6); return json.loads(call("Status", "(ss)", "today", app))
asked = lambda: open(T + "/asked").read().split()[-1]
ok = lambda r: r[0] == 0 and r[1] == "200"
N = 3 if V6 else 2
try:
    check("engine runs", d.poll() is None, open(T + "/err").read())
    check("known app is online", ok(run(KN, get("203.0.113.9"))))
    check("known app started again (other unit name)", ok(run(KN2, get("203.0.113.9"))))
    V6 and check("IPv6", ok(run(KN, get("[2001:db8::9]" if V6 else "203.0.113.9"))))
    s = status("org.known.App"); a = s["apps"]["org.known.App"]
    check("received bytes counted (500 kB each)", N * 5e5 < a["down"] < N * 5.6e5, a)
    pl = {(p["ip"], p["port"]): p for p in s["detail"]["places"]}
    check("bytes per place", ("203.0.113.9", 80) in pl and 1e6 < pl[("203.0.113.9", 80)]["down"] < 1.12e6 and (not V6 or ("2001:db8::9", 80) in pl), pl)
    check("connections counted", a["conns"] == N and pl[("203.0.113.9", 80)]["conns"] == 2, a)
    ok(run(KN, get("192.168.7.9"))); a = status()["apps"]["org.known.App"]
    check("local network counted apart", a["landown"] > 5e5 and a["down"] < 1.7e6, a)
    # cut
    call("SetMode", "(ass)", ["org.known.App"], "paused"); check("cut: no password action", asked() == "cut", asked())
    r = run(KN, get("203.0.113.9")); check("cut app is offline", not ok(r), r); check("… and hears it at once", r[2] < 1, r)
    V6 and check("… IPv6 too", not ok(run(KN, get("[2001:db8::9]" if V6 else "203.0.113.9"))))
    check("… local network too", not ok(run(KN, get("192.168.7.9"))))
    check("… this computer still works (127.0.0.1)", ok(run(KN, get("127.0.0.1:8080"))))
    check("… a later start is cut too", not ok(run("app-org.known.App@bb22.service", get("203.0.113.9"))))
    check("other units not affected", ok(run("xdg-portal.service", get("203.0.113.9"))))
    a = status()["apps"]["org.known.App"]; check("blocked attempts counted", a["blocked"] >= 3, a)
    dns = subprocess.Popen(f"python3 -m http.server 53 --bind 127.0.0.1 --directory {T}".split(), stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL); time.sleep(1)
    check("… it can still look up names (port 53 here)", ok(run(KN, get("127.0.0.1:53")))); dns.kill()
    p = [x for x in status()["tried"] if x["app"] == "org.known.App" and x["ip"] == "203.0.113.9"]
    check("… and where it wanted to go is noted", len(p) == 1 and p[0]["port"] == 80 and p[0]["conns"] >= 1 and p[0]["last"] > time.time() - 60, p)
    # lan, plug
    call("SetMode", "(ass)", ["org.known.App"], "lan")
    check("local network only", ok(run(KN, get("192.168.7.9"))) and not ok(run(KN, get("203.0.113.9"))))
    call("SetMode", "(ass)", ["org.known.App"], "paused"); call("SetMode", "(ass)", ["org.known.App"], "plug")
    check("plug back in: no password action", asked() == "plug", asked())
    check("plug gives back what it had (local network only)", status()["apps"]["org.known.App"]["mode"] == "lan")
    call("SetMode", "(ass)", ["org.known.App"], "online")
    # an open connection is cut
    p = subprocess.Popen(["bash", "-c", f'echo $$ > "$0/cgroup.procs"; exec curl -s -o {T}/part --limit-rate 3M http://203.0.113.9/huge', unit(KN)])
    time.sleep(2); call("SetMode", "(ass)", ["org.known.App"], "paused"); t = time.time()
    time.sleep(4); s1 = os.path.getsize(T + "/part"); time.sleep(3); s2 = os.path.getsize(T + "/part")
    check("an open download stops", 0 < s1 == s2 < 80_000_000, (s1, s2, p.poll())); print("     curl:", "still waiting" if p.poll() is None else f"ended, code {p.poll()}"); p.kill()
    call("SetMode", "(ass)", ["org.known.App"], "plug")
    # a new app
    r = run(NEW, get("203.0.113.9")); check("new app is held from its first packet", not ok(r), r)
    s = status(); check("… and waits for an answer", [w["id"] for w in s["waiting"]] == ["org.new.App"] and s["waiting"][0]["host"] == "wrong.example", s["waiting"])
    call("SetMode", "(ass)", ["org.new.App", "org.known.App"], "plug"); check("plug cannot sneak a new app in: password action", asked() == "allow", asked())
    call("SetMode", "(ass)", ["org.new2.App"], "paused"); call("SetMode", "(ass)", ["org.new2.App"], "plug"); check("cut and plug does not make a new app allowed", asked() == "allow", asked())
    N3 = "app-org.new3.App-99.scope"; unit(N3); time.sleep(.3)
    call("Answer", "(ss)", "org.new3.App", "once"); check("once: password action", asked() == "allow"); check("once: online", ok(run(N3, get("203.0.113.9"))))
    os.rmdir(f"{SL}/{N3}"); time.sleep(2.5); check("once: asks again after closing", not ok(run(N3, get("203.0.113.9"))))
    open(T + "/no", "w")
    try: call("Answer", "(ss)", "org.new3.App", "allow"); refused = False
    except GLib.Error: refused = True
    check("wrong password: refused", refused and not ok(run(N3, get("203.0.113.9")))); os.unlink(T + "/no")
    # everything
    call("SetAll", "(b)", True); check("pause everything", asked() == "cut" and not ok(run(KN, get("203.0.113.9"))))
    call("SetAll", "(b)", False); check("everything back, new app still waits", asked() == "plug" and ok(run(KN, get("203.0.113.9"))) and not ok(run(N3, get("203.0.113.9"))))
    # first packet of a brand-new unit, many times; ids with a dash and other odd names
    n = sum(ok(run(f"app-org.racer{i}.App-{i}00.scope", get("203.0.113.9", "--connect-timeout 0.8"))) for i in range(25))
    check("25 new apps, none slips through", n == 0, n)
    n = [run(f"app-org.known.App@f{i}.service", get("203.0.113.9")) for i in range(15)]
    check("15 starts of a known app all work", all(map(ok, n)), n); print("     slowest", round(max(x[2] for x in n), 2), "s")
    for odd in (r"app-my\x2dapp-12.scope", 'app-e"vil; flush ruleset-3.scope', "app-$x{}#-4.scope", "app-" + "l" * 200 + "-5.scope", "app-ünï-6.scope"):
        try: unit(odd)
        except OSError: continue
    time.sleep(.5)
    check("odd unit names do not break it", ok(run("app-org.known.App@ee.service", get("203.0.113.9"))) and r"my-app" in status()["apps"], open(T + "/err").read()[-500:])
    check("somebody else's table untouched", "counter packets" in sh("nft list table inet other"))
    sh("nft flush ruleset"); time.sleep(11); call("SetMode", "(ass)", ["org.known.App"], "paused")
    check("table comes back after somebody flushes everything", not ok(run(KN, get("203.0.113.9"))))
    call("SetMode", "(ass)", ["org.known.App"], "online")
    check("app that runs under its window name is known", ok(run("app-com.vendor.Claude-31.scope", get("203.0.113.9"))))
    check("app that was open at the first switch-on is known", ok(run("app-org.open.Already-5.scope", get("203.0.113.9"))))
    call("SetMode", "(ass)", ["org.known.App"], "paused")
    s1 = call("Stamp", "()"); time.sleep(3); s2 = call("Stamp", "()"); call("SetMode", "(ass)", ["org.shop"], "lan"); s3 = call("Stamp", "()"); call("SetMode", "(ass)", ["org.shop"], "online")
    check("stamp: same while nothing happens, new after a change", s1 == s2 != s3, (s1, s2, s3))
    r = subprocess.run("busctl --address=unix:path=" + T + "/bus --timeout=5 call io.github.markuspeter.Plug1 /io/github/markuspeter/Plug1 io.github.markuspeter.Plug1 Stamp", shell=True, capture_output=True, text=True)
    check("… readable the way the widget does it", s1 in r.stdout or len(r.stdout) > 18, r)
    check("the app that will leave is online", ok(run("app-org.leaving.App@1.service", get("203.0.113.9")))); time.sleep(1.6)
    # the command app-plug against the live engine
    cli = lambda *a: subprocess.run([sys.executable, HERE + "/../bin/app-plug", *a], capture_output=True, text=True)
    s = json.loads(cli("status", "--json", "--app", "org.known.App").stdout); a = [x for c in s["categories"] for x in c.get("apps", []) if x["id"] == "org.known.App"]
    check("app-plug status --json", a and not a[0]["on"] and s["detail"]["places"] and s["hourly"]["series"] and any(c.get("devices") for c in s["categories"]), s)
    run("app-vendor-claude@1.service".replace("vendor-", r"vendor\x2d"), get("203.0.113.9")); run("app-org.shop@1.service", get("203.0.113.9")); run("app-org.shop.notifier@autostart.service", get("203.0.113.9"))
    rows = lambda: [x for c in json.loads(cli("status", "--json").stdout)["categories"] for x in c.get("apps", [])]
    time.sleep(1.6); r = rows(); c = [x for x in r if x["name"] == "Claude"]
    check("two names, one row, added up", len(c) == 1 and c[0]["down"] > 1e6 and len([x for x in r if x["name"] == "Shop"]) == 1, r)
    n = len(open(T + "/asked").read().split()); cli("app", "vendor-claude", "unplug")
    check("unplug cuts both names", not ok(run("app-com.vendor.Claude-31.scope", get("203.0.113.9"))) and not ok(run(r"app-vendor\x2dclaude@1.service", get("203.0.113.9"))))
    check("… plug lets both back in, no password", cli("app", "vendor-claude", "plug").returncode == 0 and "allow" not in open(T + "/asked").read().split()[n:] and ok(run("app-com.vendor.Claude-31.scope", get("203.0.113.9"))) and ok(run(r"app-vendor\x2dclaude@1.service", get("203.0.113.9"))))
    for i in range(45): run("app-org.shop@1.service", f"curl -s -m 1 -o /dev/null http://203.0.113.9:{2000 + i}/")
    cli("app", "org.shop", "unplug"); run("app-org.shop@1.service", get("203.0.113.9")); time.sleep(1.6)
    p = json.loads(cli("status", "--json", "--app", "org.shop").stdout)["detail"]["places"]
    check("a blocked place shows although 45 others were reached", any(x["blocked"] and x["port"] == 80 for x in p) and len(p) > 40, p)
    check("app-plug app … plug", cli("app", "org.known.App", "plug").returncode == 0 and ok(run(KN, get("203.0.113.9"))))
    check("app-plug category … unplug", cli("category", "other", "unplug").returncode == 0 and not ok(run(KN, get("203.0.113.9"))))
    cli("category", "other", "plug"); check("app-plug category … plug: the new app still waits", asked() == "plug" and ok(run(KN, get("203.0.113.9"))) and not ok(run(N3, get("203.0.113.9"))))
    check("wrong input is refused", cli("app", "a;b", "plug").returncode and cli("app", "x", "mode", "nonsense").returncode)
    s = json.loads(cli("status", "--json").stdout); w = {x["id"]: x for x in s["tried"]}
    check("app-plug: blocked, by app: the new one waits, with its place", w["org.new3.App"]["state"] == "new" and w["org.new3.App"]["places"][0]["host"] == "wrong.example"
          and w["org.known.App"]["state"] == "online" and all(x["blocked"] == sum(p["conns"] for p in x["places"]) for x in w.values()), s["tried"])
    check("readable status", "ID" not in cli("status").stdout and "PLUG is on" in cli("status").stdout, cli("status").stdout)
    cli("app", "org.known.App", "unplug")
    r = subprocess.run(PLUGD, capture_output=True, text=True, timeout=10)
    check("a second engine gives up and leaves the rules alone", r.returncode and "inet plug" in sh("nft list tables") and not ok(run(KN, get("203.0.113.9"))), r)
    # restart, stop
    d.send_signal(signal.SIGTERM); d.wait(5)
    check("stopped: table gone, app online again", "inet plug" not in sh("nft list tables") and ok(run(KN, get("203.0.113.9"))))
    check("app-plug says when PLUG is off", "PLUG is off" in cli("status").stdout and json.loads(cli("status", "--json").stdout)["off"])
    c = json.loads(cli("status", "--json", "--light").stdout)["categories"]
    check("off: the installed apps' categories are there, without apps", "other" in [x["id"] for x in c] and c[-1]["id"] == "devices" and not any(x.get("apps") for x in c), c)
    # uninstalling: gone from the list at once, the permission after a day (engine/src/state.rs tests the waiting)
    sf = T + "/state/state.json"; st = json.load(open(sf)); check("menu entries are noted", st["apps"]["org.leaving.App"]["entry"] == 0 and "entry" not in st["apps"]["org.new.App"], st["apps"]["org.leaving.App"])
    os.unlink(D + "org.leaving.App.desktop"); L = "app-org.leaving.App@1.service"; os.rmdir(f"{SL}/{L}")
    d = engine(); s = status(); check("an uninstalled app leaves the list, the others stay", "org.leaving.App" not in s["apps"] and "org.leaving.App" not in s["quiet"] and "org.known.App" in s["apps"], list(s["apps"]))
    d.send_signal(signal.SIGTERM); d.wait(5); st = json.load(open(sf)); a = st["apps"]["org.leaving.App"]; check("… and keeps its permission for a day", a["allowed"] and a["gone"] > 0, a)
    st["apps"].pop("org.leaving.App"); json.dump(st, open(sf, "w")); open(D + "org.leaving.App.desktop", "w").write("[Desktop Entry]\nName=Leaving\n")   # what the engine does after the day
    d = engine(); check("installed again: has to ask", not ok(run(L, get("203.0.113.9")))); s = status(); check("… and waits for an answer", "org.leaving.App" in [w["id"] for w in s["waiting"]], s["waiting"])
    d.send_signal(signal.SIGTERM); d.wait(5)
    open(T + "/cache", "w").write("a.example IN CNAME net.example\nb.example IN CNAME net.example\nnet.example IN A 203.0.113.9\n")
    d = engine(); run("app-org.shop@1.service", get("203.0.113.9")); h = {p["host"] for p in status("org.shop")["detail"]["places"] if p["port"] == 80 and not p["blocked"]}
    check("a name saved earlier does not hide the other candidates", h == {"a.example / b.example / wrong.example"}, h)
    s = status(); check("restart remembers the cut and the history", not ok(run(KN, get("203.0.113.9"))) and s["apps"]["org.known.App"]["down"] > 1e6)
    cpu = lambda: sum(map(int, open(f"/proc/{d.pid}/stat").read().split()[13:17]))      # with nft and resolvectl
    c0 = cpu(); time.sleep(30); print("     engine CPU at rest:", round((cpu() - c0) / 30, 1), "% of one core")
    c0 = cpu()
    for _ in range(5): status()
    print("     engine CPU while somebody looks:", round((cpu() - c0) / 13, 1), "% of one core,", len(os.listdir(SL)), "units; memory", int(open(f"/proc/{d.pid}/statm").read().split()[1]) // 256, "MB")
    d.kill(); d.wait(); subprocess.run(PLUGD + ["--stop"]); check("after a crash --stop clears the table", "inet plug" not in sh("nft list tables"))
finally:
    e = open(T + "/err").read(); print("--- engine log\n" + e[-1500:])
    for p in (d, web, lo, pk, bus, srv): p.kill()
print("FAILED:" if fails else "all passed", fails or ""); sys.exit(bool(fails))
