# Licencias de los modelos 3D (ObraEnMarcha/Models)

Todos los modelos son **CC0 1.0 (dominio público)**: uso comercial libre, sin obligación de
atribución. Igual se agradece en los créditos ("Modelos 3D: Kenney (www.kenney.nl) y Quaternius (quaternius.com)").
Texto de la licencia: https://creativecommons.org/publicdomain/zero/1.0/

## Packs de terceros

Las copias de los archivos usados (sólo los usados, con su `License.txt` original) están en
`art3d/sources/<pack>/`. Se descargaron los zips oficiales de Kenney publicados por el usuario
`kenney` en OpenGameArt (kenney.nl rechazaba descargas automáticas con 403); el `License.txt` dentro
de cada zip dice: *"Created/distributed by Kenney (www.kenney.nl) — License: (Creative Commons Zero,
CC0) http://creativecommons.org/publicdomain/zero/1.0/"*.

| Pack (versión) | Autor | Página oficial | Descarga usada | Licencia | Archivos usados → modelo |
|---|---|---|---|---|---|
| Car Kit (3.1) | Kenney | https://kenney.nl/assets/car-kit | https://opengameart.org/content/car-kit | CC0 1.0 | `cone.glb` → cone; `tractor-shovel.glb` → machine_backhoe (base, recoloreado); `wheel-default.glb` → rueda de wheelbarrow |
| City Kit Suburban (2.0) | Kenney | https://kenney.nl/assets/city-kit-suburban | https://opengameart.org/content/city-kit-suburban | CC0 1.0 | `building-type-g/m/i.glb` → house_1/2/3 (paleta editada: techo teja, paredes crema/amarillas) |
| Ultimate Animated Character Pack (nov 2019) | Quaternius | https://quaternius.com/packs/ultimatedanimatedcharacter.html | https://opengameart.org/content/animated-characters-pack (subido por el autor, usuario `quaternius`) | CC0 1.0 | `FBX/Worker_Male.fbx` (+ sus animaciones Idle, Walk, Walk_Carry, PickUp, Punch, Victory) → worker*.usdz (colores editados: casco amarillo, chaleco naranja). El zip no trae archivo de licencia: la nota `sources/quaternius_ultimate-animated-character/License.txt` registra la licencia CC0 declarada en ambas páginas. |
| Mini Characters (2.0) | Kenney | https://kenney.nl/assets/mini-characters | https://opengameart.org/content/mini-characters | CC0 1.0 | `character-worker.glb` (+ animaciones) → obrero **de respaldo** en `art3d/fallback_worker_kenney/` (no está en Models) |
| Survival Kit (2.0) | Kenney | https://kenney.nl/assets/survival-kit | https://opengameart.org/content/survival-kit | CC0 1.0 | `tool-shovel.glb` → tool_shovel y pala en la mano del obrero (`held_tool`); `tool-pickaxe.glb` → tool_pickaxe |
| Nature Kit (2.1) | Kenney | https://kenney.nl/assets/nature-kit | https://opengameart.org/content/nature-kit | CC0 1.0 | `tree_thin.glb` → tree_2 (recoloreado "eucalipto"); `tree_palmDetailedTall.glb` → tree_3 (palmera) |
| Road Block Kit (2.0) | Kenney | https://kenney.nl/assets/road-block-kit | https://opengameart.org/content/road-block-kit | CC0 1.0 | `tree.glb` → tree_1 |

## Modelos propios (hechos por script en Blender para este proyecto)

Creados desde cero con `bpy` (`art3d/scripts/build_vehicles.py`, `build_props.py`, `build_tools.py`,
`build_worker_q.py` para los clips "dig" y "swing"); se publican como **CC0 1.0** igual que el resto:

- `truck.usdz` (camión volcador, ruedas propias con llanta y dibujo)
- `machine_excavator.usdz`, `machine_skidsteer.usdz`, brazo retro de `machine_backhoe.usdz`
- `wheelbarrow.usdz` (rueda Kenney), `dirt_pile.usdz` (extra), `fence.usdz`, `water_tank.usdz`, `bricks.usdz`
- `relic_glyptodon.usdz`, `relic_coin.usdz`, `gold_nugget.usdz`
- animaciones `worker_dig.usdz` y `worker_swing.usdz` (sobre el personaje de Quaternius)
- escalera de herramientas: `tool_hand.usdz`, `tool_jackhammer.usdz`, `dynamite.usdz`,
  `dynamite_bundle.usdz`, `detonator.usdz`, `machine_bucketwheel.usdz` (`art3d/scripts/build_tools.py`)

Herramientas: Blender 4.2.3 LTS (GPL, sólo como herramienta; no afecta la licencia de los
modelos), usd-core (Pixar USD, Apache-2.0-modificada, sólo como herramienta), Pillow.
