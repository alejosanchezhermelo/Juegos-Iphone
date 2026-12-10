# Obra en Marcha 🏗️

Juego para iPhone (Swift + SceneKit 3D). Arrancás con una pala en un lote de Funes y vas comprando
herramientas y máquinas, contratando cuadrilla y terminando obras cada vez más grandes.

## Cómo se juega
- **Arrastrá el dedo** sobre la tierra para cavar. Solo se puede cavar lo que está expuesto (de arriba hacia abajo).
- La tierra va a la **carretilla**. Cuando se llena, **tocá el camión** (o "Vender carga") para cobrar.
- Suelos: tierra (fácil), tosca (3 golpes), piedra (7 golpes, paga más) y tesoros 💰.
- Al excavar el 90% del lote, la obra termina: cobrás un premio y pasás a la siguiente (más dura, paga más).

## Tienda (con plata del juego)
- **Herramientas:** pala → pala ancha → pico y pala → minicargadora → retroexcavadora → excavadora gigante.
- **Mejoras:** capacidad, velocidad y valor. Cada compra encarece la siguiente.
- **Cuadrilla:** obreros que cavan solos y ganan mientras no jugás (hasta 2 horas).
- **Impulsos:** Turbo x2 y Mate para la cuadrilla (60 s).

## Instalar en el iPhone con SideStore
1. Cada push a GitHub compila el juego automáticamente (pestaña **Actions**).
2. En el iPhone, abrí **Releases** del repositorio y descargá el último `ObraEnMarcha.ipa`.
3. Abrí SideStore → **My Apps** → **+** → elegí el `.ipa`.

## Desarrollo
El proyecto Xcode se genera con [XcodeGen](https://github.com/yonaskolb/XcodeGen) desde `project.yml`:
```
brew install xcodegen && xcodegen generate && open ObraEnMarcha.xcodeproj
```
