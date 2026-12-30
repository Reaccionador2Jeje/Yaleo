import json
import math
import sys
from copy import deepcopy
from pathlib import Path

import pygame as pg
from memingo import Interpreter, parse

ROOT = Path(__file__).resolve().parent
vm = Interpreter(ROOT)
vm.run(parse((ROOT / 'game.mgo').read_text()))
get = vm.global_environment.get


def call(name, *args):
    return get(name).call(vm, list(args))


def save(scene, path):
    temp = path.with_suffix('.json.tmp')
    temp.write_text(json.dumps(scene, indent=2))
    temp.replace(path)


def draw(screen, scene, angle, selected, zoom):
    c, s = math.cos(angle), math.sin(angle)

    def project(x, y, z):
        u, v = x*c-z*s, x*s+z*c
        depth = 1350 - .76*v - .65*y
        scale = zoom / max(1, depth)
        return (480+scale*u, 305+scale*(.76*y-.65*v)), depth

    screen.fill(scene['background'])
    polygons = []
    for i, obj in enumerate(scene['entities']):
        if not obj['visible']:
            continue
        x, y, z = obj['position']
        a, b, d = [v/2 for v in obj['size']]
        corners = [(-a,-d), (a,-d), (a,d), (-a,d)]
        verts = [project(x+u, y+h, z+v) for h in (b,-b) for u,v in corners]
        faces = [(4,5,6,7)]
        if obj['kind'] == 'pyramid':
            verts[4] = project(x,y-b,z)
            faces = [(j,(j+1)%4,4) for j in range(4)]
        elif obj['kind'] == 'cube':
            faces += [(j,(j+1)%4,4+(j+1)%4,4+j) for j in range(4)]
        for n, face in enumerate(faces):
            pts = [verts[j][0] for j in face]
            depth = sum(verts[j][1] for j in face)/len(face)
            shade = [1,.65,.83,.92,.74][n]
            color = tuple(int(k*shade) for k in pg.Color(obj['color'])[:3])
            polygons.append((obj['kind']!='plane',-depth,pts,color,i))
    for _, _, pts, color, i in sorted(polygons,key=lambda p:p[:2]):
        pg.draw.polygon(screen,color,pts)
        pg.draw.polygon(screen,'white' if i == selected else '#354454',pts,2 if i == selected else 1)


def main():
    pg.display.init()
    pg.font.init()
    screen = pg.display.set_mode((960,680))
    pg.display.set_caption('Yaleo | Memingo 3D')
    font = pg.font.Font(None,24)
    clock = pg.time.Clock()
    path = ROOT / 'custom.json'
    original = json.loads((path if path.exists() else ROOT/'garden.json').read_text())
    scene = deepcopy(original)
    call('start',scene)
    editing = False
    index = 1
    angle, zoom = 0, 845
    note = ''
    while True:
        dt = min(clock.tick(60)/1000, .033)
        for event in pg.event.get():
            if event.type == pg.QUIT:
                return
            if event.type == pg.MOUSEWHEEL:
                zoom = max(540,min(990,zoom+event.y*35))
            if event.type != pg.KEYDOWN:
                continue
            k = event.key
            if k == pg.K_ESCAPE:
                return
            if k in (pg.K_F5,pg.K_r):
                if k == pg.K_F5:
                    editing = not editing
                scene = deepcopy(original)
                call('start',scene)
                note = ''
            if editing:
                items = original['entities']
                if k == pg.K_TAB:
                    index = index % (len(items)-1)+1
                obj = items[index]
                for key,axis,amount in [(pg.K_LEFT,0,-10),(pg.K_RIGHT,0,10),
                                        (pg.K_UP,2,-10),(pg.K_DOWN,2,10)]:
                    if k == key:
                        obj['position'][axis] += amount
                        note = 'Cambios sin guardar'
                if k == pg.K_F2:
                    save(original,path)
                    note = 'Guardado en custom.json'
        keys = pg.key.get_pressed()
        angle += (keys[pg.K_e]-keys[pg.K_q])*dt*1.7
        if not editing:
            x,z = keys[pg.K_d]-keys[pg.K_a],keys[pg.K_s]-keys[pg.K_w]
            c,s = math.cos(angle),math.sin(angle)
            length = math.hypot(x,z) or 1
            u,v = (x*c+z*s)/length,(z*c-x*s)/length
            call('tick',u,v,dt)
        draw(screen,original if editing else scene,angle,index if editing else -1,zoom)
        if editing:
            title = 'Editar   |   '+original['entities'][index]['name']+'     '+note
            hint = 'Tab  Seleccionar     Flechas  Mover     F2  Guardar     F5  Jugar'
        else:
            title = '¡Ganaste!   R para repetir' if get('won') else 'Puntos  %s   |   %s' % (
                get('points'), 'Recoge las pirámides' if get('remaining') else 'Ve al cubo morado')
            hint = 'WASD  Mover     Q/E  Girar     Rueda  Zoom     R  Reiniciar     F5  Editar'
        for y,label in [(0,'YALEO     /     '+title),(644,hint)]:
            screen.fill('#203248',(0,y,960,36))
            screen.blit(font.render(label,True,'white'),(18,y+10))
        pg.display.flip()


if __name__ == '__main__':
    main()
