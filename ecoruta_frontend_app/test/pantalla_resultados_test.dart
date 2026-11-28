import 'package:ecoruta_frontend_app/core/config/mostrar_demo.dart';
import 'package:ecoruta_frontend_app/core/theme/app_theme.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/modelos_resultados.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/data/repositorio_resultados.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/presentation/navegacion_controller.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/presentation/pantalla_mas.dart';
import 'package:ecoruta_frontend_app/features/municipalidad/presentation/pantalla_resultados.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'modelos_resultados_test.dart' show resultadosJson;

/// Responde lo configurado y guarda cada consulta.
class _RepositorioFalso implements RepositorioResultados {
  _RepositorioFalso({this.datos, this.error});

  final ResultadosContenedor? datos;
  final ErrorResultados? error;
  final consultas = <({String codigo, DateTime? desde, DateTime? hasta})>[];

  @override
  Future<ResultadosContenedor> cargar(
    String codigo, {
    DateTime? desde,
    DateTime? hasta,
  }) async {
    consultas.add((codigo: codigo, desde: desde, hasta: hasta));
    if (error != null) throw error!;
    return datos!;
  }
}

Future<void> _mostrar(WidgetTester tester, RepositorioResultados repo) async {
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        repositorioResultadosProvider.overrideWithValue(repo),
        codigoContenedorResultadosProvider.overrideWithValue('PROTO-UTP'),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: PantallaResultados()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tarjeta principal: espera evitada y "esperó X en vez de Y"', (
    tester,
  ) async {
    await _mostrar(
      tester,
      _RepositorioFalso(datos: ResultadosContenedor.fromJson(resultadosJson())),
    );

    final tarjeta = find.byKey(const ValueKey('tarjeta-espera-evitada'));
    expect(
      find.descendant(of: tarjeta, matching: find.text('Espera evitada')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tarjeta, matching: find.text('6 h 12 min')),
      findsOneWidget,
    );
    expect(
      find.text('El contenedor esperó 0,2 min en vez de 6,2 h'),
      findsOneWidget,
    );
    // X es MEDIDO e Y sale del horario del turno.
    expect(
      find.descendant(of: tarjeta, matching: find.text('MEDIDO')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: tarjeta,
        matching: find.text('SEGÚN HORARIO DEL TURNO'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: tarjeta,
        matching: find.text(
          'Con ruta fija: 6,2 h (desde la alerta hasta la próxima pasada)',
        ),
      ),
      findsOneWidget,
    );
    // Las marcas MEDIDO y ESTIMADO no cambian; "supuesto" no aparece.
    expect(find.text('MEDIDO'), findsWidgets);
    expect(find.text('ESTIMADO'), findsOneWidget);
    expect(
      find.textContaining(RegExp('supuesto', caseSensitive: false)),
      findsNothing,
    );
    expect(
      find.textContaining('Contenedor con sensor PROTO-UTP · sensor NODO-UTP-01'),
      findsOneWidget,
    );
  });

  testWidgets('secciones Medido y Estimado con su etiqueta', (tester) async {
    await _mostrar(
      tester,
      _RepositorioFalso(datos: ResultadosContenedor.fromJson(resultadosJson())),
    );

    final medido = find.byKey(const ValueKey('seccion-medido'));
    expect(
      find.descendant(
        of: medido,
        matching: find.text('Medido con el contenedor real'),
      ),
      findsOneWidget,
    );
    for (final texto in [
      'Tiempo de respuesta',
      '0,2 min',
      'Nivel al recolectar',
      '93 %',
      'Intervalo entre lecturas',
      '10,9 s',
      'Alertas recolectadas',
      '1 de 2',
    ]) {
      expect(
        find.descendant(of: medido, matching: find.text(texto)),
        findsWidgets,
        reason: texto,
      );
    }
    // Lista de alertas con sus esperas o el motivo de no tenerlas.
    expect(find.text('Espera evitada: 6 h 12 min'), findsOneWidget);
    expect(find.text('Esperó 0,2 min'), findsOneWidget);
    expect(
      find.text('Sin espera: se cerró porque el nivel bajó, sin recolección.'),
      findsOneWidget,
    );

    final estimado = find.byKey(const ValueKey('seccion-estimado'));
    expect(
      find.descendant(of: estimado, matching: find.text('ESTIMADO')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: estimado, matching: find.text('0,00 km')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: estimado, matching: find.text('En 1 ruta guardada')),
      findsOneWidget,
    );
  });

  testWidgets('esperas y ahorro_pct en null se muestran como "—"', (
    tester,
  ) async {
    await _mostrar(
      tester,
      _RepositorioFalso(
        datos: ResultadosContenedor.fromJson(
          resultadosJson(conEspera: false, ahorroPct: null),
        ),
      ),
    );

    final tarjeta = find.byKey(const ValueKey('tarjeta-espera-evitada'));
    expect(
      find.descendant(of: tarjeta, matching: find.text('—')),
      findsOneWidget,
    );
    expect(find.textContaining('Todavía no hay alertas con espera'), findsOne);
    expect(
      find.text('Sin espera calculada: el turno Mañana no tiene horario de '
          'ruta fija.'),
      findsOneWidget,
    );
    final estimado = find.byKey(const ValueKey('seccion-estimado'));
    expect(
      find.descendant(of: estimado, matching: find.text('—')),
      findsOneWidget,
    );
  });

  testWidgets('las notas del backend están en "¿Cómo se calcula?"', (
    tester,
  ) async {
    await _mostrar(
      tester,
      _RepositorioFalso(datos: ResultadosContenedor.fromJson(resultadosJson())),
    );
    expect(find.text('• Datos medidos del contenedor real.'), findsNothing);

    await tester.scrollUntilVisible(find.text('¿Cómo se calcula?'), 200);
    await tester.tap(find.text('¿Cómo se calcula?'));
    await tester.pumpAndSettle();

    expect(find.text('• Datos medidos del contenedor real.'), findsOneWidget);
    expect(find.text('• Estimado sobre el mapa, no medido.'), findsOneWidget);
    expect(find.text('Zona horaria: America/Lima.'), findsOneWidget);
  });

  testWidgets('404: el código no tiene sensor, sin reintentar', (tester) async {
    await _mostrar(
      tester,
      _RepositorioFalso(
        error: const ErrorResultados(
          'PROTO-UTP no tiene un sensor real vinculado.',
          codigo: 404,
        ),
      ),
    );
    expect(
      find.text('PROTO-UTP no tiene un sensor real vinculado.'),
      findsOneWidget,
    );
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('filtro de fechas: elegir un rango y volver al historial', (
    tester,
  ) async {
    final repo = _RepositorioFalso(
      datos: ResultadosContenedor.fromJson(resultadosJson()),
    );
    await _mostrar(tester, repo);
    expect(repo.consultas.single.desde, isNull);
    expect(repo.consultas.single.codigo, 'PROTO-UTP');

    await tester.tap(find.text('Elegir fechas…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final ultima = repo.consultas.last;
    expect(ultima.hasta, hoy);
    expect(ultima.desde, hoy.subtract(const Duration(days: 6)));
    expect(find.textContaining(' – '), findsOneWidget);

    await tester.tap(find.text('Todo el historial'));
    await tester.pumpAndSettle();
    expect(repo.consultas.last.desde, isNull);
    expect(repo.consultas.last.hasta, isNull);
  });

  testWidgets('con los datos de ejemplo la pantalla es coherente', (
    tester,
  ) async {
    await _mostrar(tester, RepositorioResultadosMock());
    // (1328 + 35) / 2 = 681,5 min de espera evitada promedio.
    expect(find.text('11 h 22 min'), findsOneWidget);
    expect(
      find.text('El contenedor esperó 49 min en vez de 12,2 h'),
      findsOneWidget,
    );
    expect(
      find.text('Sin espera calculada: el turno Tarde no tiene horario de '
          'ruta fija.'),
      findsOneWidget,
    );
  });

  testWidgets('Más ofrece "Resultados del contenedor real" y lo abre', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mostrarDemoProvider.overrideWithValue(false),
          repositorioResultadosProvider.overrideWithValue(
            _RepositorioFalso(
              datos: ResultadosContenedor.fromJson(resultadosJson()),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: PantallaMas()),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Resultados del contenedor real'));
    await tester.pumpAndSettle();
    expect(find.byType(PantallaResultados), findsOneWidget);

    final contenedor = ProviderScope.containerOf(
      tester.element(find.byType(PantallaMas)),
    );
    expect(
      contenedor.read(navegacionMunicipalidadProvider).opcionMas,
      OpcionMasMunicipalidad.resultados,
    );
  });
}
