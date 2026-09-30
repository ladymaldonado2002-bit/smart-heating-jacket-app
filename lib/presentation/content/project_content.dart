import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/thermal_ramp.dart';

/// Identidad académica del trabajo de titulación.
///
/// Agrupada en un solo objeto porque es lo que da peso ante un tribunal: no son
/// datos sueltos de la app, son la ficha del trabajo. La usan la franja de
/// credibilidad de la cabecera, la sección de autoría y la portada de créditos.
@immutable
class ProjectIdentity {
  final String thesisTitle;
  final String author;
  final String career;
  final String advisor;
  final String advisorRole;
  final String institution;
  final String year;

  /// Norma bajo la que se evalúa el prototipo.
  final String standard;

  const ProjectIdentity({
    required this.thesisTitle,
    required this.author,
    required this.career,
    required this.advisor,
    required this.advisorRole,
    required this.institution,
    required this.year,
    required this.standard,
  });

  /// Línea compacta institución · carrera · año para la cabecera.
  String get credibilityLine => '$institution · $career · $year';
}

/// Objetivo del trabajo de titulación.
@immutable
class ProjectObjective {
  final String text;

  /// `true` para el objetivo general, que se presenta destacado sobre los
  /// específicos en lugar de como un punto más de la lista.
  final bool isGeneral;

  const ProjectObjective(this.text, {this.isGeneral = false});
}

/// Un eslabón de la cadena de calor: de la energía al control.
///
/// Sustituye al listado por componente: el tribunal entiende antes el sistema
/// si se le cuenta como un proceso encadenado que como un inventario de piezas.
/// El inventario vive ahora en la ficha técnica.
@immutable
class HeatChainStep {
  final IconData icon;
  final String title;
  final String description;

  /// Expresión que formaliza el paso, cuando la hay (por ejemplo `P = I²R`).
  /// Se compone en monoespaciado y con acento, como en un documento técnico.
  final String? formula;

  const HeatChainStep({
    required this.icon,
    required this.title,
    required this.description,
    this.formula,
  });
}

/// Una entrada de la ficha técnica: componente, modelo y sus atributos.
@immutable
class SpecSheet {
  final IconData icon;
  final String component;
  final String model;
  final List<(String, String)> fields;

  const SpecSheet({
    required this.icon,
    required this.component,
    required this.model,
    required this.fields,
  });
}

/// Bloque de la ficha técnica (Electrónica, Energía, Textil, Rangos térmicos).
///
/// Agrupar es lo que convierte una lista de tarjetas en una hoja de datos: el
/// lector encuentra "qué batería lleva" buscando primero el bloque Energía, no
/// recorriendo ocho tarjetas seguidas.
@immutable
class SpecGroup {
  final String title;
  final IconData icon;
  final List<SpecSheet> entries;

  const SpecGroup({
    required this.title,
    required this.icon,
    required this.entries,
  });
}

/// Objetivo de Desarrollo Sostenible al que contribuye el proyecto.
@immutable
class SustainableGoal {
  final int number;
  final String title;
  final Color color;

  /// Cómo contribuye **este** proyecto al objetivo. Sin esta frase el badge es
  /// decoración; con ella es un argumento defendible ante el tribunal.
  final String contribution;

  const SustainableGoal({
    required this.number,
    required this.title,
    required this.color,
    required this.contribution,
  });
}

/// Bloque de recomendaciones de seguridad, agrupadas por momento de uso.
@immutable
class SafetyBlock {
  final IconData icon;
  final String title;
  final List<String> items;

  const SafetyBlock({
    required this.icon,
    required this.title,
    required this.items,
  });
}

/// Contenido textual del proyecto de titulación.
///
/// Centralizado aquí, fuera de los widgets, para que las pantallas de
/// información sean puro layout y el texto se pueda revisar (o traducir) sin
/// tocar código de UI. El registro es formal: esta sección la lee un tribunal.
class ProjectContent {
  const ProjectContent._();

  // --- Identidad académica --------------------------------------------------

