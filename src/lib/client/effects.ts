/**
 * Efeitos de interface em Vanilla JS (sem re-render do React) — mesma
 * abordagem do portfólio de Diego Silva.
 *
 *  [data-reveal]     -> fade-up ao rolar (100% CSS, ver globals.css)
 *  [data-count]      -> contador animado ao aparecer na tela
 *  [data-spotlight]  -> brilho radial que segue o cursor (CSS vars --mx / --my)
 *  [data-magnetic]   -> elemento é "atraído" levemente pelo cursor
 *  [data-tilt]       -> inclinação 3D sutil
 *  .fx-ripple        -> onda ao tocar/clicar
 *  :root --cx/--cy   -> posição global do cursor (usada pelo fundo)
 *
 * Tudo é delegado no document, então funciona para elementos renderizados
 * depois (troca de rota, filtros, resultados).
 */

const prefersReducedMotion = () => window.matchMedia("(prefers-reduced-motion: reduce)").matches;
const finePointer = () => window.matchMedia("(hover: hover) and (pointer: fine)").matches;

function initPointer() {
  if (!finePointer()) return () => {};

  const root = document.documentElement;
  let frame = 0;
  let last: PointerEvent | null = null;
  let magneticEl: HTMLElement | null = null;
  let tiltEl: HTMLElement | null = null;

  const resetMagnetic = () => {
    if (magneticEl) magneticEl.style.transform = "";
    magneticEl = null;
  };
  const resetTilt = () => {
    if (tiltEl) tiltEl.style.transform = "";
    tiltEl = null;
  };

  const update = () => {
    frame = 0;
    const e = last;
    if (!e) return;
    const target = e.target instanceof Element ? e.target : null;

    root.style.setProperty("--cx", `${e.clientX}px`);
    root.style.setProperty("--cy", `${e.clientY}px`);

    let node = target?.closest<HTMLElement>("[data-spotlight]") ?? null;
    while (node) {
      const r = node.getBoundingClientRect();
      node.style.setProperty("--mx", `${e.clientX - r.left}px`);
      node.style.setProperty("--my", `${e.clientY - r.top}px`);
      node = node.parentElement?.closest<HTMLElement>("[data-spotlight]") ?? null;
    }

    if (prefersReducedMotion()) return;

    const mag = target?.closest<HTMLElement>("[data-magnetic]") ?? null;
    if (mag !== magneticEl) resetMagnetic();
    if (mag && !(mag as HTMLButtonElement).disabled) {
      magneticEl = mag;
      const r = mag.getBoundingClientRect();
      const k = Number(mag.dataset.magnetic) || 0.2;
      const dx = (e.clientX - (r.left + r.width / 2)) * k;
      const dy = (e.clientY - (r.top + r.height / 2)) * k;
      mag.style.transform = `translate3d(${dx}px, ${dy}px, 0)`;
    }

    const tilt = target?.closest<HTMLElement>("[data-tilt]") ?? null;
    if (tilt !== tiltEl) resetTilt();
    if (tilt) {
      tiltEl = tilt;
      const r = tilt.getBoundingClientRect();
      const px = (e.clientX - r.left) / r.width - 0.5;
      const py = (e.clientY - r.top) / r.height - 0.5;
      tilt.style.transform = `perspective(1000px) rotateX(${(-py * 5).toFixed(2)}deg) rotateY(${(px * 6).toFixed(2)}deg) translateY(-4px)`;
    }
  };

  const onMove = (e: PointerEvent) => {
    last = e;
    if (!frame) frame = requestAnimationFrame(update);
  };
  const onLeave = () => {
    resetMagnetic();
    resetTilt();
  };

  window.addEventListener("pointermove", onMove, { passive: true });
  document.addEventListener("pointerleave", onLeave);
  window.addEventListener("blur", onLeave);

  return () => {
    cancelAnimationFrame(frame);
    window.removeEventListener("pointermove", onMove);
    document.removeEventListener("pointerleave", onLeave);
    window.removeEventListener("blur", onLeave);
  };
}

