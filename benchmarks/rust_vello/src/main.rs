// SPDX-License-Identifier: Apache-2.0 OR MIT
// Window/surface setup follows Vello's Apache-2.0/MIT `simple` example.

use std::f64::consts::TAU;
use std::mem::{size_of, zeroed};
use std::sync::Arc;
use std::time::{Duration, Instant};

use anyhow::{Context, Result, bail};
use chrono::{SecondsFormat, Utc};
use skrifa::{
    MetadataProvider,
    instance::Size,
    raw::{FileRef, FontRef},
};
use vello::kurbo::{Affine, BezPath, Circle, Ellipse, Line, Rect, RoundedRect, Stroke};
use vello::peniko::{Blob, Color, Fill, FontData, ImageAlphaType, ImageData, ImageFormat};
use vello::util::{RenderContext, RenderSurface};
use vello::wgpu::{self, CurrentSurfaceTexture};
use vello::{AaConfig, Glyph, RenderParams, Renderer, RendererOptions, Scene};
#[cfg(feature = "gpu-profiler")]
use wgpu_profiler::GpuTimerQueryResult;
use windows_sys::Win32::System::ProcessStatus::{GetProcessMemoryInfo, PROCESS_MEMORY_COUNTERS};
use windows_sys::Win32::System::Threading::GetCurrentProcess;
use winit::application::ApplicationHandler;
use winit::dpi::PhysicalSize;
use winit::event::WindowEvent;
use winit::event_loop::{ActiveEventLoop, EventLoop};
use winit::window::Window;

const WIDTH: u32 = 1280;
const HEIGHT: u32 = 720;
const OBJECT_COUNT: usize = 200;
const SELECTED_ID: usize = 84;
const WARMUP: Duration = Duration::from_secs(2);
const MEASUREMENT: Duration = Duration::from_secs(20);
const LABEL_FONT_SIZE: f32 = 13.0;
const LABEL_FONT_PATH: &str = r"C:\Windows\Fonts\seguisb.ttf";

const BACKGROUND: Color = Color::new([0.031, 0.043, 0.071, 1.0]);
const GRID: Color = Color::new([0.094, 0.125, 0.2, 1.0]);
const SELECTION: Color = Color::new([0.878, 0.969, 1.0, 1.0]);
const LABEL: Color = Color::new([1.0, 1.0, 1.0, 0.92]);
const PALETTE: [Color; 5] = [
    Color::new([0.216, 0.722, 0.831, 0.88]),
    Color::new([0.439, 0.341, 0.851, 0.88]),
    Color::new([0.957, 0.447, 0.714, 0.88]),
    Color::new([0.961, 0.62, 0.043, 0.88]),
    Color::new([0.29, 0.871, 0.502, 0.88]),
];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Variant {
    GeometryOnly,
    CachedTextNoEffects,
}

impl Variant {
    fn from_args() -> Result<Self> {
        let mut args = std::env::args().skip(1);
        let variant = match args.next().as_deref() {
            None => Self::GeometryOnly,
            Some("--variant") => match args.next().as_deref() {
                Some("geometry_only") => Self::GeometryOnly,
                Some("cached_text_no_effects") => Self::CachedTextNoEffects,
                Some(value) => bail!("unknown variant: {value}"),
                None => bail!("--variant requires a value"),
            },
            Some(value) => bail!("unknown argument: {value}"),
        };
        if let Some(value) = args.next() {
            bail!("unexpected argument: {value}");
        }
        Ok(variant)
    }

    fn report_value(self) -> &'static str {
        match self {
            Self::GeometryOnly => "geometry_only",
            Self::CachedTextNoEffects => "cached_text_no_effects",
        }
    }

    fn uses_cached_content(self) -> bool {
        self == Self::CachedTextNoEffects
    }
}

#[derive(Clone, Copy)]
struct Node {
    id: usize,
    bounds: Rect,
    color: Color,
    rotation: f64,
}

impl Node {
    fn standard(id: usize) -> Self {
        let column = id % 20;
        let row = id / 20;
        let width = 104.0 + (id % 4) as f64 * 7.0;
        let height = 76.0 + (id % 3) as f64 * 9.0;
        Self {
            id,
            bounds: Rect::new(
                column as f64 * 154.0,
                row as f64 * 126.0,
                column as f64 * 154.0 + width,
                row as f64 * 126.0 + height,
            ),
            color: PALETTE[id % PALETTE.len()],
            rotation: ((id % 7) as f64 - 3.0) * 0.012,
        }
    }
}

