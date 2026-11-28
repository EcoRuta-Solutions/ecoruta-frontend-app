/// Resultados del contenedor real con sensor (GET /informes/resultados).
///
/// - `medido`: lo MEDIDO con el contenedor real (lecturas y alertas).
///   `espera_ruta_fija_min` es un SUPUESTO (horario del turno), aunque
///   venga dentro de este bloque.
/// - `ahorro_rutas`: ahorro ESTIMADO de las rutas guardadas.
///
/// Los campos que el backend puede omitir o enviar en null quedan en null;
/// nunca se suponen.
library;

import '../../../core/tiempo/hora_lima.dart';

double? _decimal(Object? valor) => (valor as num?)?.toDouble();

int _entero(Object? valor) => (valor as num?)?.toInt() ?? 0;

DateTime? _fecha(Object? valor) => HoraLima.parse(valor);

/// `2026-11-20` → fecha (sin hora).
DateTime? _dia(Object? valor) => HoraLima.parseFecha(valor);

List<String> _textos(Object? valor) => [
  for (final item in (valor as List? ?? const []))
    if (item is String) item,
];

/// Motivo con que se cerró una alerta.
enum MotivoResolucion { recolectado, nivelBajo, activa, otro }

MotivoResolucion motivoResolucionDesde(String? valor) => switch (valor) {
  'recolectado' => MotivoResolucion.recolectado,
  'nivel_bajo' => MotivoResolucion.nivelBajo,
  null => MotivoResolucion.activa,
  _ => MotivoResolucion.otro,
};

String etiquetaMotivoResolucion(MotivoResolucion motivo) => switch (motivo) {
  MotivoResolucion.recolectado => 'Recolectado',
  MotivoResolucion.nivelBajo => 'Se cerró porque el nivel bajó',
  MotivoResolucion.activa => 'Activa',
  MotivoResolucion.otro => 'Cerrada',
};

/// Una alerta del contenedor (`AlertaResultadoOut`).
class AlertaResultado {
  const AlertaResultado({
    required this.alertaId,
    required this.creadaEn,
    this.resueltaEn,
    this.motivoResolucion,
    this.nivelAlCrearPct,
    this.tiempoRespuestaMin,
    this.nivelAlRecolectarPct,
    this.lecturaAlRecolectarEn,
    this.enlaceParada,
    this.turnoRutaFija,
    this.proximaPasadaFijaEn,
    this.esperaRutaFijaMin,
    this.esperaRealMin,
    this.esperaEvitadaMin,
  });

  final int alertaId;
  final DateTime creadaEn;
  final DateTime? resueltaEn;

  /// `recolectado`, `nivel_bajo` o null (activa).
  final String? motivoResolucion;
  final double? nivelAlCrearPct;
  final double? tiempoRespuestaMin;
  final double? nivelAlRecolectarPct;
  final DateTime? lecturaAlRecolectarEn;

  /// `recolectado_en`, `fecha_ruta` (respaldo) o null.
  final String? enlaceParada;

  /// Turno de la ruta que recolectó (`manana`, `tarde`…).
  final String? turnoRutaFija;

  /// SUPUESTO: próxima hora de inicio del turno según el horario.
  final DateTime? proximaPasadaFijaEn;

  /// SUPUESTO (según el horario del turno).
  final double? esperaRutaFijaMin;

  /// MEDIDO (= tiempo de respuesta).
  final double? esperaRealMin;

  /// Diferencia entre las dos; puede ser negativa.
  final double? esperaEvitadaMin;

  MotivoResolucion get motivo => motivoResolucionDesde(motivoResolucion);

  bool get tieneEspera =>
      esperaRutaFijaMin != null &&
      esperaRealMin != null &&
      esperaEvitadaMin != null;

  factory AlertaResultado.fromJson(Map<String, dynamic> j) => AlertaResultado(
    alertaId: (j['alerta_id'] as num).toInt(),
    creadaEn: _fecha(j['creada_en']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    resueltaEn: _fecha(j['resuelta_en']),
    motivoResolucion: j['motivo_resolucion'] as String?,
    nivelAlCrearPct: _decimal(j['nivel_al_crear_pct']),
    tiempoRespuestaMin: _decimal(j['tiempo_respuesta_min']),
    nivelAlRecolectarPct: _decimal(j['nivel_al_recolectar_pct']),
    lecturaAlRecolectarEn: _fecha(j['lectura_al_recolectar_en']),
    enlaceParada: j['enlace_parada'] as String?,
    turnoRutaFija: j['turno_ruta_fija'] as String?,
    proximaPasadaFijaEn: _fecha(j['proxima_pasada_fija_en']),
    esperaRutaFijaMin: _decimal(j['espera_ruta_fija_min']),
    esperaRealMin: _decimal(j['espera_real_min']),
    esperaEvitadaMin: _decimal(j['espera_evitada_min']),
  );
}

/// Lecturas recibidas en una hora (`LecturasHoraOut`).
class LecturasHora {
  const LecturasHora({required this.hora, required this.lecturas});

