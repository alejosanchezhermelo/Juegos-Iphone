# Modelos 3D de Obra en Marcha

Generado por `art3d/scripts/report.py` a partir de los `.usdz` de `ObraEnMarcha/Models/`
(no editar a mano; para regenerar todo: `art3d/scripts/build_all.sh`).
Licencias y autores: ver `art3d/LICENSES.md`. Vistas previas: `art3d/preview_<nombre>.png`
(el palo rojo de referencia mide 1,75 m) y `art3d/scene_preview.png`.

## Convenciones (todas los archivos)

- **Unidades:** metros (`metersPerUnit = 1`). **Y arriba** (`upAxis = "Y"`), convertido en los
  datos mismos: ningún nodo raíz rotado, así cada nodo tiene ejes limpios en SceneKit
  (única excepción: el nodo interno `rig` del obrero con esqueleto, ver abajo).
- **Origen:** en la base (Y = 0), centrado en X/Z. En las máquinas se centra el chasis/oruga
  (el brazo puede sobresalir).
- **Frente:** los vehículos y el obrero miran a **+X**. Izquierda = **−Z**, derecha = **+Z**.
  Las casas tienen la puerta hacia +X.
- **Materiales:** `UsdPreviewSurface` PBR simples. Los modelos de Kenney usan su textura-paleta
  `colormap` (PNG 512×512, < 20 KB, embebida); los modelos propios usan colores con nombre
  (`yellow`, `orange`, `dark`, `glass`, `chrome`, `steel`, `rubber`, `dirt`…) con rugosidad/metalicidad
  propias (pintura 0,38–0,45 rug.; `chrome`/`steel` metálicos; `rubber`/`dirt` mate), fáciles de
  recolorear desde código (`node.geometry?.material(named: "yellow")`). Con
  `scene.lightingEnvironment` (un HDR o cielo procedural) los metales y la pintura se ven mejor.
- **Sombreado:** suave con bordes biselados (auto-smooth 35°: superficies curvas suaves, aristas
  marcadas nítidas). Las normales van en el archivo; no hace falta nada en SceneKit.
- **Pivotes:** los nodos móviles (ruedas, caja, brazo…) tienen el origen en su eje de giro y
  **sin rotación** en reposo; sólo traslación. Cada objeto es un `Xform` con un hijo `Mesh`
  llamado `<nombre>_geo`.

## Resumen

Tamaño = bounding box en metros: X (largo, hacia el frente) × Y (alto) × Z (ancho).

{{TABLE}}

## Nodos relevantes

{{NODES}}

## Cómo animar los nodos (SceneKit)

```swift
let scene = try SCNScene(url: Bundle.main.url(forResource: "truck", withExtension: "usdz",
                                                  subdirectory: "Models")!)
let truck = scene.rootNode.childNode(withName: "truck", recursively: true)!
```

- **Ruedas** (`wheel_*`): eje = Z local. Para avanzar hacia +X: `wheel.eulerAngles.z -= distancia / radio`
  (radio camión 0,55 m; minicargadora 0,38; retro: delanteras 0,52, traseras 0,81; carretilla 0,20).
  Las del camión y la minicargadora tienen llanta, tuercas y dibujo con tacos, así que el giro se nota.
- **truck / `dump_bed`:** pivote en la bisagra trasera. Volcar = `dump_bed.eulerAngles.z = +0.8`
  (≈ 45°, levanta el frente). **`dump_load`** (hijo de la caja) es el montón de tierra: su origen está en
  el piso de la caja, así que `dump_load.scale.y = nivel` (0…1, usar 0.001 para "vacío" o `isHidden`).
- **wheelbarrow / `load`:** igual que `dump_load` (montón de tierra en la batea, `scale.y` 0…1).
  `wheel` gira en Z.
- **dirt_pile** (extra): montículo de tierra orgánico de 3,6 × 1,3 × 2,8 m, origen en el centro de la
  base; `scale.y` 0…1 sirve para mostrar cuánto se sacó del pozo.
- **machine_excavator:** `upper` (superestructura, gira en **Y** sobre la oruga) → `arm` (pluma) →
  `stick` (balancín) → `bucket` (balde). `arm`/`stick`/`bucket` giran en **Z** local
  (positivo = sube el extremo delantero). `undercarriage` es la oruga fija.
- **machine_backhoe:** `body` (tractor Kenney recoloreado) → `loader` (pala frontal, gira en Z),
  `arm` → `stick` → `bucket` (brazo retro **atrás**, apunta a −X: positivo en Z = baja el brazo),
  `rear_frame` (estabilizadores). Ruedas `wheel_front_*` / `wheel_rear_*`.
- **machine_skidsteer:** `arm` (brazos de carga, pivote atrás arriba; positivo en Z = sube) → `bucket`
  (positivo en Z = levanta el filo / "curl"). `chassis` fijo.

## Escalera de herramientas (mano → pala → pico → martillo → minicargadora → retro → dinamita → excavadora → rotopala)

- **tool_hand** (0,27 m): guante de trabajo amarillo con puño naranja, índice apuntando a **+X**, palma
  hacia abajo. Un solo nodo `hand`. Para usarlo como cursor, ubicar la punta del índice
  (≈ +0,13 m en X, 0,05 m en Y) sobre el punto apuntado.
