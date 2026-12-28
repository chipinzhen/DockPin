"""Exercise the signed appcast with Sparkle on loopback, without installing DockPin."""
import os
import plistlib
import subprocess
import tempfile
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def prepare_probe(work):
    version = plistlib.loads((ROOT / "Resources/Info.plist").read_bytes())["CFBundleShortVersionString"]
    image = DIST / f"DockPin-{version}-AppleSilicon.dmg"
    mount = work / "mount"
    mount.mkdir()
    probe = work / "Probe.app/Contents"
    (probe / "MacOS").mkdir(parents=True)
    run("hdiutil", "attach", "-quiet", "-readonly", "-nobrowse", "-mountpoint", mount, image)
    try:
        source = mount / "DockPin.app/Contents"
        run("codesign", "--verify", "--strict", "--deep", source.parent)
        info = plistlib.loads((source / "Info.plist").read_bytes())
        run("ditto", source / "Frameworks", probe / "Frameworks")
    finally:
        run("hdiutil", "detach", "-quiet", mount)
    run("swiftc", "-swift-version", "6", "-F", probe / "Frameworks", "-Xlinker", "-rpath",
        "-Xlinker", "@executable_path/../Frameworks", ROOT / "Scripts/UpdateProbe.swift",
        "-o", probe / "MacOS/Probe")
    info["CFBundleExecutable"] = "Probe"
    return probe, info


def check_feed(work):
    probe, info = prepare_probe(work)
    home = work / "home"
    home.mkdir()
    directory = work / "feed"
    directory.mkdir()
    feed = (DIST / "appcast.xml").read_bytes()
    (directory / "appcast.xml").write_bytes(feed)
    (directory / "invalid.xml").write_bytes(feed.replace(b"<title>DockPin", b"<title>MockPin", 1))
    build = int(info["CFBundleVersion"])
    cases = [(build - 1, "appcast.xml", f"available {build}"),
             (build, "appcast.xml", "current"),
             (build - 1, "invalid.xml", "invalid signature")]
    handler = partial(SimpleHTTPRequestHandler, directory=str(directory))
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            for installed, filename, expected in cases:
                info["CFBundleVersion"] = str(installed)
                info["SUFeedURL"] = f"http://127.0.0.1:{server.server_port}/{filename}"
                (probe / "Info.plist").write_bytes(plistlib.dumps(info))
                run("codesign", "--force", "--sign", "-", probe.parent)
                result = run(probe / "MacOS/Probe", env=dict(os.environ, CFFIXED_USER_HOME=str(home)),
                             stdout=subprocess.PIPE, text=True, timeout=20)
                if result.stdout.strip() != expected:
                    raise RuntimeError(f"Expected {expected}, got {result.stdout!r}")
                print(f"Build {installed} with {filename} — {expected}")
        finally:
            server.shutdown()


if __name__ == "__main__":
    (ROOT / ".build").mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / ".build") as directory:
        check_feed(Path(directory))