  final DateTime hora;
  final int lecturas;

  factory LecturasHora.fromJson(Map<String, dynamic> j) => LecturasHora(
    hora: _fecha(j['hora']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    lecturas: _entero(j['lecturas']),
  );
}

/// Cómo funcionó el sensor (`FuncionamientoSensorOut`).
class FuncionamientoSensor {
  const FuncionamientoSensor({
    required this.lecturasTotal,
    this.primeraLectura,
    this.ultimaLectura,
    this.intervaloPromedioS,
    this.lecturasPorHora = const [],
  });

  final int lecturasTotal;
  final DateTime? primeraLectura;
  final DateTime? ultimaLectura;
  final double? intervaloPromedioS;
  final List<LecturasHora> lecturasPorHora;

  factory FuncionamientoSensor.fromJson(Map<String, dynamic> j) =>
      FuncionamientoSensor(
        lecturasTotal: _entero(j['lecturas_total']),
        primeraLectura: _fecha(j['primera_lectura']),
        ultimaLectura: _fecha(j['ultima_lectura']),
        intervaloPromedioS: _decimal(j['intervalo_promedio_s']),
        lecturasPorHora: [
          for (final item in (j['lecturas_por_hora'] as List? ?? const []))
            if (item is Map<String, dynamic>) LecturasHora.fromJson(item),
        ],
      );
}

/// Promedios MEDIDOS (`PromediosMedidosOut`). Las esperas son el promedio
/// de las [alertasConEsperaEvitada] alertas que tienen los tres valores.
class PromediosMedidos {
  const PromediosMedidos({
    required this.alertas,
    required this.recolectadas,
    required this.resueltasPorNivelBajo,
    required this.activas,
    this.tiempoRespuestaMin,
    this.nivelAlRecolectarPct,
    this.intervaloPromedioS,
    this.alertasConEsperaEvitada = 0,
    this.esperaRutaFijaMin,
    this.esperaRealMin,
    this.esperaEvitadaMin,
  });

  final int alertas;
  final int recolectadas;
  final int resueltasPorNivelBajo;
  final int activas;
  final double? tiempoRespuestaMin;
  final double? nivelAlRecolectarPct;
  final double? intervaloPromedioS;
  final int alertasConEsperaEvitada;
  final double? esperaRutaFijaMin;
  final double? esperaRealMin;
  final double? esperaEvitadaMin;

  factory PromediosMedidos.fromJson(Map<String, dynamic> j) =>
      PromediosMedidos(
        alertas: _entero(j['alertas']),
        recolectadas: _entero(j['recolectadas']),
        resueltasPorNivelBajo: _entero(j['resueltas_por_nivel_bajo']),
        activas: _entero(j['activas']),
        tiempoRespuestaMin: _decimal(j['tiempo_respuesta_min']),
        nivelAlRecolectarPct: _decimal(j['nivel_al_recolectar_pct']),
        intervaloPromedioS: _decimal(j['intervalo_promedio_s']),
        alertasConEsperaEvitada: _entero(j['alertas_con_espera_evitada']),
        esperaRutaFijaMin: _decimal(j['espera_ruta_fija_min']),
        esperaRealMin: _decimal(j['espera_real_min']),
        esperaEvitadaMin: _decimal(j['espera_evitada_min']),
      );
}

/// Bloque `medido` (`MedidoOut`).
class MedidoResultados {
  const MedidoResultados({
    required this.alertas,
    required this.funcionamiento,
    required this.promedios,
    this.notas = const [],
  });

  final List<AlertaResultado> alertas;
  final FuncionamientoSensor funcionamiento;
  final PromediosMedidos promedios;
  final List<String> notas;

  factory MedidoResultados.fromJson(Map<String, dynamic> j) => MedidoResultados(
    alertas: [
      for (final item in (j['alertas'] as List? ?? const []))
        if (item is Map<String, dynamic>) AlertaResultado.fromJson(item),
    ],
    funcionamiento: FuncionamientoSensor.fromJson(
      (j['funcionamiento'] as Map<String, dynamic>?) ?? const {},
    ),
    promedios: PromediosMedidos.fromJson(
      (j['promedios'] as Map<String, dynamic>?) ?? const {},
    ),
    notas: _textos(j['notas']),
  );
}

/// Ahorro ESTIMADO acumulado de las rutas guardadas (`AhorroRutasOut`).
/// [ahorroPct] es null si la distancia base es 0.
class AhorroRutas {
  const AhorroRutas({
    required this.rutas,
    required this.distanciaBaseKm,
    required this.distanciaOptimizadaKm,
    required this.ahorroKm,
    required this.ahorroMin,
    this.ahorroPct,
    this.notas = const [],
  });

