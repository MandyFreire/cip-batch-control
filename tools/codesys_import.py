"""Builds a CODESYS project from src/ and can run the tests in simulation mode.

This file runs in the CODESYS script engine (IronPython), not in normal Python.
From a command prompt, with the folder and profile name of your installation:

    CODESYS.exe --profile="<profile name>" --noUI
        --runscript="<repo>\\tools\\codesys_import.py"
        --scriptargs:"--test"

Options in --scriptargs:
    --test        run PRG_Tests in simulation mode and read the result
    --out=FOLDER  where the project and codesys_report.txt go (default: build/)
    --base=FILE   import into a copy of this project instead of a new one. For
                  CODESYS-based tools whose PLCs need the vendor's project wizard

The .st files are the source. The project is created again on every run.
"""
from __future__ import print_function

import io
import os
import re
import shutil
import sys
import time
import traceback

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(sys.argv[0])))
SRC = os.path.join(ROOT, "src")
sys.path.insert(0, os.path.join(ROOT, "tools"))
from sfc_to_plcopen import build_xml, has_sfc  # noqa: E402

TASK_INTERVAL_MS = "100"
TEST_TIMEOUT_S = 900
STANDARD_LIBRARY = "Standard, * (System)"

# Tried in this order. The newest installed version is used.
DEVICES = [
    (4096, "0000 0004", "CODESYS Control Win V3 x64"),
    (4096, "0000 0001", "CODESYS Control Win V3"),
    (4097, "0000 000a", "Simulation Device x64"),
    (4097, "0000 0002", "Simulation Device"),
]


class Report(object):
    """Prints each line and keeps a copy in a file."""

    def __init__(self, path):
        self.file = io.open(path, "w", encoding="utf-8")

    def line(self, text):
        text = u"%s" % text
        print(text)
        self.file.write(text + u"\n")
        self.file.flush()


def read_sources():
    """Returns [(name, kind, declaration, implementation)], types first."""
    objects = []
    for folder, _, files in os.walk(SRC):
        for file_name in files:
            if not file_name.endswith(".st"):
                continue
            with io.open(os.path.join(folder, file_name), encoding="utf-8") as f:
                text = f.read().replace("\r\n", "\n")
            objects.append(split_source(file_name[:-3], text))
    order = {"DUT": 0, "GVL": 1, "FUNCTION_BLOCK": 2, "SFC": 2, "PROGRAM": 3}
    return sorted(objects, key=lambda o: (order[o[1]], o[0]))


def split_source(name, text):
    match = re.search(r"^(TYPE|VAR_GLOBAL|FUNCTION_BLOCK|PROGRAM)\b", text, re.M)
    if not match:
        raise ValueError("%s.st: unknown object type" % name)
    keyword = match.group(1)
    if keyword == "TYPE":
        return name, "DUT", text, None
    if keyword == "VAR_GLOBAL":
        return name, "GVL", text, None
    end = re.search(r"^END_%s\s*\Z" % keyword, text, re.M)
    if keyword == "FUNCTION_BLOCK" and has_sfc(text):
        return name, "SFC", text[:text.index("INITIAL_STEP")].rstrip() + "\n", build_xml(text)
    blocks = list(re.finditer(r"^END_VAR[ \t]*$", text, re.M))
    if not end or not blocks:
        raise ValueError("%s.st: END_%s or END_VAR not found" % (name, keyword))
    cut = blocks[-1].end()
    return name, keyword, text[:cut] + "\n", text[cut:end.start()].strip("\n") + "\n"


def find_device():
    installed = [d.device_id for d in device_repository.get_all_devices()]
    for dev_type, dev_id, name in DEVICES:
        found = [d for d in installed if d.type == dev_type and d.id.lower() == dev_id]
        if found:
            newest = max(found, key=lambda d: [int(n) for n in re.findall(r"\d+", d.version)])
            return newest, name
    raise RuntimeError("no soft PLC or simulation device in the device repository")


def find_plc(project):
    return [o for o in project.get_children(False) if o.is_device][0]


def add_standard_library(app):
    """R_TRIG lives here. Projects made by a wizard already have it."""
    libraries = app.get_library_manager()
    if not any(re.match(r"#?Standard(,|$)", name) for name in libraries.get_libraries()):
        libraries.add_placeholder("Standard", STANDARD_LIBRARY)


def import_sfc(app, folder, name, declaration, xml):
    file_name = os.path.join(folder, name + ".xml")
    with io.open(file_name, "w", encoding="utf-8") as f:
        f.write(u"%s" % xml)
    app.import_xml(file_name)
    app.find(name, False)[0].textual_declaration.replace(declaration)


