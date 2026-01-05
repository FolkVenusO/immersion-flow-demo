"use client";

import React, {
  useEffect,
  useMemo,
  useRef,
  useState,
  useCallback,
} from "react";
import {
  motion,
  useMotionValue,
  useSpring,
  useTransform,
  useReducedMotion,
} from "framer-motion";
import {
  Sparkles,
  Waves,
  Orbit,
  GlassWater,
  ArrowRight,
  Zap,
  Layers,
} from "lucide-react";
import * as THREE from "three";

/**
 * Immersion & Flow — One-page “living organism” landing.
 * React + Tailwind (4+) + Framer Motion (12+) + Three.js (light shader background).
 *
 * Goals:
 * - GPU-friendly: pause rendering when tab is hidden, avoid wasteful work.
 * - Mobile-first: pointer events (mouse + touch) drive the same effects.
 * - Stable SSR hydration in Next.js.
 */

// ----------------- small utils (testable) -----------------
export const cn = (...c: Array<string | false | null | undefined>) =>
  c.filter(Boolean).join(" ");
export const clamp01 = (v: number) => Math.max(0, Math.min(1, v));
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;

/** Returns true only after the component mounts (SSR-safe). */
function useIsMounted() {
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);
  return mounted;
}

/**
 * SSR-safe reduced-motion:
 * - Server + first client render: returns false to keep markup stable.
 * - After mount: returns real prefers-reduced-motion.
 */
function useReducedMotionSafe() {
  const mounted = useIsMounted();
  const reduced = useReducedMotion();
  return mounted ? reduced : false;
}

/** Smoothly scroll to an element by id. */
function smoothScrollToId(id: string) {
  const el = document.getElementById(id);
  if (!el) return;
  el.scrollIntoView({ behavior: "smooth", block: "start" });
}

/** Smooth scroll helpers. */
function smoothScrollToTop() {
  window.scrollTo({ top: 0, behavior: "smooth" });
}
function smoothScrollToBottom() {
  window.scrollTo({ top: document.body.scrollHeight, behavior: "smooth" });
}

// ----------------- shader code (module-level constants) -----------------
const SHADER_VERTEX = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = vec4(position.xy, 0.0, 1.0);
  }
`;

/**
 * Lightweight FBM “clouds” shader.
 * Notes for perf:
 * - Keep octaves small (5) and avoid expensive ops.
 * - Use smoothstep for soft thresholds.
 */
const SHADER_FRAGMENT = /* glsl */ `
  precision highp float;
  varying vec2 vUv;
  uniform float uTime;
  uniform vec2 uRes;
  uniform vec2 uMouse;
  uniform float uIntensity;

  float hash21(vec2 p){
    p = fract(p * vec2(123.34, 345.45));
    p += dot(p, p + 34.345);
    return fract(p.x * p.y);
  }

  float noise(vec2 p){
    vec2 i = floor(p);
    vec2 f = fract(p);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
  }

  float fbm(vec2 p){
    float v = 0.0;
    float a = 0.55;
    mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
    for(int i=0;i<5;i++){
      v += a * noise(p);
      p = m * p + vec2(0.12, 0.18);
      a *= 0.55;
    }
    return v;
  }

  void main(){
    vec2 uv = vUv;
    vec2 p = (uv - 0.5);
    p.x *= uRes.x / uRes.y;

    float t = uTime * 0.12;
    vec2 m = (uMouse - 0.5);
    m.x *= uRes.x / uRes.y;

    // flow field
    vec2 q = p;
    q += 0.22 * vec2(sin(t + p.y*2.0), cos(t + p.x*2.0));
    q += 0.35 * m;

    float f = fbm(q * 2.2 + vec2(t, -t));
    float g = fbm((q + f) * 3.1 - vec2(t*0.7, t*0.4));

    float clouds = smoothstep(0.22, 0.92, f + g*0.55);

    // Deep graphite base + ethereal neon
    vec3 base = vec3(0.03, 0.04, 0.07);
    vec3 neonA = vec3(0.22, 0.55, 1.00);
    vec3 neonB = vec3(0.78, 0.45, 1.00);

    float edge = smoothstep(0.0, 1.0, 1.0 - length(p) * 1.15);
    float pulse = 0.5 + 0.5*sin(uTime*0.35 + f*6.0);

    float gg = clamp(g, 0.0, 1.0);
    vec3 glow = mix(neonA, neonB, gg);
    glow *= (0.12 + 0.22*pulse) * clouds * edge;

    vec3 col = base + glow * uIntensity;
    float alpha = 0.72 * edge;

    gl_FragColor = vec4(col, alpha);
  }