  static const ProjectIdentity identity = ProjectIdentity(
    // [verificar] Título exacto tal como consta en la portada de la tesis.
    thesisTitle:
        'Desarrollo de un prototipo de prenda calefactable con control '
        'electrónico para el confort térmico de trabajadores expuestos al frío',
    author: 'Lady Sarai Maldonado Chachalo',
    career: 'Ingeniería Textil',
    advisor: 'MSc. Lenin Omar Lara Castro',
    advisorRole: 'Director del trabajo de titulación',
    institution: 'Universidad Técnica del Norte',
    // [verificar] Año de sustentación.
    year: '2025',
    standard: 'ISO/IEC 25010',
  );

  // --- Descripción ----------------------------------------------------------

  static const String whatItIs =
      'Prototipo textil calefactable con hilos conductores de cobre y control '
      'electrónico, que genera calor regulable por efecto Joule para dar '
      'confort térmico a quien la lleva puesta.';

  static const String problem =
      'Los trabajadores de seguridad que cubren turnos nocturnos, entre las '
      '19:00 y las 06:00, en el cantón Cayambe se exponen de forma prolongada a '
      'temperaturas de 10 a 12 ºC. Esta exposición sostenida incrementa el '
      'riesgo de hipotermia y de afecciones respiratorias y cardiovasculares, '
      'lo que repercute tanto en su salud como en su desempeño laboral.';

  static const String solution =
      '${AppStrings.appName} es una prenda calefactable —una chompa— '
      'construida con '
      'hilos conductores de cobre y control electrónico, capaz de generar '
      'calor regulable entre 30 y 40 ºC mediante el efecto Joule. La prenda '
      'se gobierna desde el teléfono por Bluetooth, de modo que el usuario '
      'mantiene su confort térmico durante toda la jornada.';

  // --- Objetivos ------------------------------------------------------------

  /// [verificar] Reemplazar por el objetivo general y los específicos tal como
  /// están redactados en el documento de tesis. La estructura (uno general,
  /// tres específicos) ya coincide con la de la pantalla.
  static const List<ProjectObjective> objectives = [
    ProjectObjective(
      'Desarrollar un prototipo de prenda calefactable con control electrónico '
      'que contribuya al confort térmico de trabajadores expuestos al frío '
      'durante jornadas nocturnas.',
      isGeneral: true,
    ),
    ProjectObjective(
      'Diseñar el sistema textil-electrónico de calentamiento, integrando '
      'hilos conductores de cobre en la estructura de la prenda.',
    ),
    ProjectObjective(
      'Implementar el control de temperatura del prototipo y la aplicación '
      'móvil de monitoreo y regulación.',
    ),
    ProjectObjective(
      'Evaluar la usabilidad y la satisfacción del usuario conforme a la norma '
      'ISO/IEC 25010.',
    ),
  ];

  // --- Marco de evaluación --------------------------------------------------

  static const String qualityStandard =
      'El prototipo se evalúa bajo la norma ISO/IEC 25010, modelo de calidad '
      'del producto software, con énfasis en las características de usabilidad '
      'y satisfacción del usuario. La evaluación se aplica tanto a la prenda '
      'como a esta aplicación de control, entendidas como un único sistema.';

  // --- Objetivos de Desarrollo Sostenible -----------------------------------

  /// Objetivos de Desarrollo Sostenible a los que contribuye el proyecto.
  ///
  /// Los códigos de color son los **oficiales de Naciones Unidas** para cada
  /// ODS. Son la única excepción a la regla de "ningún color literal": no son
  /// estilo sino dato, identifican el objetivo igual que su número, y por eso
  /// no cambian entre el tema claro y el oscuro. El texto que va encima usa
  /// `colors.onSaturated`.
  static const List<SustainableGoal> goals = [
    SustainableGoal(
      number: 3,
      title: 'Salud y bienestar',
      color: Color(0xFF4C9F38),
      contribution:
          'Previene las enfermedades asociadas a la exposición prolongada al '
          'frío en el puesto de trabajo, en particular las afecciones '
          'respiratorias y cardiovasculares y el riesgo de hipotermia.',
    ),
    SustainableGoal(
      number: 8,
      title: 'Trabajo decente y crecimiento económico',
      color: Color(0xFFA21942),
      contribution:
          'Mejora las condiciones laborales de quienes desempeñan su jornada a '
          'la intemperie, tratando el confort térmico como parte de la '
          'seguridad y salud en el trabajo.',
    ),
    SustainableGoal(
      number: 9,
      title: 'Industria, innovación e infraestructura',
      color: Color(0xFFFD6925),
      contribution:
          'Integra electrónica embebida y estructura textil en un mismo '
          'producto, aportando una solución innovadora desde la industria '
          'textil nacional.',
    ),
    SustainableGoal(
      number: 12,
      title: 'Producción y consumo responsables',
      color: Color(0xFFBF8B2E),
      contribution:
          'Aplica calor localizado y de bajo consumo sobre el cuerpo del '
          'usuario, en lugar de climatizar ambientes completos, reduciendo la '
          'energía necesaria para obtener el mismo confort.',
    ),
  ];

