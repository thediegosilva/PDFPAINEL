import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/pix.dart';
import '../../core/tools.dart';
import '../../services/api_client.dart';
import '../../services/settings.dart';
import '../app_scope.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Página de texto simples (título, introdução e seções).
class ProsePage extends StatelessWidget {
  const ProsePage({super.key, required this.title, this.lead, required this.sections});
  final String title;
  final String? lead;
  final List<(String, List<Widget>)> sections;

  @override
  Widget build(BuildContext context) => Constrained(
        maxWidth: 780,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 36),
          Text(title, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
          if (lead != null) ...[const SizedBox(height: 10), MutedText(lead!, size: 17)],
          for (final (h, body) in sections) ...[
            const SizedBox(height: 28),
            Text(h, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            ...spaced(body, 10),
          ],
        ]),
      );
}

class _P extends StatelessWidget {
  const _P(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 15.5, height: 1.6));
}

class _Bullets extends StatelessWidget {
  const _Bullets(this.items);
  final List<Widget> items;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 2, right: 8), child: Text('•', style: TextStyle(fontSize: 15.5))),
                Expanded(child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 15.5, height: 1.5), child: i)),
              ]),
            ),
        ],
      );
}

Widget _toolLink(BuildContext context, ToolDefinition t, String suffix) => Text.rich(TextSpan(children: [
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: InkWell(
          onTap: () => context.go('/${t.slug}'),
          child: Text(t.name, style: TextStyle(color: context.colors.brand, fontWeight: FontWeight.w600, fontSize: 15.5)),
        ),
      ),
      TextSpan(text: suffix),
    ]));

final _faq = [
  (
    'Meus arquivos são enviados para algum servidor?',
    'Em $localToolCount das ${tools.length} ferramentas, não: o processamento acontece inteiramente no seu dispositivo. Só Comprimir e Office para PDF enviam o arquivo ao servidor do PDFPAINEL que você configurar, que o processa numa pasta temporária e o apaga imediatamente após responder.',
  ),
  ('Preciso criar uma conta?', 'Não. Todas as ferramentas podem ser usadas sem cadastro.'),
  (
    'Existe limite de tamanho?',
    'Nas ferramentas locais, o limite é a memória do seu dispositivo (aceitamos arquivos de até 950 MB; acima de 300 MB o processamento fica mais lento). Nas ferramentas de servidor, o limite é configurado pelo administrador.',
  ),
  (
    'A assinatura do PDFPAINEL tem validade jurídica?',
    'A ferramenta Assinar PDF insere uma imagem da sua assinatura (desenhada ou digitada). Ela não é uma assinatura digital com certificado ICP-Brasil.',
  ),
  ('Funciona no celular?', 'Sim. O app roda no Android, iOS, Windows, macOS, Linux e no navegador.'),
];

class HowItWorksPage extends StatelessWidget {
  const HowItWorksPage({super.key});

