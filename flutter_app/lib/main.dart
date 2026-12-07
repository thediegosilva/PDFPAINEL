import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/tools.dart';
import 'services/settings.dart';
import 'ui/covers.dart';
import 'ui/splash.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap());
}

/// Mostra a abertura enquanto carrega o motor de PDF, as preferências e as
/// capas; o app é montado por trás e revelado no fim da animação.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  AppSettings? _settings;
  bool _splash = true;

  Future<void> _precacheCovers() async {
    await Covers.load();
    if (!mounted) return;
    final view = View.of(context);
    final compact = view.physicalSize.width / view.devicePixelRatio < 600;
    final jobs = <Future<void>>[];
    for (final t in tools) {
      final cover = Covers.of(t);
      if (cover == null) continue;
      // Mesmas chaves de cache usadas pelas capas na tela.
      jobs.add(precacheImage(ResizeImage(AssetImage(cover), width: 480), context));
    }
    for (final slug in const ['jpg-para-pdf', 'juntar-pdf']) {
      final cover = Covers.of(getTool(slug)!);
      if (cover == null) continue;
      jobs.add(precacheImage(compact ? ResizeImage(AssetImage(cover), width: 1080) : AssetImage(cover), context));
    }
    // Não segura a abertura por mais que alguns segundos.
    await Future.wait(jobs).timeout(const Duration(seconds: 5), onTimeout: () => const []);
  }

  @override
  Widget build(BuildContext context) => MediaQuery.fromView(
    view: View.of(context),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Roboto', color: Color(0xFFFFFFFF), decoration: TextDecoration.none),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_settings != null) PdfPainelApp(settings: _settings!) else const ColoredBox(color: Color(0xFF03050A)),
            if (_splash)
              Builder(
                builder: (context) => IntroSplash(
                  steps: [
                    LoadStep('Ligando o motor de PDF', pdfrxFlutterInitialize),
                    LoadStep('Carregando suas preferências', () async {
                      final s = await AppSettings.load();
                      if (mounted) setState(() => _settings = s);
                    }),
                    LoadStep('Preparando as capas', _precacheCovers),
                  ],
                  onFinished: () => setState(() => _splash = false),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
