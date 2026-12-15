# Registro de cambios

[English](CHANGELOG.md) · **Español** · [日本語](CHANGELOG.ja.md)

## 1.2.3 — 2026-12-16

- Un equipo Windows al que se llega por SSH se mide con la sonda en la línea de comandos de ssh, y ya no por su entrada
  estándar. Por un enlace lento o con pérdidas (una VPN), el fin de esa entrada a veces no llegaba a PowerShell del otro
  lado y la medición esperaba hasta agotar su tiempo: así se colgaron 12 de 19 intentos, y 0 de 6 por la línea de
  comandos.

## 1.2.2 — 2026-12-14

- El botón Medir ahora se dibuja como la flecha circular de siempre: un círculo abierto arriba a la derecha con
  una punta rellena. Antes, la punta eran dos trazos cortos separados del círculo.

## 1.2.1 — 2026-12-14

Primera versión para macOS, con la cara, los temas, los textos y los pings de sesión de las versiones 1.2.1 para
Linux y Windows.

- Un widget de escritorio que muestra, para cada equipo de su lista, cuánto se usó del plan de Claude con sesión
  iniciada allí: la sesión de 5 horas, la semana y el límite semanal de cada modelo (Fable, por ejemplo), con dos
  anillos y la hora de los próximos reinicios. Avisa con tres días de anticipación que el inicio de sesión de Claude
  Code en un equipo está por vencer.
- Mide este Mac por sí mismo, leyendo el inicio de sesión de Claude Code de `~/.claude` o del llavero de inicio de
  sesión, y otros equipos (Windows, Linux, macOS) por SSH; el token de inicio de sesión nunca sale de su equipo, y solo
  vuelven porcentajes y horas.
- Vive en la barra de menús, sin ícono en el Dock salvo con una de sus ventanas abierta: el ícono de la barra de menús
  tiene el menú del widget, y al lado el porcentaje de la sesión. El widget vive en el escritorio de todos los espacios (nunca sobre una app en pantalla completa), y se puede
  ocultar y volver a mostrar.
- Interfaz en inglés, español y japonés; ocho temas, la opacidad del fondo, seis juegos de colores, un ícono en seis
  colores y el tamaño del widget en cada pantalla, opcionalmente en todas las pantallas.
- **Pings de sesión** desde un LaunchAgent: una palabra a Claude a las horas que elijas, solo si no hay una ventana
  abierta, y nunca tarde después de que el Mac estuvo en reposo.
- Arranca al iniciar sesión como ítem de inicio de sesión de la app; la configuración, en
  `~/Library/Application Support/Faro`.
- Se actualiza solo desde `Faro-<versión>-macOS.zip`, comprobando con CryptoKit la firma del autor. Firmado ad hoc: la
  primera vez, se permite en Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente. Necesita macOS 13 o posterior.
