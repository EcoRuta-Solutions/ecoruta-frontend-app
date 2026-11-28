import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../conductor/data/modelos_conductor.dart' show etiquetaTurno;
import '../data/modelos_resultados.dart';
import '../data/repositorio_resultados.dart';
import 'resultados_providers.dart';
import 'widgets/aviso_datos_ejemplo.dart';
import 'widgets/chip_tipo_dato.dart';
import '../../../core/tiempo/hora_lima.dart';

/// Resultados del contenedor real (PROTO-UTP): lo MEDIDO con el sensor y
/// el ahorro ESTIMADO de las rutas, con filtro opcional de fechas.
class PantallaResultados extends ConsumerWidget {
  const PantallaResultados({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultados = ref.watch(resultadosProvider);
    final codigo = ref.watch(codigoContenedorResultadosProvider);
    final textos = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final margen = constraints.maxWidth < EcoLayout.anchoCompacto
            ? 16.0
            : 24.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: EcoLayout.anchoContenido,
            ),
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(resultadosProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(margen, 16, margen, 32),
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Resultados',
                        style: textos.headlineMedium?.copyWith(
                          color: EcoColors.primario,
                        ),
                      ),
                      if (AppConfig.usarDatosDeEjemplo)
                        const AvisoDatosEjemplo(),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _subtitulo(codigo, resultados.asData?.value),
                    style: textos.bodyMedium?.copyWith(
                      color: EcoColors.textoSecundario,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _FiltroFechas(),
                  const SizedBox(height: 16),
                  ...resultados.when(
                    loading: () => const [
                      Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ],
                    error: (error, _) => [
                      _Error(
                        error: error,
                        onReintentar: () => ref.invalidate(resultadosProvider),
                      ),
                    ],
                    data: (datos) => [
                      _TarjetaEsperaEvitada(promedios: datos.medido.promedios),
                      const SizedBox(height: 24),
                      _SeccionMedido(medido: datos.medido),
                      const SizedBox(height: 24),
                      _SeccionEstimado(ahorro: datos.ahorroRutas),
                      const SizedBox(height: 24),
                      _ComoSeCalcula(resultados: datos),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _subtitulo(String codigo, ResultadosContenedor? datos) {
    final nodo = datos?.nodoCodigo;
    return 'Contenedor con sensor $codigo'
        '${nodo == null || nodo.isEmpty ? '' : ' · sensor $nodo'}'
        ' · hora de Lima';
  }
}

class _FiltroFechas extends ConsumerWidget {
  const _FiltroFechas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroFechasResultadosProvider);
    final controlador = ref.read(filtroFechasResultadosProvider.notifier);

    Future<void> elegir() async {
      final hoy = HoraLima.hoy();
      final rango = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2025),
        lastDate: hoy,
        initialDateRange: filtro.esTodoElHistorial
            ? DateTimeRange(
                start: hoy.subtract(const Duration(days: 6)),
                end: hoy,
              )
            : DateTimeRange(start: filtro.desde!, end: filtro.hasta!),
        helpText: 'Elige el rango de días',
        saveText: 'Aplicar',
      );
      if (rango != null) controlador.elegirRango(rango.start, rango.end);
    }

    String dia(DateTime fecha) =>
        '${fecha.day.toString().padLeft(2, '0')}/'
        '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(
          label: const Text('Todo el historial'),
          selected: filtro.esTodoElHistorial,
          onSelected: (_) => controlador.todoElHistorial(),
        ),
        ChoiceChip(
          key: const ValueKey('filtro-rango'),
          avatar: const Icon(Icons.date_range_rounded, size: 18),
          label: Text(
            filtro.esTodoElHistorial
                ? 'Elegir fechas…'
                : '${dia(filtro.desde!)} – ${dia(filtro.hasta!)}',
          ),
          selected: !filtro.esTodoElHistorial,
          onSelected: (_) => elegir(),
        ),
      ],
    );
  }
}

class _TarjetaEsperaEvitada extends StatelessWidget {
  const _TarjetaEsperaEvitada({required this.promedios});

  final PromediosMedidos promedios;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final evitada = promedios.esperaEvitadaMin;
    final real = promedios.esperaRealMin;
    final fija = promedios.esperaRutaFijaMin;
    final n = promedios.alertasConEsperaEvitada;

