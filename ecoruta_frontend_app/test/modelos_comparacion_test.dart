import 'package:ecoruta_frontend_app/core/tiempo/hora_lima.dart';
import 'dart:math' as math;

import 'package:ecoruta_frontend_app/features/conductor/data/comparacion_ejemplo.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/generar_mi_ruta.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/modelos_comparacion.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/modelos_conductor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Respuesta de GET /rutas/comparacion-mia con la forma del contrato.
Map<String, dynamic> comparacionJson({
  double ahorroKm = 0,
  double ahorroMin = 0,
  double? porcentaje = 0,
}) => {
  'tipo': 'estimado',
  'metodo_distancia': 'osrm',
  'nro_puntos': 2,
  'inicio': {'codigo': '130101-18', 'criterio': 'Punto con el id más bajo'},
  'ruta_fija': {
    'descripcion': 'Ruta base de referencia. No es la ruta real',
    'paradas': [
      {
        'orden': 2,
        'codigo': 'PROTO-UTP',
        'nombre': 'Av. UTP',
        'lat': -8.10,
        'lon': -79.01,
      },
      {
        'orden': 1,
        'codigo': '130101-18',
        'nombre': 'Avenida Uno',
        'lat': -8.09,
        'lon': -79.0,
      },
    ],
    'distancia_km': 4.685,
    'duracion_min': 34.1,
  },
  'ruta_optimizada': {
    'descripcion': 'Ruta optimizada con OR-Tools',
    'paradas': [
      {
        'orden': 1,
        'codigo': '130101-18',
        'nombre': 'Avenida Uno',
        'lat': -8.09,
        'lon': -79.0,
      },
      {
        'orden': 2,
        'codigo': 'PROTO-UTP',
        'nombre': 'Av. UTP',
        'lat': -8.10,
        'lon': -79.01,
      },
    ],
    'distancia_km': 4.685 - ahorroKm,
    'duracion_min': 34.1 - ahorroMin,
  },
  'ahorro': {
    'tipo': 'estimado',
    'km': ahorroKm,
    'minutos': ahorroMin,
    'porcentaje': porcentaje,
  },
  'parametros': {'velocidad_kmh': 20},
  'notas': ['Comparación estimada.', 7],
};

double _kmRecta(ParadaComparacion a, ParadaComparacion b) {
  const radio = 6371.0;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLon = rad(b.lon - a.lon);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * radio * math.asin(math.sqrt(h));
}

