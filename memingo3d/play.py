import json
import math
from editor import Editor, COLORS, TYPES, role, validate, export_game
from copy import deepcopy
from pathlib import Path

import pygame as pg
from memingo import Interpreter, parse

ROOT = Path(__file__).resolve().parent
vm = Interpreter(ROOT)
vm.run(parse((ROOT / "game.mgo").read_text()))
get = vm.global_environment.get


def call(name, *args):
    return get(name).call(vm, list(args))


def save(scene, path):
    temp = path.with_suffix(".json.tmp")
    temp.write_text(json.dumps(scene, indent=2))
    temp.replace(path)


def draw(screen, scene, angle, selected, zoom):
    c, s = math.cos(angle), math.sin(angle)

    def project(x, y, z):
        u, v = x * c - z * s, x * s + z * c
        depth = 1350 + 0.76 * v - 0.65 * y
        scale = zoom / max(1, depth)
        return (
            screen.get_width() / 2 + scale * u,
            screen.get_height() * 0.43 + scale * (0.76 * y - 0.65 * v),
        ), depth

    screen.fill(scene["background"])
    polygons = []
    for i, obj in enumerate(scene["entities"]):
        if not obj["visible"]:
            continue
        x, y, z = obj["position"]
        a, b, d = [v / 2 for v in obj["size"]]
        corners = [(-a, -d), (a, -d), (a, d), (-a, d)]
        verts = [project(x + u, y + h, z + v) for h in (b, -b) for u, v in corners]
        faces = [(4, 5, 6, 7)]
        if obj["kind"] == "pyramid":
            verts[4] = project(x, y - b, z)
            faces = [(j, (j + 1) % 4, 4) for j in range(4)]
        elif obj["kind"] == "cube":
            faces += [(j, (j + 1) % 4, 4 + (j + 1) % 4, 4 + j) for j in range(4)]
        for n, face in enumerate(faces):
            pts = [verts[j][0] for j in face]
            depth = sum(verts[j][1] for j in face) / len(face)
            shade = [1, 0.65, 0.83, 0.92, 0.74][n]
            color = tuple(int(k * shade) for k in pg.Color(obj["color"])[:3])
            polygons.append((obj["kind"] != "plane", -depth, pts, color, i))
    hits = []
    for _, _, pts, color, i in sorted(polygons, key=lambda p: p[:2]):
        pg.draw.polygon(screen, color, pts)
        if not i and selected >= 0:
            for k in range(-350, 351, 50):
                tint = "#567A58" if k == 0 else "#799F70"
                for a, b in [
                    ((k, 41, -370), (k, 41, 370)),
                    ((-370, 41, k), (370, 41, k)),
                ]:
                    pg.draw.line(screen, tint, project(*a)[0], project(*b)[0])
        if i:
            hits.append((i, pts))
        pg.draw.polygon(
            screen,
            "white" if i == selected else "#354454",
            pts,
            2 if i == selected else 1,
        )

    return hits


def unproject(pos, angle, zoom, view):
    u = (pos[0] - view.centerx) / zoom
    t = (pos[1] - view.y - view.h * 0.43) / zoom
    v = 1350 * t / (-0.76 * t - 0.65)
    u *= 1350 + 0.76 * v
    c, s = math.cos(angle), math.sin(angle)
    return u * c + v * s, v * c - u * s


def inside(pos, poly):
    x, y = pos
    return (
        sum(
            (a[1] > y) != (b[1] > y)
            and x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]
            for a, b in zip(poly, poly[1:] + poly[:1])
        )
        % 2
    )


