from copy import deepcopy
from uuid import uuid4
import json
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parent
COLORS = ["#408FD4", "#EDAF32", "#D7574E", "#7BAE6E", "#946BC4", "#768394", "#F1EEE5"]
TYPES = {
    "Bloque": ("cube", "static", 5, []),
    "Cristal": ("pyramid", "trigger", 1, ["score", "hide"]),
    "Peligro": ("cube", "trigger", 2, ["restart"]),
    "Adorno": ("pyramid", "none", 3, []),
}


def role(o):
    if o["controller"] == "topdown":
        return "Jugador"
    if o["body"] == "static":
        return "Bloque"
    actions = [r["action"] for r in o["rules"]]
    for key, label in [("win", "Meta"), ("score", "Cristal"), ("restart", "Peligro")]:
        if key in actions:
            return label
    return "Adorno"


def validate(scene):
    floor, *items = scene["entities"]
    for i, o in enumerate(items):
        for a in (0, 2):
            if (
                abs(o["position"][a] - floor["position"][a]) * 2 + o["size"][a]
                > floor["size"][a]
            ):
                return o["name"] + " fuera del suelo"
        for other in items[:i]:
            if all(
                abs(o["position"][a] - other["position"][a]) * 2
                < o["size"][a] + other["size"][a]
                for a in (0, 2)
            ):
                return o["name"] + " se cruza con " + other["name"]
    return ""


class Editor:
    def __init__(self, scene):
        self.scene = scene
        self.saved = deepcopy(scene)
        self.index = 1
        self.past = []
        self.future = []
        self.note = ""
        self.snap = 10

    @property
    def items(self):
        return self.scene["entities"]

    @property
    def obj(self):
        return self.items[self.index]

    @property
    def dirty(self):
        return self.saved != self.scene

    def snapshot(self):
        return deepcopy(self.scene), self.index

    def record(self, before):
        if before[0] != self.scene:
            self.past.append(before)
            self.past = self.past[-80:]
            self.future.clear()
            self.note = ""

    def undo(self, redo=False):
        src, dst = (self.future, self.past) if redo else (self.past, self.future)
        if src:
            dst.append(self.snapshot())
            self.scene, self.index = src.pop()
            self.note = ""

    def place(self, x, z):
        for a, v in [(0, x), (2, z)]:
            limit = (self.items[0]["size"][a] - self.obj["size"][a]) / 2
            self.obj["position"][a] = max(
                -limit, min(limit, round(v / self.snap) * self.snap)
            )

    def edit(self, cmd):
        before = self.snapshot()
        o = self.obj
        protected = role(o) in ("Jugador", "Meta")
        if cmd in ("Duplicar", "Borrar") and protected:
            self.note = "El jugador y la meta son únicos"
            return
        if cmd == "Borrar":
            del self.items[self.index]
            self.index = min(self.index, len(self.items) - 1)
        elif cmd in TYPES or cmd == "Duplicar":
            new = deepcopy(o)
            if cmd in TYPES:
                kind, body, color, actions = TYPES[cmd]
                new.update(
                    kind=kind,
                    body=body,
                    controller="none",
                    size=[50, 60, 50],
                    color=COLORS[color],
                    rules=[dict(event="touch", action=a, value=1) for a in actions],
                    visible=True,
                )
            new["id"] = uuid4().hex[:16]
            new["name"] = role(new) + " " + str(len(self.items))
            self.items.append(new)
            self.index = len(self.items) - 1
            x, _, z = o["position"]
            for dx, dz in sorted(
                ((a, b) for a in range(-320, 321, 40) for b in range(-320, 321, 40)),
                key=lambda p: (p[0] - x) ** 2 + (p[1] - z) ** 2,
            ):
                self.place(dx, dz)
                if not validate(self.scene):
                    break
            else:
                self.scene, self.index = before
                self.note = "Sin hueco libre o escena inválida"
                return
        elif cmd.startswith("#"):
            o["color"] = cmd
        elif cmd.startswith("name:"):
            o["name"] = cmd[5:].strip()[:18] or o["name"]
        elif cmd == "Vaciar":
            self.scene["entities"] = [self.items[0]] + [
                v for v in self.items[1:] if role(v) in ("Jugador", "Meta")
            ]
            self.index = 1
        else:
            attr, sign = cmd.split()
            delta = self.snap if sign == "+" else -self.snap
            if attr in ("X", "Z"):
                x, _, z = o["position"]
                self.place(x + delta * (attr == "X"), z + delta * (attr == "Z"))
            elif attr == "Velocidad":
                o["speed"] = min(600, max(50, o["speed"] + delta))
            elif attr == "Puntos":
                rule = next(r for r in o["rules"] if r["action"] == "score")
                rule["value"] = max(
                    1, min(99, rule["value"] + (1 if delta > 0 else -1))
                )
            else:
                a = ["Ancho", "Alto", "Fondo"].index(attr)
                o["size"][a] = max(10, min(300, o["size"][a] + delta))
                o["position"][1] = 41 - o["size"][1] / 2
                self.place(o["position"][0], o["position"][2])
        self.record(before)


def export_game(scene, path):
    if validate(scene):
        raise ValueError(validate(scene))
    temp = path.with_suffix(".zip.tmp")
    with ZipFile(temp, "w", ZIP_DEFLATED) as out:
        for file in ["play.py", "editor.py", "game.mgo", "requirements.txt"]:
            out.write(ROOT / file, file)
        out.writestr("garden.json", json.dumps(scene))
        out.writestr("run.py", "from play import main\nmain(player=True)\n")
        out.writestr(
            "LEEME.txt",
            "Python 3.10+ y Git. En un entorno virtual ejecuta python -m pip install -r requirements.txt y luego python run.py. WASD mueve, Q/E gira, R reinicia, Esc sale.",
        )
    temp.replace(path)
