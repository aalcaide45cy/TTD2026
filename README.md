# Transport Tycoon 2026

Juego de gestión de transporte en 2D isométrico hecho en **Godot 4.3+ (GDScript)**, inspirado en los clásicos tycoon de transporte pero con contenido 100 % original: de las diligencias de 1830 al hyperloop y los drones de carga.

## Cómo jugar

1. Abre Godot 4.3 o superior y pulsa **Importar** → selecciona `project.godot` de esta carpeta.
2. Pulsa **F5** (Ejecutar proyecto).
3. En el menú elige año de inicio, tamaño de mapa, agua y relieve, y pulsa **Nueva partida**.

### Controles

| Acción | Tecla / ratón |
|---|---|
| Mover cámara | WASD / flechas / arrastrar con clic derecho o central |
| Zoom | Rueda del ratón |
| Velocidad | 1–5, espacio = pausa |
| Cancelar herramienta | Esc o clic derecho |
| Cuadrícula | G |
| Guardar / cargar | F5 / F9 |

### Primeros pasos

1. **Carretera → Parada**: construye dos paradas sobre calles rectas de dos ciudades (o dentro de una grande).
2. **Carretera → Cochera** junto a una calle, haz clic en ella con *Info* y pulsa **Comprar vehículo** (p. ej. una diligencia).
3. Tras comprar, haz clic en las estaciones de la ruta. Con dos paradas el vehículo arranca solo.
4. Para mercancías: pon una estación cuya área de captación (zona azul) cubra una industria, y otra junto a la industria o ciudad que acepta esa carga.

## Contenido

- **6 eras**: caballos (1830), vapor (1870), motor (1910), reactor (1950), digital (1990) y futura (2030+). Cada año salen vehículos, vías, puentes e industrias nuevas.
- **Carretera**: camino de tierra, calzada empedrada, asfalto, autopista y vía inteligente; 14 vehículos (carretas, diligencias, ómnibus, carros de vapor, autobuses, camiones, autocares, eléctricos, autónomos y cápsulas de carga).
- **Ferrocarril**: vía primitiva, de acero, electrificada y de alta velocidad, más **monorraíl, maglev e hyperloop** con sus propias vías. Locomotoras de vapor, diésel, eléctricas, AVE, maglev y cápsulas hyperloop; 5 tipos de vagón.
- **Agua**: muelles, astilleros y canales excavables; gabarras, veleros, vapores de ruedas, cargueros, ferris, petroleros, portacontenedores, aerodeslizadores, hidroalas y buques autónomos.
- **Aire**: aeródromos, aeropuertos internacionales, helipuertos y vertipuertos; dirigibles, biplanos, aviones de hélice, reactores, jumbos, supersónicos, helicópteros, drones de carga, taxis aéreos eVTOL, zepelines solares e hipersónicos.
- **Puentes** de madera, piedra, hierro, hormigón, colgantes y de fibra de carbono, y **túneles**.
- **19 cargas y 17 industrias** con cadenas de producción (madera → aserradero → mercancías, mineral → acería → acero → fábrica, petróleo → refinería → combustible + químicos, tierras raras → electrónica, litio → baterías, hidrógeno verde…).
- **Ciudades vivas** que crecen según el servicio de transporte y las entregas, construyen calles nuevas y renuevan sus edificios con el estilo de cada era.
- Estaciones con valoración por carga, transbordos, carga completa, préstamos, mantenimiento, autoguardado anual y quiebra.

## Arte

Los sprites se cargan de `assets/sprites/<clave>.png`. Si falta alguno, el juego genera un sprite isométrico procedural, así que siempre es jugable. Las claves están en `scripts/render/ObjectLayer.gd`, `scripts/render/VehicleLayer.gd` y `scripts/autoload/Art.gd`.

## Pruebas automáticas

```
godot --headless --path . --import
godot --headless --path . res://tests/TestRunner.tscn
```

Genera mapas, construye carreteras, vías, puentes, aeródromos, compra vehículos, simula dos años y prueba guardar/cargar.

## Estructura

- `scripts/autoload/` — `Defs` (todos los datos), `Game` (estado y simulación), `Art` (sprites)
- `scripts/world/` — mapa, generación procedural, proyección isométrica
- `scripts/sim/` — ciudades, industrias, estaciones, vehículos, A*
- `scripts/render/` — terreno por chunks, edificios, vehículos, puentes, superposiciones
- `scripts/ui/` — interfaz