struct CachedContent {
    font: FontData,
    labels: Vec<Vec<Glyph>>,
    descent: f32,
    raster_tile: ImageData,
}

impl CachedContent {
    fn load() -> Result<Self> {
        let bytes = std::fs::read(LABEL_FONT_PATH)
            .with_context(|| format!("could not read benchmark font at {LABEL_FONT_PATH}"))?;
        let font = FontData::new(Blob::from(bytes), 0);
        let font_ref = to_font_ref(&font).context("invalid benchmark font")?;
        let location = font_ref.axes().location(std::iter::empty::<(&str, f32)>());
        let size = Size::new(LABEL_FONT_SIZE);
        let metrics = font_ref.metrics(size, &location);
        let charmap = font_ref.charmap();
        let glyph_metrics = font_ref.glyph_metrics(size, &location);
        let labels = (0..OBJECT_COUNT)
            .map(|id| {
                let mut pen_x = 0.0;
                format!("Objeto {}", id + 1)
                    .chars()
                    .map(|character| {
                        let glyph_id = charmap.map(character).unwrap_or_default();
                        let glyph = Glyph {
                            id: glyph_id.to_u32(),
                            x: pen_x,
                            y: 0.0,
                        };
                        pen_x += glyph_metrics.advance_width(glyph_id).unwrap_or_default();
                        glyph
                    })
                    .collect()
            })
            .collect();

        Ok(Self {
            font,
            labels,
            descent: metrics.descent,
            raster_tile: make_raster_tile(),
        })
    }
}

#[derive(Default)]
struct Metrics {
    frame_interval_ms: Vec<f64>,
    scene_build_ms: Vec<f64>,
    render_to_texture_ms: Vec<f64>,
    surface_acquire_ms: Vec<f64>,
    blit_present_ms: Vec<f64>,
    cpu_active_ms: Vec<f64>,
    cpu_frame_ms: Vec<f64>,
    vello_gpu_ms: Vec<f64>,
}

struct FrameMeasurement {
    interval: Option<Duration>,
    scene_build: Duration,
    render_to_texture: Duration,
    surface_acquire: Duration,
    blit_present: Duration,
    cpu_frame: Duration,
    vello_gpu_ms: Option<f64>,
}

impl Metrics {
    fn record(&mut self, measurement: FrameMeasurement) {
        if let Some(interval) = measurement.interval {
            self.frame_interval_ms.push(as_ms(interval));
        }
        self.scene_build_ms.push(as_ms(measurement.scene_build));
        self.render_to_texture_ms
            .push(as_ms(measurement.render_to_texture));
        self.surface_acquire_ms
            .push(as_ms(measurement.surface_acquire));
        self.blit_present_ms.push(as_ms(measurement.blit_present));
        self.cpu_active_ms.push(as_ms(
            measurement.scene_build + measurement.render_to_texture + measurement.blit_present,
        ));
        self.cpu_frame_ms.push(as_ms(measurement.cpu_frame));
        if let Some(value) = measurement.vello_gpu_ms {
            self.vello_gpu_ms.push(value);
        }
    }

