import { ArrowUpRight, Download, FileUp, Laptop, ShieldCheck, SlidersHorizontal, Zap } from "lucide-react";
import Link from "next/link";
import type { CSSProperties, ReactNode } from "react";
import { ToolGrid } from "@/components/home/tool-grid";
import { LinkButton } from "@/components/ui/button";
import { ToolIcon } from "@/components/ui/tool-icon";
import { TOOLS } from "@/lib/tools";

const HERO_WORDS = "Tudo o que você faz com PDF, em um só painel.".split(" ");

const localCount = TOOLS.filter((t) => t.mode === "local").length;

const STATS = [
  { value: TOOLS.length, suffix: "", label: "ferramentas" },
  { value: localCount, suffix: "", label: "sem upload" },
  { value: 950, suffix: " MB", label: "por arquivo" },
  { value: 0, suffix: "", label: "cadastros" },
];

const STEPS = [
  { icon: FileUp, title: "Envie o arquivo", text: "Arraste para a página ou selecione no seu dispositivo." },
  { icon: SlidersHorizontal, title: "Ajuste as opções", text: "Escolha páginas, ordem, qualidade ou posição." },
  { icon: Download, title: "Baixe o resultado", text: "O arquivo final fica pronto para download na hora." },
];

const FAQ = [
  {
    q: "Meus arquivos são enviados para algum servidor?",
    a: `Em ${localCount} das ${TOOLS.length} ferramentas, não: o processamento acontece inteiramente no seu navegador. As ferramentas marcadas como “No servidor” (comprimir, proteger, desbloquear e converter documentos Office) enviam o arquivo ao servidor do FIN-Painel, que o processa em uma pasta temporária e o apaga imediatamente após responder.`,
  },
  {
    q: "Preciso criar uma conta?",
    a: "Não. Todas as ferramentas podem ser usadas sem cadastro.",
  },
  {
    q: "Existe limite de tamanho?",
    a: "Nas ferramentas locais, o limite é a memória do seu dispositivo (aceitamos arquivos de até 950 MB; acima de 300 MB o processamento fica mais lento e exige bastante memória, então prefira um computador). Nas ferramentas de servidor, o limite é configurado pelo administrador e exibido na própria ferramenta.",
  },
  {
    q: "A assinatura do FIN-Painel tem validade jurídica?",
    a: "A ferramenta Assinar PDF insere uma imagem da sua assinatura (desenhada ou digitada). Ela não é uma assinatura digital com certificado ICP-Brasil. Para documentos que exigem certificação, use um serviço de assinatura digital certificada.",
  },
  {
    q: "Funciona no celular?",
    a: "Sim. A interface é responsiva e as ferramentas funcionam em navegadores móveis modernos. Arquivos muito grandes podem ser lentos em aparelhos com pouca memória.",
  },
];

const d = (ms: number) => ({ "--d": `${ms}ms` }) as CSSProperties;

function Eyebrow({ children }: { children: ReactNode }) {
  return (
    <p className="fx-eyebrow">
      <span className="fx-eyebrow-dot" aria-hidden />
      {children}
    </p>
  );
}

/** Faixa infinita com os nomes das ferramentas (duplicada para o loop contínuo). */
function ToolMarquee() {
  const half = Math.ceil(TOOLS.length / 2);
  const rows = [TOOLS.slice(0, half), TOOLS.slice(half)];
  return (
    <section aria-label="Ferramentas disponíveis" className="relative overflow-hidden border-y border-[var(--glass-border)] py-6">
      <div className="fx-section-glass absolute inset-0" aria-hidden />
      {rows.map((row, r) => (
        <div key={r} className={`fx-marquee relative ${r ? "mt-3" : ""}`}>
          <div className={`fx-marquee-track flex w-max gap-3 ${r ? "fx-reverse" : ""}`}>
            {[...row, ...row].map((t, i) => (
              <Link
                key={`${t.slug}-${i}`}
                href={`/${t.slug}`}
                data-cat={t.category}
                tabIndex={i >= row.length ? -1 : undefined}
                aria-hidden={i >= row.length || undefined}
                className="fx-glass group inline-flex shrink-0 items-center gap-2.5 rounded-full border py-2 pl-2 pr-4 text-sm font-medium text-muted transition-colors hover:border-[var(--cat)] hover:text-text"
              >
                <ToolIcon icon={t.icon} category={t.category} size="sm" />
                {t.name}
              </Link>
            ))}
          </div>
        </div>
      ))}
    </section>
  );
}

