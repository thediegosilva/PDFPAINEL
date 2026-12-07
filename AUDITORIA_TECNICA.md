# Auditoria Técnica — PDFPAINEL (ex-FIN-Painel)

> **Data:** 07/12/2026 · **Commit auditado:** `146bc53` (branch `main`, árvore limpa)
> **Escopo:** leitura integral do código de servidor, das operações de PDF e do fluxo das ferramentas; execução
> real de lint, typecheck, testes unitários, build, testes E2E e um benchmark de memória/fila.
> **Nenhum arquivo do projeto foi alterado nesta etapa** (exceto a criação deste relatório).

---

## 1. Arquitetura atual

O PDFPAINEL é um **monólito Next.js 16 (App Router) com processamento híbrido**:

```
                         ┌──────────────────────────── Navegador ─────────────────────────────┐
                         │  13 ferramentas locais: pdf-lib + PDF.js (Web Worker) + fflate     │
 Usuário ──► Next.js ───►│  O arquivo NUNCA sai do dispositivo.                               │
             (páginas    └────────────────────────────────────────────────────────────────────┘
             estáticas)                          │ 4 ferramentas de servidor (XHR multipart)
                                                 ▼
                         ┌──────────────── Route Handlers (Node) ────────────────┐
                         │ /api/pdf/{compress,protect,unlock}  /api/convert/office│
                         │ rate limit (memória) → leitura limitada do upload →   │
                         │ sniff de assinatura → fila em memória (withJobSlot) → │
                         │ pasta temp exclusiva → execFile (sem shell) → apaga    │
                         └──────────────┬──────────────────────┬─────────────────┘
                                        ▼                      ▼
                                  Ghostscript (-dSAFER)   LibreOffice headless
```

- **Sem banco de dados, sem contas, sem estado persistente.** Todo estado de servidor (fila, rate limit, cache de
  capacidades) vive na memória do processo.
- **Registro único de ferramentas** (`src/lib/tools.ts`) alimenta menu, home, sitemap, páginas e testes — bom
  ponto de extensão.
- **Componentes de fluxo reutilizáveis** (`src/components/tool/*`: dropzone, workspace, page-grid, result-view,
  single-pdf-tool) e um hook de execução (`use-runner.ts`) com progresso e cancelamento no cliente.
- **Deploy duplo:** Netlify (só as 13 ferramentas locais; as de servidor aparecem como "Indisponível") e Docker
  (todas as 17, imagem com usuário sem privilégios e HEALTHCHECK).

## 2. Tecnologias utilizadas

| Camada | Tecnologia | Versão |
|---|---|---|
| Framework | Next.js (App Router, `cacheComponents`, Turbopack) | 16.4.6 |
| UI | React · Tailwind CSS · lucide-react · dnd-kit | 19.3 · 4.3 |
| Linguagem | TypeScript (strict) | 5 |
| PDF no navegador | pdf-lib · pdfjs-dist · fflate (ZIP) | 1.17 · 6.5 · 0.8 |
| PDF no servidor | Ghostscript (testado com 10.06.0) · LibreOffice (opcional) | — |
| Testes | Vitest · Playwright (desktop + Pixel 7) | 5.1 · 1.65 |
| Runtime | Node.js ≥ 20.9 (imagem: node 22 bookworm-slim) | — |
| Infra | Dockerfile multi-stage · netlify.toml | — |
| Banco / cache / fila | **Nenhum** | — |
| CI | **Nenhum** (não há `.github/`) | — |

## 3. Funcionalidades existentes (verificadas)

| Ferramenta | Onde processa | Coberta por E2E |
|---|---|:-:|
| Juntar, Dividir, Remover páginas, Extrair páginas, Organizar, Girar | Navegador | ✅ |
| Números de página, Marca d'água, Editar metadados, Assinar (imagem) | Navegador | ✅ |
| PDF→JPG/PNG (ZIP datado), JPG→PDF (com correção EXIF), PDF→texto | Navegador | ✅ |
| Comprimir (3 níveis), Proteger (RC4-128), Desbloquear | Servidor · Ghostscript | ✅ |
| Office→PDF (10 formatos) | Servidor · LibreOffice | ⚠️ só o caminho "indisponível" (LibreOffice não instalado nesta máquina) |

