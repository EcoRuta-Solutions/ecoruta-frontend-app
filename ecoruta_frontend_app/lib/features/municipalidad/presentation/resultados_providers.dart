import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/modelos_resultados.dart';
import '../data/repositorio_resultados.dart';

/// Rango de días (hora de Lima, inclusivo). Sin fechas = todo el historial.
class FiltroFechasResultados {
  const FiltroFechasResultados({this.desde, this.hasta});

  final DateTime? desde;
  final DateTime? hasta;

  bool get esTodoElHistorial => desde == null && hasta == null;

  @override
  bool operator ==(Object other) =>
      other is FiltroFechasResultados &&
      other.desde == desde &&
      other.hasta == hasta;

  @override
  int get hashCode => Object.hash(desde, hasta);
}

final filtroFechasResultadosProvider =
    NotifierProvider<FiltroFechasResultadosController, FiltroFechasResultados>(
      FiltroFechasResultadosController.new,
    );

class FiltroFechasResultadosController
    extends Notifier<FiltroFechasResultados> {
  @override
  FiltroFechasResultados build() => const FiltroFechasResultados();

  void elegirRango(DateTime desde, DateTime hasta) {
    state = FiltroFechasResultados(
      desde: DateTime(desde.year, desde.month, desde.day),
      hasta: DateTime(hasta.year, hasta.month, hasta.day),
    );
  }

  void todoElHistorial() => state = const FiltroFechasResultados();
}

/// GET /informes/resultados del contenedor con sensor, con el filtro
/// vigente. Lanza `ErrorResultados`.
final resultadosProvider = FutureProvider.autoDispose<ResultadosContenedor>((
  ref,
) {
  final filtro = ref.watch(filtroFechasResultadosProvider);
  return ref
      .watch(repositorioResultadosProvider)
      .cargar(
        ref.watch(codigoContenedorResultadosProvider),
        desde: filtro.desde,
        hasta: filtro.hasta,
      );
}, retry: (_, _) => null);
