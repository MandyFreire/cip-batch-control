"""Turns a function block with a textual SFC body into PLCopen XML.

CODESYS stores SFC as a drawing, so it cannot be pasted as text like the other
objects. tools/codesys_import.py calls build_xml() and imports the result.
Runs in Python 3 and in the CODESYS script engine (IronPython).

Handles a single sequence of steps that ends with a jump, which is what the CIP
recipe needs.
"""
from __future__ import print_function

import io
import re
import sys
from xml.sax.saxutils import escape

NS = "http://www.plcopen.org/xml/tc6_0200"
XHTML = "http://www.w3.org/1999/xhtml"
X, DY = 20, 6


def has_sfc(text):
    return re.search(r"^INITIAL_STEP\b", text, re.M) is not None


def parse(text):
    """Returns (steps, initial step, {step: (next step, condition)}, actions)."""
    steps, initial, moves = [], None, {}
    pattern = r"^(INITIAL_STEP|STEP)\s+(\w+)\s*:(.*?)END_STEP"
    for kind, name, body in re.findall(pattern, text, re.M | re.S):
        steps.append((name, re.findall(r"(\w+)\s*\(\s*N\s*\)\s*;", body)))
        if kind == "INITIAL_STEP":
            initial = name
    pattern = r"^TRANSITION\s+FROM\s+(\w+)\s+TO\s+(\w+)\s*:=(.*?);\s*END_TRANSITION"
    for source, target, condition in re.findall(pattern, text, re.M | re.S):
        if source in moves:
            raise ValueError("step %s has two transitions" % source)
        moves[source] = (target, condition.strip())
    actions = re.findall(r"^ACTION\s+(\w+)\s*:[ \t]*\n(.*?)^END_ACTION", text, re.M | re.S)
    return steps, initial, moves, actions


def sequence(steps, initial, moves):
    """Steps in running order, and the step the last one jumps to."""
    order, name = [], initial
    while name not in order:
        order.append(name)
        name = moves[name][0]
    if len(order) != len(steps):
        raise ValueError("the chart is not a single sequence")
    return order, name


def variables(text):
    out = []
    for tag, section in (("inputVars", "VAR_INPUT"), ("outputVars", "VAR_OUTPUT")):
        block = re.search(r"^%s\b(.*?)^END_VAR" % section, text, re.M | re.S)
        if not block:
            continue
        out.append("<%s>" % tag)
        for name, kind in re.findall(r"^\s*(\w+)\s*:\s*(BOOL|INT|REAL)\b", block.group(1), re.M):
            out.append('<variable name="%s"><type><%s/></type></variable>' % (name, kind))
        out.append("</%s>" % tag)
    return out


def st(code):
    return '<ST><xhtml xmlns="%s">%s</xhtml></ST>' % (XHTML, escape(code))


def dedent(code):
    lines = code.rstrip().split("\n")
    margin = min(len(l) - len(l.lstrip()) for l in lines if l.strip())
    return "\n".join(l[margin:] for l in lines)


def flag_settings(text):
    """Marks the SFC flags the block declares itself as used, not auto-declared."""
    flags = re.findall(r"^\s*SFC(Init|Reset|Pause)\s*:\s*BOOL", text, re.M)
    return ('<addData><data name="http://www.3s-software.com/plcopenxml/sfcsettings" '
            'handleUnknown="implementation"><SFCSettings><LibTitle>IecSfc</LibTitle>'
            '<LibCompany>System</LibCompany><LibVersion>3.4.2.0</LibVersion>'
            '<LibNamespace>IecSfc</LibNamespace><CalcActiveTransOnly>false</CalcActiveTransOnly>'
            '<UseDefaults>false</UseDefaults><Flags>%s</Flags></SFCSettings></data></addData>'
            % "".join('<%s Declare="false" Use="true"/>' % f for f in flags))


def build_xml(text):
    name = re.search(r"^FUNCTION_BLOCK\s+(\w+)", text, re.M).group(1)
    steps, initial, moves, actions = parse(text)
    order, jump = sequence(steps, initial, moves)
    acts = dict(steps)

    chart, ident, previous = [], 0, None
    for k, step in enumerate(order):
        y = 2 + k * 2 * DY
        step_id, trans_id, block_id, cond_id = ident, ident + 1, ident + 2, ident + 3
        ident += 4
        link = ""
        if previous is not None:
            link = '<connectionPointIn><connection refLocalId="%d"/></connectionPointIn>' % previous
        chart.append(
            '<step localId="%d" name="%s" initialStep="%s"><position x="%d" y="%d"/>%s'
            '<connectionPointOut formalParameter="sfc"/>'
            '<connectionPointOutAction formalParameter="action"/></step>' % (
                step_id, step, "true" if step == initial else "false", X, y, link))
        if acts[step]:
            chart.append(
                '<actionBlock localId="%d"><position x="%d" y="%d"/><connectionPointIn>'
                '<connection refLocalId="%d" formalParameter="action"/></connectionPointIn>' % (
                    block_id, X + 15, y, step_id))
            for a in acts[step]:
                chart.append(
                    '<action localId="%d" qualifier="N"><relPosition x="0" y="0"/>'
                    '<reference name="%s"/></action>' % (block_id, a))
            chart.append("</actionBlock>")
        # CODESYS reads the condition from a connected inVariable, not from inline ST.
        chart.append(
            '<inVariable localId="%d"><position x="%d" y="%d"/><connectionPointOut/>'
            '<expression>%s</expression></inVariable>' % (
                cond_id, X - 10, y + DY, escape(moves[step][1])))
        chart.append(
            '<transition localId="%d"><position x="%d" y="%d"/><connectionPointIn>'
            '<connection refLocalId="%d" formalParameter="sfc"/></connectionPointIn>'
            '<condition><connectionPointIn><connection refLocalId="%d"/></connectionPointIn>'
            '</condition></transition>' % (trans_id, X, y + DY, step_id, cond_id))
        previous = trans_id
    chart.append(
        '<jumpStep localId="%d" targetName="%s"><position x="%d" y="%d"/><connectionPointIn>'
        '<connection refLocalId="%d"/></connectionPointIn></jumpStep>' % (
            ident, jump, X, 2 + len(order) * 2 * DY, previous))

    stamp = "2000-01-01T00:00:00"
    out = ['<?xml version="1.0" encoding="utf-8"?>', '<project xmlns="%s">' % NS,
           '<fileHeader companyName="" productName="cip-batch-control" productVersion="1" '
           'creationDateTime="%s"/>' % stamp,
           '<contentHeader name="%s" modificationDateTime="%s"><coordinateInfo>' % (name, stamp)]
    for lang in ("fbd", "ld", "sfc"):
        out.append('<%s><scaling x="1" y="1"/></%s>' % (lang, lang))
    out += ["</coordinateInfo></contentHeader>", "<types><dataTypes/><pous>",
            '<pou name="%s" pouType="functionBlock">' % name, "<interface>"]
    out += variables(text)
    out += ["</interface>", "<actions>"]
    for a, code in actions:
        out.append('<action name="%s"><body>%s</body></action>' % (a, st(dedent(code))))
    out += ["</actions>", "<body><SFC>"] + chart + ["</SFC></body>", flag_settings(text), "</pou>",
            "</pous></types>", "<instances><configurations/></instances>", "</project>"]
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    with io.open(sys.argv[1], encoding="utf-8") as f:
        print(build_xml(f.read()))