    fn print_report(&self, adapter: &wgpu::AdapterInfo, variant: Variant) {
        let intervals = Summary::from(&self.frame_interval_ms);
        let builds = Summary::from(&self.scene_build_ms);
        let renders = Summary::from(&self.render_to_texture_ms);
        let acquires = Summary::from(&self.surface_acquire_ms);
        let presents = Summary::from(&self.blit_present_ms);
        let active = Summary::from(&self.cpu_active_ms);
        let cpu_frames = Summary::from(&self.cpu_frame_ms);
        let gpu = Summary::from(&self.vello_gpu_ms);
        let over_120 = self
            .frame_interval_ms
            .iter()
            .filter(|value| **value > 8.33)
            .count();
        let over_60 = self
            .frame_interval_ms
            .iter()
            .filter(|value| **value > 16.67)
            .count();

        println!("Vectory Rust Vello canvas benchmark");
        println!("metric_version=3");
        println!(
            "captured_at={}",
            Utc::now().to_rfc3339_opts(SecondsFormat::Millis, true)
        );
        println!("platform={}", windows_version());
        println!("engine=vello_0.10.0");
        println!("renderer=vello_compute_wgpu");
        println!("variant={}", variant.report_value());
        if variant.uses_cached_content() {
            println!("font=Segoe_UI_Semibold_system");
            println!("text_layout=cached_simple_latin_glyph_run");
        }
        println!("window_physical_px={}x{}", WIDTH, HEIGHT);
        println!("fixture_objects={OBJECT_COUNT}");
        println!("adapter_name={}", sanitize(&adapter.name));
        println!("adapter_backend={:?}", adapter.backend);
        println!("frames={}", self.cpu_frame_ms.len());
        intervals.print("frame_interval");
        builds.print("scene_build");
        renders.print("render_to_texture");
        acquires.print("surface_acquire");
        presents.print("blit_present");
        active.print("cpu_active");
        cpu_frames.print("cpu_frame");
        if !self.vello_gpu_ms.is_empty() {
            gpu.print("vello_gpu");
            println!("vello_gpu_samples={}", self.vello_gpu_ms.len());
            println!("gpu_timing_scope=render_to_texture_only");
        }
        println!("frame_intervals_over_8_33_ms={over_120}");
        println!("frame_intervals_over_16_67_ms={over_60}");
        println!("rss_mb={:.1}", current_rss_mb());
        println!("gpu_timing_available={}", !self.vello_gpu_ms.is_empty());
    }
}

struct Summary {
    p50: f64,
    p95: f64,
    p99: f64,
    max: f64,
}

impl Summary {
    fn from(values: &[f64]) -> Self {
        let mut sorted = values.to_vec();
        sorted.sort_by(f64::total_cmp);
        Self {
            p50: percentile(&sorted, 0.50),
            p95: percentile(&sorted, 0.95),
            p99: percentile(&sorted, 0.99),
            max: sorted.last().copied().unwrap_or_default(),
        }
    }

    fn print(&self, prefix: &str) {
        println!("{prefix}_p50_ms={:.3}", self.p50);
        println!("{prefix}_p95_ms={:.3}", self.p95);
        println!("{prefix}_p99_ms={:.3}", self.p99);
        println!("{prefix}_max_ms={:.3}", self.max);
    }
}

#[derive(Debug)]
enum RenderState {
    Active {
        surface: Box<RenderSurface<'static>>,
        valid_surface: bool,
        window: Arc<Window>,
    },
    Suspended(Option<Arc<Window>>),
}

struct BenchmarkApp {
    context: RenderContext,
    renderers: Vec<Option<Renderer>>,
    state: RenderState,
    scene: Scene,
    nodes: Vec<Node>,
    variant: Variant,
    cached_content: Option<CachedContent>,
    started_at: Option<Instant>,
    previous_frame_at: Option<Instant>,
    metrics: Metrics,
}

impl BenchmarkApp {
    fn new(variant: Variant) -> Result<Self> {
        let cached_content = variant
            .uses_cached_content()
            .then(CachedContent::load)
            .transpose()?;
        Ok(Self {
            context: RenderContext::new(),
            renderers: Vec::new(),
            state: RenderState::Suspended(None),
            scene: Scene::new(),
            nodes: (0..OBJECT_COUNT).map(Node::standard).collect(),
            variant,
            cached_content,
            started_at: None,
            previous_frame_at: None,
            metrics: Metrics::default(),
        })
    }

