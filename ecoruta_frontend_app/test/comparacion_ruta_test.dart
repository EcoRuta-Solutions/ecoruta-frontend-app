import 'package:ecoruta_frontend_app/core/tiempo/hora_lima.dart';
import 'package:dio/dio.dart';
import 'package:ecoruta_frontend_app/core/theme/app_theme.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/comparacion_ejemplo.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/generar_mi_ruta.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/modelos_comparacion.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/modelos_conductor.dart';
import 'package:ecoruta_frontend_app/features/conductor/data/repositorio_conductor.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/comparacion_ruta_providers.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/mis_rutas_controller.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/navegacion_conductor_controller.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/pantalla_comparacion_ruta.dart';
import 'package:ecoruta_frontend_app/features/conductor/presentation/tarjeta_parada_conductor.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/modelos_reportes_campo.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/repositorio_puntos_criticos.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/repositorio_reportes_campo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'modelos_comparacion_test.dart' show comparacionJson;

/// Dio que responde [datos] o falla con [codigo] y guarda la ruta pedida.
Dio _dio({Object? datos, int? codigo, List<String>? rutas}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://prueba'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (opciones, handler) {
        rutas?.add('${opciones.method} ${opciones.path}');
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

/// Conductor cuya comparación y generación responden lo configurado.
class _RepositorioFalso implements RepositorioConductor {
  _RepositorioFalso({
    ComparacionRutas? comparacion,
    this.errorComparacion,
    this.errorGenerar,
  }) : comparacion =
           comparacion ??
           comparacionEjemplo(EscenarioComparacionEjemplo.conAhorro);

  final ComparacionRutas comparacion;
  final ErrorGenerarMiRuta? errorComparacion;
  final ErrorGenerarMiRuta? errorGenerar;
  int comparaciones = 0;
  int generadas = 0;
  int consultasRutas = 0;

  @override
  Future<ComparacionRutas> comparacionMiRuta() async {
    comparaciones++;
    if (errorComparacion != null) throw errorComparacion!;
    return comparacion;
  }

  @override
  Future<ResultadoGenerarMiRuta> generarMiRuta() async {
    if (errorGenerar != null) throw errorGenerar!;
    generadas++;
    return ResultadoGenerarMiRuta(
      nroPuntos: comparacion.nroPuntos,
      metodoDistancia: comparacion.metodoDistancia,
      rutasReemplazadas: 1,
      rutaId: 77,
      comparacion: comparacion,
    );
  }

  @override
  Future<List<RutaConductor>> misRutas() async {
    consultasRutas++;
    return const [];
  }

  @override
  Future<RutaConductor> detalle(int id) => throw UnimplementedError();

  @override
  Future<RutaConductor> cambiarEstado(int id, EstadoRutaConductor estado) =>
      throw UnimplementedError();

  @override
  Future<ParadaConductor> marcarParada(
    int rutaId,
    int paradaId,
    bool recolectado,
  ) => throw UnimplementedError();
}

void main() {
  group('RepositorioConductorApi', () {
    test('GET /rutas/comparacion-mia lee la comparación', () async {
      final rutas = <String>[];
      final repo = RepositorioConductorApi(
        _dio(datos: comparacionJson(), rutas: rutas),
      );
      final c = await repo.comparacionMiRuta();
      expect(rutas, ['GET /rutas/comparacion-mia']);
      expect(c.rutaOptimizada.paradas, hasLength(2));
    });

    for (final (codigo, mensaje) in [
      (409, mensajeYaTieneRuta),
      (422, mensajeSinPuntosLlenos),
    ]) {
      test('$codigo se traduce a un mensaje claro con el detalle', () async {
        final repo = RepositorioConductorApi(
          _dio(codigo: codigo, datos: {'detail': 'texto del servidor'}),
        );
        await expectLater(
          repo.comparacionMiRuta(),
          throwsA(
            isA<ErrorGenerarMiRuta>()
                .having((e) => e.codigo, 'codigo', codigo)
                .having((e) => e.mensaje, 'mensaje', mensaje)
                .having((e) => e.detalle, 'detalle', 'texto del servidor'),
          ),
        );
      });
    }
  });

  group('RepositorioConductorMock', () {
    setUp(ReportesCampoEjemplo.reiniciar);
    tearDown(ReportesCampoEjemplo.reiniciar);

    test('por defecto compara los puntos llenos de ejemplo (ahorro 0)', () async {
      final c = await RepositorioConductorMock().comparacionMiRuta();
      expect(c.ahorro.esCero, isTrue);
      expect(c.rutaOptimizada.paradas.map((p) => p.codigo).toSet(), {
        'EJEMPLO-01',
        'EJEMPLO-02',
        'EJEMPLO-PROTO',
      });
    });

    test('generar-mia guarda el orden optimizado y devuelve la comparación', () async {
      final repo = RepositorioConductorMock(
        escenarioComparacion: EscenarioComparacionEjemplo.conAhorro,
      );
      final resultado = await repo.generarMiRuta();
      final ruta = await repo.detalle(resultado.rutaId!);

      expect(resultado.comparacion, isNotNull);
      expect(resultado.nroPuntos, 5);
      expect(
        ruta.paradas.map((p) => p.codigo),
        resultado.comparacion!.rutaOptimizada.paradas.map((p) => p.codigo),
      );
    });

    test('la vista previa trae la espera del prototipo; generar-mia no',
        () async {
      final repo = RepositorioConductorMock();
      final vista = await repo.comparacionMiRuta();
      expect(vista.espera?.principal?.codigo, 'EJEMPLO-PROTO');
      expect(vista.espera?.principal?.esperaHastaAhoraMin, 10);
      expect((await repo.generarMiRuta()).comparacion?.espera, isNull);
    });

    test('409 con una ruta en proceso hoy', () async {
      final repo = RepositorioConductorMock();
      await repo.cambiarEstado(101, EstadoRutaConductor.enProceso);
      await expectLater(
        repo.comparacionMiRuta(),
        throwsA(isA<ErrorGenerarMiRuta>().having((e) => e.codigo, 'c', 409)),
      );
    });

    test('422 sin puntos llenos', () async {
      for (final punto in RepositorioPuntosCriticosMock.todos) {
        ReportesCampoEjemplo.agregar(
          NuevoReporteCampo(
            codigoPunto: punto.codigo,
            estado: NivelLlenado.vacio,
          ),
          punto,
        );
      }
      await expectLater(
        RepositorioConductorMock().comparacionMiRuta(),
        throwsA(isA<ErrorGenerarMiRuta>().having((e) => e.codigo, 'c', 422)),
      );
    });

    test('marcar una parada guarda la hora de recolección', () async {
      final repo = RepositorioConductorMock();
      final ruta = await repo.detalle(101);
      final marcada = await repo.marcarParada(101, ruta.paradas.first.id, true);
      expect(marcada.recolectadoEn, isNotNull);
      final desmarcada = await repo.marcarParada(
        101,
        ruta.paradas.first.id,
        false,
      );
      expect(desmarcada.recolectadoEn, isNull);
    });
  });

  test('comparacionMiRutaProvider pide la vista previa al repositorio', () async {
    final repo = _RepositorioFalso();
    final contenedor = ProviderContainer(
      overrides: [repositorioConductorProvider.overrideWithValue(repo)],
    );
    addTearDown(contenedor.dispose);
    final sub = contenedor.listen(comparacionMiRutaProvider, (_, _) {});
    addTearDown(sub.close);

    final c = await contenedor.read(comparacionMiRutaProvider.future);
    expect(c.nroPuntos, 5);
    expect(repo.comparaciones, 1);
  });

  group('pantalla de comparación', () {
    Future<ProviderContainer> mostrar(
      WidgetTester tester,
      _RepositorioFalso repo,
    ) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [repositorioConductorProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    Consumer(
                      builder: (context, ref, _) => Text(
                        'Destino: '
                        '${ref.watch(navegacionConductorProvider).destino.name}',
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PantallaComparacionRuta(),
                        ),
                      ),
                      child: const Text('Abrir'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final contenedor = ProviderScope.containerOf(
        tester.element(find.text('Abrir')),
      );
      contenedor
          .read(navegacionConductorProvider.notifier)
          .seleccionar(DestinoConductor.mapa);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      return contenedor;
    }

    testWidgets('muestra las dos rutas, el ahorro estimado y el mapa', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await mostrar(tester, _RepositorioFalso());

      expect(find.text('Ruta fija (referencia)'), findsWidgets);
      expect(find.text('Ruta optimizada'), findsWidgets);
      expect(find.text('ESTIMADO'), findsOneWidget);
      expect(find.text('Estimado con datos de ejemplo'), findsOneWidget);
      expect(find.text('Ahorro de la ruta optimizada'), findsOneWidget);
      expect(find.text('0,86 km'), findsOneWidget);
      expect(find.text('2,6 min'), findsOneWidget);
      expect(find.text('9,9 %'), findsOneWidget);
      expect(find.text('8,7 km'), findsOneWidget);
      expect(find.text('7,9 km'), findsOneWidget);
      expect(find.text('51 min'), findsOneWidget);
      expect(find.text('49 min'), findsOneWidget);
      // Contenedor con sensor resaltado en el mapa y en la leyenda.
      expect(
        find.bySemanticsLabel(RegExp('contenedor con sensor')),
        findsOneWidget,
      );
      expect(find.text('Contenedor con sensor'), findsOneWidget);
      expect(find.text('Usar ruta optimizada'), findsOneWidget);
      semantica.dispose();
    });

    testWidgets('con OSRM la etiqueta dice "Estimado sobre calles reales"', (
      tester,
    ) async {
      await mostrar(
        tester,
        _RepositorioFalso(
          comparacion: ComparacionRutas.fromJson(
            comparacionJson(ahorroKm: 0.5, ahorroMin: 1.5, porcentaje: 10.7),
          ),
        ),
      );
      expect(find.text('Estimado sobre calles reales'), findsOneWidget);
      expect(find.text('PROTO-UTP'), findsWidgets);
    });

    testWidgets('ahorro 0: "Con estas paradas el orden ya era óptimo"', (
      tester,
    ) async {
      await mostrar(
        tester,
        _RepositorioFalso(
          comparacion: comparacionEjemplo(EscenarioComparacionEjemplo.sinAhorro),
        ),
      );
      expect(
        find.text('Con estas paradas el orden ya era óptimo'),
        findsOneWidget,
      );
      expect(find.text('0,00 km'), findsOneWidget);
    });

    testWidgets('porcentaje null se muestra como "—"', (tester) async {
      await mostrar(
        tester,
        _RepositorioFalso(
          comparacion: ComparacionRutas.fromJson(
            comparacionJson(porcentaje: null),
          ),
        ),
      );
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('las notas están en "¿Cómo se calcula?"', (tester) async {
      await mostrar(tester, _RepositorioFalso());
      final nota =
          '• Comparación estimada sobre el mapa: no son recorridos medidos '
          'con GPS.';
      expect(find.text(nota), findsNothing);
      await tester.tap(find.text('¿Cómo se calcula?'));
      await tester.pumpAndSettle();
      expect(find.text(nota), findsOneWidget);
    });

    testWidgets('"Usar ruta optimizada" guarda, recarga y abre "Mi ruta"', (
      tester,
    ) async {
      final repo = _RepositorioFalso();
      final contenedor = await mostrar(tester, repo);
      contenedor.listen(misRutasControllerProvider, (_, _) {});
      await contenedor.read(misRutasControllerProvider.future);
      final consultasAntes = repo.consultasRutas;

      await tester.tap(find.text('Usar ruta optimizada'));
      await tester.pumpAndSettle();

      expect(repo.generadas, 1);
      expect(find.byType(PantallaComparacionRuta), findsNothing);
      expect(find.text('Destino: miRuta'), findsOneWidget);
      expect(
        find.text('Ruta optimizada guardada con 5 puntos.'),
        findsOneWidget,
      );
      await contenedor.read(misRutasControllerProvider.future);
      expect(repo.consultasRutas, greaterThan(consultasAntes));
    });

    testWidgets('si el POST falla con 409 se queda y muestra el mensaje', (
      tester,
    ) async {
      await mostrar(
        tester,
        _RepositorioFalso(
          errorGenerar: const ErrorGenerarMiRuta(
            mensajeYaTieneRuta,
            codigo: 409,
          ),
        ),
      );
      await tester.tap(find.text('Usar ruta optimizada'));
      await tester.pumpAndSettle();

      expect(find.byType(PantallaComparacionRuta), findsOneWidget);
      expect(find.text(mensajeYaTieneRuta), findsOneWidget);
      expect(find.text('Destino: mapa', skipOffstage: false), findsOneWidget);
    });

    testWidgets('409 en la vista previa: mensaje claro, sin reintentar', (
      tester,
    ) async {
      await mostrar(
        tester,
        _RepositorioFalso(
          errorComparacion: const ErrorGenerarMiRuta(
            mensajeYaTieneRuta,
            codigo: 409,
            detalle: 'Ya tienes una ruta en proceso',
          ),
        ),
      );
      expect(find.text('No se puede armar una ruta nueva'), findsOneWidget);
      expect(find.text(mensajeYaTieneRuta), findsOneWidget);
      expect(
        find.text('Detalle del servidor: Ya tienes una ruta en proceso'),
        findsOneWidget,
      );
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text('Usar ruta optimizada'), findsNothing);

      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(PantallaComparacionRuta), findsNothing);
    });

    testWidgets('422 en la vista previa: no hay contenedores llenos', (
      tester,
    ) async {
      await mostrar(
        tester,
        _RepositorioFalso(
          errorComparacion: const ErrorGenerarMiRuta(
            mensajeSinPuntosLlenos,
            codigo: 422,
          ),
        ),
      );
      expect(find.text('Nada que recoger por ahora'), findsOneWidget);
      expect(find.text(mensajeSinPuntosLlenos), findsOneWidget);
      expect(find.text('Usar ruta optimizada'), findsNothing);
    });

    group('tarjeta de espera', () {
      // Fechas locales para no depender de la zona horaria del equipo.
      EsperaComparacion espera({
        bool conPasada = true,
        String turno = 'manana',
        List<EsperaPunto> extra = const [],
      }) => EsperaComparacion(
        turno: turno,
        horaInicioRutaFija: conPasada ? '05:30' : null,
        calculadoEn: HoraLima.instante(2026, 11, 27, 22, 10),
        puntos: [
          ...extra,
          EsperaPunto(
            codigo: 'PROTO-UTP',
            alertaCreadaEn: HoraLima.instante(2026, 11, 27, 22),
            proximaPasadaFijaEn: conPasada
                ? HoraLima.instante(2026, 11, 28, 5, 30)
                : null,
            esperaRutaFijaMin: conPasada ? 450 : null,
            esperaHastaAhoraMin: 10,
          ),
        ],
        notas: const ['proxima_pasada_fija_en es un SUPUESTO.'],
      );

      ComparacionRutas con(
        EsperaComparacion? e, {
        EscenarioComparacionEjemplo escenario =
            EscenarioComparacionEjemplo.sinAhorro,
      }) {
        final c = comparacionEjemplo(escenario);
        return ComparacionRutas(
          metodoDistancia: c.metodoDistancia,
          nroPuntos: c.nroPuntos,
          inicio: c.inicio,
          rutaFija: c.rutaFija,
          rutaOptimizada: c.rutaOptimizada,
          ahorro: c.ahorro,
          notas: c.notas,
          espera: e,
        );
      }

      final tarjeta = find.byKey(const ValueKey('tarjeta-espera'));
      Finder dentro(String texto) =>
          find.descendant(of: tarjeta, matching: find.text(texto));

      testWidgets('va arriba de todo con la pasada fija y "lo incluyes '
          'ahora"', (tester) async {
        await mostrar(tester, _RepositorioFalso(comparacion: con(espera())));

        expect(tarjeta, findsOneWidget);
        expect(
          tester.getTopLeft(tarjeta).dy,
          lessThan(tester.getTopLeft(find.text('Comparación de rutas')).dy),
        );
        expect(
          tester.getTopLeft(tarjeta).dy,
          lessThan(tester.getTopLeft(find.text('Datos de ejemplo')).dy),
        );
        expect(
          dentro(
            'Con la ruta fija, este contenedor se recogería mañana a las '
            '05:30 (en 7 h 20 min).',
          ),
          findsOneWidget,
        );
        expect(
          dentro('Según el horario del turno mañana (05:30)'),
          findsOneWidget,
        );
        // La palabra no aparece en la interfaz (las notas del backend solo
        // se ven dentro de "¿Cómo se calcula?", que está cerrado).
        expect(
          find.textContaining(RegExp('supuesto', caseSensitive: false)),
          findsNothing,
        );
        expect(dentro('Con EcoRuta, lo incluyes ahora.'), findsOneWidget);
        expect(dentro('Lleno desde hace 10 min'), findsOneWidget);
        expect(dentro('PROTO-UTP · contenedor lleno'), findsOneWidget);
      });

      testWidgets('si las rutas miden lo mismo, "el orden ya era óptimo" '
          'queda como dato secundario debajo', (tester) async {
        await mostrar(tester, _RepositorioFalso(comparacion: con(espera())));

        final optimo = find.text('Con estas paradas el orden ya era óptimo');
        expect(optimo, findsOneWidget);
        expect(
          tester.getTopLeft(optimo).dy,
          greaterThan(tester.getBottomLeft(tarjeta).dy),
        );
        final estilo = tester.widget<Text>(optimo).style!;
        expect(estilo.fontWeight, isNot(FontWeight.w700));
        expect(estilo.color, EcoColors.textoSecundario);
        expect(
          find.text('Las dos rutas miden lo mismo: 2,4 km · 22 min.'),
          findsOneWidget,
        );
        // Sin las cifras grandes de ahorro.
        expect(find.text('menos de recorrido'), findsNothing);
      });

      testWidgets('sin espera no hay tarjeta y el "óptimo" sigue de título', (
        tester,
      ) async {
        await mostrar(tester, _RepositorioFalso(comparacion: con(null)));

        expect(tarjeta, findsNothing);
        final optimo = find.text('Con estas paradas el orden ya era óptimo');
        expect(tester.widget<Text>(optimo).style!.fontWeight, FontWeight.w700);
        expect(find.text('menos de recorrido'), findsOneWidget);
      });

      testWidgets('con ahorro, la tarjeta de ahorro se mantiene completa', (
        tester,
      ) async {
        await mostrar(
          tester,
          _RepositorioFalso(
            comparacion: con(
              espera(),
              escenario: EscenarioComparacionEjemplo.conAhorro,
            ),
          ),
        );
        expect(tarjeta, findsOneWidget);
        expect(find.text('Ahorro de la ruta optimizada'), findsOneWidget);
        expect(find.text('0,86 km'), findsOneWidget);
      });

      testWidgets('sin horario del turno lo dice, sin inventar la hora', (
        tester,
      ) async {
        await mostrar(
          tester,
          _RepositorioFalso(
            comparacion: con(espera(conPasada: false, turno: 'tarde')),
          ),
        );
        expect(
          dentro(
            'Con la ruta fija, el turno Tarde no tiene horario de pasada '
            'para este contenedor.',
          ),
          findsOneWidget,
        );
        expect(dentro('Con EcoRuta, lo incluyes ahora.'), findsOneWidget);
        expect(dentro('Lleno desde hace 10 min'), findsOneWidget);
        // Sin hora de inicio, el chip nombra solo el turno.
        expect(dentro('Según el horario del turno tarde'), findsOneWidget);
      });

      test('textoSegunHorario usa turno y hora_inicio_ruta_fija', () {
        EsperaComparacion e(String turno, String? hora) => EsperaComparacion(
          turno: turno,
          horaInicioRutaFija: hora,
          calculadoEn: DateTime(2026, 11, 27),
          puntos: const [],
        );
        expect(
          textoSegunHorario(e('manana', '05:30')),
          'Según el horario del turno mañana (05:30)',
        );
        expect(
          textoSegunHorario(e('noche', '21:00')),
          'Según el horario del turno noche (21:00)',
        );
        expect(
          textoSegunHorario(e('tarde', null)),
          'Según el horario del turno tarde',
        );
        expect(textoSegunHorario(e('', null)), 'Según el horario del turno');
      });

      testWidgets('varios puntos: destaca el del sensor y nombra los demás', (
        tester,
      ) async {
        await mostrar(
          tester,
          _RepositorioFalso(
            comparacion: con(
              espera(
                extra: [
                  EsperaPunto(
                    codigo: '130101-18',
                    alertaCreadaEn: HoraLima.instante(2026, 11, 27, 21),
                    proximaPasadaFijaEn: HoraLima.instante(2026, 11, 28, 5, 30),
                    esperaRutaFijaMin: 510,
                    esperaHastaAhoraMin: 70,
                  ),
                ],
              ),
            ),
          ),
        );
        expect(dentro('PROTO-UTP · contenedor lleno'), findsOneWidget);
        expect(dentro('Lleno desde hace 10 min'), findsOneWidget);
        expect(
          dentro('También tiene alerta activa: 130101-18'),
          findsOneWidget,
        );
      });

      testWidgets('las notas de la espera están en "¿Cómo se calcula?"', (
        tester,
      ) async {
        await mostrar(tester, _RepositorioFalso(comparacion: con(espera())));
        expect(
          find.text('• proxima_pasada_fija_en es un SUPUESTO.'),
          findsNothing,
        );
        await tester.tap(find.text('¿Cómo se calcula?'));
        await tester.pumpAndSettle();
        expect(
          find.text('• proxima_pasada_fija_en es un SUPUESTO.'),
          findsOneWidget,
        );
      });
    });

    group('mapa', () {
      List<Polyline> lineas(WidgetTester tester) =>
          (tester.widget(find.byWidgetPredicate((w) => w is PolylineLayer))
                  as PolylineLayer)
              .polylines;

      Finder marcador(String etiqueta) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == etiqueta,
      );

      bool esFija(Polyline linea) => linea.color == colorRutaFija;

      testWidgets('"Ambas" por defecto: la fija debajo, gruesa, punteada y '
          'con contorno; la optimizada encima, delgada y sólida', (
        tester,
      ) async {
        await mostrar(tester, _RepositorioFalso());

        final chip = tester.widget<ChoiceChip>(
          find.byKey(const ValueKey('vista-mapa-ambas')),
        );
        expect(chip.selected, isTrue);

        final [fija, optimizada] = lineas(tester);
        // Se dibujan en este orden: la primera queda debajo.
        expect(esFija(fija), isTrue);
        expect(fija.strokeWidth, inInclusiveRange(9, 10));
        expect(fija.borderStrokeWidth, greaterThan(0));
        expect(fija.borderColor, colorContornoRutaFija);
        expect(fija.pattern.segments, isNotNull, reason: 'punteada');

        expect(optimizada.color, colorRutaOptimizada);
        expect(optimizada.strokeWidth, 4);
        expect(optimizada.borderStrokeWidth, 0);
        expect(optimizada.pattern, const StrokePattern.solid());
        expect(fija.strokeWidth, greaterThan(optimizada.strokeWidth));

        // Leyenda con los dos estilos.
        expect(
          find.text('Ruta fija (referencia): gris punteada, debajo'),
          findsOneWidget,
        );
        expect(find.text('Ruta optimizada: sólida, encima'), findsOneWidget);
      });

      testWidgets('"Ruta fija" muestra solo la fija, numerada en su orden', (
        tester,
      ) async {
        // conAhorro: la fija va 01, PROTO, 02, 04, 03; la optimizada
        // 01, PROTO, 04, 02, 03.
        await mostrar(tester, _RepositorioFalso());
        await tester.tap(find.text('Ruta fija'));
        await tester.pumpAndSettle();

        final visibles = lineas(tester);
        expect(visibles, hasLength(1));
        expect(esFija(visibles.single), isTrue);
        expect(marcador('Parada 3: EJEMPLO-02'), findsOneWidget);
        expect(marcador('Parada 4: EJEMPLO-04'), findsOneWidget);
        expect(
          find.text('Ruta fija (referencia): gris punteada, debajo'),
          findsOneWidget,
        );
        expect(find.text('Ruta optimizada: sólida, encima'), findsNothing);
      });

      testWidgets('"Optimizada" muestra solo la optimizada', (tester) async {
        await mostrar(tester, _RepositorioFalso());
        await tester.tap(find.text('Optimizada'));
        await tester.pumpAndSettle();

        final visibles = lineas(tester);
        expect(visibles, hasLength(1));
        expect(visibles.single.color, colorRutaOptimizada);
        expect(marcador('Parada 3: EJEMPLO-04'), findsOneWidget);
        expect(marcador('Parada 4: EJEMPLO-02'), findsOneWidget);
        expect(
          find.text('Ruta fija (referencia): gris punteada, debajo'),
          findsNothing,
        );

        // Volver a "Ambas" muestra de nuevo las dos.
        await tester.tap(find.text('Ambas'));
        await tester.pumpAndSettle();
        expect(lineas(tester), hasLength(2));
      });

      testWidgets('mismo orden de paradas: "Las dos rutas coinciden"', (
        tester,
      ) async {
        await mostrar(
          tester,
          _RepositorioFalso(
            comparacion: comparacionEjemplo(
              EscenarioComparacionEjemplo.sinAhorro,
            ),
          ),
        );
        expect(find.text('Las dos rutas coinciden'), findsOneWidget);
        // Aunque coincidan, las dos líneas se dibujan.
        expect(lineas(tester), hasLength(2));
      });

      testWidgets('con distinto orden no dice que coinciden', (tester) async {
        await mostrar(tester, _RepositorioFalso());
        expect(find.text('Las dos rutas coinciden'), findsNothing);
      });
    });

    test('rutasCoinciden compara el orden de las paradas', () {
      expect(
        rutasCoinciden(
          comparacionEjemplo(EscenarioComparacionEjemplo.sinAhorro),
        ),
        isTrue,
      );
      expect(
        rutasCoinciden(
          comparacionEjemplo(EscenarioComparacionEjemplo.conAhorro),
        ),
        isFalse,
      );
      // El JSON trae las paradas desordenadas; se comparan por `orden`.
      expect(
        rutasCoinciden(ComparacionRutas.fromJson(comparacionJson())),
        isTrue,
      );
    });
  });

  testWidgets('la parada recolectada muestra la hora de recolección', (
    tester,
  ) async {
    final hora = HoraLima.instante(2026, 11, 20, 8, 42);
    final ruta = crearRutasEjemplo(DateTime(2026, 11, 20)).first.copiar(
      estado: EstadoRutaConductor.enProceso,
    );
    Future<void> mostrarParada(ParadaConductor parada) async {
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
    }

    await mostrarParada(
      ruta.paradas.first.copiar(recolectado: true, recolectadoEn: hora),
    );
    expect(find.text('Recolectada a las 08:42'), findsOneWidget);

    // Sin la hora (rutas antiguas) solo dice "Recolectada".
    await mostrarParada(ruta.paradas.first.copiar(recolectado: true));
    expect(find.text('Recolectada'), findsOneWidget);
  });
}
