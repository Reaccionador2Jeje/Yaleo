# Yaleo en Memingo · Jardín 3D

Prototipo independiente basado en collect3d de Yaleo 0.2. El intérprete ejecuta game.mgo para controlar movimiento, límites del jardín, colisiones XZ, puntos y victoria. Python y pygame-ce gestionan la cámara en perspectiva, el dibujo por caras, teclado, edición y archivos. No requiere Ruby ni Zig.

Desde la raíz de Yaleo en Linux con Python 3.10 o posterior y venv disponible

    python3 -m venv .venv
    .venv/bin/python -m pip install pygame-ce==2.5.9 git+https://github.com/Reaccionador2Jeje/Memingo.git@130675b61fca7ff4a3a261a737705298d4c73cf8
    .venv/bin/python memingo3d/test_game.py
    .venv/bin/python memingo3d/play.py

Mueve el cubo azul con WASD, recoge las cuatro pirámides y toca la meta morada. Q/E gira la cámara, la rueda ajusta el zoom, R reinicia y Esc sale.

F5 alterna edición y partida. Tab selecciona objetos y las flechas cambian X/Z en pasos de 10. F2 guarda en custom.json junto al programa. F5 permite probar los cambios sin guardar. Para recuperar el jardín original cierra Yaleo y renombra custom.json.

Solo se admite la estructura de garden.json, con el suelo primero y un jugador. Evita colocar objetos fuera del jardín o sobre la roca. El editor no valida posiciones. Las caras se ordenan por profundidad media, con posibles errores de superposición. No hay colisiones verticales, importación de mallas ni soporte general para las reglas de Ruby. Las pruebas usan SDL sin pantalla.
