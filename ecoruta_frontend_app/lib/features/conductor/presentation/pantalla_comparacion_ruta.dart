import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../municipalidad/presentation/widgets/aviso_datos_ejemplo.dart';
import '../../municipalidad/presentation/widgets/chip_tipo_dato.dart';
import '../data/generar_mi_ruta.dart';
import '../data/modelos_comparacion.dart';
import '../data/modelos_conductor.dart' show etiquetaTurno;
import '../data/repositorio_conductor.dart';
import 'accesibilidad_conductor.dart';
import 'comparacion_ruta_providers.dart';
import 'error_conductor.dart';
import 'mis_rutas_controller.dart';
import 'navegacion_conductor_controller.dart';

const _maximoAncho = 920.0;

/// Ruta fija (referencia): gris oscuro, gruesa, punteada y con contorno.
/// Se dibuja DEBAJO de la optimizada para que se vea aunque coincidan.
const colorRutaFija = Color(0xFF4A545E);
const colorContornoRutaFija = Colors.white;
const grosorRutaFija = 9.0;
const grosorContornoRutaFija = 1.5;

/// Ruta optimizada: sólida, delgada y en el color de acento, ENCIMA de la
/// fija (se ve "dentro" de ella cuando coinciden).
const colorRutaOptimizada = EcoColors.acento;
const grosorRutaOptimizada = 4.0;

/// Qué rutas se muestran en el mapa de la comparación.
enum VistaMapaComparacion { ambas, fija, optimizada }

String etiquetaVistaMapa(VistaMapaComparacion vista) => switch (vista) {
  VistaMapaComparacion.ambas => 'Ambas',
  VistaMapaComparacion.fija => 'Ruta fija',
  VistaMapaComparacion.optimizada => 'Optimizada',
};

/// Las dos rutas visitan las paradas en el mismo orden.
bool rutasCoinciden(ComparacionRutas comparacion) {
  final fija = comparacion.rutaFija.paradas;
  final optimizada = comparacion.rutaOptimizada.paradas;
  if (fija.length != optimizada.length) return false;
  for (var i = 0; i < fija.length; i++) {
    if (fija[i].codigo != optimizada[i].codigo) return false;
  }
  return true;
}

/// Vista previa ESTIMADA de la ruta del conductor: ruta fija de referencia
/// frente a la optimizada, con el ahorro y un mapa. "Usar ruta optimizada"
/// la guarda con POST /rutas/generar-mia y abre "Mi ruta".
class PantallaComparacionRuta extends ConsumerStatefulWidget {
  const PantallaComparacionRuta({super.key});

  @override
  ConsumerState<PantallaComparacionRuta> createState() =>
      _PantallaComparacionRutaState();
}

