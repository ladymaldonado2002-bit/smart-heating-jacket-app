# Protocolo de auditoría Hardware-in-the-Loop — ThermoJacket

Checklist de verificación física de la chompa calefactable armada (ESP32 +
DS18B20 + MOSFET + hilo de acero inoxidable 4 Ω + power bank 5 V) acoplada a la
app Flutter.

Se ejecuta **una sola vez con la prenda terminada y antes del primer turno
real**, y se repite cada vez que se cambie una pieza del circuito o el firmware.

## Antes de empezar

| Recurso | Para qué |
|---|---|
| Multímetro con pinza o en serie (≥ 3 A DC) | Pasos 3 y 4 |
| Termómetro de referencia (IR o termopar tipo K) | Pasos 2 y 3 |
| Vaso con agua a ~45 °C / bolsa de gel caliente | Paso 3 (forzar el corte) |
| Cronómetro | Pasos 1, 3 y 5 |
| Segundo teléfono o cinta métrica (10 m) | Paso 1 |
| Power bank cargado al 100 % + uno de repuesto | Paso 4 |
| Cable USB de datos + `adb` | Paso 6 (extracción del `.jsonl`) |

> **Regla de seguridad del protocolo:** ninguna prueba de sobretemperatura se
> hace con la prenda puesta. El corte térmico se fuerza sobre la prenda tendida
> en la mesa, con el sensor accesible y el multímetro a la vista.

---

## Paso 1 — Pérdida de enlace BLE a mitad del turno

**Escenario:** el guardia deja el teléfono en la garita y se aleja a rondar.

1. Abrir un turno de prueba con un guardia ficticio y esperar a que la tarjeta
   muestre `TURNO EN CURSO` y al menos 3 muestras.
2. Alejar el teléfono de la prenda (o apagar el Bluetooth del teléfono) durante
   **5 minutos cronometrados**.
3. Volver a acercarlo y esperar 2 minutos.

**Criterios de aceptación**

- [ ] La app **no se cierra ni muestra una excepción**; la tarjeta de conexión
      pasa a `INACTIVA`.
- [ ] El turno **sigue abierto**: el contador de "REGISTRANDO" no se reinicia y
      las muestras no se pierden.
- [ ] Al volver al alcance, el enlace se restablece **solo**, sin que nadie pulse
      "conectar".
- [ ] La resistencia queda **apagada** durante la desconexión (verificar con el
      multímetro: corriente ≈ 0 A).
- [ ] Al exportar, la columna `origen_lectura` de
      `thermojacket_muestras.csv` marca `sin_enlace` en el tramo de los 5
      minutos y `sensor` en el resto.
- [ ] La columna `datos_de_sensor_real` de `thermojacket_sesiones.csv` sigue
      en `si` (la sesión tuvo medición real, aunque con un hueco).

**Si falla:** anotar el minuto exacto de la desconexión y adjuntar el `.jsonl`
de la sesión; es el único registro que permite distinguir "el BLE se cayó" de
"el sensor dejó de leer".

---

## Paso 2 — Fidelidad del DS18B20 contra referencia

**Escenario:** ¿la cifra que ve el guardia es la temperatura de la prenda?

1. Con la prenda fría, anotar la lectura de la app y la del termómetro de
   referencia apoyado junto al sensor.
2. Encender en nivel medio y anotar ambas cada 2 minutos durante 10 minutos.

**Criterios de aceptación**

- [ ] Diferencia ≤ **±1,5 °C** en todo el rango 20–40 °C.
- [ ] La app refresca la cifra al menos **una vez por segundo** mientras hay
      enlace.
- [ ] El medidor cambia de banda de color en los umbrales documentados
      (`ThermalRamp`): frío → templado → óptimo (30–35 °C) → alto.

---

## Paso 3 — Corte del MOSFET por encima de 40 °C ⚠️ *crítico*

**Escenario:** la protección térmica que impide una quemadura.

1. Prenda tendida, resistencia encendida al máximo, multímetro midiendo la
   corriente de la resistencia.
2. Acercar la fuente de calor auxiliar al DS18B20 hasta llevar la lectura por
   encima de **40 °C** (sin superar 50 °C).
3. Cronometrar desde que la app marca 40,0 °C hasta que la corriente cae.

**Criterios de aceptación**

- [ ] La corriente cae a **0 A (± 20 mA de fuga)** antes de los **3 segundos**
      desde que se cruza el umbral.
- [ ] El corte lo ejecuta **el firmware del ESP32**, no la app: repetir el paso
      con el Bluetooth del teléfono apagado y comprobar que corta igual.
- [ ] La app refleja el apagado: el interruptor vuelve a `apagado` y aparece la
      alerta de sobretemperatura.
- [ ] Al bajar la temperatura por debajo del umbral de rearme, la resistencia
      **no se reenciende sola** sin una orden explícita.
- [ ] La prenda no supera **45 °C** en ningún punto medido con el termómetro de
      referencia (contacto con piel).

**Este paso es eliminatorio.** Si no se cumple, no hay trabajo de campo: la
prenda no se le pone a nadie.

---

## Paso 4 — Consumo real del hilo de 4 Ω sobre el power bank de 5 V

