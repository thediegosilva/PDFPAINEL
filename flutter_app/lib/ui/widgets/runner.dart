import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../services/file_io.dart';

class RunResult {
  const RunResult(this.files, {this.summary});
  final List<OutputFile> files;

  /// Texto exibido na tela de resultado.
  final String? summary;
}

class Progress {
  const Progress(this.value, [this.label]);

  /// 0..1, ou null para indeterminado.
  final double? value;
  final String? label;
}

/// Contexto entregue a cada execução: progresso e cancelamento.
class RunContext {
  RunContext._(this._runner, this._id);
  final RunController _runner;
  final int _id;

  bool get cancelled => _runner._runId != _id;

  void setProgress(double? value, [String? label]) {
    if (!cancelled) _runner._setProgress(Progress(value, label));
  }

  void throwIfCancelled() {
    if (cancelled) throw const CancelledError();
  }
}

/// Controla o ciclo processar → resultado/erro de uma ferramenta.
class RunController extends ChangeNotifier {
  bool busy = false;
  String? error;
  RunResult? result;
  Progress? progress;
  int _runId = 0;

  void _setProgress(Progress p) {
    progress = p;
    notifyListeners();
  }

  Future<void> run(Future<RunResult> Function(RunContext ctx) fn) async {
    final id = ++_runId;
    busy = true;
    error = null;
    progress = const Progress(null);
    notifyListeners();
    // Deixa a interface pintar o estado "processando" antes do trabalho pesado.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    try {
      final res = await fn(RunContext._(this, id));
      if (_runId == id) result = res;
    } on CancelledError {
      // cancelado: nada a mostrar
    } catch (e, st) {
      if (_runId == id) {
        debugPrint('Erro ao processar: $e\n$st');
        error = toUserMessage(e);
      }
    } finally {
      if (_runId == id) {
        busy = false;
        progress = null;
        notifyListeners();
      }
    }
  }

  void cancel() {
    _runId++;
    busy = false;
    progress = null;
    notifyListeners();
  }

  void reset() {
    cancel();
    error = null;
    result = null;
    notifyListeners();
  }

  void clearResult() {
    result = null;
    notifyListeners();
  }
}
