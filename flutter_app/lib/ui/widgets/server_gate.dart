import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../../services/api_client.dart';
import '../app_scope.dart';
import '../theme.dart';
import 'common.dart';

/// Só exibe a ferramenta se o servidor configurado tiver o software necessário.
class ServerGate extends StatefulWidget {
  const ServerGate({super.key, required this.tool, required this.builder});

  final ToolDefinition tool;
  final Widget Function(BuildContext context, Health health) builder;

  @override
  State<ServerGate> createState() => _ServerGateState();
}

class _ServerGateState extends State<ServerGate> {
  Future<Health>? _health;
  String? _url;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = AppScope.settingsOf(context);
    if (_url != settings.serverUrl) {
      _url = settings.serverUrl;
      _health = settings.hasServer ? AppScope.apiOf(context).health() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tool = widget.tool;
    if (_health == null) {
      return _Unavailable(
        title: 'Esta ferramenta precisa de um servidor',
        text:
            '${tool.name} usa ${tool.capability == ServerCapability.libreoffice ? 'o LibreOffice' : 'o Ghostscript'}, que roda no servidor do PDFPAINEL. Configure o endereço do seu servidor para usá-la. As demais ferramentas funcionam sem servidor.',
      );
    }
    return FutureBuilder<Health>(
      future: _health,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const CenteredSpinner(label: 'Verificando disponibilidade do servidor…', minHeight: 280);
        }
        if (snap.hasError) {
          return AppAlert(
            tone: Tone.danger,
            title: 'Não foi possível contatar o servidor',
            action: OutlinedButton(
              onPressed: () => setState(() => _health = AppScope.apiOf(context).health(force: true)),
              child: const Text('Tentar novamente'),
            ),
            child: Text('Esta ferramenta precisa do servidor do PDFPAINEL ($_url). Verifique sua conexão ou o endereço configurado.'),
          );
        }
        final h = snap.data!;
        final ok = switch (tool.capability) {
          ServerCapability.ghostscript => h.ghostscript,
          ServerCapability.libreoffice => h.libreoffice,
          null => true,
        };
        if (!ok) {
          return _Unavailable(
            title: 'Ferramenta indisponível neste servidor',
            text:
                '${tool.name} depende do ${tool.capability == ServerCapability.libreoffice ? 'LibreOffice' : 'Ghostscript'}, que não está instalado no servidor configurado.',
          );
        }
        return DefaultTextStyle.merge(style: TextStyle(color: c.text), child: widget.builder(context, h));
      },
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.title, required this.text});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: c.warningSoft, borderRadius: BorderRadius.circular(16)),
            child: Icon(Icons.cloud_off_outlined, color: c.warning, size: 28),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: MutedText(text, align: TextAlign.center)),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => context.go('/status'),
            icon: const Icon(Icons.settings_outlined, size: 18),
            label: const Text('Configurar servidor'),
          ),
        ],
      ),
    );
  }
}