- **tool_shovel**, **tool_pickaxe**: Kenney Survival Kit (ver arriba).
- **tool_jackhammer** (1,11 m de alto, apoyado en la punta): `body` (cuerpo, manija en T, manguera)
  y **`bit`** (cincel). El origen de `bit` está en el mandril: para el golpeteo animar
  `bit.position.y` entre 0 y −0,03 m, y/o sacudir todo el nodo raíz unos milímetros.
- **dynamite** (cartucho rojo 0,20 m + mecha, 0,29 m en total) y **dynamite_bundle** (atado de 3 con
  cinta negra y una mecha común). La chispa de la punta es el material `spark` (naranja): se puede
  animar su `emission`. Un solo nodo cada uno.
- **detonator** (caja de madera 0,26 × 0,20 × 0,20 m): `body` y **`plunger`** (barra en T + vástago).
  El origen de `plunger` está en la tapa de la caja: **bajar `plunger.position.y` −0,14 m** = detonar.
- **machine_bucketwheel** (rotopala, 39 × 23,7 × 13,3 m): `undercarriage` (dos orugas, fijo) →
  `upper` (superestructura con casa de máquinas, mástil en A, contrapeso; gira en **Y**) →
  **`boom`** (pluma de celosía con cinta transportadora, cabina del operador; pivote en la bisagra,
  gira en **Z**, positivo = sube la rueda) → **`wheel`** (rueda de 12 cangilones, Ø 10,6 m, origen en
  el cubo; **gira en Z local**: `wheel.eulerAngles.z -= ω·dt` corta hacia adelante). Con su tamaño
  real conviene cámara alejada o escalar el nodo raíz (p. ej. 0,5) si no entra en el lote.

## Obrero (worker) y animaciones

Personaje *Worker_Male* del *Ultimate Animated Character Pack* de **Quaternius** (CC0): proporciones
más realistas que el muñeco de Kenney, malla suave (≈ 2 650 triángulos), casco amarillo, chaleco
naranja, remera blanca, pantalón azul. Alto 1,75 m, mira a +X. Lleva una **pala** (Kenney) en la
mano derecha.

**Es un personaje con esqueleto (UsdSkel)**: SceneKit lo carga como malla con `SCNSkinner` y la
animación del esqueleto (time samples, 24 fps). Estructura:

```
worker                (Xform raíz, sin transformación)
└─ rig                (Xform: rotación −90° en X; convierte el esqueleto Z-up de Blender a Y-up)
   └─ skeleton        (SkelRoot)
      ├─ CharacterArmature   (Skeleton, 32 huesos) + Anim (SkelAnimation)
      ├─ body / body_geo     (malla con subconjuntos por material: skin, shirt, vest, pants, helmet, eyes)
      └─ held_tool / held_tool_geo   (pala, pesada 100 % al hueso Fist_R → sigue la mano)
```

Huesos útiles: `Hips`, `Torso`, `Neck`, `Head`, `UpperArm_L/R`, `LowerArm_L/R`, `Fist_L/R`,
`UpperLeg_L/R`, `LowerLeg_L/R`, `Foot_L/R`. Ocultar la pala: `held_tool.isHidden = true` (p. ej. en
`carry`/`cheer`). Para mover al obrero, mover/rotar el nodo `worker` (no `rig`).

| Archivo | Clip | Duración | Loop | Origen |
|---|---|---|---|---|
| `worker.usdz` | idle (respiración) | 4,2 s | sí | Quaternius `Idle` |
| `worker_idle.usdz` | idle | 4,2 s | sí | Quaternius `Idle` |
| `worker_walk.usdz` | caminar | 1,25 s | sí | Quaternius `Walk` |
| `worker_run.usdz` | caminar rápido / trotar | 0,75 s | sí | `Walk` a 40 fps |
| `worker_carry.usdz` | caminar cargando con dos manos (carretilla, bolsa) | 1,25 s | sí | Quaternius `Walk_Carry` |
| `worker_dig.usdz` | **cavar con pala** (clavar, levantar, tirar) | 1,5 s | sí | propio |
| `worker_swing.usdz` | golpe de arriba hacia abajo (picar) | 1,1 s | sí | propio |
| `worker_work.usdz` | trabajar / golpear (martillar, empujar) | 0,75 s | sí | Quaternius `Punch` |
| `worker_pickup.usdz` | agacharse a levantar | 1,25 s | no | Quaternius `PickUp` |
| `worker_cheer.usdz` | festejar | 1,9 s | sí | Quaternius `Victory` |

Todos los `worker_*.usdz` tienen **la misma malla, esqueleto y nombres** que `worker.usdz`; sólo cambia
la animación. Para pasar un clip al obrero ya cargado, copiar los `SCNAnimationPlayer` nodo por nodo
(funciona igual con animaciones de esqueleto o de nodos):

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

**Verificado** con usd-core (skinning horneado en memoria: poses y bbox correctos) y en Blender
(import + render de cada clip). **No verificado en un iPhone**: el soporte de UsdSkel en SceneKit
existe (iOS 13+) pero conviene probarlo al integrar. **Plan B:** `art3d/fallback_worker_kenney/`
tiene el obrero anterior de Kenney (nodos rígidos `hips`/`torso`/`arm_*`/`hand_right`/`held_tool`…,
sin esqueleto, mismos nombres de archivo y clips): copiar esos `.usdz` a `Models/` si el esqueleto da
problemas. Regenerarlo: `MODELS_OUT=art3d/fallback_worker_kenney blender -b --python art3d/scripts/build_worker.py`.