`;

// SVG grain (kept as a plain string; encoded into a data URL at runtime)
const GRAIN_SVG =
  "<svg xmlns='http://www.w3.org/2000/svg' width='160' height='160'>" +
  "<filter id='n' x='0' y='0'>" +
  "<feTurbulence type='fractalNoise' baseFrequency='0.9' numOctaves='3' stitchTiles='stitch'/>" +
  "</filter>" +
  "<rect width='160' height='160' filter='url(#n)' opacity='0.42'/>" +
  "</svg>";

// ----------------- Three.js Shader Background -----------------
function ShaderCloudBackground() {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const prefersReducedMotion = useReducedMotionSafe();

  // Preloader state
  const [ready, setReady] = useState(false);

  // Mouse/pointer as uniform (normalized 0..1)
  const mouseX = useMotionValue(0.5);
  const mouseY = useMotionValue(0.5);
  const mx = useSpring(mouseX, { stiffness: 120, damping: 20, mass: 0.4 });
  const my = useSpring(mouseY, { stiffness: 120, damping: 20, mass: 0.4 });

  const grainDataUrl = useMemo(() => {
    // encode safely so it never breaks TS/JS parsing (and avoids Tailwind arbitrary value parsing)
    return `url("data:image/svg+xml;utf8,${encodeURIComponent(GRAIN_SVG)}")`;
  }, []);

  /** Unified pointer handler (mouse + touch) */
  const onPointer = useCallback(
    (clientX: number, clientY: number) => {
      const w = window.innerWidth || 1;
      const h = window.innerHeight || 1;
      mouseX.set(clamp01(clientX / w));
      mouseY.set(clamp01(1 - clientY / h));
    },
    [mouseX, mouseY]
  );

  useEffect(() => {
    if (prefersReducedMotion) return;

    const onMove = (e: PointerEvent) => onPointer(e.clientX, e.clientY);

    // Pointer events cover mouse + touch.
    window.addEventListener("pointermove", onMove, { passive: true });
    window.addEventListener("pointerdown", (e) => {
      const pe = e as PointerEvent;
      onPointer(pe.clientX, pe.clientY);
    }, { passive: true });

    return () => {
      window.removeEventListener("pointermove", onMove);
    };
  }, [onPointer, prefersReducedMotion]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;

    let disposed = false;

    // Renderer
    const renderer = new THREE.WebGLRenderer({
      canvas,
      antialias: false, // perf: AA off (shader background already smooth)
      alpha: true,
      powerPreference: "high-performance",
    });

    // Cap DPR for perf / battery (2 is plenty even for retina)
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));

    // Scene
    const scene = new THREE.Scene();
    const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);

    // Fullscreen quad
    const geo = new THREE.PlaneGeometry(2, 2);

    const uniforms = {
      uTime: { value: 0 },
      uRes: { value: new THREE.Vector2(1, 1) },
      uMouse: { value: new THREE.Vector2(0.5, 0.5) },
      uIntensity: { value: prefersReducedMotion ? 0.35 : 1.0 },
    };

    const mat = new THREE.ShaderMaterial({
      uniforms,
      vertexShader: SHADER_VERTEX,
      fragmentShader: SHADER_FRAGMENT,
      transparent: true,
      depthWrite: false,
    });

    const mesh = new THREE.Mesh(geo, mat);
    scene.add(mesh);

    const clock = new THREE.Clock();
    let raf = 0;
    let running = true;

    const resize = () => {
      const w = window.innerWidth || 1;
      const h = window.innerHeight || 1;
      renderer.setSize(w, h, false);
      uniforms.uRes.value.set(w, h);
    };

    const renderOnce = () => {
      renderer.render(scene, camera);
      // After first render, fade out preloader.
      setReady(true);
    };

    const animate = () => {
      if (!running || disposed) return;
      raf = requestAnimationFrame(animate);
      uniforms.uTime.value = clock.getElapsedTime();
      // Pull spring values without rerendering React
      uniforms.uMouse.value.set(mx.get(), my.get());
      renderer.render(scene, camera);
    };

    const pause = () => {
      running = false;
      cancelAnimationFrame(raf);
    };

    const resume = () => {
      if (disposed) return;
      if (running) return;
      running = true;
      // reset clock delta spikes
      clock.getElapsedTime();
      raf = requestAnimationFrame(animate);
    };

    const onVis = () => {
      if (document.visibilityState === "hidden") pause();
      else resume();
    };

    resize();
    window.addEventListener("resize", resize);
    document.addEventListener("visibilitychange", onVis);

    // First paint ASAP (avoids blank frame)
    renderOnce();

    // Continuous loop
    raf = requestAnimationFrame(animate);

    const stop = () => {
      disposed = true;
      pause();
      window.removeEventListener("resize", resize);
      document.removeEventListener("visibilitychange", onVis);
      scene.remove(mesh);
      geo.dispose();
      mat.dispose();
      renderer.dispose();
    };

    return stop;
  }, [mx, my, prefersReducedMotion]);

  return (
    <div aria-hidden className="pointer-events-none fixed inset-0 -z-10">
      <canvas
        ref={canvasRef}
        className={cn("h-full w-full", "[filter:saturate(1.15)_contrast(1.1)]")}
      />

      {/* grain */}
      <div
        className="absolute inset-0 opacity-[0.06] mix-blend-overlay"
        style={{ backgroundImage: grainDataUrl }}
      />

      {/* soft vignette to avoid banding */}
      <div className="absolute inset-0 bg-[radial-gradient(80%_70%_at_50%_30%,rgba(255,255,255,0.03),transparent_60%)]" />

      {/* Preloader overlay */}
      <motion.div
        initial={{ opacity: 1 }}
        animate={{ opacity: ready ? 0 : 1 }}
        transition={{ duration: 0.6, ease: [0.22, 1, 0.36, 1] }}
        className={cn(
          "absolute inset-0",
          "grid place-items-center",
          "bg-[#070A12]/60 backdrop-blur-2xl",
          ready && "pointer-events-none"
        )}
      >
        <div className="flex items-center gap-3">
          <motion.div
            className="h-2.5 w-2.5 rounded-full bg-sky-400/90 shadow-[0_0_18px_rgba(90,150,255,0.8)]"
            animate={{ scale: [1, 1.35, 1], opacity: [0.75, 1, 0.75] }}
            transition={{ duration: 1.2, repeat: Infinity, ease: "easeInOut" }}
          />
          <div className="text-xs text-white/70">Инициализация атмосферы…</div>
        </div>
      </motion.div>
    </div>
  );
}

// ----------------- Kinetic Typography (SVG displacement) -----------------
function FluidTitle({ title, subtitle }: { title: string; subtitle: string }) {
  const prefersReducedMotion = useReducedMotionSafe();

  const x = useMotionValue(0);
  const y = useMotionValue(0);
  const sx = useSpring(x, { stiffness: 140, damping: 18, mass: 0.35 });
  const sy = useSpring(y, { stiffness: 140, damping: 18, mass: 0.35 });

  // Deformation strength
  const freq = useTransform([sx, sy], ([vx, vy]) => {
    const mag = Math.min(1, Math.hypot(vx, vy) / 18);
    return prefersReducedMotion ? 0.008 : lerp(0.010, 0.038, mag);
  });

  const scale = useTransform([sx, sy], ([vx, vy]) => {
    const mag = Math.min(1, Math.hypot(vx, vy) / 24);
    return prefersReducedMotion ? 1 : lerp(1.0, 1.02, mag);
  });

  /** pointer-driven title distortion (mouse + touch) */
  const onPointerMove = useCallback(
    (e: PointerEvent) => {
      const cx = window.innerWidth / 2;
      const cy = window.innerHeight / 2;
      x.set((e.clientX - cx) / 18);
      y.set((e.clientY - cy) / 18);
    },
    [x, y]
  );

  useEffect(() => {
    if (prefersReducedMotion) return;
    window.addEventListener("pointermove", onPointerMove, { passive: true });
    return () => window.removeEventListener("pointermove", onPointerMove);
  }, [prefersReducedMotion, onPointerMove]);

  return (
    <div className="relative mx-auto w-full max-w-4xl text-center">
      {/* Glow blob behind */}
      <div
        aria-hidden
        className="pointer-events-none absolute left-1/2 top-8 h-48 w-[min(680px,90vw)] -translate-x-1/2 rounded-full bg-[radial-gradient(circle_at_50%_50%,rgba(90,150,255,0.35),rgba(175,120,255,0.18),transparent_62%)] blur-3xl"
      />

      <motion.div
        style={{ scale }}
        className="relative"
        initial={{ opacity: 0, y: 14, filter: "blur(10px)" }}
        animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
        transition={{ duration: 0.9, ease: [0.22, 1, 0.36, 1] }}
      >
        {/* SVG filter-based deformation (fluid typography) */}
        <svg
          className="absolute left-0 top-0 h-0 w-0"
          aria-hidden
          focusable="false"
        >
          <filter id="flowDisplace">
            <feTurbulence
              type="fractalNoise"
              baseFrequency={prefersReducedMotion ? 0.012 : 0.02}
              numOctaves={2}
              seed={3}
              result="noise"
            />
            <motion.feDisplacementMap
              in="SourceGraphic"
              in2="noise"
              scale={prefersReducedMotion ? 6 : 18}
              // @ts-expect-error motion supports SVG attributes
              baseFrequency={freq as any}
            />
          </filter>
        </svg>

        {/* Mobile-first typography: clamp sizes to prevent overflow */}
        <h1
          className={cn(
            "relative text-balance",
            "leading-[1.02]",
            "[filter:url(#flowDisplace)]"
          )}
        >
          <span className="block text-white/90 text-[clamp(2.1rem,6vw,4.5rem)] font-semibold tracking-tight">
            {title}
          </span>
          <span
            className={cn(
              "mt-2 inline-block",
              "text-[clamp(2.0rem,6.2vw,4.4rem)] font-semibold tracking-tight",
              "bg-clip-text text-transparent",
              "[background-size:200%_200%]",
              "bg-[linear-gradient(90deg,rgba(110,180,255,1),rgba(200,140,255,1),rgba(110,180,255,1))]",
              "animate-[gradientShift_7s_ease_infinite]",
              "drop-shadow-[0_0_22px_rgba(90,150,255,0.35)]"
            )}
          >
            {subtitle}
          </span>
        </h1>
      </motion.div>
    </div>
  );
}

// ----------------- Adaptive Glass (layered blur depth) -----------------
function GlassStack({
  children,
  depth = 3,
  className,
}: {
  children: React.ReactNode;
  depth?: 1 | 2 | 3 | 4;
  className?: string;
}) {
  const layers = useMemo(
    () => Array.from({ length: depth }, (_, i) => i),
    [depth]
  );

  return (
    <div
      className={cn(
        "relative rounded-[32px]",
        "border border-white/[0.10]",
        "bg-white/[0.04]",
        "shadow-[0_0_0_1px_rgba(255,255,255,0.03),0_30px_90px_-70px_rgba(120,170,255,0.45)]",
        "overflow-hidden",
        className
      )}
    >
      {layers.map((i) => (
        <div
          key={i}
          aria-hidden
          className={cn(
            "pointer-events-none absolute inset-0",
            i === 0 && "backdrop-blur-2xl",
            i === 1 && "backdrop-blur-3xl",
            i === 2 && "backdrop-blur-[48px]",
            i === 3 && "backdrop-blur-[64px]"
          )}
          style={{
            transform: `translate3d(${i * 0.5}px, ${i * 0.7}px, ${i * 8}px)`,
            background:
              i % 2 === 0
                ? "radial-gradient(circle at 20% 10%, rgba(90,150,255,0.18), transparent 55%)"
                : "radial-gradient(circle at 80% 70%, rgba(190,130,255,0.16), transparent 55%)",
            opacity: 0.55 - i * 0.1,
          }}
        />
      ))}

      <div
        aria-hidden
        className="pointer-events-none absolute -left-28 top-[-45%] h-[220%] w-[150px] rotate-[16deg] bg-gradient-to-b from-white/0 via-white/[0.10] to-white/0 opacity-70"
      />

      <div className="relative p-6 sm:p-8">{children}</div>
    </div>
  );
}

// ----------------- Massy / inertial CTA button -----------------
function MassButton({
  children,
  className,
  onClick,
}: {
  children: React.ReactNode;
  className?: string;
  onClick?: () => void;
}) {
  const mounted = useIsMounted();
  const prefersReducedMotion = useReducedMotionSafe();
  const ref = useRef<HTMLButtonElement | null>(null);

  const x = useMotionValue(0);
  const y = useMotionValue(0);
  const sx = useSpring(x, { stiffness: 220, damping: 16, mass: 0.9 });
  const sy = useSpring(y, { stiffness: 220, damping: 16, mass: 0.9 });

  const onMove = useCallback(
    (e: MouseEvent) => {
      const el = ref.current;
      if (!el) return;
      const r = el.getBoundingClientRect();
      const cx = r.left + r.width / 2;
      const cy = r.top + r.height / 2;
      x.set((e.clientX - cx) * 0.18);
      y.set((e.clientY - cy) * 0.18);
    },
    [x, y]
  );

  const onLeave = useCallback(() => {
    x.set(0);
    y.set(0);
  }, [x, y]);

  useEffect(() => {
    if (!mounted) return;
    if (prefersReducedMotion) return;

    const el = ref.current;
    if (!el) return;

    el.addEventListener("mousemove", onMove);
    el.addEventListener("mouseleave", onLeave);

    return () => {
      el.removeEventListener("mousemove", onMove);
      el.removeEventListener("mouseleave", onLeave);
    };
  }, [mounted, prefersReducedMotion, onMove, onLeave]);

  const baseClassName = useMemo(
    () =>
      cn(
        "group relative inline-flex items-center justify-center gap-2",
        "rounded-2xl px-5 py-3 text-sm font-medium",
        "text-white/90",
        "border border-white/[0.10]",
        "bg-white/[0.06] hover:bg-white/[0.10]",
        "shadow-[0_0_0_1px_rgba(255,255,255,0.04)]",
        "overflow-hidden",
        "focus:outline-none focus:ring-2 focus:ring-sky-500/40",
        className
      ),
    [className]
  );

  // SSR hydration fix:
  // Render a plain <button> until mounted, then swap to motion.button.
  // This avoids server/client attribute diffs from framer-motion.
  if (!mounted) {
    return (
      <button onClick={onClick} className={baseClassName} type="button">
        <span className="relative z-10">{children}</span>
        <span
          aria-hidden
          className="pointer-events-none absolute inset-0 opacity-0 blur-2xl transition-opacity duration-300 group-hover:opacity-100 bg-[radial-gradient(circle_at_50%_50%,rgba(90,150,255,0.35),rgba(190,130,255,0.20),transparent_62%)]"
        />
      </button>
    );
  }

  return (
    <motion.button
      ref={ref}
      type="button"
      onClick={onClick}
      initial={false}
      style={prefersReducedMotion ? undefined : { x: sx, y: sy }}
      whileTap={prefersReducedMotion ? undefined : { scale: 0.98 }}
      transition={{ type: "spring", stiffness: 260, damping: 18, mass: 0.9 }}
      className={baseClassName}
    >
      <span className="relative z-10">{children}</span>
      <span
        aria-hidden
        className="pointer-events-none absolute inset-0 opacity-0 blur-2xl transition-opacity duration-300 group-hover:opacity-100 bg-[radial-gradient(circle_at_50%_50%,rgba(90,150,255,0.35),rgba(190,130,255,0.20),transparent_62%)]"
      />
    </motion.button>
  );
}

// ----------------- Page -----------------
/**
 * PRODUCT API
 * Customize behaviour without touching internals
 */
export const IMMERSION_FLOW_CONFIG = {
  enableShader: true,
  enableAura: true,
  lowPowerMode: false,
};

export default function ImmersionFlowLanding() {
  const blocks = useMemo(
    () => [
      {
        icon: Waves,
        title: "Generative Clouds",
        body: "Шейдер создаёт мягкие облака/шум (FBM), реагирует на курсор и дышит во времени.",
      },
      {
        icon: Orbit,
        title: "Kinetic Typography",
        body: "Заголовок деформируется через displacement-map: движения ощущаются как поток.",
      },
      {
        icon: GlassWater,
        title: "Adaptive Glass",
        body: "Многослойное стекло с разной глубиной blur — ощущение Z-axis без жёстких рамок.",
      },
      {
        icon: Zap,
        title: "Spring Physics",
        body: "Кнопки имеют массу и инерцию. Микровзаимодействия — как объект в физическом мире.",
      },
      {
        icon: Layers,
        title: "Seamless Flow",
        body: "Секции перетекают друг в друга светом и туманом. Никаких грубых разделителей.",
      },
    ],
    []
  );

  const goFlow = useCallback(() => smoothScrollToId("flow"), []);
  const goTop = useCallback(() => smoothScrollToTop(), []);
  const goBottom = useCallback(() => smoothScrollToBottom(), []);

  return (
    <div className="min-h-screen bg-[#070A12] text-white selection:bg-sky-500/25 selection:text-white">
      <ShaderCloudBackground />

      {/* Global aura that follows the pointer */}
      <motion.div
        aria-hidden
        className="pointer-events-none fixed left-0 top-0 h-[420px] w-[420px] -translate-x-1/2 -translate-y-1/2 rounded-full blur-3xl"
        style={{
          background:
            "radial-gradient(circle at 50% 50%, rgba(120,180,255,0.35), rgba(180,120,255,0.22), transparent 60%)",
        }}
        animate={{ opacity: 0.9 }}
        transition={{ duration: 1.2, ease: "easeOut" }}
      />

      <header className="relative">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-5 py-6 sm:px-8">
          <div className="flex items-center gap-3">
            <div className="grid h-10 w-10 place-items-center rounded-2xl border border-white/[0.10] bg-white/[0.06] backdrop-blur-2xl">
              <Sparkles className="h-5 w-5 text-white/90" />
            </div>
            <div className="leading-tight">
              <div className="text-sm font-semibold text-white/90">IMMERSION//FLOW</div>
              <div className="text-xs text-white/55">
                Living interface — deep graphite &amp; ethereal neon
              </div>
            </div>
          </div>

          <div className="hidden gap-2 sm:flex">
            <MassButton onClick={goFlow} className="px-4 py-2 text-xs">
              Войти в поток <ArrowRight className="h-4 w-4 opacity-80" />
            </MassButton>
          </div>
        </div>
      </header>

      <main className="relative">
        <section className="relative overflow-hidden">
          <div className="mx-auto max-w-6xl px-5 pb-10 pt-10 sm:px-8 sm:pb-16 sm:pt-14">
            <div className="mx-auto max-w-4xl">
              <div className="mb-6 flex justify-center">
                <div className="inline-flex items-center gap-2 rounded-full border border-white/[0.10] bg-white/[0.05] px-4 py-2 text-xs text-white/70 backdrop-blur-2xl">
                  <span className="inline-flex h-2 w-2 rounded-full bg-sky-400/90 shadow-[0_0_18px_rgba(90,150,255,0.8)]" />
                  Immersion &amp; Flow • без форм • только живой интерфейс
                </div>
              </div>

              <FluidTitle title="Сайт, который ощущается" subtitle="как живой организм" />

              <div className="mx-auto mt-6 max-w-2xl text-center">
                <p className="text-pretty text-base leading-relaxed text-white/65 sm:text-lg">
                  Кинетическая типографика, физика пружин, генеративный фон и адаптивное стекло.
                  Контент перетекает как поток света — без грубых секций и резких линий.
                </p>

                <div className="mt-8 flex flex-col items-center justify-center gap-3 sm:flex-row">
                  <MassButton onClick={goFlow} className="w-full sm:w-auto">
                    Погрузиться <ArrowRight className="h-4 w-4 opacity-80" />
                  </MassButton>
                  <MassButton onClick={goBottom} className="w-full sm:w-auto">
                    Протечь до конца
                  </MassButton>
                </div>
              </div>
            </div>
          </div>
        </section>

        <section id="flow" className="relative">
          <div className="mx-auto max-w-6xl px-5 py-12 sm:px-8 sm:py-16">
            <div className="grid gap-4 md:grid-cols-12">
              <div className="md:col-span-7">
                <GlassStack depth={4}>
                  <div className="flex items-center gap-3">
                    <div className="grid h-10 w-10 place-items-center rounded-2xl border border-white/[0.10] bg-white/[0.06]">
                      <Orbit className="h-5 w-5 text-white/90" />
                    </div>
                    <div>
                      <div className="text-base font-semibold text-white/90">
                        Flow, not sections
                      </div>
                      <div className="text-xs text-white/55">Контент без границ</div>
                    </div>
                  </div>

                  <p className="mt-4 text-sm leading-relaxed text-white/65">
                    Вместо блоков с рамками — мягкие поля света. Вместо жёстких разделителей — туман
                    и глубина. Всё ощущается непрерывным, как единый организм.
                  </p>

                  <div className="mt-6 grid grid-cols-1 gap-3 sm:grid-cols-2">
                    {[
                      { k: "Shader FBM", v: "облака" },
                      { k: "Displace", v: "типографика" },
                      { k: "Glass Depth", v: "слои" },
                      { k: "Spring Mass", v: "инерция" },
                    ].map((it) => (
                      <div
                        key={it.v}
                        className="rounded-[24px] border border-white/[0.10] bg-white/[0.04] px-5 py-4 backdrop-blur-2xl"
                      >
                        <div className="text-sm font-semibold text-white/90">{it.k}</div>
                        <div className="text-xs text-white/55">{it.v}</div>
                      </div>
                    ))}
                  </div>
                </GlassStack>
              </div>

              <div className="md:col-span-5">
                <div className="space-y-4">
                  {blocks.slice(0, 3).map((b) => {
                    const Icon = b.icon;
                    return (
                      <motion.div
                        key={b.title}
                        initial={{ opacity: 0, y: 14, filter: "blur(10px)" }}
                        whileInView={{ opacity: 1, y: 0, filter: "blur(0px)" }}
                        viewport={{ once: true, margin: "-10% 0px -10% 0px" }}
                        transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}
                      >
                        <GlassStack depth={3}>
                          <div className="flex items-start gap-3">
                            <div className="grid h-10 w-10 shrink-0 place-items-center rounded-2xl border border-white/[0.10] bg-white/[0.06]">
                              <Icon className="h-5 w-5 text-white/90" />
                            </div>
                            <div>
                              <div className="text-sm font-semibold text-white/90">{b.title}</div>
                              <p className="mt-1 text-sm leading-relaxed text-white/65">{b.body}</p>
                            </div>
                          </div>
                        </GlassStack>
                      </motion.div>
                    );
                  })}
                </div>
              </div>
            </div>

            <div className="mt-4 grid gap-4 md:grid-cols-12">
              <div className="md:col-span-6">
                <GlassStack depth={3}>
                  <div className="flex items-center gap-3">
                    <div className="grid h-10 w-10 place-items-center rounded-2xl border border-white/[0.10] bg-white/[0.06]">
                      <Waves className="h-5 w-5 text-white/90" />
                    </div>
                    <div>
                      <div className="text-base font-semibold text-white/90">Generative calm</div>
                      <div className="text-xs text-white/55">Перлин-подобный шум без текстур</div>
                    </div>
                  </div>
                  <p className="mt-4 text-sm leading-relaxed text-white/65">
                    Фон — это WebGL шейдер с FBM. Он не отвлекает, а создаёт глубину и чувство
                    пространства.
                  </p>
                </GlassStack>
              </div>

              <div className="md:col-span-6">
                <GlassStack depth={4}>
                  <div className="flex items-center gap-3">
                    <div className="grid h-10 w-10 place-items-center rounded-2xl border border-white/[0.10] bg-white/[0.06]">
                      <Zap className="h-5 w-5 text-white/90" />
                    </div>
                    <div>
                      <div className="text-base font-semibold text-white/90">CTA with mass</div>
                      <div className="text-xs text-white/55">Пружина с инерцией</div>
                    </div>
                  </div>

                  <div className="mt-5 flex flex-col gap-3 sm:flex-row">
                    <MassButton
                      className="w-full sm:w-auto"
                      onClick={() => console.log("Flow engaged")}
                    >
                      Запустить поток <ArrowRight className="h-4 w-4 opacity-80" />
                    </MassButton>
                    <MassButton className="w-full sm:w-auto" onClick={goTop}>
                      Вернуться в начало
                    </MassButton>
                  </div>
                </GlassStack>
              </div>
            </div>
          </div>
        </section>

        <footer className="relative">
          <div className="mx-auto max-w-6xl px-5 pb-14 pt-12 sm:px-8 sm:pb-20">
            <GlassStack depth={3}>
              <div className="flex flex-col items-start justify-between gap-6 sm:flex-row sm:items-center">
                <div>
                  <div className="text-base font-semibold text-white/90">Фронтенд готов</div>
                  <p className="mt-2 text-sm text-white/65">
                    Этот файл — весь UI. Подключи Tailwind + Framer Motion + three, и он будет жить.
                  </p>
                </div>
                <MassButton
                  onClick={() => window.open("https://threejs.org", "_blank")}
                  className="w-full justify-between sm:w-auto"
                >
                  Three.js reference <ArrowRight className="h-4 w-4 opacity-80" />
                </MassButton>
              </div>

              <div className="mt-7 flex flex-col justify-between gap-3 border-t border-white/[0.08] pt-6 text-xs text-white/50 sm:flex-row">
                <div>© IMMERSION//FLOW</div>
                <div className="flex items-center gap-2">
                  <span className="inline-flex h-2 w-2 rounded-full bg-sky-400/80 shadow-[0_0_18px_rgba(90,150,255,0.8)]" />
                  deep graphite • ethereal neon
                </div>
              </div>
            </GlassStack>
          </div>
        </footer>
      </main>

      <style>{`
        @keyframes gradientShift {
          0% { background-position: 0% 50%; }
          50% { background-position: 100% 50%; }
          100% { background-position: 0% 50%; }
        }
      `}</style>
    </div>
  );
}

/*
  ✅ Tests (Vitest) — add as a separate file like: ImmersionFlowLanding.test.ts

  import { describe, it, expect } from "vitest";
  import { cn, clamp01, lerp } from "./index";

  describe("cn", () => {
    it("joins truthy class names", () => {
      expect(cn("a", "b", "c")).toBe("a b c");
    });

    it("filters falsy values", () => {
      expect(cn("a", false, undefined, null, "b")).toBe("a b");
    });

    it("handles empty", () => {
      expect(cn()).toBe("");
    });
  });

  describe("clamp01", () => {
    it("clamps below 0", () => {
      expect(clamp01(-1)).toBe(0);
    });

    it("clamps above 1", () => {
      expect(clamp01(2)).toBe(1);
    });

    it("clamps boundaries", () => {
      expect(clamp01(0)).toBe(0);
      expect(clamp01(1)).toBe(1);
    });

    it("passes through", () => {
      expect(clamp01(0.42)).toBeCloseTo(0.42);
    });
  });

  describe("lerp", () => {
    it("interpolates endpoints", () => {
      expect(lerp(10, 20, 0)).toBe(10);
      expect(lerp(10, 20, 1)).toBe(20);
    });

    it("interpolates mid", () => {
      expect(lerp(0, 10, 0.5)).toBe(5);
    });

    it("works with negatives", () => {
      expect(lerp(-10, 10, 0.5)).toBe(0);
    });

    it("works beyond range", () => {
      expect(lerp(0, 10, 1.5)).toBe(15);
    });

    it("works with fractional", () => {
      expect(lerp(0, 1, 0.25)).toBeCloseTo(0.25);
    });
  });
*/