    fn render_frame(&mut self, event_loop: &ActiveEventLoop) {
        let RenderState::Active {
            surface,
            valid_surface,
            window,
        } = &mut self.state
        else {
            return;
        };
        if !*valid_surface {
            return;
        }

        let now = Instant::now();
        let started_at = *self.started_at.get_or_insert(now);
        let elapsed = now.duration_since(started_at);
        if elapsed >= WARMUP + MEASUREMENT {
            let adapter = self.context.devices[surface.dev_id].adapter().get_info();
            self.metrics.print_report(&adapter, self.variant);
            event_loop.exit();
            return;
        }

        let frame_started = Instant::now();
        self.scene.reset();
        build_scene(
            &mut self.scene,
            &self.nodes,
            self.variant,
            self.cached_content.as_ref(),
            elapsed,
            WIDTH,
            HEIGHT,
        );
        let scene_built = Instant::now();

        let device_handle = &self.context.devices[surface.dev_id];
        let renderer = self.renderers[surface.dev_id]
            .as_mut()
            .expect("renderer initialized");
        renderer
            .render_to_texture(
                &device_handle.device,
                &device_handle.queue,
                &self.scene,
                &surface.target_view,
                &RenderParams {
                    base_color: BACKGROUND,
                    width: surface.config.width,
                    height: surface.config.height,
                    antialiasing_method: AaConfig::Area,
                },
            )
            .expect("Vello render failed");
        #[cfg(feature = "gpu-profiler")]
        let vello_gpu_ms = renderer
            .profile_result
            .take()
            .as_deref()
            .and_then(gpu_profile_ms);
        #[cfg(not(feature = "gpu-profiler"))]
        let vello_gpu_ms = None;
        let rendered = Instant::now();

        let surface_texture = match surface.surface.get_current_texture() {
            CurrentSurfaceTexture::Success(texture) => texture,
            CurrentSurfaceTexture::Outdated | CurrentSurfaceTexture::Suboptimal(_) => {
                self.context.configure_surface(surface);
                window.request_redraw();
                return;
            }
            CurrentSurfaceTexture::Occluded | CurrentSurfaceTexture::Timeout => {
                window.request_redraw();
                return;
            }
            CurrentSurfaceTexture::Lost => panic!("surface lost"),
            CurrentSurfaceTexture::Validation => panic!("surface validation error"),
        };
        let surface_acquired = Instant::now();

        let mut encoder =
            device_handle
                .device
                .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                    label: Some("Vectory surface blit"),
                });
        surface.blitter.copy(
            &device_handle.device,
            &mut encoder,
            &surface.target_view,
            &surface_texture
                .texture
                .create_view(&wgpu::TextureViewDescriptor::default()),
        );
        device_handle.queue.submit([encoder.finish()]);
        surface_texture.present();
        device_handle
            .device
            .poll(wgpu::PollType::Poll)
            .expect("device poll failed");

        let submitted = Instant::now();
        if elapsed >= WARMUP {
            let interval = self
                .previous_frame_at
                .map(|previous| now.duration_since(previous));
            self.metrics.record(FrameMeasurement {
                interval,
                scene_build: scene_built.duration_since(frame_started),
                render_to_texture: rendered.duration_since(scene_built),
                surface_acquire: surface_acquired.duration_since(rendered),
                blit_present: submitted.duration_since(surface_acquired),
                cpu_frame: submitted.duration_since(frame_started),
                vello_gpu_ms,
            });
        }
        self.previous_frame_at = Some(now);
        window.request_redraw();
    }
}

impl ApplicationHandler for BenchmarkApp {
    fn resumed(&mut self, event_loop: &ActiveEventLoop) {
        let RenderState::Suspended(cached_window) = &mut self.state else {
            return;
        };
        let window = cached_window
            .take()
            .unwrap_or_else(|| create_window(event_loop, self.variant));
        let size = window.inner_size();
        let surface = pollster::block_on(self.context.create_surface(
            window.clone(),
            size.width,
            size.height,
            wgpu::PresentMode::AutoVsync,
        ))
        .expect("surface creation failed");

        self.renderers
            .resize_with(self.context.devices.len(), || None);
        self.renderers[surface.dev_id].get_or_insert_with(|| {
            Renderer::new(
                &self.context.devices[surface.dev_id].device,
                RendererOptions::default(),
            )
            .expect("renderer creation failed")
        });

        let adapter = self.context.devices[surface.dev_id].adapter().get_info();
        eprintln!(
            "Warm-up 2 s + medicion 20 s | {} | GPU: {} ({:?})",
            self.variant.report_value(),
            adapter.name,
            adapter.backend,
        );
        self.started_at = Some(Instant::now());
        self.previous_frame_at = None;
        self.state = RenderState::Active {
            surface: Box::new(surface),
            valid_surface: true,
            window,
        };
    }

    fn suspended(&mut self, _event_loop: &ActiveEventLoop) {
        if let RenderState::Active { window, .. } = &self.state {
            self.state = RenderState::Suspended(Some(window.clone()));
        }
    }

