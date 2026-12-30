# Yaleo 0.4 · Memingo y OpenGL

El punto de entrada de Linux es `sh yaleo`. El lanzador compila game.mgo, gl/graphics.mgo y gl/studio.mgo juntos como bytecode Memingo. Para interpretar la fuente usa `sh yaleo --source`. No se carga play.py ni Pygame. Memingo utiliza su propio intérprete basado en Python. El adaptador C traduce comandos a OpenGL 2.1 y devuelve eventos SDL2. Requiere /dev/shm con escritura y ejecución de binarios en /tmp.

## AnduinOS y Ubuntu

Desde la raíz del repositorio, con Git y Python 3.10 o posterior

    sudo apt install build-essential libsdl2-2.0-0 libgl1 libjson-c5 python3-venv
    cd memingo3d
    python3 -m venv .venv-gl
    . .venv-gl/bin/activate
    pip install git+https://github.com/Reaccionador2Jeje/Memingo.git@d244ddfdd889d890f5b9f205b579eaf44d57e80c
    sh yaleo

Si ya tienes Memingo v1-runtime alfa 6 en PATH, puedes omitir la instalación del intérprete. Para probar sin pantalla con Mesa usa `sh gl/test.sh`. El controlador gráfico se imprime al arrancar. Si aparece llvmpipe, se está renderizando en CPU. Para forzar ese modo con Mesa usa `LIBGL_ALWAYS_SOFTWARE=1 sh yaleo`.

## Controles

La versión GL usa teclado y muestra el estado en el título de la ventana. Abre custom.json si existe y en caso contrario garden.json.

| Tecla | Acción |
|---|---|
| Tab, flechas | Elegir objeto y moverlo por los ejes del mundo |
| 1, 2, 3 | Añadir bloque, cristal o peligro |
| T | Cambiar entre automático, liso, pasto, ladrillo y madera |
| Supr, Z, Y | Eliminar, deshacer o rehacer |
| F2, F5 | Guardar custom.json o alternar edición y juego |
| WASD, espacio, R | Caminar, pausar y reiniciar |
| Q/E, -/= | Girar por cuartos de vuelta y cambiar distancia |
| F6, F7, F8 | Alternar sombras, luz y texturas |
| F9 | Alternar límite de 30 o 60 FPS |
| Esc | Salir |

## API gráfica de Memingo

Las funciones de gl/graphics.mgo acumulan comandos hasta el final del cuadro. La cámara usa grados. En el espacio de renderizado Y apunta arriba y Z hacia la cámara. shape convierte el eje Z del jardín y apoya las figuras en el suelo. Ejemplo para añadir una figura visual después de drawWorld en render, sin cambiar las colisiones

```mgo
material("#E0A34D",4)
mesh(meshes.cube,120,0,180,50,70,50)
```

- camera(yaw,radius) configura perspectiva y vista.
- sun(x,z,power) fija dirección e intensidad. Modifica la llamada en drawWorld para cambiar la luz principal.
- uploadTexture(id,w,h,pixels) carga luminancia de 0 a 255 en orden de filas. Usa un ancho múltiplo de 4 y hasta 256 por lado. Los identificadores 2 a 4 están reservados.
- material(hex,id) aplica tinte y textura. El identificador 1 desactiva la textura.
- mesh(id,x,y,z,width,height,length) dibuja cube, plane o pyramid mediante listas OpenGL reutilizables.

Perfil ligero de 960 × 600, texturas procedurales de 16 × 16 cargadas una vez y sombras planas sobre el suelo. Sin sombras entre objetos ni carga de PNG. La edición GL aún no incorpora paneles, arrastre ni exportación ZIP. El modo anterior conserva esas funciones y exporta su propio renderizador. El límite de FPS no garantiza el rendimiento del hardware.

---

## Versión anterior con Pygame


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