  @override
  Widget build(BuildContext context) => ProsePage(
        title: 'Como funciona',
        lead: 'Transparência total sobre onde seus arquivos são processados.',
        sections: [
          (
            'Processamento no dispositivo',
            [
              const _P(
                  'Estas ferramentas usam bibliotecas de PDF integradas ao app (PDFium e Syncfusion PDF). O arquivo é lido na memória do seu dispositivo, processado e salvo onde você escolher — ele não é enviado pela rede:'),
              _Bullets([for (final t in tools.where((t) => t.isLocal)) _toolLink(context, t, ' — ${t.summary}')]),
            ]
          ),
          (
            'Processamento no servidor',
            [
              const _P(
                  'Algumas operações exigem softwares especializados que não rodam no dispositivo. Nesses casos, o arquivo é enviado ao servidor do PDFPAINEL configurado, gravado numa pasta temporária exclusiva, processado e apagado assim que a resposta é enviada — com ou sem erro:'),
              _Bullets([
                for (final t in tools.where((t) => !t.isLocal))
                  _toolLink(context, t, ' — usa ${t.capability == ServerCapability.ghostscript ? 'Ghostscript' : 'LibreOffice'}.'),
              ]),
              const _P('A disponibilidade dessas ferramentas depende do servidor configurado na página “Servidor e status”.'),
            ]
          ),
          (
            'Limites',
            [
              const _Bullets([
                Text('Ferramentas no dispositivo: até 950 MB por arquivo. Acima de 300 MB, o processamento usa bastante memória.'),
                Text('Ferramentas no servidor: limite definido pelo administrador, exibido na própria ferramenta.'),
                Text('PDFs protegidos por senha precisam ser desbloqueados antes de usar as demais ferramentas.'),
              ]),
            ]
          ),
          (
            'Perguntas frequentes',
            [
              Panel(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (q, a) in _faq)
                    ExpansionTile(
                      shape: const Border(),
                      title: Text(q, style: const TextStyle(fontWeight: FontWeight.w600)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [MutedText(a)],
                    ),
                ]),
              ),
            ]
          ),
        ],
      );
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => ProsePage(
        title: 'Política de privacidade',
        lead: 'Resumo: não queremos seus arquivos. Processamos o mínimo necessário e não guardamos nada.',
        sections: const [
          (
            'Arquivos processados no dispositivo',
            [_P('Nas ferramentas identificadas como “No dispositivo”, seus documentos nunca saem do seu aparelho. Não temos acesso ao conteúdo, ao nome ou ao tamanho desses arquivos. Isso inclui Proteger e Desbloquear: a senha também fica só no seu dispositivo.')]
          ),
          (
            'Arquivos processados no servidor',
            [
              _Bullets([
                Text('O arquivo é enviado apenas ao servidor que você configurou, por HTTPS (recomendado), e gravado numa pasta temporária exclusiva.'),
                Text('Após o processamento, a pasta é apagada imediatamente, inclusive em caso de erro.'),
                Text('O conteúdo dos arquivos não é registrado em logs.'),
              ]),
            ]
          ),
          (
            'Dados coletados',
            [
              _P('O PDFPAINEL não exige cadastro, não usa rastreamento e não inclui ferramentas de análise de terceiros. O tema (claro/escuro) e o endereço do servidor são salvos apenas no armazenamento local do app.'),
            ]
          ),
        ],
      );
}

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) => const ProsePage(
        title: 'Termos de uso',
        sections: [
          (
            'Uso permitido',
            [_P('Você pode usar o PDFPAINEL para processar documentos que lhe pertencem ou que você tem autorização para manipular. É proibido usar a ferramenta Desbloquear PDF para contornar proteções de documentos aos quais você não tem direito de acesso.')]
          ),
          (
            'Responsabilidade sobre os arquivos',
            [_P('Recomendamos manter sempre uma cópia do arquivo original. O app é fornecido “no estado em que se encontra”, sem garantia de que todo documento será processado sem perdas — por exemplo, a compressão reescreve o PDF e pode não preservar formulários interativos ou assinaturas digitais.')]
          ),
          (
            'Assinatura',
            [_P('A ferramenta Assinar PDF insere uma imagem da assinatura no documento. Ela não constitui assinatura digital certificada (ICP-Brasil) e sua validade jurídica depende do contexto e da aceitação das partes envolvidas.')]
          ),
          (
            'Limites e disponibilidade',
            [_P('Ferramentas que dependem do servidor podem ficar indisponíveis ou ter limites de tamanho e de requisições.')]
          ),
        ],
      );
}

class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Constrained(
      maxWidth: 1000,
      child: Padding(
        padding: const EdgeInsets.only(top: 36),
        child: Wrap(spacing: 40, runSpacing: 32, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.favorite, size: 40, color: c.category[CategoryId.seguranca]),
              const SizedBox(height: 12),
              const Text('Apoie o PDFPAINEL', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              const _P(
                  'O PDFPAINEL é gratuito, sem anúncios e sem cadastro. Ele é mantido por ${Author.name}. Se ele te ajudou, considere contribuir com qualquer valor — você escolhe quanto no aplicativo do seu banco.'),
              const SizedBox(height: 20),
              const Text('Como contribuir', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              const _Bullets([
                Text('No computador: abra o app do banco no celular, escolha “Pagar com Pix” e escaneie o QR Code.'),
                Text('No celular: toque em “Copiar código Pix” e cole em “Pix Copia e Cola” no app do banco.'),
              ]),
              const SizedBox(height: 12),
              const MutedText('Usar o PDFPAINEL continua sendo gratuito, com ou sem contribuição. Obrigado! 💚'),
            ]),
          ),
          SizedBox(
            width: 320,
            child: Panel(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Pix — valor livre', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(8),
                  child: Semantics(
                    label: 'QR Code Pix para contribuição ao PDFPAINEL',
                    child: QrImageView(data: Pix.payload, errorCorrectionLevel: QrErrorCorrectLevel.M, backgroundColor: Colors.white),
                  ),
                ),
                const SizedBox(height: 12),
                MutedText('Recebedor: ${Pix.name}', size: 13),
                const SizedBox(height: 4),
                SelectableText('Chave aleatória: ${Pix.key}', style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 14),
                const _CopyPixButton(),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _CopyPixButton extends StatefulWidget {
  const _CopyPixButton();
  @override
  State<_CopyPixButton> createState() => _CopyPixButtonState();
}

class _CopyPixButtonState extends State<_CopyPixButton> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: Pix.payload));
          setState(() => _copied = true);
          await Future<void>.delayed(const Duration(seconds: 2));
          if (mounted) setState(() => _copied = false);
        },
        icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
        label: Text(_copied ? 'Copiado!' : 'Copiar código Pix'),
      );
}

