/// Comparación ESTIMADA entre la ruta base de referencia y la ruta
/// optimizada (`ComparacionRutasOut` de GET /rutas/comparacion-mia y del
/// campo `comparacion` de POST /rutas/generar-mia).
///
/// La "ruta fija" es una ruta base de referencia que calcula el backend
/// (vecino más cercano desde el mismo inicio, con los mismos puntos): no es
/// la ruta real de la municipalidad.
library;

import '../../../core/tiempo/hora_lima.dart';

/// Código del único contenedor con sensor real.
const codigoContenedorConSensor = 'PROTO-UTP';

/// Código del contenedor con sensor en los datos de ejemplo (USE_MOCK).
const codigoContenedorConSensorEjemplo = 'EJEMPLO-PROTO';

/// El punto es el contenedor con sensor (real o de ejemplo).
bool esContenedorConSensor(String codigo) =>
    codigo == codigoContenedorConSensor ||
    codigo == codigoContenedorConSensorEjemplo;

double _decimal(Object? valor) => (valor as num?)?.toDouble() ?? 0;

DateTime? _fecha(Object? valor) => HoraLima.parse(valor);

List<String> _textos(Object? valor) => [
  for (final item in (valor as List? ?? const []))
    if (item is String) item,
];

/// Parada de un recorrido (`ParadaComparacionOut`). `nombre` es la
/// dirección del punto.
class ParadaComparacion {
  const ParadaComparacion({
    required this.orden,
    required this.codigo,
    required this.nombre,
    required this.lat,
    required this.lon,
  });

  final int orden;
  final String codigo;
  final String nombre;
  final double lat;
  final double lon;

  bool get esConSensor => esContenedorConSensor(codigo);

  factory ParadaComparacion.fromJson(Map<String, dynamic> j) =>
      ParadaComparacion(
        orden: (j['orden'] as num).toInt(),
        codigo: (j['codigo'] as String?) ?? '',
        nombre: (j['nombre'] as String?) ?? '',
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
      );
}

/// Un recorrido (`RecorridoComparacionOut`), con paradas ordenadas.
class RecorridoComparacion {
  const RecorridoComparacion({
    required this.descripcion,
    required this.paradas,
    required this.distanciaKm,
    required this.duracionMin,
  });

  final String descripcion;
  final List<ParadaComparacion> paradas;
  final double distanciaKm;
  final double duracionMin;

  factory RecorridoComparacion.fromJson(Map<String, dynamic> j) =>
      RecorridoComparacion(
        descripcion: (j['descripcion'] as String?) ?? '',
        paradas: [
          for (final item in (j['paradas'] as List? ?? const []))
            if (item is Map<String, dynamic>) ParadaComparacion.fromJson(item),
        ]..sort((a, b) => a.orden.compareTo(b.orden)),
        distanciaKm: _decimal(j['distancia_km']),
        duracionMin: _decimal(j['duracion_min']),
      );
}

/// Ahorro estimado (`AhorroEstimadoOut`). Puede ser 0 o negativo: se
/// muestra tal cual. `porcentaje` es null si la ruta base mide 0 km.
class AhorroEstimado {
  const AhorroEstimado({
    required this.km,
    required this.minutos,
    this.porcentaje,
  });

  final double km;
  final double minutos;
  final double? porcentaje;

  /// Sin diferencia (con el redondeo del backend: 3 decimales en km).
  bool get esCero => km.abs() < 0.0005 && minutos.abs() < 0.05;

  factory AhorroEstimado.fromJson(Map<String, dynamic> j) => AhorroEstimado(
    km: _decimal(j['km']),
    minutos: _decimal(j['minutos']),
    porcentaje: (j['porcentaje'] as num?)?.toDouble(),
  );
}

/// Punto de inicio común a las dos rutas (`InicioComparacionOut`).
class InicioComparacion {
  const InicioComparacion({required this.codigo, required this.criterio});

  final String codigo;
  final String criterio;

