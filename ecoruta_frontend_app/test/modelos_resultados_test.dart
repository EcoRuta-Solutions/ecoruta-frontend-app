import 'package:dio/dio.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/modelos_resultados.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/repositorio_resultados.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/presentation/resultados_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// GET /informes/resultados con la forma del contrato (y de main).
Map<String, dynamic> resultadosJson({
  bool conEspera = true,
  double? ahorroPct = 0.0,
}) => {
  'codigo': 'PROTO-UTP',
  'nodo_codigo': 'NODO-UTP-01',
  'desde': '2026-11-18',
  'hasta': '2026-11-20',
  'zona_horaria': 'America/Lima',
  'medido': {
    'tipo': 'medido',
    'alertas': [
      {
        'alerta_id': 1,
        'creada_en': '2026-11-19T04:47:59Z',
        'resuelta_en': '2026-11-19T04:48:09Z',
        'motivo_resolucion': 'recolectado',
        'nivel_al_crear_pct': 88.0,
        'tiempo_respuesta_min': 0.16,
        'nivel_al_recolectar_pct': 93.0,
        'lectura_al_recolectar_en': '2026-11-19T04:48:05Z',
        'enlace_parada': 'recolectado_en',
        'turno_ruta_fija': 'manana',
        'proxima_pasada_fija_en': '2026-11-19T06:00:00-05:00',
        'espera_ruta_fija_min': conEspera ? 372.02 : null,
        'espera_real_min': conEspera ? 0.16 : null,
        'espera_evitada_min': conEspera ? 371.86 : null,
      },
      {
        'alerta_id': 2,
        'creada_en': '2026-11-19T20:10:00Z',
        'resuelta_en': '2026-11-19T20:30:00Z',
        'motivo_resolucion': 'nivel_bajo',
        'nivel_al_crear_pct': 85.0,
        'tiempo_respuesta_min': null,
        'nivel_al_recolectar_pct': null,
        'lectura_al_recolectar_en': null,
      },
    ],
    'funcionamiento': {
      'lecturas_total': 5,
      'primera_lectura': '2026-11-19T04:47:20Z',
      'ultima_lectura': '2026-11-19T04:48:05Z',
      'intervalo_promedio_s': 10.9,
      'lecturas_por_hora': [
        {'hora': '2026-11-18T23:00:00-05:00', 'lecturas': 5},
      ],
    },
    'promedios': {
      'tipo': 'medido',
      'alertas': 2,
      'recolectadas': 1,
      'resueltas_por_nivel_bajo': 1,
      'activas': 0,
      'tiempo_respuesta_min': 0.16,
      'nivel_al_recolectar_pct': 93.0,
      'intervalo_promedio_s': 10.9,
      'alertas_con_espera_evitada': conEspera ? 1 : 0,
      'espera_ruta_fija_min': conEspera ? 372.02 : null,
      'espera_real_min': conEspera ? 0.16 : null,
      'espera_evitada_min': conEspera ? 371.86 : null,
    },
    'notas': ['Datos medidos del contenedor real.'],
  },
  'ahorro_rutas': {
    'tipo': 'estimado',
    'rutas': 1,
    'distancia_base_km': 8.444,
    'distancia_optimizada_km': 8.444,
    'ahorro_km': 0.0,
    'ahorro_min': 0.0,
    'ahorro_pct': ahorroPct,
    'notas': ['Estimado sobre el mapa, no medido.'],
  },
};

Dio _dio({Object? datos, int? codigo, List<RequestOptions>? pedidos}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://prueba'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (opciones, handler) {
        pedidos?.add(opciones);
        if (codigo != null) {
          handler.reject(
            DioException(
              requestOptions: opciones,
              response: Response(
                requestOptions: opciones,
                statusCode: codigo,
                data: datos,
              ),
            ),
          );
          return;
        }
        handler.resolve(
          Response(requestOptions: opciones, statusCode: 200, data: datos),
        );
      },
    ),
  );
  return dio;
}