class _PantallaComparacionRutaState
    extends ConsumerState<PantallaComparacionRuta> {
  bool _usando = false;
  ErrorGenerarMiRuta? _errorUso;

  @override
  Widget build(BuildContext context) {
    final comparacion = ref.watch(comparacionMiRutaProvider);
    final datos = comparacion.asData?.value;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: EcoColors.fondo,
        title: const Text('Ruta optimizada'),
      ),
      body: comparacion.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _EstadoError(
          error: error,
          onReintentar: () => ref.invalidate(comparacionMiRutaProvider),
        ),
        data: (datos) => _Contenido(comparacion: datos),
      ),
      bottomNavigationBar: datos == null ? null : _barraUsar(context),
    );
  }

  Widget _barraUsar(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          color: EcoColors.superficie,
          border: Border(top: BorderSide(color: EcoColors.borde)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        // heightFactor: 1 para que la barra no ocupe todo el alto.
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maximoAncho),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorUso != null) ...[
                  Text(
                    _errorUso!.mensaje,
                    style: textos.bodyMedium?.copyWith(
                      color: EcoColors.critico,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_errorUso!.detalle != null)
                    Text(
                      'Detalle del servidor: ${_errorUso!.detalle}',
                      style: textos.bodySmall?.copyWith(
                        color: EcoColors.textoSecundario,
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                semanticaBotonConductor(
                  etiqueta: _usando
                      ? 'Guardando la ruta optimizada'
                      : 'Usar ruta optimizada',
                  child: FilledButton.icon(
                    style: estiloBotonConductor,
                    onPressed: _usando ? null : _usarRutaOptimizada,
                    icon: _usando
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _usando ? 'Guardando ruta…' : 'Usar ruta optimizada',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _usarRutaOptimizada() async {
    setState(() {
      _usando = true;
      _errorUso = null;
    });
    try {
      final resultado = await ref
          .read(repositorioConductorProvider)
          .generarMiRuta();
      // Sin caché: "Mi ruta" vuelve a pedir las rutas y muestra la nueva.
      ref.invalidate(misRutasControllerProvider);
      final rutaId = resultado.rutaId;
      if (rutaId != null) ref.invalidate(detalleRutaProvider(rutaId));
      ref
          .read(navegacionConductorProvider.notifier)
          .seleccionar(DestinoConductor.miRuta);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              resultado.nroPuntos == 1
                  ? 'Ruta optimizada guardada con 1 punto.'
                  : 'Ruta optimizada guardada con '
                        '${resultado.nroPuntos} puntos.',
            ),
          ),
        );
      await Navigator.of(context).maybePop();
    } on ErrorGenerarMiRuta catch (error) {
      if (mounted) setState(() => _errorUso = error);
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorUso = const ErrorGenerarMiRuta(
            'No se pudo guardar la ruta. Inténtalo de nuevo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _usando = false);
    }
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.comparacion});

  final ComparacionRutas comparacion;

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final margen = ancho < EcoLayout.anchoCompacto ? 16.0 : 24.0;
    final textos = Theme.of(context).textTheme;
    final ancha = ancho >= 760;
    final fija = _TarjetaRecorrido(
      titulo: 'Ruta fija (referencia)',
      recorrido: comparacion.rutaFija,
      color: colorRutaFija,
      esFija: true,
    );
    final optimizada = _TarjetaRecorrido(
      titulo: 'Ruta optimizada',
      recorrido: comparacion.rutaOptimizada,
      color: colorRutaOptimizada,
      esFija: false,
    );

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: margen, vertical: 20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maximoAncho),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // La espera evitada va arriba de todo cuando hay alertas
                // de sensor activas.
                if (comparacion.espera?.principal != null) ...[
                  TarjetaEsperaComparacion(espera: comparacion.espera!),
                  const SizedBox(height: 16),
                ],
                if (AppConfig.usarDatosDeEjemplo) ...[
                  const AvisoDatosEjemplo(),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Comparación de rutas',
                      style: textos.titleLarge?.copyWith(
                        color: EcoColors.primario,
                      ),
                    ),
                    const ChipTipoDato(TipoDato.estimado),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${comparacion.nroPuntos == 1 ? '1 contenedor lleno' : '${comparacion.nroPuntos} contenedores llenos'}'
                  ' · las dos rutas salen de ${comparacion.inicio.codigo}',
                  style: textos.bodyMedium?.copyWith(
                    color: EcoColors.textoSecundario,
                  ),
                ),
                const SizedBox(height: 16),
                _TarjetaAhorro(
                  comparacion: comparacion,
                  // Con la espera arriba, "el orden ya era óptimo" pasa a
                  // ser un dato secundario.
                  secundario: comparacion.espera?.principal != null,
                ),
                const SizedBox(height: 16),
                _MapaComparacion(comparacion: comparacion),
                const SizedBox(height: 16),
                if (ancha)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: fija),
                      const SizedBox(width: 16),
                      Expanded(child: optimizada),
                    ],
                  )
                else ...[
                  fija,
                  const SizedBox(height: 16),
                  optimizada,
                ],
                const SizedBox(height: 16),
                _ComoSeCalcula(comparacion: comparacion),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Etiqueta del ahorro según cómo se midieron las distancias.
String etiquetaAhorro(String metodo) => switch (metodo) {
  'osrm' => 'Estimado sobre calles reales',
  'osrm_parcial' => 'Estimado sobre calles reales (en parte)',
  'haversine_aprox' => 'Estimado en línea recta corregida',
  'ejemplo' => 'Estimado con datos de ejemplo',
  _ => 'Estimado',
};

class _TarjetaAhorro extends StatelessWidget {
  const _TarjetaAhorro({required this.comparacion, this.secundario = false});

  final ComparacionRutas comparacion;

