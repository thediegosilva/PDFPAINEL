/// Registro central das ferramentas do PDFPAINEL.
///
/// Única fonte de verdade para navegação, cards da home, rotas e testes.
/// Espelha `src/lib/tools.ts` do site; diferenças do app estão comentadas.
library;

import 'format.dart';

enum CategoryId { organizar, otimizar, converter, editar, seguranca, leitura }

/// - [local]: processamento 100% no dispositivo (o arquivo não sai dele).
/// - [servidor]: o arquivo é enviado ao servidor do PDFPAINEL, processado e descartado.
enum ProcessingMode { local, servidor }

/// Binário de servidor exigido por ferramentas [ProcessingMode.servidor].
enum ServerCapability { ghostscript, libreoffice }

enum AcceptKind { pdf, image, office }

const acceptExtensions = <AcceptKind, List<String>>{
  AcceptKind.pdf: ['pdf'],
  AcceptKind.image: ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'],
  AcceptKind.office: ['doc', 'docx', 'odt', 'rtf', 'xls', 'xlsx', 'ods', 'ppt', 'pptx', 'odp'],
};

const acceptLabel = <AcceptKind, String>{
  AcceptKind.pdf: 'PDF',
  AcceptKind.image: 'JPG, PNG, WEBP, GIF ou BMP',
  AcceptKind.office: 'DOC, DOCX, ODT, RTF, XLS, XLSX, ODS, PPT, PPTX ou ODP',
};

class Category {
  const Category(this.id, this.name, this.description);
  final CategoryId id;
  final String name;
  final String description;
}

const categories = <Category>[
  Category(CategoryId.organizar, 'Organizar', 'Junte, divida, reordene e selecione páginas.'),
  Category(CategoryId.otimizar, 'Otimizar', 'Reduza o tamanho dos seus documentos.'),
  Category(CategoryId.converter, 'Converter', 'Transforme imagens, documentos e PDFs.'),
  Category(CategoryId.editar, 'Editar', 'Gire, numere, carimbe e ajuste propriedades.'),
  Category(CategoryId.seguranca, 'Segurança', 'Assine, proteja e desbloqueie PDFs.'),
  Category(CategoryId.leitura, 'Leitura', 'Leia PDFs e códigos QR.'),
];

Category categoryOf(CategoryId id) => categories.firstWhere((c) => c.id == id);

class ToolDefinition {
  const ToolDefinition({
    required this.slug,
    required this.name,
    required this.summary,
    required this.description,
    required this.category,
    required this.icon,
    required this.mode,
    this.capability,
    required this.actionLabel,
    required this.accept,
    required this.multiple,
    required this.keywords,
  });

  final String slug;
  final String name;

  /// Frase curta usada nos cards.
  final String summary;

  /// Descrição mais completa exibida no topo da página da ferramenta.
  final String description;
  final CategoryId category;

  /// Nome do ícone (mesmos nomes do lucide no site).
  final String icon;
  final ProcessingMode mode;
  final ServerCapability? capability;

  /// Rótulo do botão de ação principal.
  final String actionLabel;
  final AcceptKind accept;
  final bool multiple;
  final List<String> keywords;

  bool get isLocal => mode == ProcessingMode.local;
}

