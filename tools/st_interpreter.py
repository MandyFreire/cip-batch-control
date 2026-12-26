"""Small interpreter for the Structured Text subset used in this repository.

It translates the .st files to Python and checks names and types on the way.
It lets the tests run on any machine and in CI. It does not replace a build in
CODESYS, which remains the reference compiler.
"""
import re
import struct
from pathlib import Path

TOKEN = re.compile(r"""(?P<ws>\s+|//[^\n]*|\(\*.*?\*\)|\{[^}]*\})
|(?P<real>\d+\.\d+)|(?P<int>\d+)|(?P<str>'[^']*')|(?P<id>[A-Za-z_]\w*)
|(?P<op>:=|=>|<=|>=|<>|\.\.|[-+*/=<>():;,.])""", re.S | re.X)
BASIC = {"BOOL": False, "INT": 0, "REAL": 0.0, "STRING": ""}
FUNCS = {"MIN": 2, "MAX": 2, "LIMIT": 3, "ABS": 1}


class StError(Exception):
    pass


def f32(x):
    return struct.unpack("f", struct.pack("f", x))[0]


class Struct:
    """Value-type structure."""

    def __init__(self, make):
        for name, factory in make.items():
            setattr(self, name, factory())

    def copy(self):
        new = object.__new__(Struct)
        for k, v in self.__dict__.items():
            new.__dict__[k] = v.copy() if isinstance(v, Struct) else v
        return new


class Step:
    """SFC step, with its active flag."""

    def __init__(self):
        self.x = False


class RTrig:
    def __init__(self):
        self.CLK = self.Q = self.last = False

    def __call__(self):
        self.Q = self.CLK and not self.last
        self.last = self.CLK


def copy(v):
    return v.copy() if isinstance(v, Struct) else v


def limit(lo, x, hi):
    return max(lo, min(x, hi))


class Library:
    def __init__(self, folder):
        self.enums, self.structs, self.gvls, self.pous = {}, {}, {}, {}
        self.programs = {}
        files = sorted(Path(folder).rglob("*.st"))
        parsers = [Parser(self, f) for f in files]
        for p in parsers:
            p.declarations()
        for p in parsers:
            p.resolve()
        for p in parsers:
            p.body()

    def factory(self, typ, init=None):
        if typ in BASIC:
            value = BASIC[typ] if init is None else init
            return lambda: value
        if typ in self.enums:
            value = min(self.enums[typ].values()) if init is None else init
            return lambda: value
        if typ in self.structs:
            fields, init = self.structs[typ], init or {}
            return lambda: Struct({n: self.factory(t, init.get(n, i))
                                   for n, (t, i, _) in fields.items()})
        if typ == "STEP":
            return Step
        if typ == "R_TRIG":
            return RTrig
        return lambda: self.new(typ)

    def new(self, name):
        if name in self.programs:
            return self.programs[name]
        cls = self.pous[name]["cls"]
        obj = cls()
        if self.pous[name]["program"]:
            self.programs[name] = obj  # a program exists once
        for n, (t, i, _) in self.pous[name]["vars"].items():
            setattr(obj, n, self.factory(t, i)())
        return obj

    def members(self, typ):
        if typ in self.structs:
            return self.structs[typ]
        if typ == "R_TRIG":
            return {"CLK": ("BOOL", None, "VAR_INPUT"), "Q": ("BOOL", None, "VAR_OUTPUT")}
        if typ == "STEP":
            return {"x": ("BOOL", None, "VAR_OUTPUT")}
        if typ in self.pous:
            return self.pous[typ]["vars"]
        return None


