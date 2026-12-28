"""Draws the operator screen in a CODESYS project. Used by codesys_import.py.

Runs in the CODESYS script engine and needs CODESYS Visualization 4.10 or later.
The screen reads and writes PRG_Main only.

Setting a property by script takes about 10 MB that CODESYS does not give back, too
much for a whole screen. So one element of each kind is made by script, with a marker
in every property. It is exported, copied in the file with the real values, and the
file is imported as the finished screen. The property names are the ones that the
visualization editor shows in English.

Grey is normal. White means open or running. Colour is kept for abnormal states
(amber) and alarms (red).
"""
import io
import os
import re
import uuid
from xml.sax.saxutils import escape

import clr
clr.AddReference("System.Drawing")
clr.AddReference("PropertyView")
from System.Drawing import Color, Font, FontStyle  # noqa: E402
from _3S.CoDeSys.PropertyView import ColorFontView  # noqa: E402

NAME = "OperatorScreen"
CONTROL = "PRG_Main.fbControl."
FIELD = "PRG_Main.fbSim.stIn."
ALARMS = "PRG_Main.fbAlarms."

BACKGROUND = (212, 212, 212)
PANEL = (226, 226, 226)
OFF = (120, 120, 120)
ON = (255, 255, 255)
LINE = (110, 110, 110)
LIQUID = (160, 160, 160)
TEXT = (30, 30, 30)
DIM = (120, 120, 120)
AMBER = (255, 176, 0)
RED = (200, 0, 0)

TANK_FULL_L = 500.0
VALVE_NAMES = {
    "XV101": "XV-101 Water",
    "XV102": "XV-102 Caustic",
    "XV103": "XV-103 Acid",
    "XV104": "XV-104 Steam",
    "XV105": "XV-105 Tank drain",
    "XV110": "XV-110 Supply",
    "XV120": "XV-120 Drain",
    "XV121": "XV-121 Return",
}
ALARM_ROWS = [
    ("fbValve", "Valve fault"),
    ("fbPump", "Pump P-100 fault"),
    ("fbLowFlow", "Low supply flow"),
    ("fbInterlock", "Pump interlock"),
    ("fbNotClean", "Return water not clean"),
    ("fbTimeout", "Step took too long"),
    ("fbTankHigh", "Tank level high high"),
]
COMMANDS = ["Start", "Hold", "Restart", "Stop", "Abort", "Reset", "Ack"]


# Markers, one per property. Numbers that the screen itself never uses.
X, Y, WIDTH, HEIGHT = 7001, 7002, 7003, 7004
FONT_SIZE = 77
FILL, FRAME, ALARM_FILL, ALARM_FRAME, INK = [(1, 2, n) for n in range(3, 8)]
SHAPE = [("Position.X", X), ("Position.Y", Y), ("Position.Width", WIDTH),
         ("Position.Height", HEIGHT), ("Texts.Text", "@TEXT@")]
DRAWING = [
    ("Text properties.Horizontal alignment", "RIGHT"),
    ("Text variables.Text variable", "@VARIABLE@"),
    ("State variables.Invisible", "@HIDDEN@"),
    ("Color variables.Toggle color", "@SWITCH@"),
    ("Color variables.Normal state.Fill color", "@FILL@"),
    ("Color variables.Normal state.Frame color", "@FRAME@"),
    ("Font variables.Color", "@INK@"),
    ("Relative movement.Movement top-left.Y", "@MOVE@"),
    ("Appearance.Line style", "PS_HOLLOW"),
    ("Appearance.Fill attributes", "BS_HOLLOW"),
]
# Only written when the element uses them; otherwise CODESYS keeps its default.
OPTIONAL = ["@VARIABLE@", "@HIDDEN@", "@SWITCH@", "@FILL@", "@FRAME@", "@INK@", "@MOVE@",
            "PS_HOLLOW", "BS_HOLLOW"]
MEMBER = re.compile(r"(?ms)^( *)<Single Type=\"\{c694e3a2-[^\n]*\n.*?^\1</Single>\n")
ELEMENT = re.compile(r"(?ms)^( *)<Single Type=\"\{f86c2928-[^\n]*\n.*?^\1</Single>\n")


