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
- 22 armas con balas propias (escopetas, uzi, francotirador, lanzacohetes, lanzallamas, dardos…), munición y recarga.
- Oleadas infinitas con dificultad progresiva, oleadas malditas, rachas y créditos.
- Caja misteriosa, power-ups y altar de mutaciones.
- Tres tipos de enemigo con IA:
  - **Directo** (cuerpo a cuerpo): 5 personalidades (combo, embestida, finta, esquivo, rabia), te rodea y castiga el roll.
  - **Tirador**: se cubre, cambia de posición y adelanta sus disparos.
  - **Excavador**: se entierra y sale por tus flancos.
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

Proyecto personal y sin fines comerciales. Algunos recursos pertenecen a sus dueños:

- Sprites de armas y efectos de sonido de **Terraria** (Re-Logic).
- Sprites del Tirador basados en el Bullet Kin de **Enter the Gungeon** (Dodge Roll / Devolver Digital).
- Fuente Alagard.
- Plugin [Godot Super Wakatime](addons/godot_super-wakatime/README.md) con su propia licencia.