    fn window_event(
        &mut self,
        event_loop: &ActiveEventLoop,
        window_id: winit::window::WindowId,
        event: WindowEvent,
    ) {
        match event {
            WindowEvent::CloseRequested => event_loop.exit(),
            WindowEvent::Resized(size) => {
                let RenderState::Active {
                    surface,
                    valid_surface,
                    window,
                } = &mut self.state
                else {
                    return;
                };
                if window.id() != window_id {
                    return;
                }
                if size.width == 0 || size.height == 0 {
                    *valid_surface = false;
                } else {
                    self.context
                        .resize_surface(surface, size.width, size.height);
                    *valid_surface = true;
                }
            }
            WindowEvent::RedrawRequested => {
                let is_own_window = matches!(
                    &self.state,
                    RenderState::Active { window, .. } if window.id() == window_id
                );
                if is_own_window {
                    self.render_frame(event_loop);
                }
            }
            _ => {}
        }
    }
}

fn build_scene(
    scene: &mut Scene,
    nodes: &[Node],
    variant: Variant,
    cached_content: Option<&CachedContent>,
    elapsed: Duration,
    width: u32,
    height: u32,
) {
    let phase = elapsed.as_secs_f64() / (WARMUP + MEASUREMENT).as_secs_f64() * TAU;
    let pan_x = -610.0 + phase.sin() * 440.0;
    let pan_y = -215.0 + (phase * 2.0).sin() * 135.0;
    let scale = 0.64 + (phase * 1.5).sin() * 0.10;
    let selected_dx = (phase * 4.0).sin() * 52.0;
    let selected_dy = (phase * 3.0).cos() * 34.0;

    draw_grid(scene, width, height);

    let viewport = Rect::new(
        -pan_x / scale - 170.0,
        -pan_y / scale - 170.0,
        (width as f64 - pan_x) / scale + 170.0,
        (height as f64 - pan_y) / scale + 170.0,
    );
    let camera = Affine::translate((pan_x, pan_y)) * Affine::scale(scale);

    for node in nodes {
        let (dx, dy) = if node.id == SELECTED_ID {
            (selected_dx, selected_dy)
        } else {
            (0.0, 0.0)
        };
        let bounds = Rect::new(
            node.bounds.x0 + dx,
            node.bounds.y0 + dy,
            node.bounds.x1 + dx,
            node.bounds.y1 + dy,
        );
        if !overlaps(viewport, bounds.inflate(32.0, 32.0)) {
            continue;
        }

        let local = Rect::new(
            -bounds.width() / 2.0,
            -bounds.height() / 2.0,
            bounds.width() / 2.0,
            bounds.height() / 2.0,
        );
        let transform = camera
            * Affine::translate((bounds.center().x, bounds.center().y))
            * Affine::rotate(node.rotation);

        match node.id % 3 {
            0 => {
                let shape = RoundedRect::from_rect(local, 16.0);
                scene.fill(Fill::NonZero, transform, node.color, None, &shape);
            }
            1 => {
                let shape =
                    Ellipse::new((0.0, 0.0), (local.width() / 2.0, local.height() / 2.0), 0.0);
                scene.fill(Fill::NonZero, transform, node.color, None, &shape);
            }
            _ => {
                let mut path = BezPath::new();
                path.move_to((local.x0, local.y1));
                path.line_to((0.0, local.y0));
                path.quad_to((local.x1, 0.0), (local.x1, local.y1));
                path.close_path();
                scene.fill(Fill::NonZero, transform, node.color, None, &path);
            }
        }

        if let Some(content) = cached_content.filter(|_| variant.uses_cached_content()) {
            if node.id % 5 == 0 {
                draw_raster_tile(scene, content, local, transform);
            }
            draw_cached_label(scene, content, node.id, local, transform);
        }

        if node.id == SELECTED_ID {
            let outline = RoundedRect::from_rect(local.inflate(5.0, 5.0), 19.0);
            scene.stroke(
                &Stroke::new(2.5 / scale),
                transform,
                SELECTION,
                None,
                &outline,
            );
            for point in [
                (local.x0, local.y0),
                (local.x1, local.y0),
                (local.x0, local.y1),
                (local.x1, local.y1),
            ] {
                scene.fill(
                    Fill::NonZero,
                    transform,
                    SELECTION,
                    None,
                    &Circle::new(point, 5.0 / scale),
                );
            }
        }
    }
}