class Screen(object):
    """Collects the elements. finish() turns them into one visualization."""

    def __init__(self, app, element_type, event_type):
        self.app, self.types, self.events = app, element_type, event_type
        self.elements = []

    def element(self, kind, x, y, w, h, text="", size=10, bold=False, ink=TEXT, fill=PANEL,
                frame=LINE, switched=PANEL, switched_frame=LINE, align="LEFT", **optional):
        self.elements.append((kind, {
            X: x, Y: y, WIDTH: w, HEIGHT: h, X + WIDTH // 2: x + w // 2, Y + HEIGHT // 2: y + h // 2,
            argb(FILL): argb(fill), argb(FRAME): argb(frame),
            argb(ALARM_FILL): argb(switched), argb(ALARM_FRAME): argb(switched_frame),
            argb(INK): argb(ink), FONT_SIZE: size, "bold": bold, "RIGHT": align, "@TEXT@": text,
        }, optional))

    def box(self, x, y, w, h, fill, frame=None, kind="Rectangle", switch=None, switched=PANEL,
            hidden=None, move=None, fill_code=None, frame_code=None):
        """switch: expression that changes the fill to the colour in switched."""
        self.element(kind, x, y, w, h, fill=fill, frame=frame or fill, switched=switched,
                     switched_frame=frame or switched, SWITCH=switch, HIDDEN=hidden, MOVE=move,
                     FILL=fill_code, FRAME=frame_code)

    def text(self, x, y, w, h, text, variable=None, size=10, bold=False, ink=TEXT,
             align="LEFT", hidden=None, ink_code=None):
        self.element("Rectangle", x, y, w, h, text, size, bold, ink, align=align,
                     VARIABLE=variable, HIDDEN=hidden, INK=ink_code, hollow=True)

    def button(self, x, y, w, h, text, tap=None, code=None):
        """tap: variable that is TRUE while the button is pressed. code: runs on a click."""
        self.element("TapButton" if tap else "CodeButton", x, y, w, h, text, 11, True,
                     fill=(190, 190, 190), TAP=tap, CODE=code)

    def pipe(self, *points):
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            self.box(min(x1, x2) - 2, min(y1, y2) - 2, abs(x2 - x1) + 4, abs(y2 - y1) + 4, LINE)

    def valve(self, tag, x, y, dx=-50, align="HCENTER"):
        """x, y is the centre. dx places the texts."""
        is_open, is_closed = FIELD + "x%s_Open" % tag, FIELD + "x%s_Closed" % tag
        self.box(x - 12, y - 9, 24, 18, OFF, TEXT, switch=is_open, switched=ON)
        self.text(x + dx, y - 27, 120, 16, VALVE_NAMES[tag], align=align, size=9)
        self.text(x + dx, y + 11, 120, 15, "%s",
                  choose(is_open, is_closed, "'MOVING'", "'CLOSED'", "'OPEN'", "'SWITCH ERROR'"),
                  align=align, size=8)

    def value(self, x, y, tag, form, variable):
        self.box(x, y, 142, 22, PANEL, LINE)
        self.text(x + 4, y, 50, 22, tag, size=9)
        self.text(x + 52, y, 86, 22, form, variable, bold=True, align="RIGHT")

    def finish(self, folder):
        visu = self.app.create_visualobject(NAME)
        kinds = ["Rectangle", "RoundedRectangle", "Ellipse", "TapButton", "CodeButton"]
        for kind in kinds:
            self.make_template(visu, kind)
        file_name = os.path.join(folder, NAME + ".export")
        visu.export_native(file_name)
        visu.remove()
        with io.open(file_name, encoding="utf-8-sig") as f:
            xml = f.read().replace("\r\n", "\n")
        found = list(ELEMENT.finditer(xml))
        if len(found) != len(kinds):
            raise RuntimeError("screen template: %d elements in the export" % len(found))
        templates = dict(zip(kinds, [m.group(0) for m in found]))
        body = [fill_template(templates[kind], number, values, optional)
                for number, (kind, values, optional) in enumerate(self.elements)]
        with io.open(file_name, "w", encoding="utf-8") as f:
            f.write(xml[:found[0].start()] + u"".join(body) + xml[found[-1].end():])
        self.app.import_native(file_name)
        if not self.app.find(NAME, False):
            raise RuntimeError("the screen was not imported")

    def make_template(self, visu, kind):
        button = kind.endswith("Button")
        element = visu.visual_element_list.add_element(
            getattr(self.types, "Button" if button else kind))
        font = ColorFontView(color(INK), Font("Arial", FONT_SIZE, FontStyle.Bold))
        font.FontName = font.WindowsFontName = "Arial"  # not filled in by the constructor
        values = SHAPE + [("Text properties.Font", font)]
        if button:
            values.append(("Colors.Color", color(FILL)))
        else:
            values += DRAWING + [("Colors.%s state.%s color" % names, color(marker))
                                 for names, marker in ((("Normal", "Fill"), FILL),
                                                       (("Normal", "Frame"), FRAME),
                                                       (("Alarm", "Fill"), ALARM_FILL),
                                                       (("Alarm", "Frame"), ALARM_FRAME))]
        if kind == "TapButton":
            values.append(("Input configuration.Tap.Variable", "@TAP@"))
        for name, value in values:
            element.set_property(name, value)
        if kind == "CodeButton":
            element.add_input_action(visu.input_action_factory.create_execute_st_code("@CODE@"),
                                     self.events.OnMouseClick)