export default function Home() {
  const featured = ["pdf-para-jpg", "jpg-para-pdf", "juntar-pdf", "comprimir-pdf"].map(
    (s) => TOOLS.find((t) => t.slug === s)!,
  );

  return (
    <>
      {/* Hero */}
      <section className="relative overflow-hidden">
        <div className="relative mx-auto grid max-w-7xl items-center gap-14 px-4 pb-20 pt-16 sm:px-6 sm:pt-24 lg:grid-cols-[1.2fr_1fr] lg:pb-28 lg:pt-28">
          <div className="text-center lg:text-left">
            <div className="fx-in">
              <Eyebrow>
                <ShieldCheck className="size-3.5 text-brand" aria-hidden />
                {localCount} ferramentas sem upload
              </Eyebrow>
            </div>
            <h1
              aria-label="Tudo o que você faz com PDF, em um só painel."
              className="fx-mega mt-6 font-semibold text-balance"
            >
              {HERO_WORDS.map((w, i) => (
                <span
                  key={i}
                  aria-hidden
                  className={i >= HERO_WORDS.length - 3 ? "fx-word fx-gradient-text" : "fx-word"}
                  style={{ "--i": i } as CSSProperties}
                >
                  {w}
                  {i < HERO_WORDS.length - 1 ? " " : ""}
                </span>
              ))}
            </h1>
            <p style={d(450)} className="fx-in mx-auto mt-6 max-w-xl text-lg leading-relaxed text-muted text-pretty lg:mx-0">
              Junte, divida, comprima, converta, assine e proteja documentos em segundos. Sem cadastro, sem marca
              d&apos;água no resultado e com privacidade por padrão.
            </p>
            <div style={d(600)} className="fx-in mt-9 flex flex-col items-stretch gap-3 sm:flex-row sm:justify-center lg:justify-start">
              <LinkButton href="#ferramentas" size="lg" data-magnetic="0.2" className="group rounded-full px-7">
                Ver todas as ferramentas
                <ArrowUpRight className="size-4 transition-transform duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5" aria-hidden />
              </LinkButton>
              <LinkButton href="/como-funciona" size="lg" variant="outline" data-magnetic="0.2" className="rounded-full px-7">
                Como funciona
              </LinkButton>
            </div>

            <dl style={d(750)} className="fx-in mt-12 grid grid-cols-2 gap-3 sm:grid-cols-4">
              {STATS.map((s) => (
                <div key={s.label} data-spotlight className="fx-glass fx-spotlight rounded-2xl border px-4 py-3 text-left">
                  <dt className="font-mono text-[11px] uppercase tracking-[0.16em] text-subtle">{s.label}</dt>
                  <dd className="mt-1 text-2xl font-semibold tracking-tight">
                    <span className="fx-text-gradient" data-count={s.value} suppressHydrationWarning>
                      {s.value}
                    </span>
                    <span className="text-base text-muted">{s.suffix}</span>
                  </dd>
                </div>
              ))}
            </dl>
          </div>

          <div className="relative hidden sm:block">
            <div aria-hidden className="fx-orb" />
            <div aria-hidden className="fx-ring" />
            <div className="relative grid grid-cols-2 items-start gap-4">
              {featured.map((t, i) => (
                <div key={t.slug} className="fx-in" style={{ ...d(300 + i * 110), marginTop: i % 2 ? "2rem" : undefined }}>
                  <Link
                    href={`/${t.slug}`}
                    data-cat={t.category}
                    data-tilt
                    data-spotlight
                    className="fx-glass fx-spotlight fx-border group block rounded-3xl border p-5 sm:p-6"
                  >
                    <div className="flex items-start justify-between">
                      <span className="transition-transform duration-500 group-hover:-rotate-6 group-hover:scale-110">
                        <ToolIcon icon={t.icon} category={t.category} size="lg" />
                      </span>
                      <ArrowUpRight className="size-4 text-subtle transition-all duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5 group-hover:text-[var(--cat)]" aria-hidden />
                    </div>
                    <p className="mt-5 font-semibold">{t.name}</p>
                    <p className="mt-1 line-clamp-2 text-sm text-muted">{t.summary}</p>
                  </Link>
                </div>
              ))}
            </div>
          </div>
        </div>
      </section>

      <ToolMarquee />

      {/* Ferramentas */}
      <section id="ferramentas" className="scroll-mt-20">
        <div className="mx-auto max-w-7xl px-4 py-24 sm:px-6">
          <div data-reveal className="mb-10 max-w-2xl">
            <Eyebrow>01 — Ferramentas</Eyebrow>
            <h2 className="fx-h2 mt-5 font-semibold">
              Escolha a ferramenta, <span className="fx-text-gradient">o resto é com a gente.</span>
            </h2>
            <p className="mt-4 text-muted">
              {TOOLS.length} ferramentas prontas para uso. Filtre por categoria ou busque pelo que precisa.
            </p>
          </div>
          <ToolGrid />
        </div>
      </section>

      {/* Como funciona */}
      <section className="fx-section-glass border-y border-[var(--glass-border)]">
        <div className="mx-auto max-w-7xl px-4 py-24 sm:px-6">
          <div data-reveal>
            <Eyebrow>02 — Como funciona</Eyebrow>
            <h2 className="fx-h2 mt-5 font-semibold">
              Três passos, <span className="fx-text-gradient">nenhum cadastro.</span>
            </h2>
          </div>
          <ol className="relative mt-12 grid gap-6 md:grid-cols-3">
            <div aria-hidden className="absolute left-0 right-0 top-12 hidden h-px bg-[linear-gradient(90deg,transparent,var(--glass-border),transparent)] md:block" />
            {STEPS.map((s, i) => (
              <li
                key={s.title}
                data-reveal
                data-spotlight
                data-tilt
                style={d(i * 120)}
                className="fx-glass fx-spotlight fx-border relative rounded-3xl border p-7"
              >
                <div className="flex items-start justify-between">
                  <span className="inline-flex size-12 items-center justify-center rounded-2xl bg-brand-soft text-brand">
                    <s.icon className="size-6" aria-hidden />
                  </span>
                  <span className="fx-num" aria-hidden>
                    0{i + 1}
                  </span>
                </div>
                <h3 className="mt-6 text-lg font-semibold">{s.title}</h3>
                <p className="mt-1 text-sm text-muted">{s.text}</p>
              </li>
            ))}
          </ol>
        </div>
      </section>

      {/* Privacidade */}
      <section>
        <div className="mx-auto grid max-w-7xl gap-12 px-4 py-24 sm:px-6 lg:grid-cols-2 lg:items-center">
          <div data-reveal>
            <Eyebrow>03 — Privacidade</Eyebrow>
            <h2 className="fx-h2 mt-5 font-semibold">
              Privacidade não é <span className="fx-text-gradient">um recurso extra.</span>
            </h2>
            <p className="mt-5 leading-relaxed text-muted">
              Sempre que tecnicamente possível, o FIN-Painel processa seus documentos no próprio navegador, usando
              bibliotecas de código aberto. Nesses casos o arquivo nunca trafega pela rede. Cada ferramenta informa
              claramente onde o processamento acontece.
            </p>
            <Link href="/privacidade" className="group mt-5 inline-flex items-center gap-1 text-sm font-medium text-brand">
              Leia a política de privacidade
              <ArrowUpRight className="size-4 transition-transform duration-300 group-hover:-translate-y-0.5 group-hover:translate-x-0.5" aria-hidden />
            </Link>
          </div>
          <ul className="grid gap-4 sm:grid-cols-2">
            {[
              { icon: Laptop, t: "Processamento local", d: "Juntar, dividir, girar, assinar e mais rodam no seu dispositivo." },
              { icon: ShieldCheck, t: "Descarte imediato", d: "No servidor, arquivos vivem só em uma pasta temporária durante o processamento." },
              { icon: Zap, t: "Sem filas", d: "Ferramentas locais não dependem de servidor: o resultado sai na hora." },
              { icon: Download, t: "Sem marca d'água", d: "O resultado é seu, exatamente como você configurou." },
            ].map((f, i) => (
              <li
                key={f.t}
                data-reveal
                data-spotlight
                data-tilt
                style={d(i * 100)}
                className="fx-glass fx-spotlight fx-border rounded-3xl border p-6"
              >
                <span className="inline-flex size-10 items-center justify-center rounded-xl bg-brand-soft text-brand">
                  <f.icon className="size-5" aria-hidden />
                </span>
                <p className="mt-4 font-medium">{f.t}</p>
                <p className="mt-1 text-sm text-muted">{f.d}</p>
              </li>
            ))}
          </ul>
        </div>
      </section>

      {/* FAQ */}
      <section className="fx-section-glass border-t border-[var(--glass-border)]">
        <div className="mx-auto max-w-3xl px-4 py-24 sm:px-6">
          <div data-reveal className="text-center">
            <Eyebrow>04 — Dúvidas</Eyebrow>
            <h2 className="fx-h2 mt-5 font-semibold">
              Perguntas <span className="fx-text-gradient">frequentes.</span>
            </h2>
          </div>
          <div data-reveal className="mt-10 space-y-3">
            {FAQ.map((f) => (
              <details
                key={f.q}
                data-spotlight
                className="fx-glass fx-spotlight group rounded-2xl border px-5 py-4 transition-colors open:border-[var(--brand)] [&_summary::-webkit-details-marker]:hidden"
              >
                <summary className="flex cursor-pointer list-none items-center justify-between gap-4 font-medium">
                  {f.q}
                  <span
                    className="inline-flex size-7 shrink-0 items-center justify-center rounded-full border border-[var(--glass-border)] text-lg leading-none text-subtle transition-transform duration-300 group-open:rotate-45 group-open:text-brand"
                    aria-hidden
                  >
                    +
                  </span>
                </summary>
                <p className="mt-3 text-sm leading-relaxed text-muted">{f.a}</p>
              </details>
            ))}
          </div>
        </div>
      </section>
    </>
  );
}