class Studio:
    def __init__(self, screen, path, player=False):
        self.screen = screen
        self.path = path
        self.player = player
        self.ed = Editor(
            json.loads(
                (
                    path if path.exists() and not player else ROOT / "garden.json"
                ).read_text()
            )
        )
        self.angle = 0
        self.zoom = 735
        self.scroll = 0
        self.font = pg.font.Font(None, 20)
        self.bold = pg.font.Font(None, 23)
        self.buttons = []
        self.hits = []
        self.drag = None
        self.naming = None
        self.confirm = False
        self.running = True
        self.game = None
        self.paused = False
        if player:
            self.play()

    def play(self):
        issue = validate(self.ed.scene)
        if issue:
            self.ed.note = issue
            return
        self.game = deepcopy(self.ed.scene)
        call("start", self.game)
        self.paused = False

    def command(self, cmd):
        e = self.ed
        if cmd == "Salir":
            if e.dirty and not self.confirm:
                self.confirm = True
                e.note = "Esc otra vez para salir sin guardar"
                self.game = None
            else:
                self.running = False
            return
        self.confirm = False
        if cmd == "F5" and not self.player:
            if self.game:
                self.game = None
            else:
                self.play()
            return
        if self.game:
            if cmd == "Pausa":
                self.paused = not self.paused
            if cmd == "Reiniciar":
                self.play()
            return
        if isinstance(cmd, int):
            e.index = cmd
        elif cmd == "Nombre":
            self.naming = e.obj["name"]
        elif cmd == "Tab":
            e.index = e.index % (len(e.items) - 1) + 1
        elif cmd == "Rejilla":
            e.snap = {1: 10, 10: 20, 20: 1}[e.snap]
        elif cmd == "Deshacer":
            e.undo()
        elif cmd == "Rehacer":
            e.undo(True)
        elif cmd in ("Guardar", "Exportar"):
            try:
                if cmd == "Guardar":
                    save(e.scene, self.path)
                    e.saved = deepcopy(e.scene)
                    e.note = "Guardado en " + self.path.name
                else:
                    export_game(e.scene, self.path.with_name("Yaleo.zip"))
                    e.note = "Juego exportado a Yaleo.zip"
            except (OSError, ValueError) as err:
                e.note = str(err)
        else:
            e.edit(cmd)
        self.scroll = max(0, min(self.scroll, e.index - 1))
        self.scroll = max(self.scroll, e.index - 13)

    def handle(self, event):
        e = self.ed
        if self.drag and event.type in (pg.QUIT, pg.WINDOWFOCUSLOST, pg.KEYDOWN):
            e.record(self.drag[0])
            self.drag = None
        if event.type == pg.QUIT:
            self.command("Salir")
        elif event.type == pg.KEYDOWN:
            k = event.key
            if self.naming is not None:
                if k == pg.K_RETURN:
                    e.edit("name:" + self.naming)
                    self.naming = None
                elif k == pg.K_ESCAPE:
                    self.naming = None
                elif k == pg.K_BACKSPACE:
                    self.naming = self.naming[:-1]
                elif event.unicode.isprintable():
                    self.naming = (self.naming + event.unicode)[:18]
                return
            shortcuts = {
                pg.K_ESCAPE: "Salir",
                pg.K_F5: "F5",
                pg.K_F2: "Guardar",
                pg.K_TAB: "Tab",
                pg.K_DELETE: "Borrar",
                pg.K_LEFT: "X -",
                pg.K_RIGHT: "X +",
                pg.K_DOWN: "Z +",
                pg.K_UP: "Z -",
            }
            if self.game:
                shortcuts.update({pg.K_r: "Reiniciar", pg.K_SPACE: "Pausa"})
            elif getattr(event, "mod", 0) & pg.KMOD_CTRL:
                shortcuts.update(
                    {
                        pg.K_s: "Guardar",
                        pg.K_z: "Deshacer",
                        pg.K_y: "Rehacer",
                        pg.K_d: "Duplicar",
                    }
                )
            if k in shortcuts:
                self.command(shortcuts[k])
        elif event.type == pg.MOUSEWHEEL and not self.drag:
            if not self.game and pg.mouse.get_pos()[0] < 178:
                self.scroll = max(0, min(len(e.items) - 14, self.scroll - event.y))
            else:
                self.zoom = min(1100, max(410, self.zoom + 35 * event.y))
        elif event.type == pg.MOUSEBUTTONDOWN and event.button == 1:
            for rect, cmd in self.buttons:
                if rect.collidepoint(event.pos):
                    self.naming = None
                    self.command(cmd)
                    return
            if not self.game and self.view.collidepoint(event.pos):
                local = (event.pos[0] - self.view.x, event.pos[1] - self.view.y)
                for i, poly in reversed(self.hits):
                    if inside(local, poly):
                        self.command(i)
                        self.drag = (
                            e.snapshot(),
                            unproject(event.pos, self.angle, self.zoom, self.view),
                        )
                        break
        elif event.type == pg.MOUSEMOTION and self.drag:
            before, (x, z) = self.drag
            u, v = unproject(event.pos, self.angle, self.zoom, self.view)
            p = before[0]["entities"][before[1]]["position"]
            e.place(p[0] + u - x, p[2] + v - z)
        elif event.type == pg.MOUSEBUTTONUP and self.drag:
            e.record(self.drag[0])
            self.drag = None

    def update(self, dt):
        keys = pg.key.get_pressed()
        if self.naming is not None or self.drag:
            return
        self.angle += (keys[pg.K_e] - keys[pg.K_q]) * dt * 1.7
        if self.game and not self.paused:
            x, z = keys[pg.K_d] - keys[pg.K_a], keys[pg.K_s] - keys[pg.K_w]
            c, s = math.cos(self.angle), math.sin(self.angle)
            length = math.hypot(x, z) or 1
            call("tick", (x * c + z * s) / length, (z * c - x * s) / length, dt)

    def label(self, x, y, txt, color="#E1E6EC", large=False):
        self.screen.blit(
            (self.bold if large else self.font).render(str(txt), True, color), (x, y)
        )

    def button(self, x, y, w, cmd, label=None, active=False):
        rect = pg.Rect(x, y, w, 26)
        self.buttons.append((rect, cmd))
        color = (
            "#336CA0"
            if active
            else "#465360" if rect.collidepoint(pg.mouse.get_pos()) else "#333E49"
        )
        self.screen.fill(color, rect)
        self.label(x + 7, y + 6, label or cmd)

    def render(self):
        self.buttons = []
        s = self.screen
        s.fill("#232B34")
        e = self.ed
        self.view = (
            pg.Rect(0, 42, 1040, 600) if self.game else pg.Rect(178, 42, 652, 600)
        )
        self.hits = draw(
            s.subsurface(self.view),
            self.game or e.scene,
            self.angle,
            -1 if self.game else e.index,
            self.zoom,
        )
        b, l = self.button, self.label
        l(14, 13, "YALEO" + (" *" if e.dirty else ""), "#8EC6FC", True)
        if self.game:
            if not self.player:
                b(95, 8, 96, "F5", "F5   Detener", True)
            b(202, 8, 108, "Pausa", "Continuar" if self.paused else "Pausa")
            b(318, 8, 95, "Reiniciar")
            l(
                440,
                13,
                "Puntos   %s       Restantes   %s       Caídas   %s"
                % (get("points"), get("remaining"), get("deaths")),
            )
            l(
                12,
                653,
                "WASD   Mover      Q/E   Girar      Espacio   Pausa      R   Reiniciar",
            )
            l(
                795,
                653,
                (
                    "¡Ganaste!"
                    if get("won")
                    else (
                        "Busca la meta"
                        if not get("remaining")
                        else "Recoge los cristales"
                    )
                ),
                "#FFCF70",
                True,
            )
            return
        for i, cmd in enumerate(
            ["Guardar", "Deshacer", "Rehacer", "Rejilla", "Exportar", "F5"]
        ):
            b(
                98 + i * 110,
                8,
                104,
                cmd,
                {"Rejilla": f"Paso   {e.snap}", "F5": "F5   Jugar"}.get(cmd),
                cmd == "F5",
            )
        l(842, 13, "MEMINGO    /    3D", "#9BB2C6")
        l(12, 55, "ESCENA", "#9BB2C6")
        for i in range(1 + self.scroll, min(len(e.items), 14 + self.scroll)):
            b(
                7,
                80 + 28 * (i - 1 - self.scroll),
                164,
                i,
                e.items[i]["name"][:18],
                i == e.index,
            )
        l(12, 460, "AÑADIR", "#9BB2C6")
        for i, cmd in enumerate(TYPES):
            b(7 + 84 * (i % 2), 485 + 30 * (i // 2), 80, cmd)
        b(7, 556, 164, "Vaciar", "Dejar jugador y meta")
        l(12, 610, f"{len(e.items)-1} objetos")
        o = e.obj
        l(845, 55, "INSPECTOR   /   " + role(o), "#9BB2C6")
        b(
            842,
            82,
            186,
            "Nombre",
            (self.naming + "|" if self.naming is not None else o["name"]),
        )
        attrs = [
            ("X", o["position"][0]),
            ("Z", o["position"][2]),
            *zip(["Ancho", "Alto", "Fondo"], o["size"]),
        ]
        if role(o) == "Jugador":
            attrs.append(("Velocidad", o["speed"]))
        if role(o) == "Cristal":
            attrs.append(
                (
                    "Puntos",
                    next(r["value"] for r in o["rules"] if r["action"] == "score"),
                )
            )
        for i, (key, val) in enumerate(attrs):
            y = 127 + i * 38
            l(845, y + 6, key)
            b(928, y, 24, key + " -", "-")
            l(957, y + 6, "%g" % val)
            b(1005, y, 23, key + " +", "+")
        l(845, 372, "COLOR", "#9BB2C6")
        for i, color in enumerate(COLORS):
            r = pg.Rect(843 + 27 * i, 396, 23, 23)
            s.fill(color, r)
            if o["color"] == color:
                pg.draw.rect(s, "white", r, 2)
            self.buttons.append((r, color))
        b(842, 450, 186, "Duplicar", "Duplicar       Ctrl+D")
        b(842, 481, 186, "Borrar", "Borrar          Supr")
        l(845, 552, "Q/E     Girar cámara")
        l(845, 577, "Rueda     Zoom")
        l(845, 602, "F2     Guardar")
        issue = validate(e.scene)
        l(
            12,
            653,
            (
                e.note
                or issue
                or "Arrastra un objeto en el visor. Pulsa F5 para probar la escena."
            )[:95],
            "#FFCF70" if issue or self.confirm else "#D0DAE5",
        )


def main(player=False):
    pg.display.init()
    pg.font.init()
    screen = pg.display.set_mode((1040, 680))
    pg.display.set_caption("Yaleo | Memingo 3D")
    studio = Studio(screen, ROOT / "custom.json", player)
    clock = pg.time.Clock()
    while studio.running:
        dt = min(clock.tick(60) / 1000, 0.033)
        studio.render()
        pg.display.flip()
        for event in pg.event.get():
            studio.handle(event)
        studio.update(dt)


if __name__ == "__main__":
    main()