  factory InicioComparacion.fromJson(Map<String, dynamic> j) =>
      InicioComparacion(
        codigo: (j['codigo'] as String?) ?? '',
        criterio: (j['criterio'] as String?) ?? '',
      );
}

/// Espera de un punto con alerta de sensor activa (`EsperaPuntoOut`).
class EsperaPunto {
  const EsperaPunto({
    required this.codigo,
    required this.alertaCreadaEn,
    required this.esperaHastaAhoraMin,
    this.proximaPasadaFijaEn,
    this.esperaRutaFijaMin,
  });

  final String codigo;

  /// Cuándo se creó la alerta de lleno (hora local). MEDIDO por el sensor.
  final DateTime alertaCreadaEn;

  /// SUPUESTO: próxima pasada de la ruta fija según el horario del turno;
  /// null si el turno no tiene horario.
  final DateTime? proximaPasadaFijaEn;

  /// Desde la alerta hasta la pasada fija (SUPUESTO); null sin horario.
  final double? esperaRutaFijaMin;

  /// Desde la alerta hasta el momento de la consulta.
  final double esperaHastaAhoraMin;

  bool get esConSensor => esContenedorConSensor(codigo);

  factory EsperaPunto.fromJson(Map<String, dynamic> j) => EsperaPunto(
    codigo: (j['codigo'] as String?) ?? '',
    alertaCreadaEn:
        _fecha(j['alerta_creada_en']) ??
        DateTime.fromMillisecondsSinceEpoch(0),
    proximaPasadaFijaEn: _fecha(j['proxima_pasada_fija_en']),
    esperaRutaFijaMin: (j['espera_ruta_fija_min'] as num?)?.toDouble(),
    esperaHastaAhoraMin: _decimal(j['espera_hasta_ahora_min']),
  );
}

/// Bloque `espera` de GET /rutas/comparacion-mia (`EsperaComparacionOut`):
/// cuánto esperarían los puntos con alerta de sensor activa a la ruta fija.
/// Es un SUPUESTO (horario del turno). Null si no hay alertas activas.
class EsperaComparacion {
  const EsperaComparacion({
    required this.turno,
    required this.calculadoEn,
    required this.puntos,
    this.tipo = 'supuesto',
    this.horaInicioRutaFija,
    this.notas = const [],
  });

  final String tipo;

  /// Turno del camión del conductor (`manana`, `tarde`…).
  final String turno;

  /// `HH:MM` (hora de Lima) de la ruta fija; null sin horario.
  final String? horaInicioRutaFija;

  /// Momento del cálculo (hora local).
  final DateTime calculadoEn;
  final List<EsperaPunto> puntos;
  final List<String> notas;

  /// El punto que se destaca: el contenedor con sensor si está, si no el
  /// primero (el backend los ordena por creación de la alerta).
  EsperaPunto? get principal =>
      puntos.where((p) => p.esConSensor).firstOrNull ?? puntos.firstOrNull;

  factory EsperaComparacion.fromJson(Map<String, dynamic> j) =>
      EsperaComparacion(
        tipo: (j['tipo'] as String?) ?? 'supuesto',
        turno: (j['turno'] as String?) ?? '',
        horaInicioRutaFija: j['hora_inicio_ruta_fija'] as String?,
        calculadoEn:
            _fecha(j['calculado_en']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        puntos: [
          for (final item in (j['puntos'] as List? ?? const []))
            if (item is Map<String, dynamic>) EsperaPunto.fromJson(item),
        ],
        notas: _textos(j['notas']),
      );
}

/// `ComparacionRutasOut`.
class ComparacionRutas {
  const ComparacionRutas({
    required this.metodoDistancia,
    required this.nroPuntos,
    required this.inicio,
    required this.rutaFija,
    required this.rutaOptimizada,
    required this.ahorro,
    this.tipo = 'estimado',
    this.parametros = const {},
    this.notas = const [],
    this.espera,
  });

