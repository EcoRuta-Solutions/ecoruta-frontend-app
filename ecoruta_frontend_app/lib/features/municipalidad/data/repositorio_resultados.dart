import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../conductor/data/comparacion_ejemplo.dart';
import '../../conductor/data/modelos_comparacion.dart';
import 'modelos_resultados.dart';
import '../../../core/tiempo/hora_lima.dart';

abstract interface class RepositorioResultados {
  /// GET /informes/resultados. [desde] y [hasta] son días en hora de Lima,
  /// inclusivos; sin ellos, todo el historial. Lanza [ErrorResultados].
  Future<ResultadosContenedor> cargar(
    String codigo, {
    DateTime? desde,
    DateTime? hasta,
  });
}

/// Error de GET /informes/resultados con un mensaje en español.
class ErrorResultados implements Exception {
  const ErrorResultados(this.mensaje, {this.codigo, this.detalle});

  final String mensaje;
  final int? codigo;
  final String? detalle;

  @override
  String toString() => detalle == null ? mensaje : '$mensaje ($detalle)';
}

ErrorResultados errorResultadosDesde(DioException error, String codigoPunto) {
  final codigo = error.response?.statusCode;
  final datos = error.response?.data;
  final detalle = datos is Map && datos['detail'] is String
      ? datos['detail'] as String
      : null;
  final mensaje = switch (codigo) {
    null => 'No se pudo conectar con el servidor. Revisa tu conexión.',
    404 => '$codigoPunto no tiene un sensor real vinculado.',
    422 => 'El rango de fechas no es válido.',
    401 => 'Tu sesión venció. Inicia sesión nuevamente.',
    403 => 'Solo la municipalidad puede ver estos resultados.',
    _ => 'El servidor respondió con un error ($codigo).',
  };
  return ErrorResultados(mensaje, codigo: codigo, detalle: detalle);
}

final repositorioResultadosProvider = Provider<RepositorioResultados>(
  (ref) => AppConfig.usarDatosDeEjemplo
      ? RepositorioResultadosMock()
      : RepositorioResultadosApi(ref.read(dioProvider)),
);

/// Código del contenedor con sensor que se consulta: PROTO-UTP, o el
/// prototipo de ejemplo con USE_MOCK.
final codigoContenedorResultadosProvider = Provider<String>(
  (ref) => AppConfig.usarDatosDeEjemplo
      ? codigoContenedorConSensorEjemplo
      : codigoContenedorConSensor,
);

class RepositorioResultadosApi implements RepositorioResultados {
  RepositorioResultadosApi(this._dio);

  final Dio _dio;

  @override
  Future<ResultadosContenedor> cargar(
    String codigo, {
    DateTime? desde,
    DateTime? hasta,
  }) async {
    try {
      final respuesta = await _dio.get(
        '/informes/resultados',
        queryParameters: {
          'codigo': codigo,
          if (desde != null) 'desde': formatoDiaApi(desde),
          if (hasta != null) 'hasta': formatoDiaApi(hasta),
        },
      );
      return ResultadosContenedor.fromJson(
        respuesta.data as Map<String, dynamic>,
      );
    } on DioException catch (error) {
      throw errorResultadosDesde(error, codigo);
    }
  }
}

/// Datos de ejemplo (USE_MOCK=true) con las mismas reglas del backend:
/// - cuatro alertas en los dos días anteriores a [hoy]: dos del turno
///   mañana con espera evitada, una del turno tarde (sin horario de ruta
///   fija: esperas en null) y una cerrada porque el nivel bajó;
/// - los promedios se calculan con las alertas del rango pedido;
/// - el ahorro estimado suma las dos comparaciones de ejemplo del conductor.
class RepositorioResultadosMock implements RepositorioResultados {
  /// [hoy] es una fecha de Lima (año, mes y día); por defecto, hoy.
  RepositorioResultadosMock({DateTime? hoy, this.sinSensor = false})
    : _hoy = hoy == null ? HoraLima.hoy() : _soloDia(hoy);

  final DateTime _hoy;

  /// Simula el 404 del backend (tests).
  final bool sinSensor;

  static DateTime _soloDia(DateTime fecha) =>
      DateTime(fecha.year, fecha.month, fecha.day);

  /// Hora de Lima de la pasada de la ruta fija del turno mañana.
  static const _horaPasadaManana = 6;

  /// Lecturas por hora (≈ una cada 10,9 s).
  static const _lecturasPorHora = 330;