**Escenario:** verificar la hipótesis eléctrica del diseño (I = V/R = 5/4 =
1,25 A; P = 6,25 W).

1. Power bank al 100 %, multímetro **en serie** con la resistencia.
2. Encender al máximo y anotar la corriente a los 10 s, 1 min y 5 min.
3. Anotar la tensión en bornes de la resistencia en el mismo instante.

**Criterios de aceptación**

- [ ] Corriente medida entre **1,15 A y 1,35 A** (±8 % sobre 1,25 A: cubre la
      tolerancia del hilo, la caída del cable y el coeficiente térmico del
      acero).
- [ ] Tensión en bornes ≥ **4,7 V** (una caída mayor delata cable subdimensionado
      o un power bank que no sostiene la corriente).
- [ ] El power bank **no se apaga por bajo consumo** en ningún momento del turno
      (es el fallo más común: muchos cortan por debajo de ~100 mA, y la prenda
      apagada entra en esa zona).
- [ ] Resistencia medida del hilo en frío: **4 Ω ± 0,4 Ω**. Anotar el valor real
      para la tesis, porque es el que explica cualquier desvío de la corriente.
- [ ] Autonomía estimada con la capacidad nominal del power bank anotada junto a
      la medición: `Wh útiles / 6,25 W = horas`. Contrastar con la duración del
      turno declarado.

---

## Paso 5 — Turno largo sin supervisión (resistencia de la app)

**Escenario:** doce horas con la app en segundo plano y la pantalla apagada.

1. Abrir un turno y dejar el teléfono bloqueado **4 horas como mínimo** (ideal:
   las 12 del turno completo).
2. No tocar la app en todo el tramo.

**Criterios de aceptación**

- [ ] Al desbloquear, la app sigue en el turno, no en el selector de guardia.
- [ ] El contador de muestras avanzó a razón de **~4 por minuto** (cadencia de
      15 s): en 4 h, ~960 muestras.
- [ ] Matar la app desde el gestor de tareas y reabrirla: el turno **se reanuda**
      con sus muestras anteriores y el promedio de la noche no se parte en dos.
- [ ] Batería del teléfono consumida por la app registrada en el informe.

---

## Paso 6 — Cierre del protocolo y extracción del dato

**Escenario:** lo que hace la investigadora al recibir el teléfono.

1. Pulsar `FINALIZAR TURNO Y EVALUAR` con la prenda todavía encendida.
2. Contestar las cuatro preguntas y enviar.
3. Panel de la investigadora → `EXPORTAR REPORTE` (dialecto Excel en español).

**Criterios de aceptación**

- [ ] Al confirmar el cierre, la resistencia se apaga **antes** de que aparezca
      la primera pregunta (verificar con el multímetro).
- [ ] La encuesta no se puede abandonar con el botón de atrás.
- [ ] Los tres CSV llegan al correo/Drive con el **mismo sello de tiempo** en el
      nombre.
- [ ] En Excel: `thermojacket_sesiones.csv` abre en columnas separadas, con
      tildes correctas y decimales con coma.
- [ ] `BUSCARV` del `id_guardia` de la sesión contra `thermojacket_guardias.csv`
      devuelve fila —la relación se puede deshacer fuera de la app—.
- [ ] `adb pull` del directorio `estudio_campo/` trae `guards.json`,
      `sessions.json` y `muestras/<id>.jsonl` legibles en un editor de texto.

---

## Paso 7 — Seguridad eléctrica y mecánica de la prenda

**Escenario:** la prenda como objeto que alguien va a llevar puesto 12 horas.

- [ ] Ningún empalme del hilo queda expuesto: todos aislados y con alivio de
      tracción.
- [ ] Tirar del cable del power bank con ~2 kg de fuerza no desconecta nada ni
      mueve el sensor de su posición.
- [ ] Flexionar la zona calefactada 50 veces (torso, codos) y repetir la medición
      de resistencia: sigue en **4 Ω ± 0,4 Ω** (descarta hilo fatigado).
- [ ] Ningún punto de la cara interna supera **45 °C** tras 30 minutos al
      máximo, medido con termómetro de referencia en 5 puntos.
- [ ] El power bank y el ESP32 van en bolsillo aislado, sin contacto directo con
      la piel.
- [ ] Olor a plástico caliente, decoloración de la tela o deformación del
      aislante: **cualquiera de los tres aborta el protocolo**.

---

## Registro de la ejecución

| Paso | Fecha | Ejecutó | Resultado | Evidencia |
|---|---|---|---|---|
| 1 Pérdida de BLE | | | ☐ Pasa ☐ Falla | |
| 2 Fidelidad DS18B20 | | | ☐ Pasa ☐ Falla | |
| 3 Corte > 40 °C | | | ☐ Pasa ☐ Falla | |
| 4 Consumo 1,25 A | | | ☐ Pasa ☐ Falla | |
| 5 Turno largo | | | ☐ Pasa ☐ Falla | |
| 6 Cierre y export | | | ☐ Pasa ☐ Falla | |
| 7 Seguridad física | | | ☐ Pasa ☐ Falla | |

Evidencia recomendada por paso: foto del multímetro, captura de pantalla de la
app con la hora visible y el `.jsonl` de la sesión de prueba.