  final String tipo;
  final String metodoDistancia;
  final int nroPuntos;
  final InicioComparacion inicio;
  final RecorridoComparacion rutaFija;
  final RecorridoComparacion rutaOptimizada;
  final AhorroEstimado ahorro;

  /// Parámetros de generación, sin interpretar.
  final Map<String, dynamic> parametros;
  final List<String> notas;

  /// Solo en GET /rutas/comparacion-mia, y null si no hay alertas de
  /// sensor activas entre los puntos.
  final EsperaComparacion? espera;

  /// Alguna parada es el contenedor con sensor.
  bool get incluyeContenedorConSensor =>
      rutaOptimizada.paradas.any((p) => p.esConSensor);

  factory ComparacionRutas.fromJson(Map<String, dynamic> j) {
    final parametros = j['parametros'];
    return ComparacionRutas(
      tipo: (j['tipo'] as String?) ?? 'estimado',
      metodoDistancia: (j['metodo_distancia'] as String?) ?? '',
      nroPuntos: (j['nro_puntos'] as num?)?.toInt() ?? 0,
      inicio: InicioComparacion.fromJson(
        (j['inicio'] as Map<String, dynamic>?) ?? const {},
      ),
      rutaFija: RecorridoComparacion.fromJson(
        j['ruta_fija'] as Map<String, dynamic>,
      ),
      rutaOptimizada: RecorridoComparacion.fromJson(
        j['ruta_optimizada'] as Map<String, dynamic>,
      ),
      ahorro: AhorroEstimado.fromJson(
        (j['ahorro'] as Map<String, dynamic>?) ?? const {},
      ),
      parametros: parametros is Map<String, dynamic> ? parametros : const {},
      notas: _textos(j['notas']),
      espera: j['espera'] is Map<String, dynamic>
          ? EsperaComparacion.fromJson(j['espera'] as Map<String, dynamic>)
          : null,
    );
  }
}

/// Espera para leer de corrido: `10.4` → `10 min`, `440` → `7 h 20 min`,
/// `120` → `2 h`.
String formatoEspera(double minutos) {
  final total = minutos.round().abs();
  if (total < 60) return '$total min';
  final h = total ~/ 60;
  final m = total % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// `mañana a las 05:30`, `hoy a las 05:30` o `el 30/11 a las 05:30`,
/// en hora de Lima, según el día de [fecha] respecto de [referencia].
String formatoCuando(DateTime fecha, DateTime referencia) =>
    HoraLima.cuando(fecha, referencia);

/// `4.685` → `4,7 km`.
String formatoKm(double km) => '${_coma(km.toStringAsFixed(1))} km';

/// `34.1` → `34 min`; desde 60, `1 h 05 min`.
String formatoMinutos(double minutos) {
  final total = minutos.round();
  if (total.abs() < 60) return '$total min';
  final signo = total < 0 ? '-' : '';
  final h = total.abs() ~/ 60;
  final m = total.abs() % 60;
  return '$signo$h h ${m.toString().padLeft(2, '0')} min';
}

/// Porcentaje con un decimal, o "—" si es null.
String formatoPorcentaje(double? valor) =>
    valor == null ? '—' : '${_coma(valor.toStringAsFixed(1))} %';

/// `2.574` → `2,6` (coma decimal).
String formatoDecimal(double valor, [int decimales = 1]) =>
    _coma(valor.toStringAsFixed(decimales));

String _coma(String texto) => texto.replaceAll('.', ',');

/// Nombre legible de `metodo_distancia`.
String etiquetaMetodoDistancia(String metodo) => switch (metodo) {
  'osrm' => 'Distancias por calles reales (OSRM)',
  'osrm_parcial' => 'Distancias por calles reales en parte (OSRM parcial)',
  'haversine_aprox' => 'Distancias aproximadas en línea recta corregida',
  'ejemplo' => 'Distancias de ejemplo',
  '' => 'Método de distancia sin informar',
  final otro => 'Método de distancia: $otro',
};