  static const _notasMedido = [
    'Datos de ejemplo: no vienen del contenedor real.',
    'tiempo_respuesta_min: desde que se creó la alerta hasta que el '
        'conductor marcó el punto como recolectado. Las alertas cerradas '
        'porque el nivel bajó no tienen tiempo de respuesta.',
    'nivel_al_recolectar_pct: la última lectura del sensor con hora menor o '
        'igual a la de recolección.',
    'espera_real_min: MEDIDA, igual a tiempo_respuesta_min.',
    'proxima_pasada_fija_en: según el horario de inicio del turno '
        '(zonas_ruta). Se toma una pasada diaria a la hora de inicio (hora de '
        'Lima) del tramo 1 más temprano del turno de la ruta que recolectó; '
        'el contenedor no tiene zona asignada.',
    'espera_ruta_fija_min: desde la creación de la alerta hasta '
        'proxima_pasada_fija_en.',
    'La ruta fija llegaría al punto después de su hora de inicio, así que '
        'espera_evitada_min está subestimada (a favor de la ruta fija).',
    'Sin horario para el turno (p. ej. tarde) o sin parada enlazada: las '
        'esperas quedan en null.',
  ];

  static const _notasEstimado = [
    'Datos de ejemplo: no vienen del servidor.',
    'Estimado sobre el mapa, no medido: suma de las rutas guardadas con su '
        'comparación.',
    'La ruta base de referencia no es la ruta real de la municipalidad: no '
        'tenemos esas rutas.',
  ];

  List<AlertaResultado> _alertas() {
    final ayer = _hoy.subtract(const Duration(days: 1));
    final anteayer = _hoy.subtract(const Duration(days: 2));
    DateTime en(DateTime dia, int h, int m) => HoraLima.enDia(dia, h, m);

    AlertaResultado recolectada({
      required int id,
      required DateTime creada,
      required double minutos,
      required double nivelAlCrear,
      required double nivelAlRecolectar,
      required String turno,
      DateTime? pasadaFija,
    }) {
      final resuelta = creada.add(
        Duration(seconds: (minutos * 60).round()),
      );
      final esperaFija = pasadaFija == null
          ? null
          : pasadaFija.difference(creada).inSeconds / 60;
      return AlertaResultado(
        alertaId: id,
        creadaEn: creada,
        resueltaEn: resuelta,
        motivoResolucion: 'recolectado',
        nivelAlCrearPct: nivelAlCrear,
        tiempoRespuestaMin: minutos,
        nivelAlRecolectarPct: nivelAlRecolectar,
        lecturaAlRecolectarEn: resuelta.subtract(const Duration(seconds: 6)),
        enlaceParada: 'recolectado_en',
        turnoRutaFija: turno,
        proximaPasadaFijaEn: pasadaFija,
        esperaRutaFijaMin: esperaFija,
        esperaRealMin: esperaFija == null ? null : minutos,
        esperaEvitadaMin: esperaFija == null ? null : esperaFija - minutos,
      );
    }

    return [
      // Se llenó a las 07:30, después de la pasada de las 06:00: la ruta
      // fija recién volvería al día siguiente.
      recolectada(
        id: 4,
        creada: en(ayer, 7, 30),
        minutos: 22,
        nivelAlCrear: 86,
        nivelAlRecolectar: 93,
        turno: 'manana',
        pasadaFija: en(_hoy, _horaPasadaManana, 0),
      ),
      // Turno tarde: no hay horario de ruta fija, las esperas quedan null.
      recolectada(
        id: 3,
        creada: en(ayer, 15, 5),
        minutos: 26,
        nivelAlCrear: 85,
        nivelAlRecolectar: 90,
        turno: 'tarde',
      ),
      // Cerrada porque el nivel bajó (sin recolección).
      AlertaResultado(
        alertaId: 2,
        creadaEn: en(anteayer, 10, 0),
        resueltaEn: en(anteayer, 10, 20),
        motivoResolucion: 'nivel_bajo',
        nivelAlCrearPct: 85,
      ),
      // Se llenó de madrugada, antes de la pasada de las 06:00.
      recolectada(
        id: 1,
        creada: en(anteayer, 4, 10),
        minutos: 75,
        nivelAlCrear: 88,
        nivelAlRecolectar: 88,
        turno: 'manana',
        pasadaFija: en(anteayer, _horaPasadaManana, 0),
      ),
    ];
  }

  /// [instante] cae en el rango de días de Lima.
  bool _enRango(DateTime instante, DateTime? desde, DateTime? hasta) =>
      _diaEnRango(HoraLima.dia(instante), desde, hasta);

  bool _diaEnRango(DateTime dia, DateTime? desde, DateTime? hasta) =>
      (desde == null || !dia.isBefore(_soloDia(desde))) &&
      (hasta == null || !dia.isAfter(_soloDia(hasta)));

