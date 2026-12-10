# Modelos 3D de Obra en Marcha

Generado por `art3d/scripts/report.py` a partir de los `.usdz` de `ObraEnMarcha/Models/`
(no editar a mano; para regenerar todo: `art3d/scripts/build_all.sh`).
Licencias y autores: ver `art3d/LICENSES.md`. Vistas previas: `art3d/preview_<nombre>.png`
(el palo rojo de referencia mide 1,75 m) y `art3d/scene_preview.png`.

## Convenciones (todas los archivos)

- **Unidades:** metros (`metersPerUnit = 1`). **Y arriba** (`upAxis = "Y"`), convertido en los
  datos mismos: ningún nodo raíz rotado, así cada nodo tiene ejes limpios en SceneKit.
- **Origen:** en la base (Y = 0), centrado en X/Z. En las máquinas se centra el chasis/oruga
  (el brazo puede sobresalir).
- **Frente:** los vehículos y el obrero miran a **+X**. Izquierda = **−Z**, derecha = **+Z**.
  Las casas tienen la puerta hacia +X.
- **Materiales:** `UsdPreviewSurface` simples. Los modelos de Kenney usan su textura-paleta
  `colormap` (PNG 512×512, < 20 KB, embebida); los modelos propios usan colores planos
  con nombre (`yellow`, `orange`, `dark`, `glass`, `dirt`…), fáciles de recolorear desde código
  (`node.geometry?.material(named: "yellow")`). Metálicos sólo en moneda y pepita (metalness 0,35–0,4:
  con `scene.lightingEnvironment` se ven más brillantes).
- **Pivotes:** los nodos móviles (ruedas, caja, brazo…) tienen el origen en su eje de giro y
  **sin rotación** en reposo; sólo traslación. Cada objeto es un `Xform` con un hijo `Mesh`
  llamado `<nombre>_geo`.

## Resumen

Tamaño = bounding box en metros: X (largo, hacia el frente) × Y (alto) × Z (ancho).

