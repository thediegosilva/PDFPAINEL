import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../layout.dart';
import '../theme.dart';
import '../tools/registry.dart';
import '../widgets/common.dart';
import '../widgets/poster.dart';

class ToolPage extends StatelessWidget {
  const ToolPage({super.key, required this.tool});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = sizeClassOf(context) == SizeClass.compact;
    final heroH = headerExtent(context) + (compact ? 150 : 210);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: heroH,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ToolArt(tool: tool, dots: true),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x73000000),
                      Color(0x00000000),
                      Color(0x8C000000),
                    ],
                    stops: [0, 0.4, 1],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: compact ? 18 : 28,
                child: Constrained(
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tool.name,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: compact ? 32 : 46,
                            fontWeight: FontWeight.w900,
                            height: 1.05,
                            letterSpacing: -0.8,
                            shadows: const [
                              Shadow(
                                color: Color(0x99000000),
                                blurRadius: 14,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        MetaLine(tool: tool, onDark: true),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Constrained(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Text(
                  tool.description,
                  style: TextStyle(
                    fontSize: compact ? 14.5 : 15.5,
                    height: 1.5,
                    color: c.text,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    tool.isLocal
                        ? Icons.lock_outline
                        : Icons.cloud_upload_outlined,
                    size: 15,
                    color: c.subtle,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      tool.isLocal ? 'Seu arquivo não sai do aparelho.' : 'Enviado ao servidor configurado e apagado logo após o processamento.',
                      style: TextStyle(fontSize: 12.5, color: c.subtle),
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 16 : 24),
              toolScreen(tool),
            ],
          ),
        ),
      ],
    );
  }
}
