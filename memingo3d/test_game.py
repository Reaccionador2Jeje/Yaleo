import os
os.environ['SDL_VIDEODRIVER'] = 'dummy'
from play import ROOT, call, get, pg, draw, save, json, Path, main
from tempfile import TemporaryDirectory


def test_game():
    scene = json.loads((ROOT/'garden.json').read_text())
    call('start',scene)
    p = get('hero')['position']
    for i in range(80):
        call('tick',1,0,1/60)
    assert 48 < p[0] <= 53, p
    for i in range(180):
        call('tick',-1,0,1/60)
    assert p[0] == -338
    for x,z in [(0,-310),(-200,-150),(200,-180),(-130,170),(210,190),(0,-310)]:
        assert not get('won')
        for axis,target in [(2,z),(0,x)]:
            for frame in range(180):
                delta = target-p[axis]
                if abs(delta)<3:
                    break
                step = 1 if delta>0 else -1
                call('tick',step if axis==0 else 0,step if axis==2 else 0,1/60)
            assert abs(target-p[axis])<3 or get('won'), p
        call('tick',0,0,.016)
        call('tick',0,0,.016)
    assert get('won') and get('points') == 4
    with TemporaryDirectory() as folder:
        path = Path(folder)/'custom.json'
        save(scene,path)
        assert json.loads(path.read_text()) == scene
    surface = pg.Surface((960,680))
    for angle in [0,.5,1,2]:
        draw(surface,scene,angle,1,845)
    pg.display.init()
    pg.event.post(pg.event.Event(pg.KEYDOWN,key=pg.K_F5))
    pg.event.post(pg.event.Event(pg.KEYDOWN,key=pg.K_RIGHT))
    pg.event.post(pg.event.Event(pg.QUIT))
    main()


if __name__ == '__main__':
    test_game()
    print('OK')