| Archivo | Tamaño X × Y × Z (m) | Triángulos | Peso | Animación | Origen |
|---|---|---|---|---|---|
| `truck.usdz` | 6.65 × 3.34 × 2.78 | 4320 | 132 KB | — | propio (Blender) + ruedas Kenney Car Kit |
| `worker.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 119 KB | 0–32 @24 fps (1.33 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_idle.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 119 KB | 0–32 @24 fps (1.33 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_walk.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 118 KB | 0–16 @24 fps (0.67 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_run.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 117 KB | 0–12 @24 fps (0.50 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_dig.usdz` | 1.08 × 1.76 × 1.65 | 1017 | 121 KB | 0–36 @24 fps (1.50 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_work.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 116 KB | 0–16 @24 fps (0.67 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_swing.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 116 KB | 0–10 @24 fps (0.42 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_pickup.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 115 KB | 0–8 @24 fps (0.33 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_cheer.usdz` | 0.99 × 1.81 × 1.52 | 1017 | 116 KB | 0–16 @24 fps (0.67 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `worker_carry.usdz` | 1.04 × 1.80 × 1.37 | 1017 | 113 KB | 0–4 @24 fps (0.17 s) | Kenney Mini Characters (rig rígido + clip dig propio) |
| `tool_shovel.usdz` | 0.13 × 1.20 × 0.29 | 124 | 31 KB | — | Kenney Survival Kit |
| `tool_pickaxe.usdz` | 0.15 × 0.95 × 0.71 | 74 | 27 KB | — | Kenney Survival Kit |
| `wheelbarrow.usdz` | 1.73 × 0.86 × 0.71 | 1044 | 67 KB | — | propio + rueda Kenney Car Kit |
| `machine_skidsteer.usdz` | 3.02 × 2.07 × 1.97 | 2364 | 96 KB | — | propio + ruedas Kenney Car Kit |
| `machine_backhoe.usdz` | 7.39 × 2.98 × 2.89 | 3514 | 252 KB | — | Kenney Car Kit tractor-shovel (recoloreado) + brazo propio |
| `machine_excavator.usdz` | 7.46 × 4.00 × 2.68 | 2808 | 90 KB | — | propio |
| `house_1.usdz` | 7.72 × 5.03 × 9.50 | 1067 | 108 KB | — | Kenney City Kit Suburban (building-type-g, techo teja) |
| `house_2.usdz` | 10.00 × 5.16 × 10.00 | 1112 | 112 KB | — | Kenney City Kit Suburban (building-type-m) |
| `house_3.usdz` | 7.19 × 5.16 × 9.00 | 800 | 87 KB | — | Kenney City Kit Suburban (building-type-i) |
| `tree_1.usdz` | 3.71 × 6.50 × 3.71 | 164 | 24 KB | — | Kenney Road Block Kit (tree) |
| `tree_2.usdz` | 5.38 × 13.00 × 5.94 | 228 | 21 KB | — | Kenney Nature Kit (tree_thin, recoloreado "eucalipto") |
| `tree_3.usdz` | 5.81 × 8.00 × 5.81 | 336 | 31 KB | — | Kenney Nature Kit (tree_palmDetailedTall, palmera) |
| `fence.usdz` | 3.12 × 2.10 × 0.47 | 716 | 26 KB | — | propio (alambrado olímpico) |
| `water_tank.usdz` | 1.76 × 4.67 × 1.75 | 1492 | 49 KB | — | propio (tanque elevado) |
| `cone.usdz` | 0.56 × 0.70 × 0.56 | 172 | 29 KB | — | Kenney Car Kit (cone) |
| `bricks.usdz` | 1.03 × 0.83 × 1.00 | 3484 | 114 KB | — | propio (pallet de ladrillos huecos) |
| `relic_glyptodon.usdz` | 3.46 × 0.97 × 1.71 | 1820 | 58 KB | — | propio (caparazón fósil) |
| `relic_coin.usdz` | 0.05 × 0.01 × 0.05 | 692 | 25 KB | — | propio |
| `gold_nugget.usdz` | 0.07 × 0.04 × 0.06 | 80 | 6 KB | — | propio |

## Nodos relevantes

**truck.usdz** — nodos (ruta bajo `/truck`, posición del pivote en m, Y arriba):

- `chassis` @ (-0.03, 0.00, 0.00)
- `dump_bed` @ (-3.08, 1.12, -0.00)
- `dump_bed/dump_load` @ (-1.05, 1.28, -0.00)
- `wheel_front_left` @ (2.12, 0.55, -1.00)
- `wheel_front_right` @ (2.12, 0.55, 1.00)
- `wheel_rear1_left` @ (-1.23, 0.55, -1.00)
- `wheel_rear1_right` @ (-1.23, 0.55, 1.00)
- `wheel_rear2_left` @ (-2.41, 0.55, -1.00)
- `wheel_rear2_right` @ (-2.41, 0.55, 1.00)

**worker.usdz** — nodos (ruta bajo `/worker`, posición del pivote en m, Y arriba):

- `hips` @ (-0.07, -0.00, -0.00)
- `hips/leg_left` @ (-0.13, 0.37, -0.18)
- `hips/leg_left/leg_left_mesh` @ (-0.13, 0.37, -0.18)
- `hips/leg_right` @ (-0.13, 0.37, 0.18)
- `hips/leg_right/leg_right_mesh` @ (-0.13, 0.37, 0.18)
- `hips/torso` @ (-0.13, 0.37, -0.00)
- `hips/torso/arm_left` @ (-0.11, 0.61, -0.21)
- `hips/torso/arm_left/arm_left_mesh` @ (-0.11, 0.61, -0.21)
- `hips/torso/arm_right` @ (-0.11, 0.61, 0.21)
- `hips/torso/arm_right/arm_right_mesh` @ (-0.11, 0.61, 0.21)
- `hips/torso/arm_right/hand_right` @ (-0.13, 0.42, 0.26)
- `hips/torso/arm_right/hand_right/held_tool` @ (-0.13, 0.42, 0.26)
- `hips/torso/head` @ (-0.08, 0.73, -0.00)
- `hips/torso/head/head_mesh` @ (-0.08, 0.73, -0.00)
- `hips/torso/torso_mesh` @ (-0.13, 0.37, -0.00)

**wheelbarrow.usdz** — nodos (ruta bajo `/wheelbarrow`, posición del pivote en m, Y arriba):

- `wheel` @ (0.66, 0.20, -0.00)
- `body` @ (0.04, 0.00, -0.00)
- `body/load` @ (0.16, 0.47, -0.00)

**machine_skidsteer.usdz** — nodos (ruta bajo `/machine_skidsteer`, posición del pivote en m, Y arriba):

- `wheel_rear_left` @ (-0.48, 0.38, -0.73)
- `wheel_rear_right` @ (-0.48, 0.38, 0.73)
- `wheel_front_right` @ (0.58, 0.38, 0.73)
- `wheel_front_left` @ (0.58, 0.38, -0.73)
- `chassis` @ (0.10, 0.00, -0.00)
- `arm` @ (-0.75, 1.85, -0.00)
- `arm/bucket` @ (1.15, 0.62, -0.00)

**machine_backhoe.usdz** — nodos (ruta bajo `/machine_backhoe`, posición del pivote en m, Y arriba):

- `body` @ (-0.00, 0.05, 0.00)
- `body/rear_frame` @ (0.00, 0.05, -0.00)
- `body/arm` @ (-2.65, 1.45, -0.00)
- `body/arm/stick` @ (-4.30, 2.35, -0.00)
- `body/arm/stick/bucket` @ (-4.65, 0.80, -0.00)
- `body/loader` @ (1.10, 1.24, 0.00)
- `wheel_rear_right` @ (-1.19, 0.81, 0.85)
- `wheel_rear_left` @ (-1.19, 0.81, -0.85)
- `wheel_front_right` @ (0.72, 0.52, 0.72)
- `wheel_front_left` @ (0.72, 0.52, -0.72)

**machine_excavator.usdz** — nodos (ruta bajo `/machine_excavator`, posición del pivote en m, Y arriba):

- `upper` @ (0.00, 0.97, -0.00)
- `upper/arm` @ (1.05, 2.05, 0.25)
- `upper/arm/stick` @ (3.95, 3.10, 0.25)
- `upper/arm/stick/bucket` @ (4.35, 1.25, 0.25)
- `undercarriage` @ (0.00, 0.00, 0.00)


## Cómo animar los nodos (SceneKit)

```swift
let scene = try SCNScene(url: Bundle.main.url(forResource: "truck", withExtension: "usdz",
                                                  subdirectory: "Models")!)
let truck = scene.rootNode.childNode(withName: "truck", recursively: true)!
```

- **Ruedas** (`wheel_*`): eje = Z local. Para avanzar hacia +X: `wheel.eulerAngles.z -= distancia / radio`
  (radio camión 0,55 m; minicargadora 0,38; retro: delanteras 0,52, traseras 0,81; carretilla 0,20).
- **truck / `dump_bed`:** pivote en la bisagra trasera. Volcar = `dump_bed.eulerAngles.z = +0.8`
  (≈ 45°, levanta el frente). **`dump_load`** (hijo de la caja) es el montón de tierra: su origen está en
  el piso de la caja, así que `dump_load.scale.y = nivel` (0…1, usar 0.001 para "vacío" o `isHidden`).
- **wheelbarrow / `load`:** igual que `dump_load` (montón de tierra en la batea, `scale.y` 0…1).
  `wheel` gira en Z.
- **machine_excavator:** `upper` (superestructura, gira en **Y** sobre la oruga) → `arm` (pluma) →
  `stick` (balancín) → `bucket` (balde). `arm`/`stick`/`bucket` giran en **Z** local
  (positivo = sube el extremo delantero). `undercarriage` es la oruga fija.
- **machine_backhoe:** `body` (tractor Kenney recoloreado) → `loader` (pala frontal, gira en Z),
  `arm` → `stick` → `bucket` (brazo retro **atrás**, apunta a −X: positivo en Z = baja el brazo),
  `rear_frame` (estabilizadores). Ruedas `wheel_front_*` / `wheel_rear_*`.
- **machine_skidsteer:** `arm` (brazos de carga, pivote atrás arriba; positivo en Z = sube) → `bucket`
  (positivo en Z = levanta el filo / "curl"). `chassis` fijo.

## Obrero (worker) y animaciones

Personaje *Mini Characters* de Kenney (casco amarillo, chaleco naranja con banda reflectiva,
mameluco azul), alto ≈ 1,75 m (proporciones "chibi": cabeza grande). El glTF original era un
skin rígido; se convirtió a **nodos rígidos** (sin esqueleto) y las animaciones se hornearon como
animación de transformaciones (time samples USD, 24 fps), que SceneKit reproduce sin `SCNSkinner`.

Jerarquía: `hips` → `leg_left`, `leg_right`, `torso` → `arm_left`, `arm_right` → `hand_right` →
`held_tool` (pala en la mano; ocultarla con `isHidden` cuando no cava), `head`.
Rotar en Z local: positivo = brazo/pierna hacia adelante; torso negativo = se inclina hacia adelante.

| Archivo | Clip | Duración | Loop | Origen |
|---|---|---|---|---|
| `worker.usdz` | idle (respiración) | 1,33 s | sí | Kenney `idle` |
| `worker_idle.usdz` | idle | 1,33 s | sí | Kenney `idle` |
| `worker_walk.usdz` | caminar | 0,67 s | sí | Kenney `walk` |
| `worker_run.usdz` | correr | 0,50 s | sí | Kenney `sprint` |
| `worker_dig.usdz` | **cavar con pala** (clavar, levantar, tirar) | 1,50 s | sí | propio |
| `worker_work.usdz` | trabajar/manipular (mano derecha) | 0,67 s | sí | Kenney `interact-right` |
| `worker_swing.usdz` | golpe (picar con pico) | 0,42 s | sí | Kenney `attack-melee-right` |
| `worker_pickup.usdz` | agacharse a levantar | 0,33 s | no | Kenney `pick-up` |
| `worker_cheer.usdz` | festejar / "sí" | 0,67 s | sí | Kenney `emote-yes` |
| `worker_carry.usdz` | cargar con dos manos (empujar carretilla) | 0,17 s | pose | Kenney `holding-both` |

Todos los `worker_*.usdz` tienen **la misma jerarquía y nombres** que `worker.usdz`, así que un clip
se puede pasar al obrero ya cargado copiando los `SCNAnimationPlayer` nodo por nodo:

```swift
func clip(_ file: String) -> [String: SCNAnimationPlayer] {
    let url = Bundle.main.url(forResource: file, withExtension: "usdz", subdirectory: "Models")!
    let src = try! SCNScene(url: url)
    var out: [String: SCNAnimationPlayer] = [:]
    src.rootNode.enumerateHierarchy { n, _ in
        if let name = n.name, let key = n.animationKeys.first, let p = n.animationPlayer(forKey: key) {
            out[name] = p
        }
    }
    return out
}
func play(_ players: [String: SCNAnimationPlayer], on worker: SCNNode) {
    for (name, p) in players {
        guard let n = worker.childNode(withName: name, recursively: true) else { continue }
        n.removeAllAnimations()
        p.animation.repeatCount = .greatestFiniteMagnitude
        n.addAnimationPlayer(p, forKey: "clip"); p.play()
    }
}
```

(Verificado en Blender/usd-core; conviene confirmar en el dispositivo cómo SceneKit nombra las
claves de animación. Alternativa sin archivos: animar `arm_right`, `torso`, etc. por código.)
