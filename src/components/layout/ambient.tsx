"use client";

import { useEffect, useRef } from "react";
import { initEffects } from "@/lib/client/effects";

/**
 * Fundo ambiente fixo + efeitos globais de interface:
 *  - aurora: gradientes radiais que se movem lentamente (só CSS / transform)
 *  - partículas conectadas em <canvas> (desligadas em toque, pausam com a aba oculta)
 *  - brilho que segue o cursor (usa --cx/--cy definidos em lib/client/effects)
 */
export function Ambient() {
  const canvasRef = useRef<HTMLCanvasElement>(null);

  useEffect(() => initEffects(), []);

  useEffect(() => {
    const canvas = canvasRef.current;
    const ctx = canvas?.getContext("2d");
    if (!canvas || !ctx) return;
    if (window.matchMedia("(hover: none)").matches) {
      canvas.style.display = "none";
      return;
    }
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
    const LINK = 130;
    let w = 0;
    let h = 0;
    let raf = 0;
    let color = "47 184 149";
    type P = { x: number; y: number; vx: number; vy: number; r: number };
    let particles: P[] = [];

    // Cor das partículas acompanha a marca e o tema atual
    const readColor = () => {
      const probe = document.createElement("span");
      probe.style.color = "var(--brand)";
      document.body.appendChild(probe);
      const m = getComputedStyle(probe).color.match(/\d+(\.\d+)?/g);
      probe.remove();
      if (m) color = m.slice(0, 3).join(" ");
    };

    const resize = () => {
      w = window.innerWidth;
      h = window.innerHeight;
      canvas.width = w * dpr;
      canvas.height = h * dpr;
      canvas.style.width = `${w}px`;
      canvas.style.height = `${h}px`;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const count = Math.round(Math.min(60, (w * h) / 26000));
      particles = Array.from({ length: count }, () => ({
        x: Math.random() * w,
        y: Math.random() * h,
        vx: (Math.random() - 0.5) * 0.18,
        vy: (Math.random() - 0.5) * 0.18,
        r: Math.random() * 1.2 + 0.4,
      }));
    };

    const draw = () => {
      ctx.clearRect(0, 0, w, h);
      for (let i = 0; i < particles.length; i++) {
        const p = particles[i];
        if (!reduced) {
          p.x += p.vx;
          p.y += p.vy;
          if (p.x < 0 || p.x > w) p.vx *= -1;
          if (p.y < 0 || p.y > h) p.vy *= -1;
        }
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
        ctx.fillStyle = `rgb(${color} / 0.55)`;
        ctx.fill();
        for (let j = i + 1; j < particles.length; j++) {
          const q = particles[j];
          const d = Math.hypot(p.x - q.x, p.y - q.y);
          if (d < LINK) {
            ctx.strokeStyle = `rgb(${color} / ${((1 - d / LINK) * 0.16).toFixed(3)})`;
            ctx.lineWidth = 0.6;
            ctx.beginPath();
            ctx.moveTo(p.x, p.y);
            ctx.lineTo(q.x, q.y);
            ctx.stroke();
          }
        }
      }
      if (!reduced && !document.hidden) raf = requestAnimationFrame(draw);
    };

    const restart = () => {
      cancelAnimationFrame(raf);
      draw();
    };
    const onResize = () => {
      resize();
      restart();
    };
    const themeObs = new MutationObserver(() => {
      readColor();
      restart();
    });
    themeObs.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] });

    readColor();
    resize();
    draw();
    window.addEventListener("resize", onResize);
    document.addEventListener("visibilitychange", restart);
    return () => {
      cancelAnimationFrame(raf);
      themeObs.disconnect();
      window.removeEventListener("resize", onResize);
      document.removeEventListener("visibilitychange", restart);
    };
  }, []);

  return (
    <div aria-hidden className="fx-ambient">
      <div className="fx-aurora fx-aurora-1" />
      <div className="fx-aurora fx-aurora-2" />
      <div className="fx-aurora fx-aurora-3" />
      <div className="fx-grid-floor" />
      <canvas ref={canvasRef} className="absolute inset-0" />
      <div className="fx-cursor-glow" />
      <div className="fx-noise" />
    </div>
  );
}
