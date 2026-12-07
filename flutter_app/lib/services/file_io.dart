import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../core/tools.dart';

/// Arquivo escolhido pelo usuário, já lido na memória.
class InputFile {
  InputFile(this.name, this.bytes) : id = '${_seq++}';

  static int _seq = 0;

  final String id;
  final String name;
  final Uint8List bytes;

  int get size => bytes.length;
}

/// Arquivo gerado por uma ferramenta, pronto para salvar.
class OutputFile {
  const OutputFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;

  int get size => bytes.length;
}

/// Abre o seletor de arquivos do sistema. Devolve os arquivos (ainda não lidos).
Future<List<XFile>> pickFiles(AcceptKind accept, {required bool multiple}) async {
  final exts = acceptExtensions[accept]!;
  final files = multiple
      ? await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: exts)
      : [?await FilePicker.pickFile(type: FileType.custom, allowedExtensions: exts)];
  return [for (final f in files) f.xFile];
}

Future<InputFile> readInput(XFile f) async => InputFile(f.name, await f.readAsBytes());

String mimeFor(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'zip' => 'application/zip',
    'txt' => 'text/plain',
    _ => 'application/octet-stream',
  };
}

/// Salva um arquivo: no web, baixa; no desktop e no celular, abre o diálogo "Salvar como".
/// Retorna false se o usuário cancelou.
Future<bool> saveOutput(OutputFile file) async {
  final ext = file.name.contains('.') ? file.name.split('.').last : null;
  final uri = await FilePicker.saveFile(
    fileName: file.name,
    bytes: file.bytes,
    mimeType: mimeFor(file.name),
    dialogTitle: 'Salvar ${file.name}',
    allowedExtensions: ext == null || kIsWeb ? null : [ext],
  );
  return uri != null;
}

/// Garante nomes únicos dentro de um ZIP.
List<String> uniqueNames(List<OutputFile> files) {
  final used = <String, int>{};
  return [
    for (final f in files)
      () {
        final n = used[f.name] ?? 0;
        used[f.name] = n + 1;
        if (n == 0) return f.name;
        final dot = f.name.lastIndexOf('.');
        return dot > 0 ? '${f.name.substring(0, dot)} (${n + 1})${f.name.substring(dot)}' : '${f.name} (${n + 1})';
      }(),
  ];
}

Uint8List _zip(List<OutputFile> files) {
  final names = uniqueNames(files);
  final archive = Archive();
  for (var i = 0; i < files.length; i++) {
    // PDF, JPG e PNG já são comprimidos; texto se beneficia de deflate.
    final file = ArchiveFile.bytes(names[i], files[i].bytes)
      ..compression = names[i].toLowerCase().endsWith('.txt') ? CompressionType.deflate : CompressionType.none;
    archive.add(file);
  }
  return ZipEncoder().encodeBytes(archive);
}

Future<Uint8List> zipFiles(List<OutputFile> files) => compute(_zip, files);
