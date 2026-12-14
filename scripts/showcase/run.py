"""Build an isolated Connect IQ simulator app from the release sources."""
import os
from pathlib import Path
import shutil
import signal
import struct
import subprocess
import tempfile
import sys
import time
import uuid
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[2]
TOOLS = Path(__file__).resolve().parent
OUTPUT = ROOT / ".private/store-assets"
WORK = OUTPUT / "work"
SDK = Path(os.environ["CONNECTIQ_SDK"]).resolve() / "bin"
TARGET = "instinct2"
SIMULATOR = SDK / "ConnectIQ.app/Contents/MacOS/simulator"


def overlay_text(path, old, new):
    original = path.read_text()
    if old not in original:
        raise RuntimeError(f"Showcase adapter no longer matches {path.name}")
    path.write_text(original.replace(old, new))


def build(scenario, tour=""):
    directory = WORK / (f"capture-{tour}" if tour else scenario)
    directory.mkdir(parents=True, exist_ok=True)
    for name in ("source", "resources"):
        generated = directory / name
        if generated.exists():
            shutil.rmtree(generated)
        shutil.copytree(ROOT / name, generated)
    shutil.copy2(ROOT / "monkey.jungle", directory)
    manifest = (ROOT / "manifest.xml").read_text()
    app = ET.fromstring(manifest).find("{http://www.garmin.com/xml/connectiq}application")
    release_id = app.attrib["id"]
    showcase_id = uuid.uuid5(uuid.UUID(release_id), f"BatteryLab showcase/{scenario}").hex
    if showcase_id == release_id:
        raise RuntimeError("Showcase and release UUIDs must differ.")
    manifest = manifest.replace(release_id, showcase_id, 1)
    if tour != "glance":
        # Keep the foreground UI identical. The simulator watch-app host has
        # room for the fixture writer and the normal widget code together.
        manifest = manifest.replace('type="widget"', 'type="watch-app"', 1)
    (directory / "manifest.xml").write_text(manifest)
    source = directory / "source"
    fixture = (TOOLS / "ShowcaseView.mc").read_text()
    (source / "ShowcaseView.mc").write_text(
        fixture.replace("@SCENARIO@", scenario).replace("@TOUR@", tour)
    )
    app_path = source / "BatteryLabApp.mc"
    overlay_text(app_path, "        CoreEngine.observe(1);\n        CoreEngine.schedule();\n"
                 "        CoreEngine.syncActivityRegistration();\n        var v=new MainView();",
                 "        var v=new ShowcaseView();")
    overlay_text(app_path, "    function getServiceDelegate() { return [new BatteryService()]; }\n", "")
    if tour != "glance":
        overlay_text(app_path, "    function getGlanceView() { return [new BatteryGlance()]; }\n", "")
    for filename in ("MainView.mc", "BatteryGlance.mc", "AnalyticsEngine.mc"):
        overlay_text(source / filename, "System.getSystemStats()", "ShowcaseInputs.stats()")
        overlay_text(source / filename, "Time.now().value()", "ShowcaseInputs.now()")
    overlay_text(source / "HistoryStore.mc", "Time.now().value()", "ShowcaseInputs.now()")
    overlay_text(source / "BatteryGlance.mc", "dc.clear();", 'dc.clear(); System.println("SHOWCASE GLANCE");')
    program = directory / f"BatteryLab-showcase-{scenario}.prg"
    subprocess.run(
        [SDK / "monkeyc", "-f", "monkey.jungle", "-d", TARGET, "-y",
         os.environ["CONNECTIQ_KEY"], "-r", "-l", "0", "-O", "3z", "-o", program],
        cwd=directory, check=True,
    )
    return program


def start_simulator():
    # Restart only this exact SDK executable. monkeydo can retain the previous
    # program's debugger connection even after its widget has been closed.
    listing = subprocess.check_output(["/bin/ps", "-axo", "pid=,comm="], text=True)
    for line in listing.splitlines():
        pid, command = line.strip().split(maxsplit=1)
        if Path(command).resolve() == SIMULATOR:
            os.kill(int(pid), signal.SIGTERM)
            time.sleep(2)
    subprocess.run([SDK / "connectiq"], check=True)
    for _ in range(30):
        if str(SIMULATOR) in subprocess.check_output(["/bin/ps", "-axo", "comm="], text=True):
            time.sleep(2)
            return
        time.sleep(1)
    raise RuntimeError("The Connect IQ Simulator did not start.")