void main() {
  group('ResultadosContenedor.fromJson', () {
    test('lee medido, ahorro y los campos opcionales', () {
      final r = ResultadosContenedor.fromJson(resultadosJson());

      expect(r.codigo, 'PROTO-UTP');
      expect(r.nodoCodigo, 'NODO-UTP-01');
      expect(r.desde, DateTime(2026, 11, 18));
      expect(r.hasta, DateTime(2026, 11, 20));
      expect(r.zonaHoraria, 'America/Lima');

      final a = r.medido.alertas.first;
      expect(a.alertaId, 1);
      expect(a.motivo, MotivoResolucion.recolectado);
      expect(a.tiempoRespuestaMin, 0.16);
      expect(a.lecturaAlRecolectarEn!.toUtc(), DateTime.utc(2026, 11, 19, 4, 48, 5));
      expect(a.enlaceParada, 'recolectado_en');
      expect(a.turnoRutaFija, 'manana');
      expect(a.proximaPasadaFijaEn!.toUtc(), DateTime.utc(2026, 11, 19, 11));
      expect(a.esperaRutaFijaMin, 372.02);
      expect(a.esperaRealMin, 0.16);
      expect(a.esperaEvitadaMin, 371.86);
      expect(a.tieneEspera, isTrue);

      final nivelBajo = r.medido.alertas.last;
      expect(nivelBajo.motivo, MotivoResolucion.nivelBajo);
      expect(nivelBajo.tieneEspera, isFalse);
      expect(nivelBajo.enlaceParada, isNull);

      expect(r.medido.funcionamiento.lecturasTotal, 5);
      expect(r.medido.funcionamiento.lecturasPorHora.single.lecturas, 5);
      expect(r.medido.promedios.alertasConEsperaEvitada, 1);
      expect(r.medido.promedios.esperaEvitadaMin, 371.86);
      expect(r.medido.notas, hasLength(1));
      expect(r.ahorroRutas.rutas, 1);
      expect(r.ahorroRutas.distanciaBaseKm, 8.444);
      expect(r.ahorroRutas.ahorroPct, 0.0);
    });

    test('esperas y ahorro_pct en null no rompen', () {
      final r = ResultadosContenedor.fromJson(
        resultadosJson(conEspera: false, ahorroPct: null),
      );
      expect(r.medido.alertas.first.tieneEspera, isFalse);
      expect(r.medido.promedios.esperaEvitadaMin, isNull);
      expect(r.medido.promedios.alertasConEsperaEvitada, 0);
      expect(r.ahorroRutas.ahorroPct, isNull);
      expect(formatoPctDecimal(r.ahorroRutas.ahorroPct), '—');
    });

    test('sin los campos opcionales de main (backend anterior)', () {
      final json = resultadosJson()
        ..remove('nodo_codigo')
        ..remove('desde')
        ..remove('hasta');
      final medido = json['medido'] as Map<String, dynamic>;
      final alerta =
          (medido['alertas'] as List).first as Map<String, dynamic>;
      for (final campo in [
        'lectura_al_recolectar_en',
        'enlace_parada',
        'turno_ruta_fija',
        'proxima_pasada_fija_en',
        'espera_ruta_fija_min',
        'espera_real_min',
        'espera_evitada_min',
      ]) {
        alerta.remove(campo);
      }
      final r = ResultadosContenedor.fromJson(json);
      expect(r.nodoCodigo, isNull);
      expect(r.desde, isNull);
      expect(r.medido.alertas.first.tieneEspera, isFalse);
    });
  });

  test('formatos de duración, horas, % y segundos', () {
    expect(formatoDuracion(0.16), '0,2 min');
    expect(formatoDuracion(48.5), '49 min');
    expect(formatoDuracion(371.86), '6 h 12 min');
    expect(formatoDuracion(120), '2 h');
    expect(formatoDuracion(-35), '-35 min');
    expect(formatoDuracion(null), '—');
    expect(formatoHoras(372.02), '6,2 h');
    expect(formatoHoras(null), '—');
    expect(formatoPct(93), '93 %');
    expect(formatoSegundos(10.9), '10,9 s');
    expect(formatoSegundos(90), '1,5 min');
    expect(formatoDiaApi(DateTime(2026, 1, 5)), '2026-01-05');
  });

  group('RepositorioResultadosApi', () {
    test('envía codigo, desde y hasta como AAAA-MM-DD', () async {
      final pedidos = <RequestOptions>[];
      final repo = RepositorioResultadosApi(
        _dio(datos: resultadosJson(), pedidos: pedidos),
      );
      await repo.cargar(
        'PROTO-UTP',
        desde: DateTime(2026, 11, 18),
        hasta: DateTime(2026, 11, 20),
      );
      expect(pedidos.single.path, '/informes/resultados');
      expect(pedidos.single.queryParameters, {
        'codigo': 'PROTO-UTP',
        'desde': '2026-11-18',
        'hasta': '2026-11-20',
      });
    });

    test('sin fechas no envía desde/hasta', () async {
      final pedidos = <RequestOptions>[];
      await RepositorioResultadosApi(
        _dio(datos: resultadosJson(), pedidos: pedidos),
      ).cargar('PROTO-UTP');
      expect(pedidos.single.queryParameters, {'codigo': 'PROTO-UTP'});
    });

    test('404: el código no tiene sensor', () async {
      final repo = RepositorioResultadosApi(
        _dio(codigo: 404, datos: {'detail': 'Sin sensor real'}),
      );
      await expectLater(
        repo.cargar('OTRO'),
        throwsA(
          isA<ErrorResultados>()
              .having((e) => e.codigo, 'codigo', 404)
              .having(
                (e) => e.mensaje,
                'mensaje',
                'OTRO no tiene un sensor real vinculado.',
              )
              .having((e) => e.detalle, 'detalle', 'Sin sensor real'),
        ),
      );
    });
  });

  group('RepositorioResultadosMock', () {
    final hoy = DateTime(2026, 11, 20);

    test('promedios coherentes con sus alertas', () async {
      final r = await RepositorioResultadosMock(hoy: hoy).cargar('EJEMPLO');
      final p = r.medido.promedios;

      expect(p.alertas, 4);
      expect(p.recolectadas, 3);
      expect(p.resueltasPorNivelBajo, 1);
      expect(p.activas, 0);
      expect(p.tiempoRespuestaMin, closeTo((22 + 26 + 75) / 3, 1e-9));

      // Solo las dos del turno mañana tienen espera (tarde: sin horario).
      final conEspera = r.medido.alertas.where((a) => a.tieneEspera).toList();
      expect(conEspera, hasLength(2));
      expect(p.alertasConEsperaEvitada, 2);
      for (final a in conEspera) {
        expect(a.esperaRealMin, a.tiempoRespuestaMin);
        expect(
          a.esperaEvitadaMin,
          closeTo(a.esperaRutaFijaMin! - a.esperaRealMin!, 1e-9),
        );
      }
      expect(p.esperaRutaFijaMin, closeTo((1350 + 110) / 2, 1e-9));
      expect(p.esperaRealMin, closeTo((22 + 75) / 2, 1e-9));
      expect(p.esperaEvitadaMin, closeTo((1328 + 35) / 2, 1e-9));

      final tarde = r.medido.alertas.firstWhere(
        (a) => a.turnoRutaFija == 'tarde',
      );
      expect(tarde.tieneEspera, isFalse);
      expect(tarde.tiempoRespuestaMin, 26);

      // Ahorro = las dos comparaciones de ejemplo del conductor.
      expect(r.ahorroRutas.rutas, 2);
      expect(r.ahorroRutas.ahorroKm, closeTo(0.858, 1e-9));
      expect(r.medido.funcionamiento.lecturasTotal, 48 * 330);
    });

    test('el filtro de fechas recorta alertas, lecturas y rutas', () async {
      final ayer = hoy.subtract(const Duration(days: 1));
      final r = await RepositorioResultadosMock(
        hoy: hoy,
      ).cargar('EJEMPLO', desde: ayer, hasta: ayer);

      expect(r.medido.alertas.map((a) => a.alertaId), [4, 3]);
      expect(r.medido.promedios.alertasConEsperaEvitada, 1);
      expect(r.medido.funcionamiento.lecturasPorHora, hasLength(24));
      expect(r.ahorroRutas.rutas, 1);
    });

    test('sin sensor responde como el 404', () async {
      await expectLater(
        RepositorioResultadosMock(sinSensor: true).cargar('X'),
        throwsA(isA<ErrorResultados>().having((e) => e.codigo, 'c', 404)),
      );
    });
  });

  test('resultadosProvider vuelve a consultar al cambiar el filtro', () async {
    final pedidos = <RequestOptions>[];
    final contenedor = ProviderContainer(
      overrides: [
        repositorioResultadosProvider.overrideWithValue(
          RepositorioResultadosApi(
            _dio(datos: resultadosJson(), pedidos: pedidos),
          ),
        ),
        codigoContenedorResultadosProvider.overrideWithValue('PROTO-UTP'),
      ],
    );
    addTearDown(contenedor.dispose);
    final sub = contenedor.listen(resultadosProvider, (_, _) {});
    addTearDown(sub.close);

    await contenedor.read(resultadosProvider.future);
    expect(pedidos.last.queryParameters, {'codigo': 'PROTO-UTP'});

    contenedor
        .read(filtroFechasResultadosProvider.notifier)
        .elegirRango(DateTime(2026, 11, 18, 15), DateTime(2026, 11, 20));
    await contenedor.read(resultadosProvider.future);
    expect(pedidos.last.queryParameters['desde'], '2026-11-18');
    expect(pedidos.last.queryParameters['hasta'], '2026-11-20');

    contenedor.read(filtroFechasResultadosProvider.notifier).todoElHistorial();
    await contenedor.read(resultadosProvider.future);
    expect(pedidos.last.queryParameters, {'codigo': 'PROTO-UTP'});
    expect(pedidos, hasLength(3));
  });
}