void main() {
  group('ComparacionRutas.fromJson', () {
    test('lee el contrato y ordena las paradas por orden', () {
      final c = ComparacionRutas.fromJson(comparacionJson());

      expect(c.tipo, 'estimado');
      expect(c.metodoDistancia, 'osrm');
      expect(c.nroPuntos, 2);
      expect(c.inicio.codigo, '130101-18');
      expect(c.rutaFija.paradas.map((p) => p.codigo), [
        '130101-18',
        'PROTO-UTP',
      ]);
      expect(c.rutaFija.distanciaKm, 4.685);
      expect(c.rutaFija.duracionMin, 34.1);
      expect(c.parametros['velocidad_kmh'], 20);
      expect(c.notas, ['Comparación estimada.'], reason: 'ignora no-textos');
      expect(c.incluyeContenedorConSensor, isTrue);
    });

    test('ahorro 0 se reconoce como orden ya óptimo', () {
      final c = ComparacionRutas.fromJson(comparacionJson());
      expect(c.ahorro.esCero, isTrue);
      expect(formatoPorcentaje(c.ahorro.porcentaje), '0,0 %');
    });

    test('ahorro negativo se conserva tal cual', () {
      final c = ComparacionRutas.fromJson(
        comparacionJson(ahorroKm: -0.4, ahorroMin: -1.2, porcentaje: -8.5),
      );
      expect(c.ahorro.esCero, isFalse);
      expect(c.ahorro.km, -0.4);
      expect(c.ahorro.minutos, -1.2);
      expect(formatoPorcentaje(c.ahorro.porcentaje), '-8,5 %');
    });

    test('porcentaje null se muestra como "—"', () {
      final c = ComparacionRutas.fromJson(comparacionJson(porcentaje: null));
      expect(c.ahorro.porcentaje, isNull);
      expect(formatoPorcentaje(c.ahorro.porcentaje), '—');
    });
  });

  test('POST /rutas/generar-mia lee la comparación opcional', () {
    final con = ResultadoGenerarMiRuta.fromJson({
      'nro_puntos': 2,
      'metodo_distancia': 'osrm',
      'rutas_reemplazadas': 0,
      'parametros': <String, dynamic>{},
      'ruta': {'ruta_id': 55},
      'comparacion': comparacionJson(ahorroKm: 0.3, ahorroMin: 0.9),
    });
    expect(con.rutaId, 55);
    expect(con.comparacion?.ahorro.km, 0.3);

    final sin = ResultadoGenerarMiRuta.fromJson({
      'nro_puntos': 1,
      'metodo_distancia': 'osrm',
      'rutas_reemplazadas': 0,
      'ruta': {'ruta_id': 56},
    });
    expect(sin.comparacion, isNull);
  });

  group('ParadaOut.recolectado_en', () {
    Map<String, dynamic> parada(Object? recolectadoEn) => {
      'id': 1,
      'ruta_id': 2,
      'orden': 1,
      'recolectado': recolectadoEn != null,
      'recolectado_en': recolectadoEn,
    };

    test('se lee como instante (se muestra en hora de Lima) o null', () {
      final hecha = ParadaConductor.fromJson(
        parada('2026-11-20T13:42:00Z'),
      );
      expect(hecha.recolectadoEn, DateTime.utc(2026, 11, 20, 13, 42));
      expect(HoraLima.hora(hecha.recolectadoEn!), '08:42');
      expect(ParadaConductor.fromJson(parada(null)).recolectadoEn, isNull);
      final sinCampo = ParadaConductor.fromJson({
        'id': 1,
        'ruta_id': 2,
        'orden': 1,
      });
      expect(sinCampo.recolectadoEn, isNull);
    });

    test('al desmarcar se borra la hora', () {
      final hecha = ParadaConductor.fromJson(
        parada('2026-11-20T13:42:00Z'),
      );
      expect(hecha.copiar(recolectado: false).recolectadoEn, isNull);
      expect(hecha.copiar().recolectadoEn, isNotNull);
    });
  });

  group('formatos', () {
    test('km, minutos y método', () {
      expect(formatoKm(4.685), '4,7 km');
      expect(formatoMinutos(34.1), '34 min');
      expect(formatoMinutos(65), '1 h 05 min');
      expect(formatoDecimal(2.574), '2,6');
      expect(
        etiquetaMetodoDistancia('osrm'),
        'Distancias por calles reales (OSRM)',
      );
    });

    test('el contenedor con sensor se reconoce (real y de ejemplo)', () {
      expect(esContenedorConSensor('PROTO-UTP'), isTrue);
      expect(esContenedorConSensor('EJEMPLO-PROTO'), isTrue);
      expect(esContenedorConSensor('130101-18'), isFalse);
    });
  });

  group('comparaciones de ejemplo (mismo criterio que el backend)', () {
    for (final escenario in EscenarioComparacionEjemplo.values) {
      test('${escenario.name}: mismo inicio, mismos puntos y ruta base = '
          'vecino más cercano', () {
        final c = comparacionEjemplo(escenario);
        final fija = c.rutaFija.paradas;
        final optimizada = c.rutaOptimizada.paradas;

        expect(fija.first.codigo, c.inicio.codigo);
        expect(optimizada.first.codigo, c.inicio.codigo);
        expect(
          {for (final p in fija) p.codigo},
          {for (final p in optimizada) p.codigo},
        );
        expect(c.nroPuntos, fija.length);

        // Vecino más cercano desde el inicio sobre las coordenadas.
        final pendientes = [...fija.skip(1)];
        var actual = fija.first;
        for (final siguiente in fija.skip(1)) {
          pendientes.sort(
            (a, b) => _kmRecta(actual, a).compareTo(_kmRecta(actual, b)),
          );
          expect(siguiente.codigo, pendientes.first.codigo);
          pendientes.removeAt(0);
          actual = siguiente;
        }

        // Duración = km / 20 km/h + 5 min por parada; ahorro de los km.
        for (final r in [c.rutaFija, c.rutaOptimizada]) {
          expect(
            r.duracionMin,
            closeTo(r.distanciaKm / 20 * 60 + r.paradas.length * 5, 0.05),
          );
        }
        expect(
          c.ahorro.km,
          closeTo(c.rutaFija.distanciaKm - c.rutaOptimizada.distanciaKm, 1e-9),
        );
        expect(c.ahorro.km, greaterThanOrEqualTo(0));
        expect(c.incluyeContenedorConSensor, isTrue);
      });
    }

    test('un caso con ahorro 0 y otro con ahorro pequeño', () {
      final sin = comparacionEjemplo(EscenarioComparacionEjemplo.sinAhorro);
      final con = comparacionEjemplo(EscenarioComparacionEjemplo.conAhorro);
      expect(sin.ahorro.esCero, isTrue);
      expect(sin.ahorro.porcentaje, 0);
      expect(con.ahorro.esCero, isFalse);
      expect(con.ahorro.km, closeTo(0.858, 1e-9));
      expect(con.ahorro.minutos, 2.6);
      expect(con.ahorro.porcentaje, 9.9);
    });
  });

  group('bloque espera (GET /rutas/comparacion-mia)', () {
    Map<String, dynamic> esperaJson({Object? proxima = '2026-11-28T10:30:00Z'}) => {
      'tipo': 'supuesto',
      'turno': 'manana',
      'hora_inicio_ruta_fija': proxima == null ? null : '05:30',
      'calculado_en': '2026-11-28T03:10:00Z',
      'puntos': [
        {
          'codigo': '130101-18',
          'alerta_creada_en': '2026-11-28T02:00:00Z',
          'proxima_pasada_fija_en': proxima,
          'espera_ruta_fija_min': proxima == null ? null : 510.0,
          'espera_hasta_ahora_min': 70.0,
        },
        {
          'codigo': 'PROTO-UTP',
          'alerta_creada_en': '2026-11-28T03:00:00Z',
          'proxima_pasada_fija_en': proxima,
          'espera_ruta_fija_min': proxima == null ? null : 450.0,
          'espera_hasta_ahora_min': 10.0,
        },
      ],
      'notas': ['proxima_pasada_fija_en es un SUPUESTO.'],
    };

    test('se lee completo y destaca el contenedor con sensor', () {
      final c = ComparacionRutas.fromJson({
        ...comparacionJson(),
        'espera': esperaJson(),
      });
      final espera = c.espera!;
      expect(espera.tipo, 'supuesto');
      expect(espera.turno, 'manana');
      expect(espera.horaInicioRutaFija, '05:30');
      expect(espera.calculadoEn.toUtc(), DateTime.utc(2026, 11, 28, 3, 10));
      expect(espera.puntos, hasLength(2));
      expect(espera.principal!.codigo, 'PROTO-UTP');
      expect(espera.principal!.esperaRutaFijaMin, 450);
      expect(espera.principal!.esperaHastaAhoraMin, 10);
      expect(
        espera.principal!.proximaPasadaFijaEn!.toUtc(),
        DateTime.utc(2026, 11, 28, 10, 30),
      );
      expect(espera.notas, ['proxima_pasada_fija_en es un SUPUESTO.']);
    });

    test('espera null, ausente o sin horario no rompe', () {
      expect(
        ComparacionRutas.fromJson({...comparacionJson(), 'espera': null})
            .espera,
        isNull,
      );
      expect(ComparacionRutas.fromJson(comparacionJson()).espera, isNull);
      final sinHorario = EsperaComparacion.fromJson(esperaJson(proxima: null));
      expect(sinHorario.horaInicioRutaFija, isNull);
      expect(sinHorario.principal!.proximaPasadaFijaEn, isNull);
      expect(sinHorario.principal!.esperaRutaFijaMin, isNull);
    });

    test('formatoEspera y formatoCuando', () {
      expect(formatoEspera(10.4), '10 min');
      expect(formatoEspera(440), '7 h 20 min');
      expect(formatoEspera(120), '2 h');
      final ref = HoraLima.instante(2026, 11, 27, 22, 10);
      expect(formatoCuando(HoraLima.instante(2026, 11, 28, 5, 30), ref),
          'mañana a las 05:30');
      expect(formatoCuando(HoraLima.instante(2026, 11, 27, 23, 5), ref),
          'hoy a las 23:05');
      expect(formatoCuando(HoraLima.instante(2026, 11, 30, 5, 30), ref),
          'el 30/11 a las 05:30');
    });

    test('espera de ejemplo: próxima pasada a las 05:30 después de la alerta',
        () {
      for (final ahora in [
        HoraLima.instante(2026, 11, 27, 22, 10), // de noche: pasada mañana
        HoraLima.instante(2026, 11, 28, 4, 0), // de madrugada: pasada hoy
        HoraLima.instante(2026, 11, 28, 5, 35), // alerta 05:25: pasada hoy 05:30
      ]) {
        final espera = esperaEjemplo(ahora);
        final punto = espera.principal!;
        expect(punto.codigo, 'EJEMPLO-PROTO');
        expect(punto.esperaHastaAhoraMin, 10);
        expect(punto.alertaCreadaEn, ahora.subtract(const Duration(minutes: 10)));
        final pasada = punto.proximaPasadaFijaEn!;
        expect(HoraLima.hora(pasada), '05:30');
        expect(pasada.isAfter(punto.alertaCreadaEn), isTrue);
        expect(
          pasada.difference(punto.alertaCreadaEn),
          lessThanOrEqualTo(const Duration(days: 1)),
        );
        expect(
          punto.esperaRutaFijaMin,
          pasada.difference(punto.alertaCreadaEn).inSeconds / 60,
        );
      }
      expect(
        comparacionEjemplo(EscenarioComparacionEjemplo.sinAhorro).espera,
        isNull,
        reason: 'sin `ahora` (p. ej. generar-mia) no hay espera',
      );
    });
  });
}
