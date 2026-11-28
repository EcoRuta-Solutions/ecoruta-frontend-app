// Horas y fechas siempre en hora de Lima, sin depender de la zona del
// dispositivo.
//
// Los datos de entrada son instantes en UTC o con zona (como los envía el
// backend), así que estos tests reproducen lo que ve un dispositivo en UTC.
// Para correr toda la suite como si el dispositivo estuviera en UTC (o en
// UTC+9):
//   TZ=UTC flutter test
//   TZ=JST-9 flutter test
import 'package:ecoruta_frontend_app/core/theme/app_theme.dart';
import 'package:ecoruta_frontend_app/core/tiempo/hora_lima.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/modelos_comparacion.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/modelos_conductor.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/repositorio_conductor.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/pantalla_comparacion_ruta.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/tarjeta_parada_conductor.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/modelos_alertas_activas.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/modelos_resultados.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/modelos_zonas_ruta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 28/11/2026 05:30 en Lima = 10:30 UTC.
final _pasada = DateTime.utc(2026, 11, 28, 10, 30);

/// 27/11/2026 22:10 en Lima = 28/11 03:10 UTC (ya es "mañana" en UTC).
final _calculado = DateTime.utc(2026, 11, 28, 3, 10);

void main() {
  group('HoraLima', () {
    test('muestra la hora de Lima de un instante UTC', () {
      expect(HoraLima.hora(_pasada), '05:30');
      expect(HoraLima.fechaHora(_pasada), '28/11 05:30');
      expect(HoraLima.fechaHoraCompleta(_pasada), '28/11/2026 05:30');
      expect(HoraLima.fecha(_pasada), '28/11/2026');
      expect(HoraLima.horaDelDia(_pasada), 5);
      expect(HoraLima.minutosDelDia(_pasada), 5 * 60 + 30);
    });

    test('el resultado no depende de cómo venga representado el instante', () {
      for (final mismo in [_pasada, _pasada.toLocal(), _pasada.toUtc()]) {
        expect(HoraLima.hora(mismo), '05:30');
        expect(HoraLima.dia(mismo), DateTime(2026, 11, 28));
      }
    });

    test('lee fechas del backend: con Z, con -05:00 y sin zona (Lima)', () {
      for (final texto in [
        '2026-11-28T10:30:00Z',
        '2026-11-28T05:30:00-05:00',
        '2026-11-28T05:30:00',
      ]) {
        final instante = HoraLima.parse(texto)!;
        expect(instante.isAtSameMomentAs(_pasada), isTrue, reason: texto);
        expect(HoraLima.hora(instante), '05:30', reason: texto);
      }
      expect(HoraLima.parse(null), isNull);
      expect(HoraLima.parse(''), isNull);
      expect(HoraLima.parse('no es fecha'), isNull);
      expect(HoraLima.parseFecha('2026-11-20'), DateTime(2026, 11, 20));
      expect(() => HoraLima.parseRequerido(null), throwsFormatException);
    });

    test('"hoy/mañana" según el día de Lima, no el de UTC', () {
      // En UTC las dos horas son del 28 ("hoy a las 10:30" era el bug);
      // en Lima la referencia es del 27 y la pasada del 28.
      expect(HoraLima.cuando(_pasada, _calculado), 'mañana a las 05:30');
      expect(HoraLima.diasEntre(_pasada, _calculado), 1);
      expect(
        HoraLima.cuando(DateTime.utc(2026, 11, 28, 4), _calculado),
        'hoy a las 23:00',
      );
      expect(
        HoraLima.cuando(DateTime.utc(2026, 11, 27, 3), _calculado),
        'ayer a las 22:00',
      );
      expect(
        HoraLima.cuando(DateTime.utc(2026, 11, 30, 10, 30), _calculado),
        'el 30/11 a las 05:30',
      );
    });

    test('hoy y el día de Lima cerca de la medianoche', () {
      // 23:59 de Lima del 27 = 04:59 UTC del 28.
      expect(
        HoraLima.hoy(DateTime.utc(2026, 11, 28, 4, 59)),
        DateTime(2026, 11, 27),
      );
      expect(
        HoraLima.hoy(DateTime.utc(2026, 11, 28, 5)),
        DateTime(2026, 11, 28),
      );
    });

    test('instante y enDia construyen horas de Lima', () {
      expect(HoraLima.instante(2026, 11, 28, 5, 30), _pasada);
      expect(HoraLima.enDia(DateTime(2026, 11, 28), 5, 30), _pasada);
      // Fin de año: 31/12 22:00 de Lima es 01/01 03:00 UTC.
      expect(
        HoraLima.instante(2026, 12, 31, 22),
        DateTime.utc(2027, 1, 1, 3),
      );
      expect(HoraLima.dia(DateTime.utc(2027, 1, 1, 3)), DateTime(2026, 12, 31));
    });
  });

  group('pantallas con datos del backend (como en un dispositivo en UTC)', () {
    testWidgets('tarjeta de espera: "mañana a las 05:30 (en 7 h 20 min)"', (
      tester,
    ) async {
      final espera = EsperaComparacion.fromJson({
        'tipo': 'supuesto',
        'turno': 'manana',
        'hora_inicio_ruta_fija': '05:30',
        'calculado_en': '2026-11-28T03:10:00Z',
        'puntos': [
          {
            'codigo': 'PROTO-UTP',
            'alerta_creada_en': '2026-11-28T03:00:00Z',
            'proxima_pasada_fija_en': '2026-11-28T10:30:00Z',
            'espera_ruta_fija_min': 450.0,
            'espera_hasta_ahora_min': 10.0,
          },
        ],
        'notas': <String>[],
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: TarjetaEsperaComparacion(espera: espera)),
        ),
      );

      expect(
        find.text(
          'Con la ruta fija, este contenedor se recogería mañana a las '
          '05:30 (en 7 h 20 min).',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('10:30'), findsNothing);
      expect(
        find.text('Según el horario del turno mañana (05:30)'),
        findsOneWidget,
      );
    });

    testWidgets('parada recolectada: hora de recolectado_en en Lima', (
      tester,
    ) async {
      final ruta = crearRutasEjemplo(
        DateTime(2026, 11, 20),
      ).first.copiar(estado: EstadoRutaConductor.enProceso);
      final base = ruta.paradas.first;
      final parada = base.copiar(
        recolectado: true,
        // Como llega del backend: 13:42 UTC = 08:42 en Lima.
        recolectadoEn: HoraLima.parse('2026-11-20T13:42:00Z'),
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: TarjetaParadaConductor(ruta: ruta, parada: parada),
            ),
          ),
        ),
      );
      expect(find.text('Recolectada a las 08:42'), findsOneWidget);
    });

    test('alertas y resultados: horas en Lima', () {
      final alerta = AlertaActiva.fromJson({
        'id': 1,
        'tipo': 'lleno',
        'mensaje': '',
        'punto_codigo': 'PROTO-UTP',
        'direccion': 'Av. UTP',
        'creada_en': '2026-11-18T19:05:00Z',
      });
      expect(alerta.horaTexto, '14:05');
      expect(
        formatoFechaHora(HoraLima.parse('2026-11-19T04:47:59Z')),
        '18/11 23:47',
      );
    });

    test('ruta de hoy: el día es el de Lima aunque en UTC ya sea mañana', () {
      final rutas = crearRutasEjemplo(DateTime(2026, 11, 27));
      // 22:00 del 27 en Lima = 03:00 UTC del 28.
      final ahora = DateTime.utc(2026, 11, 28, 3);
      expect(rutaDeHoy(rutas, ahora)?.id, 101);
      expect(HoraLima.hora(rutas.first.horaInicio), '05:00');
      expect(HoraLima.hora(rutas.first.horaFin), '09:00');
    });

    test('turno de la hora actual con la hora de Lima', () {
      // 14:00 UTC = 09:00 en Lima: turno mañana (en UTC sería tarde).
      expect(TurnoZona.deHora(DateTime.utc(2026, 11, 28, 14)), TurnoZona.manana);
      // 02:00 UTC del 28 = 21:00 del 27 en Lima: noche.
      expect(TurnoZona.deHora(DateTime.utc(2026, 11, 28, 2)), TurnoZona.noche);
    });
  });
}