class Parser:
    def __init__(self, lib, path):
        self.lib, self.path = lib, path
        self.text = path.read_text(encoding="utf-8")
        self.toks, pos = [], 0
        while pos < len(self.text):
            m = TOKEN.match(self.text, pos)
            if not m:
                self.fail(f"bad character {self.text[pos]!r}", pos)
            if m.lastgroup != "ws":
                self.toks.append((m.lastgroup, m.group(), pos))
            pos = m.end()
        self.toks.append(("eof", "", pos))
        self.i, self.name = 0, None
        self.pending = []

    def fail(self, msg, pos=None):
        pos = self.toks[self.i][2] if pos is None else pos
        raise StError(f"{self.path.name}:{self.text.count(chr(10), 0, pos) + 1}: {msg}")

    def peek(self):
        return self.toks[self.i][1]

    def take(self, want=None):
        kind, val, _ = self.toks[self.i]
        if want is not None and val != want:
            self.fail(f"expected {want!r}, found {val!r}")
        self.i += 1
        return val

    def ident(self):
        if self.toks[self.i][0] != "id":
            self.fail(f"expected a name, found {self.peek()!r}")
        return self.take()

    def accept(self, val):
        if self.peek() == val:
            self.i += 1
            return True
        return False

    # declarations
    def declarations(self):
        head = self.take()
        if head == "TYPE":
            self.name = self.ident()
            self.take(":")
            if self.accept("STRUCT"):
                self.lib.structs[self.name] = self.var_block("TYPE", "END_STRUCT")
            else:
                self.take("(")
                values = {}
                while True:
                    n = self.ident()
                    self.take(":=")
                    values[n] = int(self.take())
                    if not self.accept(","):
                        break
                self.take(")")
                self.take("INT")
                self.take(";")
                self.lib.enums[self.name] = values
            self.take("END_TYPE")
        elif head == "VAR_GLOBAL":
            self.accept("CONSTANT")
            self.name = self.path.stem
            self.lib.gvls[self.name] = self.var_block("CONSTANT", "END_VAR")
        elif head in ("FUNCTION_BLOCK", "PROGRAM"):
            self.name = self.ident()
            self.vars = {}
            while self.peek() in ("VAR", "VAR_INPUT", "VAR_OUTPUT"):
                section = self.take()
                if self.accept("CONSTANT"):
                    section = "CONSTANT"
                for n, v in self.var_block(section, "END_VAR").items():
                    if n in self.vars:
                        self.fail(f"{n} declared twice")
                    self.vars[n] = v
                    self.pending.append((self.vars, n))
            self.lib.pous[self.name] = {"vars": self.vars, "program": head == "PROGRAM"}
            self.find_steps()
            self.start, self.end = self.i, "END_" + head
        else:
            self.fail(f"unexpected {head!r}")
        if self.path.stem != self.name:
            self.fail(f"file name does not match {self.name}")

    def find_steps(self):
        """Declares the steps of an SFC body, so that expressions can use them."""
        for k, tok in enumerate(self.toks):
            if tok[1] in ("INITIAL_STEP", "STEP"):
                self.vars[self.toks[k + 1][1]] = ("STEP", None, "STEP")

    def struct_init(self, typ):
        """(name := constant, ...) as the initial value of a structure."""
        fields, out = self.lib.structs[typ], {}
        self.take("(")
        while True:
            n = self.ident()
            if n not in fields:
                self.fail(f"{typ} has no member {n}")
            self.take(":=")
            code, got = self.expr()
            self.check(fields[n][0], got)
            out[n] = eval(code, {"f32": f32})
            if not self.accept(","):
                break
        self.take(")")
        return out

    def var_block(self, section, end):
        out = {}
        while not self.accept(end):
            n = self.ident()
            self.take(":")
            typ = self.ident()
            if typ == "STRING" and self.accept("("):
                self.take()
                self.take(")")
            init = None
            if self.accept(":="):
                init = self.i
                while self.peek() != ";":
                    self.i += 1
            self.take(";")
            out[n] = (typ, init, section)
            self.pending.append((out, n))
        return out

    def resolve(self):
        for table, n in self.pending:
            typ, init, section = table[n]
            known = (typ in BASIC or typ in self.lib.enums or typ in self.lib.structs
                     or typ in self.lib.pous or typ == "R_TRIG")
            if not known:
                self.fail(f"unknown type {typ}")
            if init is not None:
                self.i = init
                self.vars_backup, self.vars = getattr(self, "vars", {}), {}
                if typ in self.lib.structs:
                    table[n] = (typ, self.struct_init(typ), section)
                    self.vars = self.vars_backup
                    continue
                code, got = self.expr()
                self.vars = self.vars_backup
                self.check(typ, got)
                table[n] = (typ, eval(code, {"lib": self.lib, "f32": f32}), section)

    def body(self):
        if self.name not in self.lib.pous:
            return
        self.i = self.start
        sfc = self.peek() == "INITIAL_STEP"
        lines = self.sfc_body() if sfc else self.statements({self.end}, 1)
        self.take(self.end)
        if self.toks[self.i][0] != "eof":
            self.fail("text after the end of the unit")
        src = "def __call__(self):\n" + ("\n".join(lines) or "    pass")
        env = {"lib": self.lib, "f32": f32, "copy": copy, "limit": limit}
        for g, table in self.lib.gvls.items():
            env[g] = Struct({n: self.lib.factory(t, i) for n, (t, i, _) in table.items()})
        exec(compile(src, str(self.path), "exec"), env)
        self.lib.pous[self.name]["cls"] = type(self.name, (), {"__call__": env["__call__"]})

    def sfc_body(self):
        """Chart with one active step. Order in a scan, as in CODESYS: actions of
        the step that has just been left, actions of the active step, transition."""
        steps, moves, actions, initial = {}, [], {}, None
        while self.peek() != self.end:
            word = self.take()
            if word in ("INITIAL_STEP", "STEP"):
                n = self.ident()
                self.take(":")
                steps[n] = []
                while not self.accept("END_STEP"):
                    steps[n].append(self.ident())
                    for t in ("(", "N", ")", ";"):
                        self.take(t)
                initial = n if word == "INITIAL_STEP" else initial
            elif word == "TRANSITION":
                self.take("FROM")
                a = self.ident()
                self.take("TO")
                b = self.ident()
                self.take(":=")
                moves.append((a, b, self.bool_expr()))
                self.take(";")
                self.take("END_TRANSITION")
            elif word == "ACTION":
                n = self.ident()
                self.take(":")
                actions[n] = self.statements({"END_ACTION"}, 2)
                self.take("END_ACTION")
            else:
                self.fail(f"unexpected {word!r}")
        for a, b, _ in moves:
            if a not in steps or b not in steps:
                self.fail(f"unknown step in {a} -> {b}")
        out = ["    if not hasattr(self, 'step'):",
               f"        self.step, self.left = {initial!r}, None"]
        if "SFCReset" in self.vars:
            out += [f"    if self.SFCReset and self.step != {initial!r}:",
                    f"        self.left, self.step = self.step, {initial!r}"]
        for n in steps:
            out.append(f"    self.{n}.x = self.step == {n!r}")
        for who in ("left", "step"):
            for n, acts in steps.items():
                out.append(f"    if self.{who} == {n!r}:")
                for a in acts:
                    if a not in actions:
                        self.fail(f"unknown action {a}")
                    out += actions[a]
        out.append("    self.left = None")
        for k, (a, b, cond) in enumerate(moves):
            out.append(f"    {'elif' if k else 'if'} self.step == {a!r} and {cond}:")
            out.append(f"        self.left, self.step = {a!r}, {b!r}")
        return out

    # statements
    def statements(self, ends, depth):
        pad, out = "    " * depth, []
        while self.peek() not in ends:
            word = self.peek()
            if self.accept(";"):
                out.append(pad + "pass")
            elif self.accept("IF"):
                key = "if"
                while True:
                    out.append(f"{pad}{key} {self.bool_expr()}:")
                    self.take("THEN")
                    out += self.block({"ELSIF", "ELSE", "END_IF"}, depth)
                    if not self.accept("ELSIF"):
                        break
                    key = "elif"
                if self.accept("ELSE"):
                    out.append(pad + "else:")
                    out += self.block({"END_IF"}, depth)
                self.take("END_IF")
                self.accept(";")
            elif self.accept("CASE"):
                out += self.case(depth)
            elif self.accept("FOR"):
                var, typ = self.reference()
                self.check("INT", typ)
                self.take(":=")
                lo = self.typed("INT")
                self.take("TO")
                hi = self.typed("INT")
                self.take("DO")
                out.append(f"{pad}for {var} in range({lo}, {hi} + 1):")
                out += self.block({"END_FOR"}, depth)
                self.take("END_FOR")
                self.accept(";")
            elif self.toks[self.i][0] == "id":
                out += self.assign_or_call(pad)
            else:
                self.fail(f"unexpected {word!r}")
        return out

    def block(self, ends, depth):
        return self.statements(ends, depth + 1) or ["    " * (depth + 1) + "pass"]

    def is_label(self):
        """True at '10:' / '10, 20:' / 'E_X.Y:' and not at an assignment."""
        j = self.i
        while self.toks[j][0] in ("int", "id"):
            j += 1
            if self.toks[j][1] not in (".", ","):
                return self.toks[j][1] == ":"
            j += 1
        return False

    def case(self, depth):
        pad, out, key = "    " * depth, [], "if"
        code, typ = self.expr()
        self.take("OF")
        seen = set()
        while self.peek() not in ("ELSE", "END_CASE"):
            labels = []
            while True:
                lab, lt = self.expr()
                self.check(typ, lt)
                if lab in seen:
                    self.fail(f"duplicate case label {lab}")
                seen.add(lab)
                labels.append(lab)
                if not self.accept(","):
                    break
            self.take(":")
            out.append(f"{pad}{key} {code} in ({', '.join(labels)},):")
            body = []
            while self.peek() not in ("ELSE", "END_CASE") and not self.is_label():
                body += self.one(depth + 1)
            out += body or [pad + "    pass"]
            key = "elif"
        if self.accept("ELSE"):
            out.append(pad + "else:")
            out += self.block({"END_CASE"}, depth)
        self.take("END_CASE")
        self.accept(";")
        # evaluate the selector once, as a PLC does
        sel = f"sel{self.i}"
        return [f"{pad}{sel} = {code}"] + [
            l.replace(f" {code} in (", f" {sel} in (", 1) if l.startswith((pad + "if", pad + "elif")) else l
            for l in out]

    def one(self, depth):
        """Parse exactly one statement."""
        start, level = self.i, 0
        openers = {"IF": "END_IF", "CASE": "END_CASE", "FOR": "END_FOR"}
        if self.peek() in openers:
            j = self.i
            while True:
                t = self.toks[j][1]
                level += (t in openers) - (t in openers.values())
                j += 1
                if level == 0:
                    break
            if self.toks[j][1] == ";":
                j += 1
        else:
            j = self.i
            while self.toks[j][1] != ";":
                j += 1
            j += 1
        saved = self.toks[j]
        self.toks[j] = ("stop", "\0", saved[2])
        self.i = start
        out = self.statements({"\0"}, depth)
        self.toks[j] = saved
        return out

    def assign_or_call(self, pad):
        target, typ = self.reference(write=True)
        if self.accept(":="):
            code = self.typed(typ)
            self.take(";")
            return [f"{pad}{target} = {code}"]
        self.take("(")
        members = self.lib.members(typ)
        if typ in self.lib.structs or members is None:
            self.fail(f"{target} cannot be called")
        out = []
        while not self.accept(")"):
            n = self.ident()
            if n not in members or members[n][2] != "VAR_INPUT":
                self.fail(f"{typ} has no input {n}")
            self.take(":=")
            out.append(f"{pad}{target}.{n} = {self.typed(members[n][0])}")
            if self.peek() != ")":
                self.take(",")
        self.take(";")
        return out + [f"{pad}{target}()"]

    # expressions: each returns (python code, ST type)
    def check(self, want, got):
        if want != got and not (want == "REAL" and got == "INT"):
            self.fail(f"cannot use {got} where {want} is needed")

    def typed(self, want):
        code, got = self.expr()
        self.check(want, got)
        if want == "REAL":
            return f"f32({code})"
        return f"copy({code})" if want in self.lib.structs else code

    def bool_expr(self):
        return self.typed("BOOL")

    def reference(self, write=False):
        n = self.ident()
        if n in self.lib.pous and self.lib.pous[n]["program"]:
            typ, code = n, f"lib.new({n!r})"
        elif n not in self.vars:
            self.fail(f"unknown name {n}")
        else:
            typ, _, section = self.vars[n]
            if write and section in ("CONSTANT", "STEP"):
                self.fail(f"{n} cannot be written")
            code = f"self.{n}"
        while self.accept("."):
            m = self.ident()
            members = self.lib.members(typ)
            if members is None or m not in members:
                self.fail(f"{typ} has no member {m}")
            if write and typ in self.lib.pous and members[m][2] == "VAR_OUTPUT":
                self.fail(f"{m} is an output of {typ}")
            typ, code = members[m][0], f"{code}.{m}"
        return code, typ

    def expr(self, level=0):
        table = [("OR",), ("AND",), ("=", "<>"), ("<", ">", "<=", ">="), ("+", "-"), ("*", "/")]
        if level == len(table):
            return self.unary()
        left, lt = self.expr(level + 1)
        while self.peek() in table[level]:
            op = self.take()
            right, rt = self.expr(level + 1)
            if op in ("OR", "AND"):
                self.check("BOOL", lt)
                self.check("BOOL", rt)
                # no short circuit, as in ST
                left, lt = f"({left} {'|' if op == 'OR' else '&'} {right})", "BOOL"
                continue
            num = {"INT", "REAL"}
            if lt in num and rt in num:
                res = "REAL" if "REAL" in (lt, rt) else "INT"
            elif lt == rt and op in ("=", "<>"):
                res = lt
            else:
                self.fail(f"cannot apply {op} to {lt} and {rt}")
            pyop = {"=": "==", "<>": "!="}.get(op, op)
            if op == "/" and res == "INT":
                self.fail("integer division is not supported here")
            left = f"({left} {pyop} {right})"
            lt = res if op in "+-*/" else "BOOL"
        return left, lt

    def unary(self):
        if self.accept("NOT"):
            code, typ = self.unary()
            self.check("BOOL", typ)
            return f"(not {code})", "BOOL"
        if self.accept("-"):
            code, typ = self.unary()
            return f"(-{code})", typ
        if self.accept("("):
            code, typ = self.expr()
            self.take(")")
            return f"({code})", typ
        kind, val, _ = self.toks[self.i]
        if kind == "real":
            self.take()
            return f"f32({val})", "REAL"
        if kind == "int":
            self.take()
            return val, "INT"
        if kind == "str":
            self.take()
            return repr(val[1:-1]), "STRING"
        if val in ("TRUE", "FALSE"):
            self.take()
            return val.capitalize(), "BOOL"
        if val in FUNCS:
            self.take()
            self.take("(")
            args = [self.expr()]
            while self.accept(","):
                args.append(self.expr())
            self.take(")")
            if len(args) != FUNCS[val] or any(t not in ("INT", "REAL") for _, t in args):
                self.fail(f"bad arguments for {val}")
            typ = "REAL" if any(t == "REAL" for _, t in args) else "INT"
            return f"{val.lower()}({', '.join(a for a, _ in args)})", typ
        if val in self.lib.enums:
            self.take()
            self.take(".")
            n = self.ident()
            if n not in self.lib.enums[val]:
                self.fail(f"{val} has no value {n}")
            return str(self.lib.enums[val][n]), val
        if val in self.lib.gvls:
            self.take()
            self.take(".")
            n = self.ident()
            if n not in self.lib.gvls[val]:
                self.fail(f"{val} has no variable {n}")
            return f"{val}.{n}", self.lib.gvls[val][n][0]
        return self.reference()