function initRipple() {
  const onDown = (e: PointerEvent) => {
    const el = e.target instanceof Element ? e.target.closest<HTMLElement>(".fx-ripple") : null;
    if (!el || (el as HTMLButtonElement).disabled || prefersReducedMotion()) return;
    const r = el.getBoundingClientRect();
    const size = Math.max(r.width, r.height);
    const rip = document.createElement("span");
    rip.className = "fx-ripple-wave";
    rip.style.cssText = `width:${size}px;height:${size}px;left:${e.clientX - r.left - size / 2}px;top:${e.clientY - r.top - size / 2}px`;
    el.appendChild(rip);
    rip.addEventListener("animationend", () => rip.remove());
  };
  document.addEventListener("pointerdown", onDown);
  return () => document.removeEventListener("pointerdown", onDown);
}

function initScrollProgress() {
  const root = document.documentElement;
  let frame = 0;
  const update = () => {
    frame = 0;
    const max = root.scrollHeight - window.innerHeight;
    root.style.setProperty("--scroll", String(max > 0 ? Math.min(1, window.scrollY / max) : 0));
  };
  const onScroll = () => {
    if (!frame) frame = requestAnimationFrame(update);
  };
  update();
  window.addEventListener("scroll", onScroll, { passive: true });
  window.addEventListener("resize", onScroll);
  return () => {
    cancelAnimationFrame(frame);
    window.removeEventListener("scroll", onScroll);
    window.removeEventListener("resize", onScroll);
  };
}

/** [data-count="950"] -> conta de 0 até o valor quando aparece na tela. */
function initCountUp() {
  const run = (el: HTMLElement) => {
    const target = Number(el.dataset.count) || 0;
    if (prefersReducedMotion()) {
      el.textContent = target.toLocaleString("pt-BR");
      return;
    }
    const start = performance.now();
    const dur = 1600;
    const step = (now: number) => {
      const t = Math.min(1, (now - start) / dur);
      const eased = 1 - Math.pow(1 - t, 4);
      el.textContent = Math.round(target * eased).toLocaleString("pt-BR");
      if (t < 1) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  };
  const io = new IntersectionObserver((entries) => {
    for (const e of entries) {
      if (e.isIntersecting) {
        run(e.target as HTMLElement);
        io.unobserve(e.target);
      }
    }
  }, { threshold: 0.4 });
  const observe = (root: ParentNode) =>
    root.querySelectorAll<HTMLElement>("[data-count]").forEach((el) => io.observe(el));
  observe(document);
  const mo = new MutationObserver((ms) =>
    ms.forEach((m) => m.addedNodes.forEach((n) => n instanceof HTMLElement && observe(n))),
  );
  mo.observe(document.body, { childList: true, subtree: true });
  return () => {
    io.disconnect();
    mo.disconnect();
  };
}

export function initEffects() {
  const cleanups = [initPointer(), initRipple(), initScrollProgress(), initCountUp()];
  return () => cleanups.forEach((fn) => fn());
}

/** Comemoração ao concluir uma ferramenta (carregada sob demanda). */
export async function celebrate() {
  if (typeof window === "undefined" || prefersReducedMotion()) return;
  const { default: confetti } = await import("canvas-confetti");
  const styles = getComputedStyle(document.documentElement);
  const colors = ["--brand", "--cat-organizar", "--cat-editar", "--cat-converter", "--cat-seguranca"]
    .map((v) => styles.getPropertyValue(v).trim())
    .filter(Boolean);
  confetti({ particleCount: 90, spread: 75, origin: { y: 0.65 }, colors, disableForReducedMotion: true });
  setTimeout(() => confetti({ particleCount: 50, angle: 60, spread: 60, origin: { x: 0, y: 0.7 }, colors }), 180);
  setTimeout(() => confetti({ particleCount: 50, angle: 120, spread: 60, origin: { x: 1, y: 0.7 }, colors }), 300);
}