def fill_template(xml, number, values, optional):
    used = dict(("@%s@" % k, v) for k, v in optional.items() if v)
    if optional.get("hollow"):
        used["PS_HOLLOW"], used["BS_HOLLOW"] = "PS_HOLLOW", "BS_HOLLOW"

    def member(match):
        block = match.group(0)
        if ">%s<" % FONT_SIZE in block:
            block = block.replace('<Single Type="uint">2<',
                                  '<Single Type="uint">%d<' % (2 if values["bold"] else 0))
        for marker in OPTIONAL:
            if ">%s<" % marker in block and marker not in used:
                return ""
        return block

    xml = MEMBER.sub(member, xml)
    table = dict((str(k), v) for k, v in values.items())
    table.update(used)
    xml = re.sub(r">(%s)<" % "|".join(re.escape(k) for k in table),
                 lambda m: ">%s<" % escape(u"%s" % table[m.group(1)]), xml)
    for name, value in (("VisualElementIdentifier", "GenElemInst_%d" % (number + 1)),
                        ("VisualElementId", number),
                        ("VisualElementIdentification", uuid.uuid4())):
        xml = re.sub(r'(<Single Name="%s" Type="[^"]*">)[^<]*' % name,
                     lambda m: m.group(1) + str(value), xml)
    return xml


def color(rgb):
    return Color.FromArgb(255, *rgb)


def argb(rgb):
    return 0xFF000000 + rgb[0] * 65536 + rgb[1] * 256 + rgb[2]


def dword(rgb):
    return "DWORD#16#%08X" % argb(rgb)


def choose(first, second, neither, only_second, only_first, both):
    """ST expression that picks one of four values from two BOOLs."""
    return "SEL(%s, SEL(%s, %s, %s), SEL(%s, %s, %s))" % (
        first, second, neither, only_second, second, only_first, both)


def draw_process(s):
    s.box(10, 50, 700, 480, BACKGROUND, LINE)
    # Pipes first, so that the equipment covers their ends.
    for y in (120, 185, 250, 315):
        s.pipe((30, y), (170, y))
    s.pipe((200, 400), (200, 515))
    s.pipe((262, 400), (262, 440), (695, 440), (695, 80), (560, 80), (560, 120))
    s.pipe((560, 300), (560, 365), (290, 365))
    s.pipe((560, 365), (670, 365))

    # Tank, 0 to 500 L
    s.box(170, 100, 120, 300, PANEL, TEXT)
    s.box(172, 102, 116, 296, LIQUID,
          move="LIMIT(0, REAL_TO_INT(296.0 * (1.0 - %srLT100_L / %s)), 296)" % (FIELD, TANK_FULL_L))
    s.box(170, 131, 120, 2, RED)
    s.text(174, 113, 80, 16, "HH 450 L", size=8)
    s.text(170, 78, 120, 20, "T-100 CIP tank", bold=True, align="HCENTER")
    s.value(300, 110, "LT-100", "%.0f L", FIELD + "rLT100_L")
    s.value(300, 136, "TT-100", u"%.1f \u00b0C", FIELD + "rTT100_C")

    for tag, y in (("XV101", 120), ("XV102", 185), ("XV103", 250), ("XV104", 315)):
        s.valve(tag, 90, y)
    s.valve("XV105", 200, 484, dx=20, align="LEFT")

    # Pump and supply line
    running = FIELD + "xP100_Running"
    s.box(325, 422, 36, 36, OFF, TEXT, kind="Ellipse", switch=running, switched=ON)
    s.text(318, 402, 50, 18, "P-100", bold=True, align="HCENTER", size=9)
    s.text(303, 460, 80, 16, "%.0f %%", CONTROL + "stOut.rP100_Speed_pct", align="HCENTER")
    s.text(303, 476, 80, 16, "%s", "SEL(" + running + ", 'STOPPED', 'RUNNING')",
           align="HCENTER", size=8)
    s.valve("XV110", 450, 440, dx=-60)
    s.value(540, 452, "FT-100", "%.0f L/min", FIELD + "rFT100_Lmin")

    # Vessel and return line
    s.box(500, 120, 120, 180, PANEL, TEXT, kind="RoundedRectangle")
    s.text(500, 180, 120, 20, "Vessel", bold=True, align="HCENTER")
    s.text(500, 202, 120, 20, "%.0f L", "PRG_Main.fbSim.rVessel_L", align="HCENTER")
    s.valve("XV121", 350, 365, dx=-60)
    s.valve("XV120", 625, 365, dx=-60)
    s.value(400, 310, "TT-101", u"%.1f \u00b0C", FIELD + "rTT101_C")
    s.value(400, 334, "AT-100", "%.2f mS/cm", FIELD + "rAT100_mScm")