Páginas auxiliares: home com busca/filtro, `/status`, `/como-funciona`, `/privacidade`, `/termos`, `/apoiar`
(QR Pix gerado no build), sitemap, robots, manifest, páginas de erro.

### Resultados reais dos testes nesta auditoria

| Verificação | Resultado |
|---|---|
| `npm run lint` | ✅ sem erros |
| `npm run typecheck` | ✅ sem erros |
| `npm test` (Vitest) | ✅ **42/42** em 1,5 s (inclui Ghostscript real) |
| `npm run build` | ✅ 17 páginas de ferramenta estáticas + 5 rotas de API |
| `npm run test:e2e` (Playwright) | ✅ **53 passaram, 1 pulado** (pulo intencional: clipboard só no desktop) em 41 s |
| `npm audit --omit=dev` | ✅ 0 vulnerabilidades conhecidas |

### Benchmark reproduzível (servidor de produção local)

Ambiente: esta máquina, Node 22.22.1, Ghostscript 10.06.0, `MAX_CONCURRENT_JOBS=2` (padrão).
Entrada: PDF sintético de **192 MB** (25 páginas de imagens de ruído — pior caso para compressão).
Medição: pico de RSS do processo `next-server` amostrado a cada 100 ms (não inclui o processo `gs`).

| Cenário | Resultado |
|---|---|
| Ocioso | RSS 134 MB |
| 1 compressão (192 MB → 31 MB) | HTTP 200 em **2,5 s** · pico RSS **1,05 GB** (≈ **4,9×** o tamanho do arquivo acima do ocioso) |
| 2 compressões simultâneas | ambas 200 em ~3,5 s · pico RSS **1,37 GB** |
| 12 envios simultâneos | **10 × 200, 2 × 503** — a fila (2 ativos + 8 aguardando) funciona como projetado |

Conclusão: a estimativa do README ("~4× em RAM") está **subestimada** — medimos ~4,9× só no Node.

---

## 4. Problemas identificados

Severidade: 🔴 alta · 🟠 média · 🟡 baixa. Todos foram verificados no código (arquivo:linha) ou por medição.

### Servidor / processamento

1. 🔴 **A fila protege a CPU, mas não a memória.** `readUpload()` lê o arquivo inteiro para a RAM
   (`src/lib/server/http.ts:139-148`) **antes** de `withJobSlot()` (`ghostscript.ts:45`). Os 8 pedidos que
   aguardam na fila já estão com o arquivo carregado. Com os limites padrão (950 MB, fila de 8) o pior caso
   teórico ultrapassa **30 GB** de RAM → o processo é morto pelo sistema (OOM) e derruba todos os usuários.
   O 503 de "ocupado" também só é decidido depois que o upload inteiro foi recebido.
2. 🔴 **Rate limit global por padrão.** Sem `TRUST_PROXY=true`, a chave é `"global"`
   (`http.ts:180`): **um único usuário** fazendo 20 requisições/minuto bloqueia o serviço para todo mundo.
   Em Docker exposto diretamente, esse é o comportamento padrão.
3. 🟠 **Sem cancelamento no servidor.** Nenhuma rota observa `request.signal`. Se o usuário cancela ou fecha a
   aba, o Ghostscript/LibreOffice continua até o fim (até 10 min) ocupando uma vaga.
4. 🟠 **Cópias desnecessárias do arquivo em memória:** `FormData` → `arrayBuffer()` → `Uint8Array` →
   `writeFile`; depois `readFile` da saída inteira. Streaming direto para disco reduziria o pico para perto de zero.
5. 🟠 **Senha visível na lista de processos** (`-sPDFPassword=`, `-sUserPassword=` em `ghostscript.ts`). Já
   documentado no README; mitigável passando a senha por arquivo/PostScript em vez de argumento.
6. 🟠 **Sem limite de disco.** Cada job grava entrada + saída em `/tmp`; não há verificação de espaço livre nem
   limite de tamanho da saída do Ghostscript (uma "bomba" de descompressão pode gerar saída enorme).
7. 🟡 **Logs não estruturados:** apenas `console.error("[api] …")`. Não há ID de requisição, duração, tamanho,
   nem métricas de sucesso/falha.
8. 🟡 **`/api/health` não mede a saúde da fila** (ativos, em espera, rejeições) — só a presença dos binários.

### Segurança (processamento de documentos não confiáveis)

