import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../layout.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/poster.dart';
import 'home_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.initialCategory});
  final CategoryId? initialCategory;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();
  late CategoryId? _cat = widget.initialCategory;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sc = sizeClassOf(context);
    final edge = edgeInset(context);
    final list = popularFirst(searchTools(_query.text, _cat));
    final heading = _query.text.isEmpty
        ? (_cat == null ? 'Todas as ferramentas' : categoryOf(_cat!).name)
        : '${list.length} ${list.length == 1 ? 'resultado' : 'resultados'}';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: edge),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 8),
        TextField(
          controller: _query,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            hintText: 'Buscar ferramenta, ex.: juntar, senha, jpg…',
            filled: true,
            fillColor: c.surface2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpar busca',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_query.clear),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(children: [
            for (final (id, name) in [(null, 'Todas'), for (final cat in categories) (cat.id, cat.name)])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(name),
                  selected: _cat == id,
                  showCheckmark: false,
                  selectedColor: c.text,
                  backgroundColor: Colors.transparent,
                  labelStyle: TextStyle(color: _cat == id ? c.bg : c.text, fontWeight: FontWeight.w600),
                  side: BorderSide(color: _cat == id ? c.text : c.borderStrong),
                  shape: const StadiumBorder(),
                  onSelected: (_) => setState(() => _cat = id),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 20),
        Text(heading, style: TextStyle(fontSize: sc == SizeClass.compact ? 17 : 21, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(children: [
              Icon(Icons.search_off, size: 48, color: c.subtle),
              const SizedBox(height: 12),
              MutedText('Nenhuma ferramenta encontrada para “${_query.text}”.'),
              TextButton(
                onPressed: () => setState(() {
                  _query.clear();
                  _cat = null;
                }),
                child: const Text('Ver todas as ferramentas'),
              ),
            ]),
          )
        else
          UnavailableBuilder(
            builder: (context, unavailable) => GridView.extent(
              maxCrossAxisExtent: sc == SizeClass.compact ? 140 : 190,
              childAspectRatio: 2 / 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              clipBehavior: Clip.none,
              children: [
                for (final t in list) ToolPoster(tool: t, landscape: false, unavailable: unavailable.contains(t.slug)),
              ],
            ),
          ),
        const SizedBox(height: 32),
      ]),
    );
  }
}
