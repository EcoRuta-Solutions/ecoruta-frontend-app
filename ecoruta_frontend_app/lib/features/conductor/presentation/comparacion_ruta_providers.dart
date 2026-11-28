import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/modelos_comparacion.dart';
import '../data/repositorio_conductor.dart';

/// Vista previa de GET /rutas/comparacion-mia. Es autoDispose: se vuelve a
/// pedir cada vez que se abre la pantalla (los puntos llenos cambian).
/// Lanza `ErrorGenerarMiRuta` con los 409/422 del backend.
final comparacionMiRutaProvider =
    FutureProvider.autoDispose<ComparacionRutas>(
      (ref) => ref.watch(repositorioConductorProvider).comparacionMiRuta(),
      retry: (_, _) => null,
    );