fn draw_raster_tile(scene: &mut Scene, content: &CachedContent, local: Rect, transform: Affine) {
    let image_rect = Rect::new(
        local.x0 + 8.0,
        local.y0 + 8.0,
        local.x0 + 42.0,
        local.y0 + 42.0,
    );
    let clip = RoundedRect::from_rect(image_rect, 7.0);
    scene.push_clip_layer(Fill::NonZero, transform, &clip);
    scene.draw_image(
        &content.raster_tile,
        transform * Affine::translate((image_rect.x0, image_rect.y0)) * Affine::scale(34.0 / 72.0),
    );
    scene.pop_layer();
}

fn draw_cached_label(
    scene: &mut Scene,
    content: &CachedContent,
    node_id: usize,
    local: Rect,
    transform: Affine,
) {
    let baseline_y = local.y1 - 8.0 + f64::from(content.descent);
    scene
        .draw_glyphs(&content.font)
        .font_size(LABEL_FONT_SIZE)
        .transform(transform * Affine::translate((local.x0 + 8.0, baseline_y)))
        .brush(LABEL)
        .draw(Fill::NonZero, content.labels[node_id].iter().copied());
}

fn draw_grid(scene: &mut Scene, width: u32, height: u32) {
    let stroke = Stroke::new(1.0);
    for x in (0..width).step_by(32) {
        scene.stroke(
            &stroke,
            Affine::IDENTITY,
            GRID,
            None,
            &Line::new((x as f64, 0.0), (x as f64, height as f64)),
        );
    }
    for y in (0..height).step_by(32) {
        scene.stroke(
            &stroke,
            Affine::IDENTITY,
            GRID,
            None,
            &Line::new((0.0, y as f64), (width as f64, y as f64)),
        );
    }
}

fn overlaps(a: Rect, b: Rect) -> bool {
    a.x1 >= b.x0 && a.x0 <= b.x1 && a.y1 >= b.y0 && a.y0 <= b.y1
}

fn create_window(event_loop: &ActiveEventLoop, variant: Variant) -> Arc<Window> {
    let attributes = Window::default_attributes()
        .with_inner_size(PhysicalSize::new(WIDTH, HEIGHT))
        .with_resizable(false)
        .with_title(format!(
            "Vectory Rust/Vello Benchmark · {}",
            variant.report_value()
        ));
    Arc::new(
        event_loop
            .create_window(attributes)
            .expect("window creation failed"),
    )
}

fn make_raster_tile() -> ImageData {
    let mut pixels = Vec::with_capacity(72 * 72 * 4);
    for y in 0..72 {
        for x in 0..72 {
            let rgba = if (x / 12 + y / 12) % 2 == 0 {
                [0x37, 0xB8, 0xD4, 0xFF]
            } else {
                [0x70, 0x57, 0xD9, 0xFF]
            };
            pixels.extend(rgba);
        }
    }
    ImageData {
        data: Blob::from(pixels),
        format: ImageFormat::Rgba8,
        width: 72,
        height: 72,
        alpha_type: ImageAlphaType::Alpha,
    }
}

fn to_font_ref(font: &FontData) -> Option<FontRef<'_>> {
    match FileRef::new(font.data.as_ref()).ok()? {
        FileRef::Font(font) => Some(font),
        FileRef::Collection(collection) => collection.get(font.index).ok(),
    }
}

#[cfg(feature = "gpu-profiler")]
fn gpu_profile_ms(results: &[GpuTimerQueryResult]) -> Option<f64> {
    fn visit(result: &GpuTimerQueryResult, minimum: &mut f64, maximum: &mut f64) {
        if let Some(time) = &result.time {
            *minimum = minimum.min(time.start.min(time.end));
            *maximum = maximum.max(time.start.max(time.end));
        }
        for nested in &result.nested_queries {
            visit(nested, minimum, maximum);
        }
    }

    let mut minimum = f64::INFINITY;
    let mut maximum = f64::NEG_INFINITY;
    for result in results {
        visit(result, &mut minimum, &mut maximum);
    }
    (minimum.is_finite() && maximum.is_finite() && maximum >= minimum)
        .then_some((maximum - minimum) * 1000.0)
}

