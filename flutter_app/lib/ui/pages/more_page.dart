import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/pix.dart';
import '../app_scope.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// "Mais": configurações e páginas institucionais (navegação do celular).
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settings = AppScope.settingsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget tile(IconData icon, String title, VoidCallback onTap, {String? subtitle, Color? color, Widget? trailing}) =>
        ListTile(
          leading: Icon(icon, color: color ?? c.muted),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          subtitle: subtitle == null ? null : Text(subtitle, style: TextStyle(color: c.subtle, fontSize: 12.5)),
          trailing: trailing ?? Icon(Icons.chevron_right, color: c.subtle),
          onTap: onTap,
        );
    Widget group(List<Widget> children) => Panel(
      padding: EdgeInsets.zero,
      child: Column(children: children),
    );

    return Constrained(
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/brand/logo.png', width: 56, height: 56),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PDFPAINEL', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    MutedText('Ferramentas de PDF rápidas e privadas.', size: 13.5),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          group([
            SwitchListTile(
              secondary: Icon(dark ? Icons.dark_mode : Icons.light_mode, color: c.muted),
              title: const Text('Tema escuro', style: TextStyle(fontWeight: FontWeight.w500)),
              value: dark,
              onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
            ),
            tile(
              Icons.dns_outlined,
              'Servidor e status',
              () => context.go('/status'),
              subtitle: settings.hasServer ? settings.serverUrl : 'Nenhum servidor configurado',
            ),
          ]),
          const SizedBox(height: 14),
          group([
            tile(Icons.lightbulb_outline, 'Como funciona', () => context.go('/como-funciona')),
            tile(Icons.privacy_tip_outlined, 'Privacidade', () => context.go('/privacidade')),
            tile(Icons.gavel_outlined, 'Termos de uso', () => context.go('/termos')),
          ]),
          const SizedBox(height: 14),
          group([
            tile(Icons.favorite, 'Apoie o projeto', () => context.go('/apoiar'), color: c.category.values.last),
            tile(
              Icons.person_outline,
              'Portfólio de ${Author.name}',
              () => openUrl(Author.portfolio),
              subtitle: Uri.parse(Author.portfolio).host,
              trailing: Icon(Icons.open_in_new, size: 18, color: c.subtle),
            ),
            tile(
              Icons.code,
              'Código-fonte',
              () => openUrl(Author.github),
              trailing: Icon(Icons.open_in_new, size: 18, color: c.subtle),
            ),
          ]),
        ],
      ),
    );
  }
}
