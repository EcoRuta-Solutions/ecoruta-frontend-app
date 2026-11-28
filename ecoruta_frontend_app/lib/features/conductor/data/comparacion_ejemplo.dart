/// Comparaciones de ejemplo (USE_MOCK=true) con datos fijos.
///
/// Siguen el mismo criterio que el backend (app/services/comparacion_rutas.py):
/// - las dos rutas salen del mismo punto: el de id más bajo;
/// - la ruta base de referencia es el vecino más cercano desde ese inicio;
/// - la optimizada visita los mismos puntos en el mejor orden encontrado;
/// - duración = km / 20 km/h × 60 + paradas × 5 min (valores por defecto
///   del optimizador), así que el ahorro en minutos sale solo de los km.
///
/// Los km son "sobre calles" de ejemplo (línea recta × 1,3) entre los
/// puntos "EJEMPLO-0X" del mock; no son mediciones reales.
library;

import '../../municipalidad/data/modelos_puntos_criticos.dart';
import '../../municipalidad/data/repositorio_puntos_criticos.dart';
import 'modelos_comparacion.dart';
import '../../../core/tiempo/hora_lima.dart';

enum EscenarioComparacionEjemplo {
  /// Los puntos llenos de los reportes de ejemplo (EJEMPLO-01, EJEMPLO-PROTO
  /// y EJEMPLO-02): el vecino más cercano ya es el mejor orden.
  sinAhorro,

  /// Cinco puntos: el vecino más cercano termina con un tramo largo y el
  /// orden optimizado ahorra un poco (≈ 0,9 km).
  conAhorro,
}

const _descripcionBase =
    'Ruta base de referencia: vecino más cercano desde el punto de inicio, '
    'con los mismos puntos. No es la ruta real de la municipalidad (no la '
    'tenemos).';
const _descripcionOptimizada =
    'Ruta optimizada con OR-Tools desde el mismo punto de inicio que la ruta '
    'base.';
const _criterioInicio =
    'Punto con el id más bajo (orden del listado oficial), igual para las '
    'dos rutas.';
const _notas = [
  'Datos de ejemplo: no vienen del servidor.',
  'Comparación estimada sobre el mapa: no son recorridos medidos con GPS.',
  'La ruta base de referencia no es la ruta real de la municipalidad: no '
      'tenemos esas rutas.',
  'Las dos rutas visitan los mismos puntos y salen del mismo punto: el '
      'ahorro sale solo del orden de visita.',
  'El ahorro en minutos sale de los km (misma velocidad media y mismas '
      'paradas en las dos rutas).',
  'Un ahorro negativo se muestra tal cual.',
];

/// Orden de visita (códigos) y km de cada recorrido de ejemplo.
typedef _Recorrido = ({List<String> codigos, double km});

const _escenarios =
    <EscenarioComparacionEjemplo, ({_Recorrido fija, _Recorrido optimizada})>{
      EscenarioComparacionEjemplo.sinAhorro: (
        fija: (
          codigos: ['EJEMPLO-01', 'EJEMPLO-PROTO', 'EJEMPLO-02'],
          km: 2.412,
        ),
        optimizada: (
          codigos: ['EJEMPLO-01', 'EJEMPLO-PROTO', 'EJEMPLO-02'],
          km: 2.412,
        ),
      ),
      EscenarioComparacionEjemplo.conAhorro: (
        fija: (
          codigos: [
            'EJEMPLO-01',
            'EJEMPLO-PROTO',
            'EJEMPLO-02',
            'EJEMPLO-04',
            'EJEMPLO-03',
          ],
          km: 8.710,
        ),
        optimizada: (
          codigos: [
            'EJEMPLO-01',
            'EJEMPLO-PROTO',
            'EJEMPLO-04',
            'EJEMPLO-02',
            'EJEMPLO-03',
          ],
          km: 7.852,
        ),
      ),
    };

double _duracion(double km, int paradas) => km / 20 * 60 + paradas * 5;

double _redondear(double valor, int decimales) =>
    double.parse(valor.toStringAsFixed(decimales));

