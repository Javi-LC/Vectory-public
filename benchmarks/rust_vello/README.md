# Benchmark Rust + Vello

Referencia especializada para comparar el coste de renderizado vectorial con el
prototipo Flutter. No es una selección tecnológica ni una arquitectura de
producción.

## Alcance inicial

- Rust estable y `vello 0.10.0` sobre `wgpu`.
- Windows, ventana física fija de 1280 x 720 px.
- Variante `geometry_only`: los mismos 200 objetos deterministas, culling,
  cámara animada, selección y tiradores que el benchmark Flutter.
- Variante `cached_text_no_effects`: añade los 200 textos precalculados y 40
  imágenes recortadas, sin blur ni capas de efectos. Usa Segoe UI Semibold del
  sistema y layout latino simple; no representa aún el motor tipográfico final.
- Dos segundos de calentamiento y veinte segundos de medición; la aplicación
  imprime el informe y termina automáticamente.

El montaje de ventana, superficie y presentación deriva del ejemplo `simple`
oficial de Vello, publicado bajo Apache-2.0/MIT.

## Ejecución

Desde PowerShell nativo de Windows:

```powershell
cd benchmarks\rust_vello
$env:WGPU_BACKEND = "dx12"
cargo run --release
cargo run --release -- --variant cached_text_no_effects
cargo run --release --features gpu-profiler -- --variant cached_text_no_effects
```

La variable fija Direct3D 12 para la campaña Windows. Si se omite, wgpu puede
elegir otro backend disponible; la salida siempre registra el backend efectivo.

Para ejecutar diez procesos consecutivos y conservar la salida cruda:

```powershell
cd benchmarks\rust_vello
New-Item -ItemType Directory -Force results | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
cmd /d /c ".\run_windows_campaign.cmd 10 cached_text_no_effects" 2>&1 |
  Tee-Object ".\results\windows-dx12-$stamp.txt"
```

`results/` y los artefactos de compilación quedan fuera de Git.

También se puede pasar un tercer argumento para guardar un informe por proceso,
igual que en la campaña Flutter:

```powershell
run_windows_campaign.cmd 10 geometry_only E:\ruta\resultados
```

El cuarto argumento selecciona un adaptador mediante `WGPU_ADAPTER_NAME`. El
informe siempre debe verificarse antes de aceptar la campaña:

```powershell
run_windows_campaign.cmd 1 geometry_only E:\ruta\smoke Intel
```

## Interpretación

`frame_interval_*` mide la cadencia observada entre frames solicitados con
VSync. `scene_build_*` mide la construcción CPU; `render_to_texture_*`, la
llamada de render de Vello; `surface_acquire_*`, la espera de adquisición que
puede incluir backpressure/VSync; y `blit_present_*`, el blit, envío y present.
`cpu_active_*` excluye la adquisición y `cpu_frame_*` conserva el tiempo de
pared completo. `vello_gpu_*` usa timestamps de los pases internos de
`render_to_texture`; no incluye el blit ni la presentación.

Los timestamps se activan con la feature `gpu-profiler`. El script de campaña
la habilita; para medir RSS sin sus buffers se debe ejecutar sin esa feature.

Estas métricas no son equivalentes a `FrameTiming.buildDuration` y
`rasterDuration` de Flutter. Antes de puntuar motores hay que fijar
GPU/pantalla/energía y repetir cada variante al menos diez veces.