  /// Si las rutas miden lo mismo, se muestra en una línea discreta.
  final bool secundario;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final ahorro = comparacion.ahorro;
    if (secundario && ahorro.esCero) {
      return Card(
        key: const ValueKey('tarjeta-ahorro'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChipTipoDato(
                TipoDato.estimado,
                texto: etiquetaAhorro(comparacion.metodoDistancia),
              ),
              const SizedBox(height: 8),
              Text(
                'Con estas paradas el orden ya era óptimo',
                style: textos.bodyMedium?.copyWith(
                  color: EcoColors.textoSecundario,
                ),
              ),
              Text(
                'Las dos rutas miden lo mismo: '
                '${formatoKm(comparacion.rutaFija.distanciaKm)} · '
                '${formatoMinutos(comparacion.rutaFija.duracionMin)}.',
                style: textos.bodySmall?.copyWith(
                  color: EcoColors.textoSecundario,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final negativo = !ahorro.esCero && ahorro.km < 0;
    final titulo = ahorro.esCero
        ? 'Con estas paradas el orden ya era óptimo'
        : negativo
        ? 'La ruta optimizada sale más larga en este caso'
        : 'Ahorro de la ruta optimizada';

    return Card(
      key: const ValueKey('tarjeta-ahorro'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChipTipoDato(
              TipoDato.estimado,
              texto: etiquetaAhorro(comparacion.metodoDistancia),
            ),
            const SizedBox(height: 12),
            Text(
              titulo,
              style: textos.titleMedium?.copyWith(
                color: EcoColors.primario,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _Cifra(
                  valor: '${formatoDecimal(ahorro.km, 2)} km',
                  etiqueta: 'menos de recorrido',
                ),
                _Cifra(
                  valor: '${formatoDecimal(ahorro.minutos)} min',
                  etiqueta: 'menos de tiempo',
                ),
                _Cifra(
                  valor: formatoPorcentaje(ahorro.porcentaje),
                  etiqueta: 'sobre la ruta fija',
                ),
              ],
            ),
            if (negativo) ...[
              const SizedBox(height: 8),
              Text(
                'El valor negativo se muestra tal cual: la ruta de '
                'referencia resultó más corta.',
                style: textos.bodySmall?.copyWith(
                  color: EcoColors.textoSecundario,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tarjeta destacada con la espera del contenedor lleno: cuándo pasaría la
/// ruta fija (según el horario del turno) frente a recogerlo
/// ahora con EcoRuta.
class TarjetaEsperaComparacion extends StatelessWidget {
  const TarjetaEsperaComparacion({required this.espera, super.key});

  final EsperaComparacion espera;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final punto = espera.principal!;
    final pasada = punto.proximaPasadaFijaEn;
    final otros = [
      for (final p in espera.puntos)
        if (p != punto) p.codigo,
    ];
    final String rutaFija;
    if (pasada == null) {
      rutaFija =
          'Con la ruta fija, el turno ${etiquetaTurno(espera.turno)} no tiene '
          'horario de pasada para este contenedor.';
    } else {
      final faltan = pasada.difference(espera.calculadoEn).inSeconds / 60;
      final cuando = formatoCuando(pasada, espera.calculadoEn);
      rutaFija = faltan > 0
          ? 'Con la ruta fija, este contenedor se recogería $cuando '
                '(en ${formatoEspera(faltan)}).'
          : 'Con la ruta fija, este contenedor se habría recogido $cuando '
                '(hace ${formatoEspera(faltan)}).';
    }

    return Card(
      key: const ValueKey('tarjeta-espera'),
      color: EcoColors.primario,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  punto.esConSensor
                      ? Icons.sensors_rounded
                      : Icons.delete_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${punto.codigo} · contenedor lleno',
                    style: textos.labelLarge?.copyWith(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              rutaFija,
              style: textos.titleMedium?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 8),
            _ChipSobreOscuro(
              child: ChipTipoDato(
                TipoDato.segunHorario,
                texto: textoSegunHorario(espera),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Con EcoRuta, lo incluyes ahora.',
              style: textos.headlineSmall?.copyWith(
                color: EcoColors.acento,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Lleno desde hace ${formatoEspera(punto.esperaHastaAhoraMin)}',
              style: textos.bodyLarge?.copyWith(color: Colors.white),
            ),
            if (otros.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                otros.length == 1
                    ? 'También tiene alerta activa: ${otros.single}'
                    : 'También tienen alerta activa: ${otros.join(', ')}',
                style: textos.bodySmall?.copyWith(color: Colors.white70),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `Según el horario del turno mañana (05:30)`, con `turno` y
/// `hora_inicio_ruta_fija` del backend. Sin hora (turno sin horario), solo
/// el turno.
String textoSegunHorario(EsperaComparacion espera) {
  final turno = espera.turno.isEmpty
      ? ''
      : ' ${etiquetaTurno(espera.turno).toLowerCase()}';
  final hora = espera.horaInicioRutaFija;
  return 'Según el horario del turno$turno'
      '${hora == null || hora.isEmpty ? '' : ' ($hora)'}';
}

/// Fondo claro detrás del chip para que se lea sobre la tarjeta oscura.
class _ChipSobreOscuro extends StatelessWidget {
  const _ChipSobreOscuro({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.valor, required this.etiqueta});

  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          valor,
          style: textos.headlineSmall?.copyWith(
            color: EcoColors.primario,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          etiqueta,
          style: textos.bodySmall?.copyWith(color: EcoColors.textoSecundario),
        ),
      ],
    );
  }
}

class _MapaComparacion extends StatefulWidget {
  const _MapaComparacion({required this.comparacion});

  final ComparacionRutas comparacion;

  @override
  State<_MapaComparacion> createState() => _MapaComparacionState();
}

class _MapaComparacionState extends State<_MapaComparacion> {
  VistaMapaComparacion _vista = VistaMapaComparacion.ambas;

  @override
  Widget build(BuildContext context) {
    final comparacion = widget.comparacion;
    LatLng punto(ParadaComparacion p) => LatLng(p.lat, p.lon);
    final fija = [for (final p in comparacion.rutaFija.paradas) punto(p)];
    final optimizada = [
      for (final p in comparacion.rutaOptimizada.paradas) punto(p),
    ];
    final todos = [...fija, ...optimizada];
    final textos = Theme.of(context).textTheme;

    if (todos.isEmpty) return const SizedBox.shrink();
    final unico = todos.every(
      (p) =>
          p.latitude == todos.first.latitude &&
          p.longitude == todos.first.longitude,
    );
    final verFija = _vista != VistaMapaComparacion.optimizada;
    final verOptimizada = _vista != VistaMapaComparacion.fija;
    final coinciden = rutasCoinciden(comparacion);
    // Los números siguen el orden de la ruta que se está viendo.
    final paradasNumeradas = _vista == VistaMapaComparacion.fija
        ? comparacion.rutaFija.paradas
        : comparacion.rutaOptimizada.paradas;
    final descripcion = switch (_vista) {
      VistaMapaComparacion.ambas =>
        'Mapa con la ruta fija en gris punteado debajo y la ruta optimizada '
            'en color encima',
      VistaMapaComparacion.fija => 'Mapa con solo la ruta fija',
      VistaMapaComparacion.optimizada => 'Mapa con solo la ruta optimizada',
    };
    final orden = _vista == VistaMapaComparacion.fija
        ? 'Los números siguen el orden de la ruta fija.'
        : 'Los números siguen el orden de la ruta optimizada.';
    final superpuestas = _vista == VistaMapaComparacion.ambas
        ? ' Donde las dos rutas pasan por el mismo tramo, la optimizada se '
              've dentro de la fija.'
        : '';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 320,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Semantics(
                    label: descripcion,
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: todos.first,
                        initialZoom: 15,
                        initialCameraFit: unico
                            ? null
                            : CameraFit.coordinates(
                                coordinates: todos,
                                // Margen superior para los chips de vista.
                                padding: const EdgeInsets.fromLTRB(
                                  48,
                                  72,
                                  48,
                                  56,
                                ),
                              ),
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'com.ecoruta.app.ecoruta_frontend_app',
                        ),
                        // Orden de dibujo: primero la fija (debajo, gruesa),
                        // luego la optimizada (encima, delgada).
                        PolylineLayer(
                          polylines: [
                            if (verFija && fija.length > 1)
                              Polyline(
                                points: fija,
                                strokeWidth: grosorRutaFija,
                                color: colorRutaFija,
                                borderStrokeWidth: grosorContornoRutaFija,
                                borderColor: colorContornoRutaFija,
                                pattern: StrokePattern.dashed(
                                  segments: const [14, 8],
                                ),
                              ),
                            if (verOptimizada && optimizada.length > 1)
                              Polyline(
                                points: optimizada,
                                strokeWidth: grosorRutaOptimizada,
                                color: colorRutaOptimizada,
                              ),
                          ],
                        ),
                        MarkerLayer(
                          markers: [
                            for (final parada in paradasNumeradas)
                              Marker(
                                point: punto(parada),
                                width: parada.esConSensor ? 150 : 40,
                                height: parada.esConSensor ? 76 : 40,
                                child: _MarcadorParada(parada: parada),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final vista in VistaMapaComparacion.values)
                        ChoiceChip(
                          key: ValueKey('vista-mapa-${vista.name}'),
                          label: Text(etiquetaVistaMapa(vista)),
                          selected: _vista == vista,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          elevation: 2,
                          backgroundColor: EcoColors.superficie,
                          selectedColor: EcoColors.primario,
                          labelStyle: textos.labelMedium?.copyWith(
                            color: _vista == vista
                                ? Colors.white
                                : EcoColors.texto,
                            fontWeight: FontWeight.w700,
                          ),
                          onSelected: (_) => setState(() => _vista = vista),
                        ),
                    ],
                  ),
                ),
                if (coinciden)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      key: const ValueKey('rutas-coinciden'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: EcoColors.primario.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.merge_type_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Las dos rutas coinciden',
                            style: textos.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  children: [
                    if (verFija)
                      const _Leyenda(
                        esFija: true,
                        texto: 'Ruta fija (referencia): gris punteada, debajo',
                      ),
                    if (verOptimizada)
                      const _Leyenda(
                        esFija: false,
                        texto: 'Ruta optimizada: sólida, encima',
                      ),
                    if (comparacion.incluyeContenedorConSensor)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.sensors_rounded,
                            size: 18,
                            color: ChipTipoDato.colorMedido,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Contenedor con sensor',
                            style: textos.labelMedium,
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '$orden$superpuestas Las líneas unen las paradas en recta, '
                  'solo como guía; los km y minutos son los calculados por el '
                  'servidor.',
                  style: textos.bodySmall?.copyWith(
                    color: EcoColors.textoSecundario,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MarcadorParada extends StatelessWidget {
  const _MarcadorParada({required this.parada});

  final ParadaComparacion parada;

  @override
  Widget build(BuildContext context) {
    final circulo = Container(
      width: parada.esConSensor ? 40 : 32,
      height: parada.esConSensor ? 40 : 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: parada.esConSensor
            ? ChipTipoDato.colorMedido
            : EcoColors.primario,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)],
      ),
      child: Text(
        '${parada.orden}',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final etiqueta = 'Parada ${parada.orden}: ${parada.codigo}'
        '${parada.esConSensor ? ', contenedor con sensor' : ''}';
    if (!parada.esConSensor) {
      return Semantics(label: etiqueta, excludeSemantics: true, child: circulo);
    }
    // El contenedor con sensor lleva su código debajo del círculo.
    return Semantics(
      label: etiqueta,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 18),
          circulo,
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: ChipTipoDato.colorMedido,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sensors_rounded, size: 11, color: Colors.white),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    parada.codigo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.esFija, required this.texto});

  final bool esFija;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _MuestraLinea(esFija: esFija),
      const SizedBox(width: 6),
      Text(texto, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

/// Muestra de la línea con el mismo estilo que en el mapa: la fija gruesa,
/// punteada y con contorno; la optimizada delgada y sólida. Va sobre un
/// fondo claro, como el del mapa, para que se vea el contorno blanco.
class _MuestraLinea extends StatelessWidget {
  const _MuestraLinea({required this.esFija});

  final bool esFija;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey(esFija ? 'muestra-fija' : 'muestra-optimizada'),
    width: 38,
    height: 16,
    padding: const EdgeInsets.symmetric(horizontal: 2),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFE8ECEF),
      borderRadius: BorderRadius.circular(4),
    ),
    child: esFija
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 9,
                  height: grosorRutaFija + 2 * grosorContornoRutaFija,
                  decoration: BoxDecoration(
                    color: colorRutaFija,
                    border: Border.all(
                      color: colorContornoRutaFija,
                      width: grosorContornoRutaFija,
                    ),
                  ),
                ),
            ],
          )
        : Container(height: grosorRutaOptimizada, color: colorRutaOptimizada),
  );
}

class _TarjetaRecorrido extends StatelessWidget {
  const _TarjetaRecorrido({
    required this.titulo,
    required this.recorrido,
    required this.color,
    required this.esFija,
  });

  final String titulo;
  final RecorridoComparacion recorrido;
  final Color color;
  final bool esFija;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Card(
      key: ValueKey('recorrido-$titulo'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _MuestraLinea(esFija: esFija),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titulo,
                    style: textos.titleMedium?.copyWith(
                      color: EcoColors.primario,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (recorrido.descripcion.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                recorrido.descripcion,
                style: textos.bodySmall?.copyWith(
                  color: EcoColors.textoSecundario,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _Dato(
                  icono: Icons.straighten_rounded,
                  texto: formatoKm(recorrido.distanciaKm),
                ),
                _Dato(
                  icono: Icons.schedule_outlined,
                  texto: formatoMinutos(recorrido.duracionMin),
                ),
                _Dato(
                  icono: Icons.location_on_outlined,
                  texto: recorrido.paradas.length == 1
                      ? '1 parada'
                      : '${recorrido.paradas.length} paradas',
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final parada in recorrido.paradas)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: parada.esConSensor
                          ? ChipTipoDato.colorMedido
                          : color,
                      child: Text(
                        '${parada.orden}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  parada.codigo,
                                  style: textos.labelLarge?.copyWith(
                                    color: EcoColors.primario,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (parada.esConSensor) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.sensors_rounded,
                                  size: 16,
                                  color: ChipTipoDato.colorMedido,
                                  semanticLabel: 'Contenedor con sensor',
                                ),
                              ],
                            ],
                          ),
                          if (parada.nombre.isNotEmpty)
                            Text(parada.nombre, style: textos.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icono, size: 18, color: EcoColors.textoSecundario),
      const SizedBox(width: 6),
      Text(
        texto,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: EcoColors.texto,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class _ComoSeCalcula extends StatelessWidget {
  const _ComoSeCalcula({required this.comparacion});

  final ComparacionRutas comparacion;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final puntos = [
      etiquetaMetodoDistancia(comparacion.metodoDistancia),
      if (comparacion.inicio.criterio.isNotEmpty)
        'Inicio (${comparacion.inicio.codigo}): ${comparacion.inicio.criterio}',
      ...comparacion.notas,
      ...?comparacion.espera?.notas,
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.help_outline_rounded),
        title: const Text('¿Cómo se calcula?'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final texto in puntos)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('• $texto', style: textos.bodySmall),
            ),
        ],
      ),
    );
  }
}

class _EstadoError extends StatelessWidget {
  const _EstadoError({required this.error, required this.onReintentar});

  final Object error;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final ruta = error is ErrorGenerarMiRuta ? error as ErrorGenerarMiRuta : null;
    if (ruta == null) registrarErrorCargaConductor(error);
    final (icono, titulo) = switch (ruta?.codigo) {
      409 => (Icons.route_rounded, 'No se puede armar una ruta nueva'),
      422 => (Icons.check_circle_outline_rounded, 'Nada que recoger por ahora'),
      _ => (Icons.cloud_off_rounded, 'No se pudo cargar la comparación'),
    };
    final mensaje = ruta?.mensaje ?? mensajeErrorCargaConductor(error);
    final reintentable = ruta?.codigo != 409 && ruta?.codigo != 422;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 48, color: EcoColors.textoSecundario),
              const SizedBox(height: 16),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: textos.titleMedium?.copyWith(
                  color: EcoColors.primario,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(mensaje, textAlign: TextAlign.center),
              if (ruta?.detalle != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Detalle del servidor: ${ruta!.detalle}',
                  textAlign: TextAlign.center,
                  style: textos.bodySmall?.copyWith(
                    color: EcoColors.textoSecundario,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  semanticaBotonConductor(
                    etiqueta: 'Volver',
                    child: OutlinedButton.icon(
                      style: estiloBotonConductor,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Volver'),
                    ),
                  ),
                  if (reintentable)
                    semanticaBotonConductor(
                      etiqueta: 'Reintentar cargar la comparación',
                      child: FilledButton.icon(
                        style: estiloBotonConductor,
                        onPressed: onReintentar,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reintentar'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
