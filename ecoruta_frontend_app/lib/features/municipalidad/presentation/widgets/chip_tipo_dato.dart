import 'package:flutter/material.dart';

/// De dónde sale un dato: medido por el contenedor real, estimado sobre el
/// mapa o según el horario del turno (p. ej. la hora de paso de la ruta
/// fija).
enum TipoDato { medido, estimado, segunHorario }

/// Etiqueta que distingue lo MEDIDO de lo ESTIMADO (o lo que sale del
/// horario del turno). Además del
/// color, cambia el ícono y el estilo (sólido / con borde) para que se lea
/// sin depender del color.
class ChipTipoDato extends StatelessWidget {
  const ChipTipoDato(this.tipo, {this.texto, super.key});

  final TipoDato tipo;

  /// Texto opcional en lugar del nombre del tipo.
  final String? texto;

  /// Verde azulado más oscuro que el acento, para contraste con texto blanco.
  static const colorMedido = Color(0xFF0B7F73);
  static const colorEstimado = Color(0xFF8A5A00);
  static const colorSegunHorario = Color(0xFF6B5CA5);

  @override
  Widget build(BuildContext context) {
    final (color, icono, nombre, solido) = switch (tipo) {
      TipoDato.medido => (
        colorMedido,
        Icons.sensors_rounded,
        'MEDIDO',
        true,
      ),
      TipoDato.estimado => (
        colorEstimado,
        Icons.calculate_outlined,
        'ESTIMADO',
        false,
      ),
      TipoDato.segunHorario => (
        colorSegunHorario,
        Icons.schedule_outlined,
        'SEGÚN HORARIO DEL TURNO',
        false,
      ),
    };
    final etiqueta = texto ?? nombre;
    return Semantics(
      label: 'Dato $etiqueta',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: solido ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: solido ? 0 : 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 14, color: solido ? Colors.white : color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                etiqueta,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: solido ? Colors.white : color,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
