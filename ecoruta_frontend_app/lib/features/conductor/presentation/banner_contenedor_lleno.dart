import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../municipalidad/data/modelos_alertas_activas.dart';
import '../../municipalidad/data/modelos_reportes_campo.dart';
import '../../municipalidad/presentation/alertas_activas_providers.dart';
import '../../municipalidad/presentation/widgets/visual_llenado.dart';
import 'accesibilidad_conductor.dart';

/// Ruta de la pantalla de comparación (vista previa de la ruta optimizada).
const rutaComparacionConductor = '/conductor/comparacion';

/// Aviso "Contenedor lleno" del inicio del conductor. Solo aparece cuando
/// hay alertas activas; "Ver ruta optimizada" abre la comparación entre la
/// ruta fija de referencia y la optimizada, desde donde se guarda la ruta.
class BannerContenedorLleno extends ConsumerWidget {
  const BannerContenedorLleno({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertas = ref.watch(alertasActivasProvider).asData?.value;
    if (alertas == null || alertas.isEmpty) return const SizedBox.shrink();

    final principal = _masLlena(alertas);
    final visual = visualLlenado(context, NivelLlenado.lleno);
    final textos = Theme.of(context).textTheme;
    final restantes = alertas.length - 1;

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: visual.fondo,
          border: Border(bottom: BorderSide(color: visual.color, width: 2)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(visual.icono, color: visual.color, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Contenedor lleno · ${principal.nivelTexto}',
                            style: textos.titleMedium?.copyWith(
                              color: EcoColors.texto,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            principal.direccionTexto,
                            style: textos.bodyMedium?.copyWith(
                              color: EcoColors.texto,
                            ),
                          ),
                          if (restantes > 0)
                            Text(
                              restantes == 1
                                  ? 'y 1 contenedor lleno más'
                                  : 'y $restantes contenedores llenos más',
                              style: textos.bodySmall?.copyWith(
                                color: EcoColors.textoSecundario,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                semanticaBotonConductor(
                  etiqueta:
                      'Ver ruta optimizada con los contenedores llenos',
                  child: FilledButton.icon(
                    style: estiloBotonConductor,
                    onPressed: () => context.push(rutaComparacionConductor),
                    icon: const Icon(Icons.alt_route_rounded),
                    label: const Text('Ver ruta optimizada'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La alerta con mayor llenado; las que no tienen % van al final.
AlertaActiva _masLlena(List<AlertaActiva> alertas) =>
    alertas.reduce((a, b) => (b.nivelPct ?? -1) > (a.nivelPct ?? -1) ? b : a);