def create_project(path, base, report):
    if os.path.exists(path):
        os.remove(path)
    if base:
        shutil.copyfile(base, path)
        project = projects.open(path)
    else:
        device, _ = find_device()
        project = projects.create(path, True)
        project.add("PLC", device.type, device.id, device.version)
    plc = find_plc(project).get_device_identification()
    report.line("Device: type %s, id %s, version %s" % (plc.type, plc.id, plc.version))
    app = project.active_application

    add_standard_library(app)
    count = 0
    for name, kind, declaration, implementation in read_sources():
        if kind == "SFC":
            import_sfc(app, os.path.dirname(path), name, declaration, implementation)
            count += 1
            continue
        if kind == "DUT":
            obj = app.create_dut(name)
        elif kind == "GVL":
            obj = app.create_gvl(name)
        elif kind == "FUNCTION_BLOCK":
            obj = app.create_pou(name, PouType.FunctionBlock)
        else:
            obj = app.create_pou(name, PouType.Program)
        obj.textual_declaration.replace(declaration)
        if implementation is not None:
            obj.textual_implementation.replace(implementation)
        count += 1
    report.line("Objects created: %d" % count)

    found = app.find("MainTask", True)
    task = found[0] if found else app.create_task_configuration().create_task("MainTask")
    task.kind_of_task = KindOfTask.Cyclic
    task.interval = TASK_INTERVAL_MS
    task.interval_unit = "ms"
    task.pous.add("PRG_Main")
    task.pous.add("PRG_Tests")
    if hasattr(app, "create_visualobject"):
        import operator_screen
        report.line("Screen created: %s" % operator_screen.draw(
            app, VisualElementType, InputActionEventType, os.path.dirname(path)))
    else:
        report.line("Screen left out: this version cannot create one by script")
    project.save()
    return project, app


def build(app, report):
    """Returns the number of errors."""
    for category in system.get_message_categories(True):
        system.clear_messages(category)
    app.generate_code()  # one full build: a second one would hide its warnings
    errors = warnings = 0
    for category in system.get_message_categories(True):
        for msg in system.get_message_objects(category):
            severity = str(msg.severity)
            if "Error" in severity:
                errors += 1
            elif "Warning" in severity:
                warnings += 1
            where = msg.object.get_name(False) if msg.object else "-"
            number = "%s%s" % (msg.prefix or "", msg.number or "")
            report.line("  [%s] %s %s %s: %s" % (
                severity, number, where, msg.position_text or "", msg.text))
    report.line("Build: %d errors, %d warnings" % (errors, warnings))
    return errors


def read_int(session, expression):
    """Online values come with their type, for example INT#85."""
    return int(session.read_value(expression).split("#")[-1])


def run_tests(project, app, report):
    """Runs PRG_Tests in simulation mode. Returns True if everything passed."""
    plc = find_plc(project)
    plc.set_simulation_mode(True)
    if not plc.get_simulation_mode():
        raise RuntimeError("simulation mode is off, tests not started")
    report.line("Simulation mode: on")
    session = online.create_online_application(app)
    session.login(OnlineChangeOption.Never, False)
    try:
        session.start()
        start = time.time()
        while session.read_value("PRG_Tests.xDone").upper() != "TRUE":
            if time.time() - start > TEST_TIMEOUT_S:
                raise RuntimeError("PRG_Tests.xDone still FALSE after %d s, scenarios %s and %s" % (
                    TEST_TIMEOUT_S, session.read_value("PRG_TestsRinse.iScenario"),
                    session.read_value("PRG_TestsCip.iScenario")))
            system.delay(500)
        passed = read_int(session, "PRG_Tests.iPassed")
        failed = read_int(session, "PRG_Tests.iFailed")
        first = session.read_value("PRG_Tests.sFirstFailed")
        report.line("Tests: iPassed = %s, iFailed = %s, sFirstFailed = %s (%.0f s)" % (
            passed, failed, first, time.time() - start))
        session.stop()
    finally:
        session.logout()
    return failed == 0 and passed > 0


def main():
    options = sys.argv[1:]
    out = os.path.join(ROOT, "build")
    base = None
    for option in options:
        if option.startswith("--out="):
            out = option[len("--out="):]
        elif option.startswith("--base="):
            base = option[len("--base="):]
    if not os.path.isdir(out):
        os.makedirs(out)
    report = Report(os.path.join(out, "codesys_report.txt"))
    ok = False
    try:
        report.line("Script engine: %s" % sys.version)
        project, app = create_project(os.path.join(out, "cip-batch-control.project"), base, report)
        ok = build(app, report) == 0
        if ok and "--test" in options:
            ok = run_tests(project, app, report)
        project.save()
        project.close()
    except Exception:
        ok = False
        report.line(traceback.format_exc())
    report.line("Result: %s" % ("OK" if ok else "FAILED"))


main()