def draw_status(s):
    state = CONTROL + "eState"
    normal = " OR ".join("%s = E_PackMLState.%s" % (state, n) for n in ("IDLE", "EXECUTE", "COMPLETE"))
    fault = CONTROL + "eFault <> E_FaultCode.NONE"
    wash = CONTROL + "rWashTarget_s > 0.0"
    s.box(720, 50, 294, 216, PANEL, LINE)
    s.text(730, 56, 100, 34, "Skid state")
    s.box(830, 58, 176, 30, ON, LINE, switch="NOT (%s)" % normal, switched=AMBER)
    s.text(830, 58, 176, 30, "%s", "PRG_Main.fbTexts.sState", size=14, bold=True, align="HCENTER")
    s.text(730, 96, 100, 26, "Phase")
    s.text(830, 96, 180, 26, "%s", "PRG_Main.fbTexts.sPhase", bold=True)
    s.text(730, 126, 100, 26, "Step")
    s.text(830, 126, 180, 26, "%s", "PRG_Main.fbTexts.sStep", bold=True)
    s.text(730, 156, 100, 26, "Wash time")
    s.text(830, 156, 56, 26, "%.0f s", CONTROL + "rWashed_s", bold=True, hidden="NOT (%s)" % wash)
    s.text(888, 156, 120, 26, "of %.0f s", CONTROL + "rWashTarget_s", hidden="NOT (%s)" % wash)
    s.text(830, 156, 100, 26, "-", bold=True, hidden=wash)
    s.text(730, 192, 100, 20, "Active fault")
    s.box(730, 216, 276, 38, PANEL, LINE, switch=fault, switched=RED)
    s.text(738, 216, 262, 38, "%s", "PRG_Main.fbTexts.sFault", size=12, bold=True,
           ink_code="SEL(%s, %s, %s)" % (fault, dword(TEXT), dword(ON)))


def draw_alarms(s):
    s.box(720, 276, 294, 254, PANEL, LINE)
    s.text(730, 280, 270, 24, "Alarms", bold=True)
    for row, (block, name) in enumerate(ALARM_ROWS):
        y = 306 + 31 * row
        active, unacked = ALARMS + block + ".xActive", ALARMS + block + ".xUnacked"
        ink = choose(active, unacked, dword(DIM), dword(TEXT), dword(RED), dword(ON))
        s.box(728, y, 278, 27, PANEL,
              fill_code=choose(active, unacked, dword(PANEL), dword(AMBER), dword(PANEL), dword(RED)),
              frame_code=choose(active, unacked, dword(PANEL), dword(AMBER), dword(RED), dword(RED)))
        s.text(734, y, 146, 27, name, size=9, ink_code=ink)
        s.text(880, y, 122, 27, "%s", choose(
            active, unacked, "'Normal'", "'CLEARED, NOT ACK'", "'ACTIVE, ACK'",
            "'ACTIVE, NOT ACK'"), size=8, align="RIGHT", ink_code=ink)


def draw_commands(s):
    s.box(10, 540, 700, 70, PANEL, LINE)
    for i, name in enumerate(COMMANDS):
        s.button(20 + 98 * i, 552, 90, 46, name, tap="PRG_Main.xCmd" + name)
    s.box(720, 540, 294, 70, PANEL, LINE)
    s.text(730, 543, 190, 20, "Simulation speed", size=9)
    s.text(930, 543, 76, 20, "x %d", "PRG_Main.iSpeedUp", bold=True, align="RIGHT")
    for i, speed in enumerate((1, 10, 50)):
        s.button(730 + 94 * i, 566, 86, 36, "x %d" % speed, code="PRG_Main.iSpeedUp := %d;" % speed)


def draw(app, element_type, event_type, folder):
    s = Screen(app, element_type, event_type)
    s.box(0, 0, 1024, 620, BACKGROUND)
    s.text(14, 8, 500, 34, "CIP skid", size=18, bold=True)
    s.text(514, 8, 500, 34, "Simulated process", ink=DIM, align="RIGHT")
    draw_process(s)
    draw_status(s)
    draw_alarms(s)
    draw_commands(s)
    s.finish(folder)
    return "%s, %d elements" % (NAME, len(s.elements))