RecorridoComparacion _recorrido(_Recorrido datos, String descripcion) {
  final puntos = <String, PuntoCritico>{
    for (final punto in RepositorioPuntosCriticosMock.todos)
      punto.codigo: punto,
  };
  return RecorridoComparacion(
    descripcion: descripcion,
    distanciaKm: datos.km,
    duracionMin: _redondear(_duracion(datos.km, datos.codigos.length), 1),
    paradas: [
      for (var i = 0; i < datos.codigos.length; i++)
        ParadaComparacion(
          orden: i + 1,
          codigo: datos.codigos[i],
          nombre: puntos[datos.codigos[i]]!.direccion,
          lat: puntos[datos.codigos[i]]!.latitud!,
          lon: puntos[datos.codigos[i]]!.longitud!,
        ),
    ],
  );
}

/// Hora de inicio de la ruta fija del turno mañana (tramo 1 más temprano de
/// zonas_ruta en los datos de Trujillo).
const horaRutaFijaEjemplo = (hora: 5, minuto: 30);

/// Minutos que lleva lleno el prototipo de ejemplo (igual que la alerta
/// activa del mock de alertas).
const minutosLlenoEjemplo = 10;

const _notasEspera = [
  'Datos de ejemplo: no vienen del servidor.',
  'Solo puntos con sensor y una alerta de contenedor lleno activa.',
  'proxima_pasada_fija_en: según el horario de inicio del turno '
      '(zonas_ruta). Se toma una pasada diaria a la hora de inicio (hora de '
      'Lima) del tramo 1 más temprano del turno del camión del conductor, la '
      'siguiente después de alerta_creada_en; el contenedor no tiene zona '
      'asignada.',
  'Si el turno no tiene horario en zonas_ruta (p. ej. tarde), '
      'proxima_pasada_fija_en y espera_ruta_fija_min quedan en null.',
  'espera_hasta_ahora_min: desde la creación de la alerta hasta el momento '
      'de la consulta.',
];

/// Bloque `espera` de ejemplo para el prototipo, con la misma regla que el
/// backend: la próxima pasada es la primera hora de inicio del turno
/// posterior a la alerta.
EsperaComparacion esperaEjemplo(DateTime ahora) {
  final alerta = ahora.subtract(const Duration(minutes: minutosLlenoEjemplo));
  // 05:30 de Lima del día de la alerta, o del día siguiente si ya pasó.
  final dia = HoraLima.dia(alerta);
  var pasada = HoraLima.enDia(
    dia,
    horaRutaFijaEjemplo.hora,
    horaRutaFijaEjemplo.minuto,
  );
  if (!pasada.isAfter(alerta)) {
    pasada = HoraLima.enDia(
      DateTime(dia.year, dia.month, dia.day + 1),
      horaRutaFijaEjemplo.hora,
      horaRutaFijaEjemplo.minuto,
    );
  }
  return EsperaComparacion(
    turno: 'manana',
    horaInicioRutaFija: '05:30',
    calculadoEn: ahora,
    puntos: [
      EsperaPunto(
        codigo: codigoContenedorConSensorEjemplo,
        alertaCreadaEn: alerta,
        proximaPasadaFijaEn: pasada,
        esperaRutaFijaMin: pasada.difference(alerta).inSeconds / 60,
        esperaHastaAhoraMin: minutosLlenoEjemplo.toDouble(),
      ),
    ],
    notas: _notasEspera,
  );
}

/// La comparación de ejemplo de [escenario]. Con [ahora] incluye el bloque
/// `espera` (solo lo trae GET /rutas/comparacion-mia).
ComparacionRutas comparacionEjemplo(
  EscenarioComparacionEjemplo escenario, {
  DateTime? ahora,
}) {
  final datos = _escenarios[escenario]!;
  final fija = _recorrido(datos.fija, _descripcionBase);
  final optimizada = _recorrido(datos.optimizada, _descripcionOptimizada);
  final ahorroKm = _redondear(fija.distanciaKm - optimizada.distanciaKm, 3);
  return ComparacionRutas(
    metodoDistancia: 'ejemplo',
    nroPuntos: fija.paradas.length,
    inicio: InicioComparacion(
      codigo: fija.paradas.first.codigo,
      criterio: _criterioInicio,
    ),
    rutaFija: fija,
    rutaOptimizada: optimizada,
    ahorro: AhorroEstimado(
      km: ahorroKm,
      minutos: _redondear(
        _duracion(fija.distanciaKm, fija.paradas.length) -
            _duracion(optimizada.distanciaKm, optimizada.paradas.length),
        1,
      ),
      porcentaje: fija.distanciaKm <= 0
          ? null
          : _redondear(ahorroKm / fija.distanciaKm * 100, 1),
    ),
    notas: _notas,
    espera: ahora == null ? null : esperaEjemplo(ahora),
  );
}
