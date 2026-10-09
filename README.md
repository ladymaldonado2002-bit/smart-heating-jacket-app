# ThermoJacket

**Control y monitoreo de una chaqueta de seguridad inteligente y calefactable para guardias.**

![Flutter](https://img.shields.io/badge/Flutter-SDK-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.9.2-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-M%C3%B3vil-3DDC84?logo=android&logoColor=white)
![Bluetooth LE](https://img.shields.io/badge/Bluetooth-LE-0082FC?logo=bluetooth&logoColor=white)
![Pruebas](https://img.shields.io/badge/Pruebas-198%20aprobadas-2E7D32)

## Descripción general

ThermoJacket es una aplicación móvil desarrollada con **Flutter y Dart** que actúa como interfaz de operación de una prenda calefactable. Está orientada a guardias de seguridad que trabajan en condiciones de baja temperatura y necesitan supervisar el estado térmico de la chaqueta durante su turno.

La aplicación se comunica mediante **Bluetooth Low Energy (BLE)** con un **ESP32** integrado en la prenda. El microcontrolador adquiere la temperatura del sensor **DS18B20** y transmite las lecturas a la interfaz móvil.

Sus capacidades principales son:

- **Telemetría en tiempo real:** visualización de la temperatura y de su banda térmica.
- **Control de calefacción:** encendido, apagado y selección de niveles bajo, óptimo y alto en la interfaz.
- **Supervisión del enlace:** indicación del estado de conexión y de la disponibilidad de lecturas reales del sensor.
- **Seguridad térmica:** límite de 40 °C y señalización de sobretemperatura. El corte automático de la resistencia corresponde al firmware del ESP32 y se verifica mediante pruebas HIL, incluso sin conexión Bluetooth.
- **Registro de campo:** gestión de guardias y turnos, almacenamiento de muestras, evaluación al cierre y exportación de reportes CSV.

**Alcance del control actual:** los niveles representan la selección de un objetivo térmico en la interfaz. El contrato BLE implementado transmite comandos binarios (`1` para encender y `0` para apagar); la regulación independiente de potencia por nivel requiere soporte adicional del firmware.

## Stack Tecnológico y Herramientas

El stack tecnológico reúne el framework, el lenguaje, las bibliotecas y las herramientas con las que se construye ThermoJacket. Cada componente resuelve una necesidad concreta: presentar información al guardia, recibir mediciones de la prenda, conservar los registros del turno o verificar el comportamiento del software.

### Flutter y Dart: desarrollo de la aplicación móvil

**Flutter** es el framework principal de la aplicación. Permite construir pantallas mediante *widgets*: componentes que representan elementos como botones, textos, formularios y medidores. En ThermoJacket, estos componentes forman el panel de temperatura, el selector de calefacción, el historial y las pantallas del estudio de campo.

Flutter permite compartir una base de código entre plataformas. Este repositorio orienta la operación con la prenda a **Android**; disponer de una base multiplataforma facilita adaptar la aplicación a otros sistemas, cuya integración y validación deben realizarse por separado. En una compilación móvil de producción, el código se compila para ejecutarse de forma nativa y Flutter dibuja la interfaz con su propio motor gráfico.

**Dart** es el lenguaje con el que se programan tanto los widgets como la lógica de la app. Su sistema de tipos ayuda a detectar inconsistencias durante el desarrollo. Sus mecanismos asíncronos permiten atender operaciones que tardan en completarse sin bloquear la interfaz: `Future` representa un resultado pendiente, como una conexión o una escritura en disco, y `Stream` representa una secuencia de eventos, como las lecturas de temperatura que envía el ESP32.

La compatibilidad del SDK de Dart se declara como `^3.9.2` en `pubspec.yaml`; ese mismo archivo define las dependencias del proyecto.

### Clean Architecture: organización y separación de responsabilidades

**Clean Architecture**, o arquitectura limpia, es un enfoque de organización del software. El proyecto aplica sus principios al dividir el código en tres capas principales: **Presentación, Dominio y Datos**. Esta separación permite que la interfaz, los modelos de la aplicación y la integración con el hardware evolucionen con menor acoplamiento.

| Capa | Responsabilidad | Ubicación |
| --- | --- | --- |
| Presentación | Pantallas, componentes visuales y estado de la interfaz mediante Provider. | `lib/presentation/` |
| Dominio | Entidades y contratos de repositorio para la prenda y el estudio de campo. | `lib/domain/` |
| Datos | Transporte BLE, permisos, persistencia local y exportación de reportes. | `lib/data/` |
| Núcleo compartido | Constantes, contrato BLE, configuración y sistema de diseño. | `lib/core/` |
| Composición | Inicialización e inyección de dependencias de la aplicación. | `lib/main.dart` |

La **Presentación** interpreta las acciones del usuario y muestra el estado de la aplicación. El **Dominio** define qué datos maneja el sistema y qué operaciones ofrecen sus repositorios, mediante entidades y contratos. La capa de **Datos** implementa esos contratos utilizando Bluetooth, archivos y servicios de la plataforma.

Por ejemplo, una pantalla que solicita apagar la calefacción utiliza un provider que depende del contrato `ChompaRepository`. La implementación `BluetoothService` convierte esa solicitud en un comando BLE. La pantalla no necesita conocer los UUID ni los detalles de escritura de una característica Bluetooth.

Las implementaciones se conectan con sus contratos en `lib/main.dart`, mediante **inyección de dependencias**: cada componente recibe los servicios que necesita. En las pruebas, esto permite entregar un repositorio simulado en lugar del transporte real. También facilita ampliar el proyecto o cambiar la persistencia sin trasladar esos detalles a las pantallas.

```text
lib/
├── core/                  # Configuración, constantes y tema
├── data/
│   ├── services/          # Bluetooth y permisos del dispositivo
│   └── research/          # Almacenamiento y reportes de campo
├── domain/
│   ├── entities/          # Modelos térmicos y del estudio
│   └── repositories/      # Contratos de acceso a datos
├── presentation/
│   ├── app/               # Contenedor de navegación
│   ├── providers/         # Gestión de estado
│   ├── screens/           # Pantallas de operación
│   └── widgets/           # Componentes reutilizables
└── main.dart              # Punto de entrada
```

### Provider: gestión reactiva del estado

**`provider`** permite compartir el estado y las dependencias con los componentes de la interfaz. El estado comprende la información que puede cambiar durante el uso: temperatura actual, conexión Bluetooth, calefacción activa, preferencias y etapa del turno.

ThermoJacket utiliza clases basadas en `ChangeNotifier`, como `BluetoothProvider`, `HeaterProvider` y `ResearchProvider`. Estas clases reciben eventos o procesan acciones y notifican los cambios mediante `notifyListeners()`. Los widgets que observan ese estado reconstruyen su contenido para presentar los valores actualizados.

Por ejemplo, cuando llega una nueva lectura del sensor, `HeaterProvider` actualiza la temperatura y notifica a la interfaz. El medidor muestra el nuevo valor sin que el guardia tenga que recargar la pantalla. Este comportamiento **reactivo** mantiene coordinadas las pantallas y concentra la gestión de estado fuera de los componentes visuales.

### Bluetooth Low Energy y flutter_blue_plus: comunicación con la prenda

**Bluetooth Low Energy (BLE)** es el canal inalámbrico entre el teléfono y el ESP32. Está orientado al intercambio de datos con bajo consumo energético, adecuado para transmitir pequeñas mediciones y órdenes en un dispositivo portátil.

La biblioteca **`flutter_blue_plus`** permite acceder a las funciones BLE desde Flutter: buscar dispositivos, establecer la conexión, descubrir servicios y características, recibir notificaciones de temperatura y escribir comandos de control.

En BLE, un **servicio GATT** agrupa funciones del dispositivo y una **característica** representa un dato o un canal de comunicación. Cada uno se identifica mediante un UUID. En ThermoJacket, una característica de telemetría transporta las mediciones del DS18B20, mientras que una característica escribible permite enviar órdenes a la resistencia.

El contrato de comunicación se centraliza en [`ble_constants.dart`](lib/core/constants/ble_constants.dart). El dispositivo esperado anuncia el nombre `Chompa_Guardia` y transmite la temperatura como texto UTF-8. Para enviar órdenes, el firmware debe exponer una característica GATT escribible; actualmente el UUID de comandos queda sin fijar y el servicio utiliza la primera característica escribible descubierta.

El recorrido de una lectura es: **DS18B20 → ESP32 → notificación BLE → servicio Bluetooth → provider → interfaz**. La aplicación diferencia una lectura real recibida del sensor de un estado sin telemetría disponible.

### permission_handler: gestión de permisos de Android

**`permission_handler`** consulta y solicita las autorizaciones que el sistema operativo exige para utilizar determinadas funciones del teléfono. La gestión se concentra en `PermissionService`, antes de iniciar las operaciones Bluetooth.

La aplicación contempla permisos de **escaneo y conexión Bluetooth**, además de **ubicación** para las versiones de Android que la requieren al buscar dispositivos BLE. La ubicación se solicita por compatibilidad con ese escaneo; este requisito no implica que la app obtenga la posición geográfica del guardia.

Los permisos obligatorios se comprueban antes de continuar. Si falta una autorización, la aplicación comunica el problema; cuando el permiso se ha denegado permanentemente, puede dirigir al usuario a los ajustes del sistema. Así, los errores de acceso al hardware se gestionan de manera explícita y comprensible.

### shared_preferences y path_provider: persistencia local

**Persistir datos** significa conservarlos después de cerrar la aplicación. ThermoJacket utiliza mecanismos distintos según el tamaño y la finalidad de la información.

**`shared_preferences`** almacena valores sencillos mediante pares clave–valor. Se utiliza para preferencias, como la configuración de la app y el estado del recorrido introductorio. Permite recuperar estas decisiones en el siguiente inicio sin pedir al usuario que las configure nuevamente.

**`path_provider`** permite localizar directorios adecuados del sistema, como el directorio de documentos de la aplicación. Sobre esas rutas, `ResearchLocalStore` utiliza las funciones de archivos de Dart para guardar guardias y sesiones en **JSON**, y las series de muestras térmicas en **JSONL**. JSON representa información estructurada mediante campos y valores; JSONL guarda un objeto JSON por línea y facilita añadir muestras sucesivas durante un turno.

Esta separación evita concentrar todo el estudio de campo en el almacén de preferencias. Los registros locales permiten reconstruir las sesiones y recuperar etapas pendientes al reabrir la app. A partir de esos datos, el módulo de reportes genera archivos **CSV** para el análisis fuera de la aplicación. `path_provider` aporta las rutas de almacenamiento; la serialización y la escritura corresponden al código de persistencia del proyecto.

### fl_chart: visualización de la evolución térmica

**`fl_chart`** es la biblioteca utilizada para dibujar las gráficas de temperatura del historial. Convierte las muestras en puntos de una gráfica de líneas, donde el eje horizontal representa el tiempo y el vertical la temperatura en grados Celsius.

Esta representación permite interpretar la evolución de la prenda: observar el calentamiento inicial, identificar periodos de estabilidad y reconocer variaciones respecto de los rangos térmicos definidos. La gráfica complementa la lectura instantánea del panel y facilita analizar el comportamiento registrado durante el uso.

La biblioteca representa los datos que recibe. La adquisición de las lecturas, su almacenamiento y la definición de los umbrales térmicos se resuelven en los demás componentes de la aplicación.

### flutter_test e integration_test: verificación automatizada

La calidad del software se respalda con un **estado reportado de 198 pruebas automatizadas aprobadas**, que incluye verificaciones unitarias y de integración de extremo a extremo. Estas pruebas aportan evidencia reproducible del comportamiento evaluado y ayudan a detectar regresiones cuando se modifica el código.

**`flutter_test`** permite comprobar funciones y componentes en un entorno controlado. Las pruebas unitarias evalúan resultados concretos, como cálculos térmicos, estadísticas y transformación de datos. Las pruebas de widgets verifican la interfaz y sus interacciones. Los *golden tests* comparan imágenes de referencia para detectar cambios visuales inesperados.

**`integration_test`** comprueba cómo trabajan juntos los componentes de la app en un teléfono o emulador. La suite E2E de ThermoJacket recorre el flujo de registro de un guardia, apertura del turno, recepción de muestras, cierre, encuesta y persistencia. También verifica la recuperación de una encuesta pendiente al reabrir la aplicación.

En E2E se sustituye el transporte Bluetooth por un repositorio simulado, mientras se mantienen el árbol real de la app y el almacenamiento en archivos. El enlace físico, el sensor y el corte térmico del ESP32 se verifican mediante el protocolo **HIL (Hardware in the Loop)** descrito en la sección de pruebas. Cada nivel aporta evidencia sobre una parte distinta del sistema.

### Herramientas complementarias y hardware

- **`share_plus`:** abre la interfaz de compartición del sistema para entregar los reportes CSV a otras aplicaciones.
- **`intl` y `flutter_localizations`:** proporcionan formato de fechas y horas y adaptación de los componentes de interfaz al español.
- **`google_fonts`, `flutter_svg` y `flutter_animate`:** apoyan la tipografía, los recursos vectoriales y las animaciones de la interfaz. Las fuentes del proyecto se empaquetan para su uso sin descarga durante la operación.
- **`package_info_plus`:** obtiene la versión de la aplicación instalada para mostrarla en la configuración.
- **`flutter_lints`:** define reglas de análisis estático para mantener consistencia y detectar problemas durante el desarrollo.
- **ESP32 y DS18B20:** el microcontrolador administra la comunicación y el control embebido de la prenda; el sensor proporciona las mediciones de temperatura. El firmware es responsable del corte automático en el límite térmico de seguridad.

## Requisitos previos de instalación

- **Flutter SDK** con Dart compatible con la restricción `^3.9.2` declarada en [`pubspec.yaml`](pubspec.yaml).
- **Git**, para obtener el repositorio.
- **Android Studio o herramientas de Android SDK**, con la cadena de compilación configurada para Flutter.
- **Teléfono Android con BLE**, depuración USB habilitada y conexión USB o inalámbrica para ejecutar la app con hardware real.
- **Emulador o teléfono Android**, para ejecutar la suite E2E con transporte Bluetooth simulado.
- **Chaqueta con ESP32, DS18B20 y firmware compatible**, para validar la comunicación y el comportamiento físico del sistema.

Para la operación con la prenda, activar Bluetooth y conceder los permisos solicitados por la aplicación. En dispositivos Android que lo requieran para el escaneo BLE, habilitar también la ubicación.

## Instrucciones de ejecución

Ejecutar los siguientes comandos desde la raíz del repositorio.

### 1. Verificar el entorno

```bash
flutter doctor
```

Resolver las incidencias de la cadena de herramientas Android antes de continuar.

### 2. Instalar las dependencias

```bash
flutter pub get
```

### 3. Seleccionar el dispositivo y ejecutar

```bash
flutter devices
flutter run -d ID_DISPOSITIVO
```

Sustituir `ID_DISPOSITIVO` por el identificador mostrado por `flutter devices`. Para probar la comunicación real, utilizar un teléfono con BLE y encender la prenda antes de iniciar el enlace desde la aplicación.

### 4. Generar un APK

```bash
flutter build apk --release
```

El artefacto se genera en `build/app/outputs/flutter-apk/app-release.apk`. La configuración actual utiliza la clave de depuración también para el tipo de compilación `release`; la distribución requiere configurar la firma correspondiente en `android/app/build.gradle.kts`.

## Estructura de pruebas

**Estado de calidad reportado del proyecto: 198 pruebas aprobadas**, con pruebas unitarias y de integración E2E funcionales. La insignia refleja ese estado de referencia y es estática; no representa una ejecución de CI en tiempo real.

La validación se organiza en tres niveles complementarios:

| Nivel | Alcance | Ubicación |
| --- | --- | --- |
| Unitarias y de widgets | Lógica térmica, estado, persistencia, estadísticas, reportes CSV, navegación, temas, accesibilidad visual y regresión mediante imágenes de referencia (*golden tests*). | `test/` |
| Integración E2E | Recorrido completo de registro de guardia, turno, ingesta térmica, encuesta y guardado; recuperación de una encuesta pendiente al reabrir la app. | `integration_test/field_flow_e2e_test.dart` |
| HIL — Hardware in the Loop | Enlace BLE real, fidelidad del sensor, corte térmico, consumo, autonomía y seguridad física de la prenda. | `docs/protocolo_hil_chompa.md` |

### Análisis estático y suite local

```bash
flutter analyze
flutter test
```

Los dobles de prueba se encuentran en `test/support/`. La configuración compartida de la suite reside en `test/flutter_test_config.dart`.

### Integración de extremo a extremo

```bash
flutter devices
flutter test integration_test/field_flow_e2e_test.dart -d ID_DISPOSITIVO
```

La suite E2E ejecuta el árbol real de la aplicación, sus providers y la persistencia en archivos sobre un teléfono o emulador. Sustituye el transporte BLE mediante `FakeChompaRepository` y relee los datos guardados para comprobar la integridad de las relaciones entre guardia, sesión, muestras y encuesta.

### Validación con hardware

Seguir el [protocolo de pruebas HIL](docs/protocolo_hil_chompa.md) con la prenda ensamblada. El documento establece escenarios, criterios de aceptación y evidencias para auditar la pérdida del enlace, la medición del DS18B20, el corte automático en el umbral de 40 °C, el consumo eléctrico y los turnos prolongados.

El protocolo exige comprobar que el corte lo ejecuta el ESP32 aun con Bluetooth desactivado y realizar las pruebas de sobretemperatura con la prenda extendida sobre una mesa. La validación física se realiza antes del primer turno real y se repite cuando se modifica el circuito o el firmware.
