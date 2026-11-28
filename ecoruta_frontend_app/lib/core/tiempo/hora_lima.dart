/// Horas y fechas de la app, siempre en hora de Lima (America/Lima).
///
/// Perú no tiene horario de verano: Lima es UTC-5 todo el año. Toda hora o
/// fecha que se muestre pasa por aquí, así la app dice lo mismo en un
/// dispositivo configurado en UTC, en Lima o en cualquier otra zona.
///
/// Convención:
/// - Los modelos guardan **instantes** (`DateTime` que representan un
///   momento). Se leen con [HoraLima.parse]: si el texto del backend trae
///   zona (`Z`, `-05:00`), se respeta; si no la trae, es hora de Lima.
/// - Las **fechas sin hora** (p. ej. `fecha_inicio: 2026-11-20`) se guardan
///   como `DateTime(año, mes, día)` y se comparan por año/mes/día
///   ([HoraLima.parseFecha], [HoraLima.dia]).
/// - Para mostrar, [HoraLima.hora], [HoraLima.fechaHora], etc.
library;

abstract final class HoraLima {
  static const zona = 'America/Lima';

  /// Lima = UTC - 5 h, sin horario de verano.
  static const desfase = Duration(hours: 5);

  /// Reloj de Lima de [instante]: un `DateTime` UTC cuyos campos
  /// (año, mes, día, hora, minuto) son los de Lima. Solo para leer campos.
  static DateTime reloj(DateTime instante) =>
      instante.toUtc().subtract(desfase);

  /// Instante de la hora de reloj de Lima indicada.
  static DateTime instante(
    int anio, [
    int mes = 1,
    int dia = 1,
    int hora = 0,
    int minuto = 0,
    int segundo = 0,
  ]) => DateTime.utc(anio, mes, dia, hora, minuto, segundo).add(desfase);

  /// Instante de las [hora]:[minuto] de Lima del día [fecha] (se usan solo
  /// su año, mes y día).
  static DateTime enDia(DateTime fecha, int hora, [int minuto = 0]) =>
      instante(fecha.year, fecha.month, fecha.day, hora, minuto);

  /// Fecha de Lima (sin hora) de [instante], como `DateTime(año, mes, día)`.
  static DateTime dia(DateTime instante) {
    final r = reloj(instante);
    return DateTime(r.year, r.month, r.day);
  }

  /// Hoy en Lima, como `DateTime(año, mes, día)`.
  static DateTime hoy([DateTime? ahora]) => dia(ahora ?? DateTime.now());

  /// Días de calendario de Lima entre [referencia] y [instante]
  /// (0 = mismo día, 1 = el día siguiente, -1 = el anterior).
  static int diasEntre(DateTime instante, DateTime referencia) {
    final a = reloj(instante);
    final b = reloj(referencia);
    return DateTime.utc(
      a.year,
      a.month,
      a.day,
    ).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
  }

  /// Lee una fecha-hora del backend como instante. Con zona (`Z`,
  /// `-05:00`) se respeta; sin zona se toma como hora de Lima.
  static DateTime? parse(Object? valor) {
    if (valor is! String || valor.isEmpty) return null;
    final fecha = DateTime.tryParse(valor);
    if (fecha == null) return null;
    if (fecha.isUtc) return fecha;
    return DateTime.utc(
      fecha.year,
      fecha.month,
      fecha.day,
      fecha.hour,
      fecha.minute,
      fecha.second,
      fecha.millisecond,
      fecha.microsecond,
    ).add(desfase);
  }

  /// Como [parse], pero el valor es obligatorio.
  static DateTime parseRequerido(Object? valor) =>
      parse(valor) ??
      (throw FormatException('Fecha-hora inválida: $valor'));

  /// Lee una fecha sin hora (`2026-11-20`) como `DateTime(año, mes, día)`.
  static DateTime? parseFecha(Object? valor) {
    if (valor is! String || valor.isEmpty) return null;
    final fecha = DateTime.tryParse(valor);
    return fecha == null ? null : DateTime(fecha.year, fecha.month, fecha.day);
  }

  static String _dos(int n) => n.toString().padLeft(2, '0');

  /// `05:30`.
  static String hora(DateTime instante) {
    final r = reloj(instante);
    return '${_dos(r.hour)}:${_dos(r.minute)}';
  }

  /// Hora de Lima (0–23), p. ej. para el saludo o el turno.
  static int horaDelDia(DateTime instante) => reloj(instante).hour;

  /// Minutos desde la medianoche de Lima.
  static int minutosDelDia(DateTime instante) {
    final r = reloj(instante);
    return r.hour * 60 + r.minute;
  }

  /// `28/11 05:30`.
  static String fechaHora(DateTime instante) {
    final r = reloj(instante);
    return '${_dos(r.day)}/${_dos(r.month)} ${_dos(r.hour)}:${_dos(r.minute)}';
  }

  /// `28/11/2026 05:30`.
  static String fechaHoraCompleta(DateTime instante) {
    final r = reloj(instante);
    return '${_dos(r.day)}/${_dos(r.month)}/${r.year} '
        '${_dos(r.hour)}:${_dos(r.minute)}';
  }

  /// `28/11/2026`.
  static String fecha(DateTime instante) {
    final r = reloj(instante);
    return '${_dos(r.day)}/${_dos(r.month)}/${r.year}';
  }

  /// `hoy a las 05:30`, `mañana a las 05:30`, `ayer a las 23:10` o
  /// `el 30/11 a las 05:30`, según el día de Lima de [instante] respecto
  /// de [referencia].
  static String cuando(DateTime instante, DateTime referencia) {
    final r = reloj(instante);
    final h = hora(instante);
    return switch (diasEntre(instante, referencia)) {
      0 => 'hoy a las $h',
      1 => 'mañana a las $h',
      -1 => 'ayer a las $h',
      _ => 'el ${_dos(r.day)}/${_dos(r.month)} a las $h',
    };
  }
}