9. 🔴 **LibreOffice sem isolamento de sistema de arquivos/rede.** Documentos ODT/DOCX podem conter seções
   vinculadas e links externos; conversores headless já foram explorados para **ler arquivos locais do servidor
   e incluí-los no PDF gerado** ou fazer requisições de rede (SSRF). O processo roda com o mesmo usuário do Node,
   então poderia ler `/proc/<pid do node>/environ`. Hoje não há segredos no ambiente, mas **isso vira crítico no
   momento em que existirem `DATABASE_URL`, chaves de API etc.** (Etapa 5).
10. 🟠 **Ghostscript tem histórico extenso de CVEs** mesmo com `-dSAFER`. O mesmo argumento de isolamento se aplica.
11. 🟡 **CSP com `'unsafe-inline'` em scripts** (`next.config.ts`). Justificado no comentário (script de tema),
    mas pode ser substituído por nonce.
12. 🟡 **Proteger PDF usa RC4-128** (limitação do Ghostscript; já documentado). AES-256 exigiria qpdf.

Pontos fortes já existentes: `execFile` sem shell, `-dSAFER`, `--` antes do arquivo de entrada, nomes de arquivo
internos fixos (sem path traversal), ambiente mínimo para processos filhos, timeout com SIGKILL, limite de corpo
aplicado **durante** a leitura do stream, sniff de assinatura binária, mensagens de erro sem vazar detalhes,
cabeçalhos de segurança, sem CDN externa, sem `dangerouslySetInnerHTML` com conteúdo do usuário (os dois usos são
o QR gerado no build e o script de tema estático).

### Frontend / experiência

13. 🟠 **PDF→JPG acumula todas as imagens em memória e depois compacta tudo de uma vez** (`zipSync`, em
    `lib/client/download.ts`). Um PDF de centenas de páginas a 300 DPI pode derrubar a aba, principalmente no
    celular. O ZIP pode ser gerado em streaming (`fflate.Zip`) e gravado à medida que as páginas são renderizadas.
14. 🟡 `pdfBlob()` faz `bytes.slice()` — uma cópia extra de cada PDF gerado.
15. 🟡 O processamento local pesado (pdf-lib) roda na **thread principal**; só o PDF.js usa Worker. Em arquivos
    grandes a interface congela e o botão "Cancelar" não responde até o fim da operação.

### Engenharia / projeto

16. 🟠 **Sem CI.** Os 95 testes existem e passam, mas nada os executa automaticamente em push/PR.
17. 🟡 **Nome antigo em todo o projeto:** 57 ocorrências de `fin-painel`/`FIN-Painel` em 24 arquivos
    (package.json, README, Dockerfile, metadados, `PRODUCER` gravado nos PDFs, prefixo da pasta temporária etc.)
    e o repositório no GitHub ainda se chama `thediegosilva/fin-painel`.
18. 🟡 Documentação de arquitetura vive só no README; não há ARCHITECTURE, ROADMAP, CHANGELOG nem ADRs.

---

## 5. Riscos técnicos

| Risco | Prob. | Impacto | Observação |
|---|:-:|:-:|---|
| OOM do servidor com uploads grandes simultâneos (item 1) | Média | Alto | Derruba todos os usuários da instância |
| Negação de serviço por um único usuário via rate limit global (item 2) | Alta se exposto sem proxy | Médio | |
| Leitura de arquivos do servidor via documento Office malicioso (item 9) | Baixa hoje | **Crítico após SaaS** | Bloqueador para guardar segredos no mesmo processo |
| Adotar Postgres/Redis/filas cedo demais | — | Alto (custo/complexidade) | Ver seção 6 |
| Netlify não roda Ghostscript/LibreOffice nem workers | Certa | Médio | Qualquer evolução de servidor exige VPS/container |
| Contas obrigatórias contradizerem a proposta "sem cadastro" | — | Alto (produto) | Decisão de produto, não técnica |

---

## 6. Oportunidades de evolução — avaliação das tecnologias propostas

A regra adotada: **só introduzir o que resolve um problema medido ou necessário para um recurso decidido.**