  // --- Cadena de calor ------------------------------------------------------

  /// Los cinco eslabones que van de la batería al teléfono.
  static const List<HeatChainStep> heatChain = [
    HeatChainStep(
      icon: Icons.battery_charging_full_rounded,
      title: 'Energía',
      description:
          'Un power bank de 5 V alojado en la propia prenda alimenta todo el '
          'sistema durante la jornada.',
    ),
    HeatChainStep(
      icon: Icons.bolt_rounded,
      title: 'Generación de calor',
      description:
          'La corriente atraviesa los hilos conductores de cobre y, al '
          'encontrar resistencia, se transforma en calor distribuido de forma '
          'uniforme por la prenda. Es el efecto Joule.',
      formula: 'P = I²R',
    ),
    HeatChainStep(
      icon: Icons.thermostat_rounded,
      title: 'Medición',
      description:
          'El sensor DS18B20 mide la temperatura en el interior de la prenda '
          'en tiempo real y la transmite al microcontrolador por protocolo '
          '1-Wire.',
    ),
    HeatChainStep(
      icon: Icons.tune_rounded,
      title: 'Regulación',
      description:
          'El ESP32 procesa cada lectura y, mediante un módulo MOSFET, ajusta '
          'la energía entregada a los hilos, limitando la temperatura máxima '
          'por seguridad.',
    ),
    HeatChainStep(
      icon: Icons.phone_iphone_rounded,
      title: 'Control',
      description:
          'Por Bluetooth, la aplicación ${AppStrings.appName} muestra la '
          'temperatura '
          'medida, permite elegir el nivel de calor y monitorea el estado '
          'de la batería.',
    ),
  ];

  // --- Ficha técnica --------------------------------------------------------

  static const List<SpecGroup> specSheet = [
    SpecGroup(
      title: 'Electrónica',
      icon: Icons.memory_rounded,
      entries: [
        SpecSheet(
          icon: Icons.memory_rounded,
          component: 'Microcontrolador',
          model: 'ESP32 NodeMCU',
          fields: [
            ('Conectividad', 'Bluetooth + Wi-Fi'),
            ('Frecuencia', '240 MHz'),
            ('Memoria RAM', '520 KB'),
            ('Voltaje de operación', '3.3 V'),
          ],
        ),
        SpecSheet(
          icon: Icons.thermostat_rounded,
          component: 'Sensor de temperatura',
          model: 'DS18B20',
          fields: [
            ('Rango de medición', '−55 a 125 ºC'),
            ('Precisión', '±0.5 ºC'),
            ('Protocolo', '1-Wire'),
          ],
        ),
        SpecSheet(
          icon: Icons.electrical_services_rounded,
          component: 'Control de potencia',
          model: 'Módulo MOSFET',
          fields: [('Función', 'Regula la energía entregada a los hilos')],
        ),
      ],
    ),
    SpecGroup(
      title: 'Energía',
      icon: Icons.battery_charging_full_rounded,
      entries: [
        SpecSheet(
          icon: Icons.battery_charging_full_rounded,
          component: 'Batería',
          model: 'Power bank Ansty AP-039',
          fields: [
            ('Capacidad', '10 000 mAh'),
            ('Salida', '5 V / 2.1 A'),
            ('Química', 'Litio-polímero'),
          ],
        ),
        SpecSheet(
          icon: Icons.toggle_on_rounded,
          component: 'Interruptor físico',
          model: 'Switch deslizante SS-12D00',
          fields: [('Función', 'Corte de alimentación en la prenda')],
        ),
      ],
    ),
    SpecGroup(
      title: 'Textil',
      icon: Icons.checkroom_rounded,
      entries: [
        SpecSheet(
          icon: Icons.linear_scale_rounded,
          component: 'Elemento calefactor',
          model: 'Hilo conductor Protex Cu',
          fields: [
            ('Material', 'Cobre (Cu)'),
            ('Principio', 'Efecto Joule'),
          ],
        ),
        SpecSheet(
          icon: Icons.checkroom_rounded,
          component: 'Tela',
          model: 'Poliéster 100 %',
          fields: [
            ('Tejido', 'Plano, tafetán 1×1'),
            ('Gramaje', '233 g/m²'),
          ],
        ),
      ],
    ),
    SpecGroup(
      title: 'Rangos térmicos',
      icon: Icons.device_thermostat_rounded,
      entries: [
        SpecSheet(
          icon: Icons.device_thermostat_rounded,
          component: 'Temperatura interior de la prenda',
          model: '30 – 40 ºC',
          fields: [
            ('Bajo', 'Menos de 30 ºC'),
            ('Óptimo', '30 – 35 ºC'),
            ('Alto controlado', '35.1 – 40 ºC'),
            ('Riesgo de sobrecalentamiento', 'Más de 40 ºC'),
          ],
        ),
      ],
    ),
  ];