const tools = <ToolDefinition>[
  ToolDefinition(
    slug: 'juntar-pdf',
    name: 'Juntar PDF',
    summary: 'Combine vários PDFs em um único arquivo, na ordem que você escolher.',
    description: 'Combine dois ou mais PDFs em um único documento. Arraste os arquivos para definir a ordem final.',
    category: CategoryId.organizar,
    icon: 'combine',
    mode: ProcessingMode.local,
    actionLabel: 'Juntar PDFs',
    accept: AcceptKind.pdf,
    multiple: true,
    keywords: ['merge', 'combinar', 'unir', 'mesclar'],
  ),
  ToolDefinition(
    slug: 'dividir-pdf',
    name: 'Dividir PDF',
    summary: 'Separe um PDF por intervalos de páginas ou em arquivos individuais.',
    description:
        'Divida um PDF em vários arquivos: por intervalos personalizados, a cada N páginas ou uma página por arquivo.',
    category: CategoryId.organizar,
    icon: 'scissors',
    mode: ProcessingMode.local,
    actionLabel: 'Dividir PDF',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['split', 'separar', 'cortar'],
  ),
  ToolDefinition(
    slug: 'remover-paginas',
    name: 'Remover páginas',
    summary: 'Exclua as páginas que você não precisa de um PDF.',
    description: 'Selecione as páginas que deseja excluir tocando nas miniaturas ou informando um intervalo.',
    category: CategoryId.organizar,
    icon: 'file-minus',
    mode: ProcessingMode.local,
    actionLabel: 'Remover páginas',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['delete', 'excluir', 'apagar', 'deletar'],
  ),
  ToolDefinition(
    slug: 'extrair-paginas',
    name: 'Extrair páginas',
    summary: 'Crie um novo PDF apenas com as páginas selecionadas.',
    description: 'Escolha as páginas que deseja manter e gere um novo PDF somente com elas.',
    category: CategoryId.organizar,
    icon: 'file-output',
    mode: ProcessingMode.local,
    actionLabel: 'Extrair páginas',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['extract', 'selecionar', 'copiar páginas'],
  ),
  ToolDefinition(
    slug: 'organizar-pdf',
    name: 'Organizar PDF',
    summary: 'Reordene, gire e exclua páginas visualmente.',
    description: 'Arraste as miniaturas para reordenar, gire páginas individualmente e remova as que não quiser.',
    category: CategoryId.organizar,
    icon: 'layout-grid',
    mode: ProcessingMode.local,
    actionLabel: 'Aplicar alterações',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['organize', 'reordenar', 'ordenar', 'mover páginas'],
  ),
  ToolDefinition(
    slug: 'comprimir-pdf',
    name: 'Comprimir PDF',
    summary: 'Reduza o tamanho do arquivo mantendo a melhor qualidade possível.',
    description:
        'Diminua o tamanho do PDF otimizando imagens e estruturas internas. Escolha o equilíbrio entre tamanho e qualidade.',
    category: CategoryId.otimizar,
    icon: 'minimize-2',
    mode: ProcessingMode.servidor,
    capability: ServerCapability.ghostscript,
    actionLabel: 'Comprimir PDF',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['compress', 'reduzir', 'diminuir', 'otimizar', 'tamanho'],
  ),
  ToolDefinition(
    slug: 'jpg-para-pdf',
    name: 'Imagem para PDF',
    summary: 'Converta JPG, PNG e outras imagens em um PDF.',
    description: 'Transforme fotos e imagens em um documento PDF. Defina tamanho de página, orientação e margens.',
    category: CategoryId.converter,
    icon: 'image',
    mode: ProcessingMode.local,
    actionLabel: 'Converter para PDF',
    accept: AcceptKind.image,
    multiple: true,
    keywords: ['jpg', 'jpeg', 'png', 'imagem', 'foto', 'converter'],
  ),
  ToolDefinition(
    slug: 'pdf-para-jpg',
    name: 'PDF para imagem',
    summary: 'Converta cada página do PDF em uma imagem JPG ou PNG.',
    description: 'Gere uma imagem de alta qualidade para cada página do PDF, em JPG ou PNG.',
    category: CategoryId.converter,
    icon: 'file-image',
    mode: ProcessingMode.local,
    actionLabel: 'Converter em imagens',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['jpg', 'png', 'imagem', 'converter', 'exportar'],
  ),
  ToolDefinition(
    slug: 'pdf-para-texto',
    name: 'PDF para texto',
    summary: 'Extraia o texto de um PDF para um arquivo .txt.',
    description:
        'Extraia todo o texto selecionável de um PDF. PDFs escaneados (somente imagem) não possuem texto extraível.',
    category: CategoryId.converter,
    icon: 'file-text',
    mode: ProcessingMode.local,
    actionLabel: 'Extrair texto',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['txt', 'texto', 'extrair', 'copiar'],
  ),
  ToolDefinition(
    slug: 'office-para-pdf',
    name: 'Office para PDF',
    summary: 'Converta documentos Word, Excel e PowerPoint em PDF.',
    description:
        'Converta documentos do Word, planilhas do Excel e apresentações do PowerPoint (ou equivalentes do LibreOffice) em PDF.',
    category: CategoryId.converter,
    icon: 'file-input',
    mode: ProcessingMode.servidor,
    capability: ServerCapability.libreoffice,
    actionLabel: 'Converter para PDF',
    accept: AcceptKind.office,
    multiple: false,
    keywords: ['word', 'excel', 'powerpoint', 'docx', 'xlsx', 'pptx', 'converter'],
  ),
  ToolDefinition(
    slug: 'girar-pdf',
    name: 'Girar PDF',
    summary: 'Gire todas ou apenas algumas páginas do seu PDF.',
    description: 'Gire páginas em 90°, 180° ou 270°. Aplique a todas as páginas ou somente às selecionadas.',
    category: CategoryId.editar,
    icon: 'rotate-cw',
    mode: ProcessingMode.local,
    actionLabel: 'Girar PDF',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['rotate', 'rotacionar', 'virar'],
  ),
  ToolDefinition(
    slug: 'numeros-de-pagina',
    name: 'Números de página',
    summary: 'Adicione numeração às páginas com posição e formato personalizados.',
    description: 'Insira números de página escolhendo posição, formato, tamanho e número inicial.',
    category: CategoryId.editar,
    icon: 'hash',
    mode: ProcessingMode.local,
    actionLabel: 'Adicionar números',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['numerar', 'paginação', 'page numbers'],
  ),
  ToolDefinition(
    slug: 'marca-dagua',
    name: "Marca d'água",
    summary: 'Carimbe um texto sobre as páginas do PDF.',
    description: "Adicione uma marca d'água de texto com cor, opacidade, tamanho e ângulo personalizados.",
    category: CategoryId.editar,
    icon: 'stamp',
    mode: ProcessingMode.local,
    actionLabel: "Aplicar marca d'água",
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['watermark', 'carimbo', 'confidencial'],
  ),
  ToolDefinition(
    slug: 'editar-metadados',
    name: 'Editar metadados',
    summary: 'Edite os dados do PDF ou remova os de fotos (GPS, aparelho, data).',
    description:
        'No PDF, edite título, autor, assunto, palavras-chave e aplicativo criador. Nas fotos e imagens, veja o que '
        'elas revelam (localização GPS, aparelho, data, autor) e baixe cópias limpas, sem perder qualidade.',
    category: CategoryId.editar,
    icon: 'tags',
    mode: ProcessingMode.local,
    actionLabel: 'Salvar metadados',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['metadata', 'propriedades', 'título', 'autor', 'exif', 'gps', 'localização', 'foto', 'imagem', 'privacidade'],
  ),
  ToolDefinition(
    slug: 'assinar-pdf',
    name: 'Assinar PDF',
    summary: 'Desenhe ou digite sua assinatura e posicione-a no documento.',
    description:
        'Crie uma assinatura desenhada ou digitada e posicione-a em qualquer página. Esta é uma assinatura visual (imagem), não uma assinatura digital com certificado.',
    category: CategoryId.seguranca,
    icon: 'signature',
    mode: ProcessingMode.local,
    actionLabel: 'Assinar PDF',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['sign', 'assinatura', 'rubrica'],
  ),
  // No app, Proteger e Desbloquear rodam no dispositivo (Syncfusion/PDFium),
  // com AES-256 — no site elas dependem do Ghostscript no servidor.
  ToolDefinition(
    slug: 'proteger-pdf',
    name: 'Proteger PDF',
    summary: 'Adicione uma senha para abrir o PDF.',
    description: 'Criptografe o PDF com senha. Quem abrir o arquivo precisará informar a senha definida por você.',
    category: CategoryId.seguranca,
    icon: 'lock',
    mode: ProcessingMode.local,
    actionLabel: 'Proteger PDF',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['senha', 'password', 'criptografar', 'encrypt'],
  ),
  ToolDefinition(
    slug: 'desbloquear-pdf',
    name: 'Desbloquear PDF',
    summary: 'Remova a senha de um PDF que você tem permissão para abrir.',
    description:
        'Remova a proteção por senha de um PDF informando a senha atual. Use apenas em documentos que você tem direito de acessar.',
    category: CategoryId.seguranca,
    icon: 'lock-open',
    mode: ProcessingMode.local,
    actionLabel: 'Desbloquear PDF',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['unlock', 'remover senha', 'decrypt'],
  ),
  // Exclusivas do app (não existem no site).
  ToolDefinition(
    slug: 'ler-pdf',
    name: 'Ler PDF',
    summary: 'Abra e leia um PDF com zoom, busca no texto e navegação por páginas.',
    description:
        'Leitor de PDF: role as páginas, amplie com gesto de pinça ou pelos botões, busque palavras no texto e vá direto para qualquer página. Nada é alterado no arquivo.',
    category: CategoryId.leitura,
    icon: 'book-open',
    mode: ProcessingMode.local,
    actionLabel: 'Abrir leitor',
    accept: AcceptKind.pdf,
    multiple: false,
    keywords: ['ler', 'leitor', 'visualizar', 'abrir', 'ver', 'reader', 'viewer'],
  ),
  ToolDefinition(
    slug: 'ler-qr-code',
    name: 'Ler QR Code',
    summary: 'Aponte a câmera ou escolha uma foto para ler um QR Code.',
    description:
        'Leia QR Codes com a câmera ou a partir de uma foto/print. Se for um link, abra com um toque; se for texto, Pix ou Wi-Fi, copie o conteúdo.',
    category: CategoryId.leitura,
    icon: 'scan-qr',
    mode: ProcessingMode.local,
    actionLabel: 'Ler QR Code',
    accept: AcceptKind.image,
    multiple: false,
    keywords: ['qr', 'qrcode', 'código', 'camera', 'câmera', 'escanear', 'scanner', 'link', 'pix'],
  ),
];

/// Ferramentas mais usadas: aparecem primeiro na home e nos atalhos.
const popularSlugs = ['pdf-para-jpg', 'jpg-para-pdf'];

List<ToolDefinition> popularFirst(List<ToolDefinition> list) {
  int rank(ToolDefinition t) {
    final i = popularSlugs.indexOf(t.slug);
    return i == -1 ? popularSlugs.length : i;
  }

  final indexed = list.asMap().entries.toList()
    ..sort((a, b) {
      final r = rank(a.value).compareTo(rank(b.value));
      return r != 0 ? r : a.key.compareTo(b.key);
    });
  return [for (final e in indexed) e.value];
}

ToolDefinition? getTool(String slug) {
  for (final t in tools) {
    if (t.slug == slug) return t;
  }
  return null;
}

List<ToolDefinition> searchTools(String query, [CategoryId? category]) {
  final q = normalizeSearch(query);
  return tools.where((t) {
    if (category != null && t.category != category) return false;
    if (q.isEmpty) return true;
    final hay = normalizeSearch([t.name, t.summary, ...t.keywords].join(' '));
    return q.split(RegExp(r'\s+')).every(hay.contains);
  }).toList();
}

int get localToolCount => tools.where((t) => t.isLocal).length;
