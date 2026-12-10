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