    return Card(
      key: const ValueKey('tarjeta-espera-evitada'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Espera evitada',
                    style: textos.titleMedium?.copyWith(
                      color: EcoColors.textoSecundario,
                    ),
                  ),
                ),
                const Icon(
                  Icons.timer_off_outlined,
                  color: ChipTipoDato.colorMedido,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (evitada == null) ...[
              Text(
                '—',
                style: textos.displaySmall?.copyWith(
                  color: EcoColors.primario,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Todavía no hay alertas con espera calculada en este rango. '
                'Se calcula solo para alertas recolectadas en un turno con '
                'horario de ruta fija (por ejemplo, el turno tarde no lo '
                'tiene).',
                style: textos.bodyMedium,
              ),
            ] else ...[
              Text(
                formatoDuracion(evitada),
                style: textos.displaySmall?.copyWith(
                  color: EcoColors.primario,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                n == 1
                    ? 'en promedio, en 1 alerta'
                    : 'en promedio, en $n alertas',
                style: textos.bodySmall?.copyWith(
                  color: EcoColors.textoSecundario,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'El contenedor esperó ${formatoDuracion(real)} en vez de '
                '${formatoHoras(fija)}',
                style: textos.titleMedium?.copyWith(color: EcoColors.texto),
              ),
              if (evitada < 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'El valor negativo se muestra tal cual: la ruta fija '
                    'habría pasado antes.',
                    style: textos.bodySmall?.copyWith(
                      color: EcoColors.textoSecundario,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _FilaOrigen(
                tipo: TipoDato.medido,
                texto: 'Espera real: ${formatoDuracion(real)} (desde la alerta '
                    'hasta la recolección)',
              ),
              const SizedBox(height: 8),
              _FilaOrigen(
                tipo: TipoDato.segunHorario,
                texto: 'Con ruta fija: ${formatoHoras(fija)} (desde la alerta '
                    'hasta la próxima pasada)',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilaOrigen extends StatelessWidget {
  const _FilaOrigen({required this.tipo, required this.texto});

  final TipoDato tipo;
  final String texto;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      ChipTipoDato(tipo),
      Text(texto, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _EncabezadoSeccion extends StatelessWidget {
  const _EncabezadoSeccion({required this.titulo, required this.tipo});

  final String titulo;
  final TipoDato tipo;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        titulo,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: EcoColors.texto,
        ),
      ),
      ChipTipoDato(tipo),
    ],
  );
}

/// Cifra con su etiqueta dentro de una tarjeta pequeña.
class _Metrica extends StatelessWidget {
  const _Metrica({
    required this.etiqueta,
    required this.valor,
    this.detalle,
    this.color,
  });

  final String etiqueta;
  final String valor;
  final String? detalle;

  /// Borde izquierdo que marca el tipo de dato.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: EcoColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: EcoColors.borde),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barra que marca el tipo de dato (medido / estimado).
            Container(width: 4, color: color ?? EcoColors.borde),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      etiqueta,
                      style: textos.labelMedium?.copyWith(
                        color: EcoColors.textoSecundario,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      valor,
                      style: textos.headlineSmall?.copyWith(
                        color: EcoColors.primario,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (detalle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        detalle!,
                        style: textos.bodySmall?.copyWith(
                          color: EcoColors.textoSecundario,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rejilla de dos columnas (una en pantallas muy angostas).
class _Rejilla extends StatelessWidget {
  const _Rejilla({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columnas = constraints.maxWidth < 360 ? 1 : 2;
      final ancho = (constraints.maxWidth - 12 * (columnas - 1)) / columnas;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final hijo in children) SizedBox(width: ancho, child: hijo),
        ],
      );
    },
  );
}

class _SeccionMedido extends StatelessWidget {
  const _SeccionMedido({required this.medido});

  final MedidoResultados medido;

  @override
  Widget build(BuildContext context) {
    final p = medido.promedios;
    final f = medido.funcionamiento;
    final textos = Theme.of(context).textTheme;
    const color = ChipTipoDato.colorMedido;

    return Column(
      key: const ValueKey('seccion-medido'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _EncabezadoSeccion(
          titulo: 'Medido con el contenedor real',
          tipo: TipoDato.medido,
        ),
        const SizedBox(height: 12),
        _Rejilla(
          children: [
            _Metrica(
              etiqueta: 'Tiempo de respuesta',
              valor: formatoDuracion(p.tiempoRespuestaMin),
              detalle: 'Promedio, de la alerta a la recolección',
              color: color,
            ),
            _Metrica(
              etiqueta: 'Nivel al recolectar',
              valor: formatoPct(p.nivelAlRecolectarPct),
              detalle: 'Promedio de la última lectura',
              color: color,
            ),
            _Metrica(
              etiqueta: 'Intervalo entre lecturas',
              valor: formatoSegundos(p.intervaloPromedioS),
              detalle: '${f.lecturasTotal} lecturas en total',
              color: color,
            ),
            _Metrica(
              etiqueta: 'Alertas recolectadas',
              valor: '${p.recolectadas} de ${p.alertas}',
              detalle:
                  '${p.resueltasPorNivelBajo} por nivel bajo · '
                  '${p.activas} activas',
              color: color,
            ),
          ],
        ),
        if (f.primeraLectura != null) ...[
          const SizedBox(height: 8),
          Text(
            'Lecturas del ${formatoFechaHora(f.primeraLectura)} al '
            '${formatoFechaHora(f.ultimaLectura)}',
            style: textos.bodySmall?.copyWith(color: EcoColors.textoSecundario),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Alertas (${medido.alertas.length})',
          style: textos.titleMedium?.copyWith(color: EcoColors.texto),
        ),
        const SizedBox(height: 8),
        if (medido.alertas.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No hubo alertas del contenedor en este rango.',
                style: textos.bodyMedium,
              ),
            ),
          )
        else
          for (final alerta in medido.alertas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TarjetaAlerta(alerta: alerta),
            ),
      ],
    );
  }
}

class _TarjetaAlerta extends StatelessWidget {
  const _TarjetaAlerta({required this.alerta});

  final AlertaResultado alerta;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final niveles = [
      if (alerta.nivelAlCrearPct != null)
        'al crear ${formatoPct(alerta.nivelAlCrearPct)}',
      if (alerta.nivelAlRecolectarPct != null)
        'al recolectar ${formatoPct(alerta.nivelAlRecolectarPct)}',
    ];

    return Card(
      key: ValueKey('alerta-resultado-${alerta.alertaId}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Alerta #${alerta.alertaId} · '
                    '${formatoFechaHora(alerta.creadaEn)}',
                    style: textos.titleSmall?.copyWith(
                      color: EcoColors.primario,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  etiquetaMotivoResolucion(alerta.motivo),
                  style: textos.labelMedium?.copyWith(
                    color: EcoColors.textoSecundario,
                  ),
                ),
              ],
            ),
            if (niveles.isNotEmpty || alerta.tiempoRespuestaMin != null) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (niveles.isNotEmpty) 'Nivel ${niveles.join(' · ')}',
                  if (alerta.tiempoRespuestaMin != null)
                    'Respuesta ${formatoDuracion(alerta.tiempoRespuestaMin)}',
                ].join(' · '),
                style: textos.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            _EsperaAlerta(alerta: alerta),
          ],
        ),
      ),
    );
  }
}

class _EsperaAlerta extends StatelessWidget {
  const _EsperaAlerta({required this.alerta});

  final AlertaResultado alerta;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    if (alerta.tieneEspera) {
      final turno = alerta.turnoRutaFija == null
          ? ''
          : ', turno ${etiquetaTurno(alerta.turnoRutaFija)}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Espera evitada: ${formatoDuracion(alerta.esperaEvitadaMin)}',
            style: textos.bodyMedium?.copyWith(
              color: EcoColors.primario,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          _FilaOrigen(
            tipo: TipoDato.medido,
            texto: 'Esperó ${formatoDuracion(alerta.esperaRealMin)}',
          ),
          const SizedBox(height: 4),
          _FilaOrigen(
            tipo: TipoDato.segunHorario,
            texto:
                'Con ruta fija: ${formatoHoras(alerta.esperaRutaFijaMin)}'
                ' (pasada ${formatoFechaHora(alerta.proximaPasadaFijaEn)}'
                '$turno)',
          ),
        ],
      );
    }
    final motivo = switch (alerta.motivo) {
      MotivoResolucion.nivelBajo =>
        'Sin espera: se cerró porque el nivel bajó, sin recolección.',
      MotivoResolucion.activa => 'Alerta activa: aún no se recolecta.',
      _ when alerta.enlaceParada == null =>
        'Sin espera calculada: no se enlazó con una parada recolectada.',
      _ when alerta.turnoRutaFija != null =>
        'Sin espera calculada: el turno '
            '${etiquetaTurno(alerta.turnoRutaFija)} no tiene horario de '
            'ruta fija.',
      _ => 'Sin espera calculada.',
    };
    return Text(
      motivo,
      style: textos.bodySmall?.copyWith(color: EcoColors.textoSecundario),
    );
  }
}