  // --- Seguridad y uso ------------------------------------------------------

  /// Los cuatro datos que resumen el prototipo, para la portada del módulo.
  ///
  /// Se **derivan** de [specSheet] y de [identity] en lugar de escribirse
  /// aparte. Es la diferencia entre un resumen y una copia: si mañana el sensor
  /// cambia de modelo, la portada cambia con la ficha y no queda anunciando un
  /// componente que ya no lleva la prenda.
  ///
  /// El rango térmico sale de [ThermalRamp], que es la misma fuente que usa el
  /// medidor: la cifra de la portada y la del instrumento no pueden discrepar.
  static List<(String, String)> get quickFacts => [
    ('Microcontrolador', _modelOf('Microcontrolador')),
    ('Sensor', _modelOf('Sensor de temperatura')),
    (
      'Rango térmico',
      '${ThermalRamp.optimalMin.round()}–${ThermalRamp.safetyMax.round()} ºC',
    ),
    ('Norma de evaluación', identity.standard),
  ];

  /// Modelo del componente con ese nombre dentro de la ficha técnica.
  ///
  /// Devuelve un guion si el componente desaparece de la ficha, en lugar de
  /// lanzar: una portada con un hueco es un fallo visible y reparable; una
  /// pantalla que revienta al abrirse, en mitad de una sustentación, no.
  static String _modelOf(String component) {
    for (final group in specSheet) {
      for (final entry in group.entries) {
        if (entry.component == component) return entry.model;
      }
    }
    return '—';
  }

  static const List<SafetyBlock> safety = [
    SafetyBlock(
      icon: Icons.checklist_rounded,
      title: 'Antes de la jornada',
      items: [
        'Cargar el power bank al 100 % para cubrir el turno completo sin '
            'quedarse sin calefacción a mitad de la noche.',
        'Verificar que la chompa se empareja correctamente por Bluetooth con '
            'la aplicación antes de salir.',
      ],
    ),
    SafetyBlock(
      icon: Icons.thermostat_auto_rounded,
      title: 'Durante el uso',
      items: [
        'El sistema limita la temperatura máxima de forma automática: el '
            'control lo ejerce el ESP32 en la propia prenda.',
        'Ajustar el nivel de calor según la sensación térmica, sin necesidad '
            'de mantenerlo siempre en el nivel más alto.',
      ],
    ),
    SafetyBlock(
      icon: Icons.notifications_active_rounded,
      title: 'Alertas del sistema',
      items: [
        'Aviso de sobrecalentamiento cuando la temperatura interior supera los '
            '40 ºC.',
        'Aviso de batería baja con antelación suficiente para reemplazar o '
            'recargar el power bank.',
      ],
    ),
    SafetyBlock(
      icon: Icons.shield_rounded,
      title: 'Límites de seguridad',
      items: [
        'No exceder el rango de 40 ºC en el interior de la prenda.',
        'El sistema puede encenderse y apagarse tanto con el switch físico de '
            'la prenda como desde la aplicación.',
      ],
    ),
  ];
}
