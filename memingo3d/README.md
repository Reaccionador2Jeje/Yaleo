# Yaleo en Memingo · Jardín 3D

Prototipo independiente basado en collect3d de Yaleo 0.2. El intérprete ejecuta game.mgo para controlar movimiento, límites del jardín, colisiones XZ, puntos y victoria. Python y pygame-ce gestionan la cámara en perspectiva, el dibujo por caras, teclado, edición y archivos. No requiere Ruby ni Zig.

Desde la raíz de Yaleo en Linux con Python 3.10 o posterior y venv disponible

    python3 -m venv .venv
    .venv/bin/python -m pip install pygame-ce==2.5.9 git+https://github.com/Reaccionador2Jeje/Memingo.git@130675b61fca7ff4a3a261a737705298d4c73cf8
    .venv/bin/python memingo3d/test_game.py
    .venv/bin/python memingo3d/play.py

También puedes instalar las dependencias con `python -m pip install -r memingo3d/requirements.txt` en el entorno virtual. Ejecuta `python memingo3d/test_editor.py` para probar el editor sin pantalla.

## Crear un nivel

1. Selecciona un objeto en la lista o arrástralo en el visor. Q/E gira la cámara, la rueda cambia el zoom y Paso alterna entre 1, 10 y 20 unidades. La cuadrícula de referencia mide 50 unidades.
2. Añade bloques sólidos, cristales, peligros o adornos. Pulsa el nombre en el inspector para editarlo y confirma con Enter. Ajusta dimensiones, posición X/Z, velocidad del jugador, valor de cristales y color. El jugador y la meta son únicos.
3. Ctrl+D duplica, Supr elimina y Ctrl+Z / Ctrl+Y deshacen y rehacen. Dejar jugador y meta limpia el resto de la escena y se puede deshacer.
4. F5 inicia una copia de prueba. Mueve al jugador con WASD y recoge los cristales antes de tocar la meta. Los peligros te devuelven al inicio conservando puntos. Espacio pausa, R reinicia, F5 vuelve al editor.
5. F2 o Ctrl+S guarda custom.json. Exportar genera Yaleo.zip junto al programa con la escena actual, scripts, instrucciones y dependencias declaradas. Descomprime, instala las dependencias y ejecuta python run.py. El ZIP requiere Python y acceso a internet durante la instalación. Guardar y exportar reemplazan los archivos del mismo nombre.
6. Esc sale. Si hay cambios sin guardar, Esc de nuevo los descarta. Para recuperar el ejemplo, cierra la aplicación y renombra custom.json.

## Alcance

Una escena con el esquema de garden.json, suelo centrado de 740 unidades y colisiones en X/Z. El juego y la exportación rechazan objetos superpuestos o fuera del suelo, pero no comprueban si existe una ruta a la meta. El visor dibuja polígonos por software y ordena caras por profundidad media. Puede mostrar errores de superposición. Sin importación de mallas, físicas verticales ni compatibilidad general con reglas de Ruby.
