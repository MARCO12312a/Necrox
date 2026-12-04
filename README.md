# Necrox

Mi proyecto de juego para Harvest.

Shooter top-down de acción y horror por oleadas hecho en **Godot 4.7.2** con GDScript, inspirado en *Enter the Gungeon* y *Core Keeper*. Todo en pixel art a escala 10.

**Jugar en el navegador (versión 0.7):** https://marco12312a.github.io/Necrox/

## Controles

| Acción | Tecla |
| --- | --- |
| Moverse | W A S D |
| Apuntar y disparar | Mouse, clic izquierdo |
| Ataque especial | Clic derecho |
| Rodar | Espacio |
| Recargar | R |
| Interactuar (caja, altar, trampas) | E |
| Inventario | Tab |
| Cambiar de arma | 1, 2, 3 o rueda del mouse |
| Pausa y controles | Esc |

Los controles se pueden cambiar desde el menú de pausa.

## Qué tiene

- Movimiento y roll al estilo Gungeon, con invulnerabilidad durante el roll.
- 30 armas de fuego con balas propias (escopetas, uzi, francotirador, lanzacohetes, lanzallamas, dardos, bengalas, clavos explosivos…), munición, retroceso y recargas animadas.
- 11 armas cuerpo a cuerpo que reemplazan el puño: katanas, lanzas, un martillo con onda expansiva y una motosierra que parte a los enemigos en dos.
- Oleadas infinitas con dificultad progresiva, oleadas malditas, rachas y créditos.
- Caja misteriosa, power-ups y altar de mutaciones.
- Siete tipos de enemigo con IA:
  - **Directo** (cuerpo a cuerpo): 5 personalidades (combo, embestida, finta, esquivo, rabia), te rodea y castiga el roll.
  - **Tirador**: se cubre, cambia de posición y adelanta sus disparos.
  - **Excavador**: se entierra y sale por tus flancos.
  - **Inflado**: bolsa de carne que revienta en sangre al tocarte o al morir.
  - **Huevo y larvas**: el huevo suelta larvas rápidas hasta que lo rompes.
  - **Escudero**: escudo de hueso que te devuelve las balas; hay que flanquearlo o romperlo.
  - **Sacerdote**: revive cadáveres y le pone escudos de sangre a sus aliados.
- El cadáver del enemigo directo puede revivir si no lo rematas.
- Mapa con decoración, fuego, ratas, moscas, barriles y cajas destructibles, barriles explosivos, trampas de fuego pagadas y pinchos.
- Sangre, vísceras, partículas, luces dinámicas y post-procesado.
- Música original generada por código y efectos de sonido.
- Modo desarrollador: Ctrl + Espacio en el menú de inicio.

## Abrir el proyecto

1. Instala [Godot 4.7.2](https://godotengine.org/download).
2. Clona el repositorio e importa `project.godot` desde el gestor de proyectos.
3. Ejecuta la escena principal con F5.

La versión web exportada está en `docs/` y se publica con GitHub Pages.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `scenes/` | Escenas del juego (jugador, enemigos, armas, mapa, HUD, menús) |
| `scripts/` | Lógica en GDScript |
| `assets/` | Sprites, fuentes, sonidos y música |
| `ITEMS/` | Recursos de las armas e ítems |
| `docs/` | Exportación web jugable |

## Créditos

- Programación: Marco Molina
- Arte: Tauro

## Recursos de terceros

Proyecto personal y sin fines comerciales. Algunos recursos pertenecen a sus dueños y se usan solo como homenaje:

- **Terraria** (Re-Logic): sprites de armas y efectos de sonido. El script `descargar_assets.py` los baja de la [Wiki de Terraria](https://terraria.wiki.gg) (con respaldo en [terraria.fandom.com](https://terraria.fandom.com)). Mientras no se corra, el juego usa versiones dibujadas por código.
- **Enter the Gungeon** (Dodge Roll / Devolver Digital): sprites del Tirador basados en el Bullet Kin y recursos de referencia. Se consiguen a mano en [The Sounds Resource](https://www.sounds-resource.com/pc_computer/enterthegungeon/) y [The Spriters Resource](https://www.spriters-resource.com/pc_computer/enterthegungeon/).
- **Kenney** ([kenney.nl](https://kenney.nl)): paquetes *Impact Sounds* y *RPG Audio*, licencia CC0.
- Fuente Alagard.

Hechos para este juego (sin derechos de terceros): la música, los sonidos de tajos, estocada, martillazo y motosierra (sintetizados con Python), y los sprites de los enemigos nuevos y de las armas de relleno, dibujados por código.

### Descargar los recursos de terceros

Con Python 3 instalado, desde la carpeta del proyecto:

```
python descargar_assets.py
```

Opciones: `--solo sprites|sonidos|kenney|gungeon` y `--reemplazar-tajos` (cambia los tajos sintetizados por los de Terraria). Los sprites hechos por código quedan respaldados en `Versions/respaldo_sprites_codigo`.