  static double? _promedio(Iterable<double?> valores) {
    final lista = [for (final v in valores) ?v];
    if (lista.isEmpty) return null;
    return lista.reduce((a, b) => a + b) / lista.length;
  }

  @override
  Future<ResultadosContenedor> cargar(
    String codigo, {
    DateTime? desde,
    DateTime? hasta,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (sinSensor) {
      throw ErrorResultados('$codigo no tiene un sensor real vinculado.',
          codigo: 404);
    }
    if (desde != null && hasta != null && desde.isAfter(hasta)) {
      throw const ErrorResultados(
        'El rango de fechas no es válido.',
        codigo: 422,
      );
    }

    final alertas = [
      for (final alerta in _alertas())
        if (_enRango(alerta.creadaEn, desde, hasta)) alerta,
    ];
    final recolectadas = alertas
        .where((a) => a.motivo == MotivoResolucion.recolectado)
        .toList();
    final conEspera = alertas.where((a) => a.tieneEspera).toList();

    // Lecturas de cada hora de los dos días anteriores a hoy.
    final inicioLecturas = HoraLima.enDia(
      DateTime(_hoy.year, _hoy.month, _hoy.day - 2),
      0,
    );
    final horas = [
      for (var i = 0; i < 48; i++) inicioLecturas.add(Duration(hours: i)),
    ].where((h) => _enRango(h, desde, hasta)).toList();
    final lecturas = [
      for (final hora in horas)
        LecturasHora(hora: hora, lecturas: _lecturasPorHora),
    ];
    final intervalo = lecturas.isEmpty ? null : 10.9;

    final rutas = [
      (
        dia: _hoy.subtract(const Duration(days: 2)),
        comparacion: comparacionEjemplo(EscenarioComparacionEjemplo.sinAhorro),
      ),
      (
        dia: _hoy.subtract(const Duration(days: 1)),
        comparacion: comparacionEjemplo(EscenarioComparacionEjemplo.conAhorro),
      ),
    ].where((r) => _diaEnRango(r.dia, desde, hasta)).toList();
    final base = rutas.fold(
      0.0,
      (suma, r) => suma + r.comparacion.rutaFija.distanciaKm,
    );
    final optimizada = rutas.fold(
      0.0,
      (suma, r) => suma + r.comparacion.rutaOptimizada.distanciaKm,
    );
    final ahorroMin = rutas.fold(
      0.0,
      (suma, r) => suma + r.comparacion.ahorro.minutos,
    );

    return ResultadosContenedor(
      codigo: codigo,
      nodoCodigo: 'EJEMPLO-NODO',
      desde: desde,
      hasta: hasta,
      medido: MedidoResultados(
        alertas: alertas,
        funcionamiento: FuncionamientoSensor(
          lecturasTotal: lecturas.fold(0, (suma, l) => suma + l.lecturas),
          primeraLectura: lecturas.firstOrNull?.hora,
          ultimaLectura: lecturas.lastOrNull?.hora.add(
            const Duration(minutes: 59, seconds: 55),
          ),
          intervaloPromedioS: intervalo,
          lecturasPorHora: lecturas,
        ),
        promedios: PromediosMedidos(
          alertas: alertas.length,
          recolectadas: recolectadas.length,
          resueltasPorNivelBajo: alertas
              .where((a) => a.motivo == MotivoResolucion.nivelBajo)
              .length,
          activas: alertas
              .where((a) => a.motivo == MotivoResolucion.activa)
              .length,
          tiempoRespuestaMin: _promedio(
            recolectadas.map((a) => a.tiempoRespuestaMin),
          ),
          nivelAlRecolectarPct: _promedio(
            recolectadas.map((a) => a.nivelAlRecolectarPct),
          ),
          intervaloPromedioS: intervalo,
          alertasConEsperaEvitada: conEspera.length,
          esperaRutaFijaMin: _promedio(
            conEspera.map((a) => a.esperaRutaFijaMin),
          ),
          esperaRealMin: _promedio(conEspera.map((a) => a.esperaRealMin)),
          esperaEvitadaMin: _promedio(
            conEspera.map((a) => a.esperaEvitadaMin),
          ),
        ),
        notas: _notasMedido,
      ),
      ahorroRutas: AhorroRutas(
        rutas: rutas.length,
        distanciaBaseKm: base,
        distanciaOptimizadaKm: optimizada,
        ahorroKm: base - optimizada,
        ahorroMin: ahorroMin,
        ahorroPct: base <= 0 ? null : (base - optimizada) / base * 100,
        notas: _notasEstimado,
      ),
    );
  }
}