/// Endereço do servidor + status das ferramentas.
class StatusPage extends StatefulWidget {
  const StatusPage({super.key});
  @override
  State<StatusPage> createState() => _StatusPageState();
}

class _StatusPageState extends State<StatusPage> {
  late final _url = TextEditingController(text: AppScope.settingsOf(context).serverUrl);
  Future<Health>? _health;
  String? _checkedUrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.settingsOf(context);
    if (_checkedUrl != s.serverUrl) {
      _checkedUrl = s.serverUrl;
      _health = s.hasServer ? AppScope.apiOf(context).health(force: true) : null;
    }
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settings = AppScope.settingsOf(context);
    return Constrained(
      maxWidth: 780,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 36),
        const Text('Servidor e status', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        MutedText('$localToolCount das ${tools.length} ferramentas funcionam sem servidor. Comprimir e Office para PDF precisam de um servidor do PDFPAINEL (Docker/VPS) com Ghostscript e LibreOffice.'),
        const SizedBox(height: 20),
        Panel(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFieldBox(
              label: 'Endereço do servidor',
              controller: _url,
              placeholder: 'https://pdf.seudominio.com.br',
              hint: 'Deixe vazio para usar só as ferramentas do dispositivo.',
              keyboardType: TextInputType.url,
              onSubmitted: (v) => settings.setServerUrl(v),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              FilledButton(
                onPressed: () {
                  settings.setServerUrl(_url.text);
                  _url.text = normalizeServerUrl(_url.text);
                },
                child: const Text('Salvar'),
              ),
              if (settings.hasServer)
                OutlinedButton.icon(
                  onPressed: () => setState(() => _health = AppScope.apiOf(context).health(force: true)),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Atualizar'),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        FutureBuilder<Health>(
          future: _health,
          builder: (context, snap) {
            final waiting = _health != null && snap.connectionState != ConnectionState.done;
            final h = snap.data;
            Widget head;
            if (_health == null) {
              head = AppAlert.text('Nenhum servidor configurado. As ferramentas do dispositivo funcionam normalmente.');
            } else if (waiting) {
              head = const CenteredSpinner(label: 'Consultando o servidor…', minHeight: 80);
            } else if (snap.hasError) {
              head = AppAlert.text('Não foi possível obter o status de $_checkedUrl. As ferramentas do dispositivo continuam funcionando.',
                  tone: Tone.danger, title: 'Servidor inacessível');
            } else {
              head = AppAlert.text('Limite de upload: ${h!.maxUploadMb} MB por arquivo.', tone: Tone.success, title: 'Servidor operacional');
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              head,
              const SizedBox(height: 16),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final t in tools)
                    ListTile(
                      leading: ToolIconBox(t, size: 32),
                      title: Text(t.name),
                      onTap: () => context.go('/${t.slug}'),
                      trailing: () {
                        if (t.isLocal) return _badge('No dispositivo', c.success, c.successSoft);
                        if (h == null) return _badge(waiting ? '…' : 'Indisponível', c.warning, c.warningSoft);
                        final ok = t.capability == ServerCapability.ghostscript ? h.ghostscript : h.libreoffice;
                        return ok ? _badge('Disponível', c.info, c.infoSoft) : _badge('Indisponível', c.warning, c.warningSoft);
                      }(),
                    ),
                ]),
              ),
            ]);
          },
        ),
      ]),
    );
  }

  Widget _badge(String text, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) => Constrained(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 80),
          child: Column(children: [
            const Text('Página não encontrada', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            const MutedText('O endereço pode ter mudado. Escolha uma ferramenta na página inicial.'),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => context.go('/'), child: const Text('Ver todas as ferramentas')),
            const SizedBox(height: 8),
            TextButton(onPressed: () => openUrl(Author.github), child: const Text('Código-fonte')),
          ]),
        ),
      );
}