fn percentile(sorted: &[f64], percentile: f64) -> f64 {
    if sorted.is_empty() {
        return 0.0;
    }
    let index = ((sorted.len() - 1) as f64 * percentile).round() as usize;
    sorted[index]
}

fn as_ms(duration: Duration) -> f64 {
    duration.as_secs_f64() * 1000.0
}

fn sanitize(value: &str) -> String {
    value.replace(['\r', '\n', '='], " ")
}

fn windows_version() -> String {
    let command =
        std::env::var_os("ComSpec").unwrap_or_else(|| r"C:\Windows\System32\cmd.exe".into());
    std::process::Command::new(command)
        .args(["/C", "ver"])
        .output()
        .ok()
        .and_then(|output| {
            let value = String::from_utf8_lossy(&output.stdout);
            let start = value.find(|character: char| character.is_ascii_digit())?;
            let version: String = value[start..]
                .chars()
                .take_while(|character| character.is_ascii_digit() || *character == '.')
                .collect();
            (!version.is_empty()).then(|| format!("windows {version}"))
        })
        .unwrap_or_else(|| "windows version_unknown".to_owned())
}

fn current_rss_mb() -> f64 {
    // SAFETY: Windows initializes the structure referenced by a valid pointer;
    // `cb` is set to the exact structure size required by the API.
    unsafe {
        let mut counters: PROCESS_MEMORY_COUNTERS = zeroed();
        counters.cb = size_of::<PROCESS_MEMORY_COUNTERS>() as u32;
        if GetProcessMemoryInfo(GetCurrentProcess(), &mut counters, counters.cb) == 0 {
            return 0.0;
        }
        counters.WorkingSetSize as f64 / (1024.0 * 1024.0)
    }
}

fn main() -> Result<()> {
    let variant = Variant::from_args()?;
    let mut app = BenchmarkApp::new(variant)?;
    let event_loop = EventLoop::new().context("event loop creation failed")?;
    event_loop.run_app(&mut app).context("event loop failed")?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fixture_matches_flutter_geometry_contract() {
        let first = Node::standard(0);
        assert_eq!(first.bounds, Rect::new(0.0, 0.0, 104.0, 76.0));
        assert!((first.rotation - (-0.036)).abs() < f64::EPSILON);

        let last = Node::standard(199);
        assert_eq!(last.bounds, Rect::new(2926.0, 1134.0, 3051.0, 1219.0));
        assert!(last.rotation.abs() < f64::EPSILON);
    }

    #[test]
    fn percentile_uses_same_nearest_rank_index_as_flutter_fixture() {
        let values = [1.0, 2.0, 3.0, 4.0, 5.0];
        assert_eq!(percentile(&values, 0.50), 3.0);
        assert_eq!(percentile(&values, 0.95), 5.0);
        assert_eq!(percentile(&[], 0.50), 0.0);
    }

    #[test]
    fn culling_keeps_touching_rectangles() {
        let viewport = Rect::new(0.0, 0.0, 10.0, 10.0);
        assert!(overlaps(viewport, Rect::new(10.0, 4.0, 12.0, 6.0)));
        assert!(!overlaps(viewport, Rect::new(10.1, 4.0, 12.0, 6.0)));
    }

    #[test]
    fn raster_tile_matches_flutter_fixture() {
        let tile = make_raster_tile();
        assert_eq!((tile.width, tile.height), (72, 72));
        assert_eq!(tile.data.len(), 72 * 72 * 4);
        assert_eq!(&tile.data.as_ref()[..4], &[0x37, 0xB8, 0xD4, 0xFF]);
    }

    #[cfg(feature = "gpu-profiler")]
    #[test]
    fn gpu_profile_uses_full_nested_time_range() {
        let result = GpuTimerQueryResult {
            label: "root".to_owned(),
            pid: 1,
            tid: std::thread::current().id(),
            time: Some(1.0..1.004),
            nested_queries: vec![GpuTimerQueryResult {
                label: "nested".to_owned(),
                pid: 1,
                tid: std::thread::current().id(),
                time: Some(1.001..1.003),
                nested_queries: Vec::new(),
            }],
        };
        assert!((gpu_profile_ms(&[result]).unwrap() - 4.0).abs() < 0.000_001);
    }
}
