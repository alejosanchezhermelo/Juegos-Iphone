# Licencias de los modelos 3D (ObraEnMarcha/Models)

Todos los modelos son **CC0 1.0 (dominio público)**: uso comercial libre, sin obligación de
atribución. Igual se agradece a Kenney en los créditos ("Modelos 3D: Kenney, www.kenney.nl").
Texto de la licencia: https://creativecommons.org/publicdomain/zero/1.0/

## Packs de terceros

Las copias de los archivos usados (sólo los usados, con su `License.txt` original) están en
`art3d/sources/<pack>/`. Se descargaron los zips oficiales de Kenney publicados por el usuario
`kenney` en OpenGameArt (kenney.nl rechazaba descargas automáticas con 403); el `License.txt` dentro
de cada zip dice: *"Created/distributed by Kenney (www.kenney.nl) — License: (Creative Commons Zero,
CC0) http://creativecommons.org/publicdomain/zero/1.0/"*.

| Pack (versión) | Autor | Página oficial | Descarga usada | Licencia | Archivos usados → modelo |
|---|---|---|---|---|---|
| Car Kit (3.1) | Kenney | https://kenney.nl/assets/car-kit | https://opengameart.org/content/car-kit | CC0 1.0 | `cone.glb` → cone; `tractor-shovel.glb` → machine_backhoe (base, recoloreado); `wheel-truck.glb` → ruedas de truck; `wheel-dark.glb` → ruedas de machine_skidsteer; `wheel-default.glb` → rueda de wheelbarrow |
| City Kit Suburban (2.0) | Kenney | https://kenney.nl/assets/city-kit-suburban | https://opengameart.org/content/city-kit-suburban | CC0 1.0 | `building-type-g/m/i.glb` → house_1/2/3 (paleta editada: techo teja, paredes crema/amarillas) |
| Mini Characters (2.0) | Kenney | https://kenney.nl/assets/mini-characters | https://opengameart.org/content/mini-characters | CC0 1.0 | `character-worker.glb` (+ sus animaciones) → worker*.usdz (paleta editada: casco amarillo, chaleco naranja) |
| Survival Kit (2.0) | Kenney | https://kenney.nl/assets/survival-kit | https://opengameart.org/content/survival-kit | CC0 1.0 | `tool-shovel.glb` → tool_shovel y pala en la mano del obrero; `tool-pickaxe.glb` → tool_pickaxe |
| Nature Kit (2.1) | Kenney | https://kenney.nl/assets/nature-kit | https://opengameart.org/content/nature-kit | CC0 1.0 | `tree_thin.glb` → tree_2 (recoloreado "eucalipto"); `tree_palmDetailedTall.glb` → tree_3 (palmera) |
| Road Block Kit (2.0) | Kenney | https://kenney.nl/assets/road-block-kit | https://opengameart.org/content/road-block-kit | CC0 1.0 | `tree.glb` → tree_1 |

## Modelos propios (hechos por script en Blender para este proyecto)

Creados desde cero con `bpy` (`art3d/scripts/build_vehicles.py`, `build_props.py`,
`build_worker.py` para el clip "dig"); se publican como **CC0 1.0** igual que el resto:

- `truck.usdz` (camión volcador; sólo las ruedas son de Kenney Car Kit)
- `machine_excavator.usdz`, `machine_skidsteer.usdz` (ruedas Kenney), brazo retro de `machine_backhoe.usdz`
- `wheelbarrow.usdz` (rueda Kenney), `fence.usdz`, `water_tank.usdz`, `bricks.usdz`
- `relic_glyptodon.usdz`, `relic_coin.usdz`, `gold_nugget.usdz`
- animación `worker_dig.usdz` (sobre el personaje de Kenney)

Herramientas: Blender 4.2.3 LTS (GPL, sólo como herramienta; no afecta la licencia de los
modelos), usd-core (Pixar USD, Apache-2.0-modificada, sólo como herramienta), Pillow.