def simulator_action(*arguments):
    subprocess.run(["/usr/bin/osascript", TOOLS / "simulator.applescript", *arguments],
                   check=True, stdout=subprocess.DEVNULL, timeout=10)


def launch(program):
    start_simulator()
    log = program.with_suffix(".log")
    with log.open("w") as output:
        process = subprocess.Popen([SDK / "monkeydo", program, TARGET], stdin=subprocess.DEVNULL,
                                   stdout=output, stderr=subprocess.STDOUT, start_new_session=True)
    return process, log


def wait_for(process, log, markers, timeout=25):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        content = log.read_text()
        if any(error in content for error in ("SHOWCASE ERROR", "Error:", "Encountered an app crash")):
            break
        if all(marker in content for marker in markers):
            return
        if process.poll() is not None:
            break
        time.sleep(0.15)
    raise RuntimeError(f"Expected simulator frames did not render. See {log}")


def capture_image(name, *, publish=True):
    folder = OUTPUT / "screenshots"
    if not publish:
        folder /= "review"
    folder.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="capture-", dir=WORK) as temporary:
        simulator_action("capture", temporary, name)
        capture = Path(temporary) / f"{name}.png"
        for _ in range(15):
            if capture.is_file():
                break
            time.sleep(0.2)
        if not capture.is_file():
            raise RuntimeError("Garmin did not export a PNG. Use File > Save Screen Capture.")
        with capture.open("rb") as image:
            header = image.read(24)
        if (header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR"
                or struct.unpack(">II", header[16:24]) != (176, 176)
                or capture.stat().st_size >= 150_000):
            raise RuntimeError(f"Unexpected screenshot format or size for {name}")
        destination = folder / capture.name
        shutil.copy2(capture, destination)
        if publish:
            images = ROOT / "images"
            images.mkdir(exist_ok=True)
            shutil.copy2(capture, images / capture.name)
        print(f"{destination.relative_to(ROOT)}: 176 × 176, {destination.stat().st_size} B",
              flush=True)


CAPTURE_SCENES = {
    "normal": (("01-battery-overview", True), ("02-history", True),
               ("drain-partial", False), ("04-forecast", True), ("06-day-night", True)),
    "coverage": (("03-drain", True),),
    "charging": (("05-charging", True),),
    "insight": (("07-insights", True),),
}


def capture_scene(scene):
    if scene == "glance":
        process, log = launch(build("normal", "glance"))
        wait_for(process, log, ["SHOWCASE GLANCE"])
        # The simulator mask covers part of its selected widget glance.
        capture_image("08-glance", publish=False)
        return
    if scene in ("charging", "learning"):
        process, log = launch(build(scene))
        wait_for(process, log, [f"SHOWCASE READY {scene}"])
        name, publish = CAPTURE_SCENES[scene][0] if scene == "charging" else ("learning", False)
        capture_image(name, publish=publish)
        return
    process, log = launch(build(scene, scene))
    for name, publish in CAPTURE_SCENES[scene]:
        wait_for(process, log, [f"SHOWCASE FRAME {name}"], timeout=50)
        time.sleep(0.3)
        capture_image(name, publish=publish)


def capture_showcase(selected):
    available = (*CAPTURE_SCENES, "glance", "learning")
    if any(scene not in available for scene in selected):
        raise SystemExit(f"Capture scenes: {', '.join(available)}")
    interactive = build("normal")
    failures = []
    try:
        for scene in selected or available:
            try:
                capture_scene(scene)
            except (RuntimeError, subprocess.SubprocessError) as error:
                failures.append(scene)
                print(f"Capture of {scene}: {error}", file=sys.stderr)
    finally:
        process, log = launch(interactive)
        wait_for(process, log, ["SHOWCASE READY normal"])
        print(f"Interactive BatteryLab is open on {TARGET}. Runtime log: {log.relative_to(ROOT)}")
    if failures:
        raise SystemExit(f"Could not capture: {', '.join(failures)}")


def main():
    WORK.mkdir(parents=True, exist_ok=True)
    command = sys.argv[1]
    if command == "capture":
        capture_showcase(sys.argv[2:])
        return
    process, log = launch(build(command))
    wait_for(process, log, [f"SHOWCASE READY {command}"])
    print(f"Interactive BatteryLab is open on {TARGET}. Runtime log: {log.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
