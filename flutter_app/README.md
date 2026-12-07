<div align="center">

<img src="web/icons/Icon-192.png" alt="Logo do PDFPAINEL" width="88" height="88" />

# PDFPAINEL — app Flutter

**Android · iPhone · Windows · macOS · Linux · Web**

<img src="../docs/screenshots/app/home-pc.jpg" alt="PDFPAINEL no computador" width="100%" />

</div>

Versão multiplataforma do PDFPAINEL, com interface no estilo streaming: pôster de cinema para cada
ferramenta, destaque rotativo, abertura animada com carregamento real e fundo "sala de cinema".
O site Next.js na raiz do repositório continua independente.

- **19 ferramentas, 17 rodam no dispositivo** (PDFium via `pdfrx` + `syncfusion_flutter_pdf`),
  incluindo **leitor de PDF** e **leitor de QR Code** (câmera ou foto).
- **Salvar na galeria** no celular, além de ZIP e arquivos.
- **Editar metadados** também limpa fotos: remove GPS, aparelho, data, autor, XMP e IPTC de JPG, PNG,
  WebP e GIF direto nos bytes, sem recomprimir (fotos com rotação EXIF são giradas antes).
- **Comprimir** e **Office para PDF** chamam a API do servidor PDFPAINEL
  (`/api/health`, Ghostscript e LibreOffice). Sem servidor configurado, aparecem como “Indisponível”.

## Rodar e compilar

```bash
flutter pub get
flutter run -d linux          # ou chrome, windows, macos, android, ios
flutter test                  # 62 testes (núcleo, PDF, QR Code, metadados, telas e abertura)
```

Builds de release:

```bash
flutter build web --release        # saída em build/web (site estático)
flutter build linux --release
flutter build windows --release    # num Windows
flutter build macos --release      # num Mac
flutter build apk --release        # ou appbundle
flutter build ipa                  # num Mac com Xcode
```

### Endereço do servidor

Pode ser definido no app (página **Servidor e status**) ou na compilação:

```bash
flutter build web --dart-define=PDFPAINEL_SERVER_URL=https://pdf.seudominio.com.br
```

Na **web**, o navegador só permite chamar a API se ela estiver no mesmo domínio do app
ou responder com cabeçalhos CORS. Servir o `build/web` atrás do mesmo domínio da API evita isso.

## Observações por plataforma

- **Windows:** o `pdfrx` usa links simbólicos no build; ative o *Modo de Desenvolvedor* do Windows.
- **macOS:** entitlements de rede (cliente) e arquivos escolhidos pelo usuário já estão ativados.
- **Android:** permissão `INTERNET` (usada só pelas ferramentas de servidor).
- **iOS:** arquivos salvos ficam acessíveis no app Arquivos.

## Licenças

- **PDFPAINEL:** © 2026 Diego Silva. Todos os direitos reservados (veja [`LICENSE`](../LICENSE)).
  Portfólio: [thediegosilva.github.io](https://thediegosilva.github.io)

- Syncfusion Flutter PDF: [Community License](https://www.syncfusion.com/products/communitylicense)
  (gratuita para pessoas físicas e empresas pequenas; verifique se se aplica antes de distribuir).
- Fonte Caveat: SIL Open Font License (`assets/fonts/Caveat-OFL.txt`).

## Capas das ferramentas

Cada ferramenta pode ter um pôster próprio (2:3, de preferência 720×1080):
salve como `assets/covers/<slug>.jpg` (ex.: `assets/covers/juntar-pdf.jpg`) e
recompile. O app detecta as capas sozinho; ferramentas sem capa usam a arte gerada.
Os slugs estão em `lib/core/tools.dart`.

## Ícones do app

Todos os ícones (Android, iOS, macOS, Windows, Linux, web/PWA e o logo usado
dentro do app) saem do logo oficial do site, em `../public/icons/`. Depois de
trocar o logo, rode `python3 tool/gerar_icones.py` (precisa do Pillow) e
recompile. No Linux, `linux/br.com.pdfpainel.pdfpainel.desktop` faz o ícone
aparecer no menu e na barra de tarefas (no Wayland, o ícone vem desse atalho).