| Tecnologia | Recomendação | Justificativa |
|---|---|---|
| Next.js / React / TypeScript | **Já em uso — manter** | Nada a migrar. |
| PostgreSQL | **Somente na Etapa 5** (contas, histórico, API keys) | Hoje não há dado persistente nenhum. |
| Redis | **Somente se houver mais de uma instância** | Para uma instância, rate limit e fila em memória/Postgres bastam. |
| Fila + workers | **Sim, mas em processo separado e sem Redis no início** | Resolve os itens 1, 3, 6, 9 e 10: o worker roda isolado, sem segredos, com limites de memória próprios. Postgres (`SELECT … FOR UPDATE SKIP LOCKED`) atende como fila quando o banco existir; até lá, fila em SQLite/arquivo. |
| Docker | **Já em uso — evoluir** para `docker compose` (web + worker isolado sem rede) | |
| Object Storage | **Não agora** | As ferramentas de servidor são efêmeras; só faz sentido com "gerenciamento de documentos" na Etapa 5. |
| REST + OpenAPI | **Sim, quando houver API pública** (com API keys) | As rotas atuais já são REST; falta especificação. |
| Webhooks | **Junto com a API pública assíncrona** | Sem jobs assíncronos não há o que notificar. |
| Microsserviços | **Não** | Web + worker é a divisão que se justifica. |

**Ponto central de produto:** a maior qualidade do PDFPAINEL é que **13 das 17 ferramentas nunca enviam o arquivo
a lugar nenhum**. Filas, workers, histórico e armazenamento só se aplicam às ferramentas de servidor e a uma futura
API. A evolução SaaS deve ser **opcional** (conta só para quem quer histórico/API), sem degradar a experiência
"abriu, usou, saiu".

---

## 7. Plano de implementação priorizado

Cada etapa só começa quando a anterior estiver validada com testes.

### Etapa 3 — Fundação (baixo risco, alto retorno)
1. Renomear para **PDFPAINEL** em código, docs, metadados e Docker; renomear o repositório no GitHub (o GitHub
   redireciona o endereço antigo automaticamente) e atualizar o `origin`.
2. **GitHub Actions:** lint + typecheck + Vitest (com Ghostscript instalado) + build + Playwright.
3. **Rate limit corrigido:** limitar por IP do socket quando não houver proxy confiável, em vez de "global".
4. **Admissão antes do upload:** reservar a vaga da fila *antes* de ler o corpo; responder 503 imediatamente.
5. **Upload em streaming para disco** (sem buffer em RAM) e leitura da saída por stream.
6. **Cancelamento:** propagar `request.signal` até matar o processo filho.
7. Limite de espaço em disco e de tamanho de saída.
8. Logs estruturados (JSON) com ID de requisição, duração, tamanhos e resultado.
9. ARCHITECTURE.md, ROADMAP.md, CHANGELOG.md e `docs/adr/`.

### Etapa 4 — Processamento
- Modelo de job com estados `PENDING → PROCESSING → COMPLETED | FAILED | CANCELLED`, persistido, com
  retentativas para falhas transitórias, deduplicação por hash do arquivo + parâmetros, progresso e recuperação
  após reinício.
- Worker como **processo separado**, sem acesso à rede e sem segredos, com limite de memória (cgroup/Docker).
- PDF→JPG com ZIP em streaming; operações pesadas do pdf-lib em Web Worker.

### Etapa 5 — SaaS (requer decisões suas — ver abaixo)
Contas opcionais, autenticação com hash Argon2id, recuperação de senha (requer provedor de e-mail), histórico,
API keys, limites por plano, painel administrativo. **Sem cobrança real** sem integração autorizada.

### Etapas 6–8
Isolamento adicional (seccomp/AppArmor/bubblewrap, rede desligada no worker), painel técnico de saúde/métricas,
testes de carga reproduzíveis, testes de recuperação de falhas, CSP com nonce.

### Decisões do responsável pelo projeto (07/12/2026)
1. **Nome:** PDFPAINEL em todo o projeto e no GitHub (`thediegosilva/PDFPAINEL`). O domínio
   `pdfparajpg.netlify.app` continua. ✅ *Aplicado: 25 arquivos; lint, typecheck, 42 testes unitários, build e
   53 E2E passaram após a mudança.*
2. **Hospedagem:** preparar para VPS/Docker (`docker compose` com web + worker isolado). A Netlify continua servindo
   as ferramentas locais. Nada será contratado ou publicado sem autorização.
3. **Contas:** opcionais. As ferramentas continuam gratuitas e sem cadastro.