class _SeccionEstimado extends StatelessWidget {
  const _SeccionEstimado({required this.ahorro});

  final AhorroRutas ahorro;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    const color = ChipTipoDato.colorEstimado;

    return Column(
      key: const ValueKey('seccion-estimado'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _EncabezadoSeccion(
          titulo: 'Estimado',
          tipo: TipoDato.estimado,
        ),
        const SizedBox(height: 4),
        Text(
          'Ahorro acumulado de las rutas optimizadas frente a la ruta base '
          'de referencia (no es la ruta real de la municipalidad).',
          style: textos.bodySmall?.copyWith(color: EcoColors.textoSecundario),
        ),
        const SizedBox(height: 12),
        if (ahorro.rutas == 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Aún no hay rutas guardadas con comparación en este rango.',
                style: textos.bodyMedium,
              ),
            ),
          )
        else
          _Rejilla(
            children: [
              _Metrica(
                etiqueta: 'Ahorro de recorrido',
                valor: formatoKmResultados(ahorro.ahorroKm),
                detalle: formatoPctDecimal(ahorro.ahorroPct),
                color: color,
              ),
              _Metrica(
                etiqueta: 'Ahorro de tiempo',
                valor: formatoDuracion(ahorro.ahorroMin),
                detalle: ahorro.rutas == 1
                    ? 'En 1 ruta guardada'
                    : 'En ${ahorro.rutas} rutas guardadas',
                color: color,
              ),
              _Metrica(
                etiqueta: 'Ruta base de referencia',
                valor: formatoKmResultados(ahorro.distanciaBaseKm),
                detalle: 'Suma de las rutas',
                color: color,
              ),
              _Metrica(
                etiqueta: 'Ruta optimizada',
                valor: formatoKmResultados(ahorro.distanciaOptimizadaKm),
                detalle: 'Suma de las rutas',
                color: color,
              ),
            ],
          ),
      ],
    );
  }
}