  final int rutas;
  final double distanciaBaseKm;
  final double distanciaOptimizadaKm;
  final double ahorroKm;
  final double ahorroMin;
  final double? ahorroPct;
  final List<String> notas;

  factory AhorroRutas.fromJson(Map<String, dynamic> j) => AhorroRutas(
    rutas: _entero(j['rutas']),
    distanciaBaseKm: _decimal(j['distancia_base_km']) ?? 0,
    distanciaOptimizadaKm: _decimal(j['distancia_optimizada_km']) ?? 0,
    ahorroKm: _decimal(j['ahorro_km']) ?? 0,
    ahorroMin: _decimal(j['ahorro_min']) ?? 0,
    ahorroPct: _decimal(j['ahorro_pct']),
    notas: _textos(j['notas']),
  );
}

/// `ResultadosOut`.
class ResultadosContenedor {
  const ResultadosContenedor({
    required this.codigo,
    required this.medido,
    required this.ahorroRutas,
    this.nodoCodigo,
    this.desde,
    this.hasta,
    this.zonaHoraria = 'America/Lima',
  });

  final String codigo;

  /// Código del nodo (sensor) vinculado al punto.
  final String? nodoCodigo;

  /// Rango consultado (null = todo el historial).
  final DateTime? desde;
  final DateTime? hasta;
  final String zonaHoraria;
  final MedidoResultados medido;
  final AhorroRutas ahorroRutas;

  factory ResultadosContenedor.fromJson(Map<String, dynamic> j) =>
      ResultadosContenedor(
        codigo: (j['codigo'] as String?) ?? '',
        nodoCodigo: j['nodo_codigo'] as String?,
        desde: _dia(j['desde']),
        hasta: _dia(j['hasta']),
        zonaHoraria: (j['zona_horaria'] as String?) ?? 'America/Lima',
        medido: MedidoResultados.fromJson(
          (j['medido'] as Map<String, dynamic>?) ?? const {},
        ),
        ahorroRutas: AhorroRutas.fromJson(
          (j['ahorro_rutas'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}

String _coma(String texto) => texto.replaceAll('.', ',');

/// Duración en minutos para leer de un vistazo:
/// `0.16` → `0,2 min`, `12.4` → `12 min`, `371.86` → `6 h 12 min`.
/// Negativos con signo; null → `—`.
String formatoDuracion(double? minutos) {
  if (minutos == null) return '—';
  final signo = minutos < 0 ? '-' : '';
  final valor = minutos.abs();
  if (valor < 10) return '$signo${_coma(valor.toStringAsFixed(1))} min';
  final total = valor.round();
  if (total < 60) return '$signo$total min';
  final h = total ~/ 60;
  final m = total % 60;
  return m == 0 ? '$signo$h h' : '$signo$h h $m min';
}

/// Duración en horas: `372.02` → `6,2 h`; null → `—`.
String formatoHoras(double? minutos) =>
    minutos == null ? '—' : '${_coma((minutos / 60).toStringAsFixed(1))} h';

/// Porcentaje sin decimales (`93 %`) o `—`.
String formatoPct(double? valor) =>
    valor == null ? '—' : '${valor.round()} %';

/// Porcentaje con un decimal (`2,4 %`) o `—`.
String formatoPctDecimal(double? valor) =>
    valor == null ? '—' : '${_coma(valor.toStringAsFixed(1))} %';

/// Segundos con un decimal (`10,9 s`) o `—`; desde 60 s, en minutos.
String formatoSegundos(double? segundos) {
  if (segundos == null) return '—';
  if (segundos < 60) return '${_coma(segundos.toStringAsFixed(1))} s';
  return '${_coma((segundos / 60).toStringAsFixed(1))} min';
}

/// Km con [decimales] (`8,44 km`).
String formatoKmResultados(double km, [int decimales = 2]) =>
    '${_coma(km.toStringAsFixed(decimales))} km';

/// `20/11 14:05` en hora de Lima, o `—`.
String formatoFechaHora(DateTime? fecha) =>
    fecha == null ? '—' : HoraLima.fechaHora(fecha);

/// `2026-11-20` (formato de los parámetros desde/hasta).
String formatoDiaApi(DateTime dia) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dia.year}-${dos(dia.month)}-${dos(dia.day)}';
}
