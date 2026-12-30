import os

os.environ["SDL_VIDEODRIVER"] = "dummy"
from tempfile import TemporaryDirectory
from pathlib import Path
from zipfile import ZipFile
from copy import deepcopy
from play import pg, Studio, get, call, validate, unproject
import math, json


def test_editor():
    pg.display.init()
    pg.font.init()
    with TemporaryDirectory() as folder:
        path = Path(folder) / "custom.json"
        studio = Studio(pg.display.set_mode((1040, 680)), path)
        studio.render()
        e = studio.ed
        cmd = studio.command
        original = deepcopy(e.scene)
        for angle in [0, 0.7, 2]:
            x, z = 120, -75
            c, s = math.cos(angle), math.sin(angle)
            u, v = x * c - z * s, x * s + z * c
            scale = studio.zoom / (1350 + 0.76 * v)
            xy = unproject(
                (504 + scale * u, 300 - 0.65 * scale * v),
                angle,
                studio.zoom,
                studio.view,
            )
            assert math.dist((x, z), xy) < 0.001
        for t, pos in [
            (pg.MOUSEBUTTONDOWN, (504, 300)),
            (pg.MOUSEMOTION, (549, 300)),
            (pg.MOUSEBUTTONUP, (549, 300)),
        ]:
            studio.handle(pg.event.Event(t, button=1, pos=pos))
        assert e.obj["position"][0] == 80
        cmd("F5")
        assert not studio.game and validate(e.scene)
        cmd("Deshacer")
        assert not e.dirty
        cmd("Rehacer")
        assert e.dirty
        cmd("Deshacer")
        for name in ("Cristal", "Peligro", "Bloque", "Adorno"):
            cmd(name)
            assert len(e.items) == 9 and not validate(e.scene)
            cmd("Duplicar")
            assert len(e.items) == 10 and len(set(o["id"] for o in e.items)) == 10
            cmd("Borrar")
            cmd("Borrar")
            assert e.scene == original
        cmd("Peligro")
        hazard = e.obj["position"][:]
        cmd("Guardar")
        assert not e.dirty and json.loads(path.read_text()) == e.scene
        cmd("F5")
        studio.render()
        get("hero")["position"][:] = hazard
        call("tick", 0, 0, 0.01)
        assert get("deaths") == 1 and get("hero")["position"] == [0, 0, 0]
        cmd("Pausa")
        assert studio.paused
        cmd("F5")
        assert not e.dirty
        cmd("Exportar")
        with ZipFile(path.with_name("Yaleo.zip")) as zipfile:
            assert json.loads(zipfile.read("garden.json")) == e.scene
            assert "run.py" in zipfile.namelist()
        cmd("Vaciar")
        assert len(e.items) == 3
        cmd("Salir")
        assert studio.running
        cmd("Salir")
        assert not studio.running


if __name__ == "__main__":
    test_editor()
    print("Editor OK")