class _ComoSeCalcula extends StatelessWidget {
  const _ComoSeCalcula({required this.resultados});

  final ResultadosContenedor resultados;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    Widget bloque(String titulo, TipoDato tipo, List<String> notas) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              titulo,
              style: textos.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            ChipTipoDato(tipo),
          ],
        ),
        const SizedBox(height: 6),
        if (notas.isEmpty)
          Text('Sin notas del servidor.', style: textos.bodySmall)
        else
          for (final nota in notas)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('• $nota', style: textos.bodySmall),
            ),
      ],
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.help_outline_rounded),
        title: const Text('¿Cómo se calcula?'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bloque('Medido', TipoDato.medido, resultados.medido.notas),
          const SizedBox(height: 12),
          bloque('Estimado', TipoDato.estimado, resultados.ahorroRutas.notas),
          const SizedBox(height: 12),
          Text(
            'Zona horaria: ${resultados.zonaHoraria}.',
            style: textos.bodySmall?.copyWith(
              color: EcoColors.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.error, required this.onReintentar});

  final Object error;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    final resultado = error is ErrorResultados ? error as ErrorResultados : null;
    final sinSensor = resultado?.codigo == 404;
    final textos = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              sinSensor ? Icons.sensors_off_rounded : Icons.cloud_off_rounded,
              size: 40,
              color: EcoColors.textoSecundario,
            ),
            const SizedBox(height: 12),
            Text(
              resultado?.mensaje ??
                  'No se pudieron cargar los resultados. Inténtalo de nuevo.',
              textAlign: TextAlign.center,
              style: textos.bodyLarge,
            ),
            if (resultado?.detalle != null) ...[
              const SizedBox(height: 6),
              Text(
                'Detalle del servidor: ${resultado!.detalle}',
                textAlign: TextAlign.center,
                style: textos.bodySmall?.copyWith(
                  color: EcoColors.textoSecundario,
                ),
              ),
            ],
            if (!sinSensor) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
