<p align="center"><img src="assets/icons/faro-blue.png" width="128" alt="Faro"></p>

<h1 align="center">Faro para macOS</h1>
<p align="center"><b>Cuánto te queda de tu plan de Claude, en cada equipo que usas.</b></p>

<p align="center"><a href="README.md">English</a> · <b>Español</b> · <a href="README.ja.md">日本語</a></p>

<p align="center"><img src="docs/images/widget_es.png" width="460" alt="El widget de Faro con tres equipos"></p>

Gabriel Castiglia · 30 de diciembre de 2026 · versión 1.2.8 · GPL-2.0-only

> **Hecho para macOS 13 Ventura o posterior.** La app está firmada ad hoc, no con una cuenta de desarrollador de
> Apple, así que macOS se niega a abrirla la primera vez: ver [Descargar e instalar](#descargar-e-instalar).
> Faro no está hecho ni avalado por Anthropic. Lee el uso a través de un endpoint que Anthropic no documenta (el que
> usa el propio Claude Code para `/usage`), que puede cambiar o desaparecer sin aviso; si pasa, Faro lo dice y no
> muestra nada hasta que una versión nueva lo siga.

Faro es un pequeño widget de escritorio, escrito en Swift con AppKit, que muestra, para cada equipo de su lista,
cuánto se usó del plan de Claude con sesión iniciada allí: la sesión de 5 horas, la semana y el límite semanal de un
modelo cuando el plan lo tiene (Fable, por ejemplo). Mide este Mac directamente y otros equipos por SSH (Linux, macOS
o Windows), cada pocos minutos, y el orden de los equipos en el widget lo eliges tú. Su interfaz está en inglés,
español y japonés, con ocho temas de color. Versiones para Linux y Windows:
[github.com/Gabriel-Castiglia/faro-linux](https://github.com/Gabriel-Castiglia/faro-linux) y
[github.com/Gabriel-Castiglia/faro-windows](https://github.com/Gabriel-Castiglia/faro-windows).

## Qué muestra el widget

- **Un bloque por equipo**, en el orden de la lista de la configuración: su nombre y su plan (Pro, Max 5x, Team 5x...).
- **Sesión 5 h:** cuánto se usó de la ventana de 5 horas en curso y cuándo se reinicia. «sin sesión abierta» cuando no
  hay ninguna en marcha.
- **Semana:** cuánto se usó del límite semanal y cuándo se reinicia.
- **Una fila por cada modelo con un límite semanal propio**, cuando el plan lo tiene: Fable, por ejemplo.
- **Los dos anillos:** afuera la semana, adentro la sesión, con el porcentaje de la sesión en el centro. Verde por debajo
  del 50 %, ámbar desde el 50 %, rojo desde el 80 %.
- **La línea de estado:** cuándo se midieron los números; por qué falló la última medición (los números de arriba son
  entonces los últimos buenos); y, con tres días de anticipación, que el inicio de sesión de Claude Code en ese equipo
  está por vencer, con lo que hay que ejecutar allí (`claude auth login`). Un equipo apagado pasa a gris y conserva sus
  últimos números: así se ve cuando fallan tres mediciones seguidas y no contesta un ping, pero el camino hasta él sí.
  Si tampoco contesta el camino (una VPN desconectada), el reloj también pasa a gris y dice «SSH no accesible».
- **El indicador de pings**, en la cabecera: un punto verde y la hora del próximo ping de sesión (con el día si no es
  hoy), o un punto gris y «ping apagado». Un clic abre [Pings de sesión](#pings-de-sesión).
- **La cabecera:** Medir ahora, Configuración, Ocultar y Salir de Faro. Al pasar el puntero por un botón, dice cuál es.

El widget se puede arrastrar a cualquier lugar: cualquier parte que no sea un botón lo mueve, y Faro vuelve a abrirse
ahí. Vive en el escritorio, justo encima de sus íconos, en todos los espacios: debajo de las demás ventanas, y nunca sobre una app en pantalla completa («Mantener el widget sobre las demás ventanas» lo deja en el espacio donde está). Un clic derecho abre su menú (Medir ahora, Configuración…, Pings de
sesión…, Tema, Ícono, Idioma, Restablecer la posición, Buscar actualizaciones, Acerca de Faro, Salir de Faro).

Mientras solo está abierto el widget, Faro no tiene ícono en el Dock: vive en la barra de menús. Aparece en el Dock y
en el selector de apps mientras está abierta la configuración, los pings de sesión o Acerca de.

- **El ícono de la barra de menús** abre el mismo menú, con **Mostrar el widget** primero. Al lado del ícono, el
  porcentaje de la sesión del primer equipo de la lista (la configuración puede apagarlo).
- **Ocultar** (el botón –) deja solo el ícono de la barra de menús; **Mostrar el widget** lo vuelve a mostrar, y
  también abrir Faro otra vez desde el Finder o el Launchpad mientras está corriendo.
- Corre un solo Faro a la vez: abrirlo otra vez, desde el Finder, el Launchpad o la Terminal, muestra el que ya corre.

## Descargar e instalar

- **La app:** `Faro-<versión>-macOS.zip` desde [Releases](https://github.com/Gabriel-Castiglia/faro-macos/releases/latest).
  Abre el zip y mueve **Faro.app** a Aplicaciones.
- **La primera vez:** la app está firmada ad hoc, no con una cuenta de desarrollador de Apple, así que macOS se niega
  a abrirla. Haz doble clic en Faro.app una vez y cierra el aviso; después, en Ajustes del Sistema → Privacidad y
  seguridad, haz clic en **Abrir igualmente** junto a la línea sobre Faro y confirma. Hace falta una sola vez. O, en
  la Terminal:

  ```sh
  xattr -dr com.apple.quarantine /Applications/Faro.app
  ```

- **Iniciarlo con la sesión:** Configuración → «Iniciar Faro cuando inicio sesión» (activado de entrada). Es un ítem
  de inicio de sesión de la propia app, que aparece en Ajustes del Sistema → General → Ítems de inicio de sesión.
- **Desinstalar:** apaga los pings de sesión (eso borra su LaunchAgent) e «Iniciar Faro cuando inicio sesión», sal de
  Faro y mueve Faro.app a la Papelera. Tu configuración (`~/Library/Application Support/Faro`) queda; borra esa
  carpeta para quitarla también.
- **Desde el código:** [compílalo](#compilar) con Xcode.
- **Guías de usuario** (PDF; Word en [`docs/`](docs)): [English](docs/faro_guide_en.pdf) ·
  [Español](docs/faro_guide_es.pdf) · [日本語](docs/faro_guide_ja.pdf).

## Equipos

El primer arranque muestra este Mac, con su nombre. **Configuración → Agregar…** agrega otro equipo; **Editar…** (o
un doble clic) cambia uno; **Subir** y **Bajar** fijan el orden en el widget; **Quitar** lo saca de la lista, después
de preguntar.

<p align="center"><img src="docs/images/settings_es.png" width="560" alt="La ventana de configuración"></p>

<p align="center"><img src="docs/images/editor_es.png" width="460" alt="Edición de un equipo al que se llega por SSH"></p>

- **Este equipo:** Faro mide este Mac por sí mismo; aquí no hace falta python3. Claude Code tiene que tener la sesión
  iniciada aquí con una cuenta de Claude (Pro, Max o Team), como queda cuando `claude` entra con tu suscripción.
- **Otro equipo, por SSH:** su nombre o dirección IP, el usuario (vacío: el tuyo), el puerto y un archivo de llave
  (vacío: tu llave de siempre; **Examinar…** abre `~/.ssh`). Faro usa `/usr/bin/ssh`, con una llave sin frase de
  contraseña o ya cargada en ssh-agent: `ssh usuario@equipo` ya tiene que entrar sin preguntar nada. La primera
  conexión a un equipo guarda su llave de host, y una llave que cambie después se rechaza. Ese equipo necesita Claude
  Code con la sesión iniciada, y python3 si es Linux o macOS; un equipo Windows necesita su servidor OpenSSH.
- **Su sistema:** «Averiguarlo solo» se lo pregunta al equipo una vez mientras Faro está abierto; Windows, o Linux o
  macOS, se lo saltea.
- **Probar** mide con lo que tiene la ventana en ese momento, antes de guardarlo, y dice qué volvió o por qué falló.

## Configuración

Las ventanas de configuración, de un equipo y de pings de sesión cambian de tamaño desde cualquier borde o esquina:
desde su tamaño normal (nunca más chicas, así ningún texto queda cortado) hasta un tercio más grandes, y nunca más allá
de la pantalla en la que están.

| Opción | Qué hace |
|---|---|
| Idioma | Inglés, japonés o español, al instante. También en el menú. El primer arranque toma el idioma de macOS. |
| Tema | Noche, Océano, Retro y Alto contraste (oscuros), Papel, Arena, Retro y Alto contraste (claros). Los dos de alto contraste son negro o blanco puro, con el texto a pleno y colores vivos. Los dos Retro parecen la pantalla de una consola portátil de antes: píxeles duros, letra monoespaciada y barras de bloques. También en el menú. |
| Fondo | Cuánto se ve el escritorio a través del widget: El del tema (apenas transparente), Sólido, o una opacidad del 90 % al 30 %. Cambia en el acto. |
| Colores | Los tres colores del uso bajo, medio y alto: El del tema, o uno de seis juegos (verde · amarillo · rojo, azul · amarillo · rojo, azul · naranja · rojo, celeste · amarillo · magenta, turquesa · naranja · rosa, violeta · naranja · rojo). Retro oscuro toma su tinte del primer color, y es azul si no se elige otro juego. |
| Medir cada | 1, 2, 5, 10, 15, 30 o 60 minutos. Medir ahora mide en cualquier momento. |
| Ícono | El color del fondo del ícono que Faro muestra en el Dock, en Acerca de y en sus mensajes: noche, azul, verde azulado, ámbar, rojo o violeta. El ícono de la app en el Finder sigue siendo azul. |
| Tamaño en la pantalla, Tamaño | El tamaño del widget en cada pantalla, del 75 % al 200 %: se elige la pantalla (primero aparece la del widget) y después su tamaño. Cambia al instante; cada copia en otra pantalla tiene el tamaño elegido para su propia pantalla. |
| Iniciar Faro cuando inicio sesión | Hace de Faro un ítem de inicio de sesión. |
| Mantener el widget sobre las demás ventanas | Apagado: el widget queda en el escritorio, debajo de las demás ventanas. Encendido: encima de ellas, en el espacio donde está. |
| Mostrar el widget en todas las pantallas | Una copia del widget en cada una de las otras pantallas. Cada copia se arrastra por su cuenta, y Faro recuerda dónde quedó en cada pantalla; en una pantalla que se conecta después aparece una copia al instante. |
| Mostrar el porcentaje de la sesión en la barra de menús | La sesión del primer equipo al lado del ícono de la barra de menús (activado de entrada). |
| Buscar versiones nuevas de Faro una vez al día | Ver [Actualizaciones](#actualizaciones). |
| Restablecer la posición | Vuelve a poner el widget (y cada copia) cerca de la esquina superior derecha de su pantalla, para uno que quedó fuera de la vista. También en el menú. |

<p align="center"><img src="docs/images/themes_es.png" width="620" alt="Los ocho temas: Noche, Océano, Papel, Arena, Retro oscuro, Retro claro, Alto contraste negro y Alto contraste blanco"></p>

El ícono en seis colores, cada uno también a 256 px en [`assets/icons`](assets/icons) (`faro-<color>.png`) para quien
quiera usarlo:

<p align="center"><img src="docs/images/icon_palette.png" width="620" alt="El ícono en sus seis colores"></p>

## Pings de sesión

La ventana de 5 horas del plan se abre con el primer mensaje y se reinicia cinco horas después, al minuto.
**Pings de sesión…** (en la configuración y en el menú) envía ese primer mensaje a las horas que elijas,
para que las ventanas se abran antes de tu día y se reinicien dentro de él: cada reinicio trae un límite nuevo.

<p align="center"><img src="docs/images/pings_es.png" width="620" alt="La ventana de pings de sesión, con su reloj"></p>

- **Abrir las ventanas de 5 horas a horas fijas, desde este equipo** lo enciende; cuando todavía no hay horas, Faro
  las sugiere para tu horario.
- **Días** y **Tu horario**: los días en que corren los pings y las horas en que trabajas.
- **Pings:** hasta seis horas. Cada línea dice qué ventana abre y cuánto de ella cae en tu horario; un ping que llega
  con una ventana ya abierta dice que no envía nada. La casilla de hora bajo la lista, con **Agregar**, agrega un ping
  en cualquier minuto; **Quitar** saca el que está seleccionado. **Sugerir** hace que la primera ventana se reinicie una
  hora después de empezar tu día y pone cada ping siguiente un minuto o más después de un reinicio: para 09:00 a 18:00,
  05:00, 10:01 y 15:03, que dan tres límites nuevos en vez de dos.
- **El reloj** muestra un día, con la medianoche arriba: la banda verde es tu horario, y por dentro van las ventanas
  de 5 horas, cada una de su color, intensa donde cubre tu horario; en gris, una ventana que abre tu propio primer
  mensaje. La aguja roja y la hora en rojo bajo los números son el reloj de este Mac, que es el que siguen los pings.
  En el centro, cuántos límites nuevos tiene tu horario con los pings y sin ellos. Arrastra un punto para mover su
  ping (de a cinco minutos), arrastra un extremo de la banda verde para cambiar tu horario, y haz doble clic en el
  reloj para agregar un ping.
- **Aceptar** guarda el plan y escribe un LaunchAgent
  (`~/Library/LaunchAgents/io.github.gabriel-castiglia.faro.pings.plist`) que launchd ejecuta a cada hora, arrancando
  Faro con `--ping`, mientras el Mac está encendido y despierto. El LaunchAgent apunta a Faro.app donde está cuando
  pulsas Aceptar: si mueves la app, abre los pings de sesión y pulsa Aceptar otra vez.
- **Un ping que el Mac pasó en reposo no se envía:** launchd lo ejecuta cuando el Mac despierta, pero un ping que corre
  más de diez minutos después de su hora no envía nada, porque abriría la ventana a una hora equivocada.
- **Cada ping mide primero este Mac** y no envía nada si ya hay una ventana abierta, así dos equipos con la misma
  cuenta nunca lo envían dos veces. Si no, ejecuta `claude -p hi --model haiku`: una palabra, con el modelo más
  pequeño. Faro busca `claude` en `~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin`, `/usr/local/bin` y el PATH.
- **Si la ventana que encuentra abierta vence a mala hora**, el ping calcula el día que sigue, contando una ventana
  desde tu primer mensaje a cualquier hora del horario de trabajo. Si un ping más, en el minuto siguiente al
  vencimiento, da más límites nuevos en ese horario que el plan solo, lo deja programado en un LaunchAgent propio
  (`io.github.gabriel-castiglia.faro.pings.once`) que el ping siguiente borra. Cambiar el plan lo quita. El registro
  dice entonces `open 06:00 retry 06:01`, y la configuración muestra esa hora.
- Bajo el texto de ayuda, si los pings están programados con launchd, y el último ping
  (`~/Library/Application Support/Faro/pings.log`): enviado, no envió nada porque había una ventana abierta hasta tal
  hora, no se envió porque el Mac estaba en reposo, o falló y por qué. Al apagar los pings se borra el LaunchAgent;
  apágalos antes de borrar Faro.

## Privacidad y cómo mide Faro

- Cada equipo mide **su propia** cuenta de Claude, y solo vuelven **porcentajes y horas**. El token de inicio de
  sesión nunca sale de su equipo, y allí no se escribe nada.
- **Este Mac:** Faro lee el inicio de sesión de Claude Code de `~/.claude/.credentials.json` o, si ese archivo no
  está, del llavero de inicio de sesión (el ítem *Claude Code-credentials*, a través de `/usr/bin/security`), y le pide
  el uso a `api.anthropic.com` por sí mismo.
- **Otros equipos:** Faro les manda un script corto (Python para Linux y macOS, PowerShell para Windows) por la
  entrada estándar de ssh; el script lee el inicio de sesión de Claude Code en ese equipo (`.credentials.json` en
  `~/.claude`, o el llavero de macOS), le pide el uso a `api.anthropic.com` desde ahí y devuelve una línea de JSON.
- Cuando el token está por vencer, se renueva como lo hace Claude Code, ejecutando `claude -p /usage` en ese equipo
  (un comando local que no gasta nada del plan).
- Medir no gasta nada del plan. Los pings de sesión, si los enciendes, son los únicos mensajes que Faro le envía a
  Claude: una palabra cada uno, a través de Claude Code, y solo si no hay una ventana abierta. Faro no habla con ningún
  otro servidor, salvo GitHub para buscar actualizaciones si lo permites, y solo pregunta por la última versión
  publicada.
- `~/Library/Application Support/Faro/faro.json`, que solo tu usuario puede leer, guarda la configuración y la lista
  de equipos (nombres, direcciones, usuarios, puertos y las rutas de los archivos de llave; nunca una llave, una
  contraseña ni un token).

## Actualizaciones

- **Buscar actualizaciones** en el menú le pregunta a GitHub por la última versión publicada. El primer arranque
  pregunta «¿Buscar versiones nuevas de Faro?»: con **Sí, una vez al día** (la configuración puede cambiarlo), Faro lo
  hace solo una vez al día.
- Si la versión es más nueva, una sola pregunta: **Actualizar ahora**, **Novedades** (abre la página de la versión) o
  **Más tarde**.
- **Actualizar ahora** descarga `Faro-<versión>-macOS.zip` y la firma del autor, `Faro-<versión>-macOS.zip.sig`
  (ECDSA P-256, comprobada con CryptoKit contra dos llaves que trae Faro); un archivo que la firma no valida se borra y
  nunca se abre. El Faro.app nuevo, después de comprobar que es Faro de esa versión, ocupa el lugar de este, arranca y
  dice si la actualización funcionó.
- Faro solo puede reemplazarse a sí mismo si puede escribir en la carpeta donde está Faro.app (Aplicaciones, para un
  administrador); si no, ofrece la página de descarga y pide mover Faro a Aplicaciones.

## Línea de comandos

El programa que está dentro de la app acepta opciones, por ejemplo
`/Applications/Faro.app/Contents/MacOS/Faro --version`.

| Opción | Qué hace |
|---|---|
| `--lang=en`, `ja` o `es` | El idioma de la interfaz, que queda guardado en `faro.json`. |
| `--theme=night`, `ocean`, `paper`, `sand`, `retro-dark`, `retro-light`, `contrast-black` o `contrast-white` | El tema, que queda guardado en `faro.json`. |
| `--opacity=<porcentaje>` | La opacidad del fondo, de 20 a 100 (sólido); `0` vuelve a la del tema. Queda guardada en `faro.json`. |
| `--colours=<n>` | El juego de colores, de 1 a 6 en el orden de la configuración; `0` vuelve a los del tema. Queda guardado en `faro.json`. |
| `--settings` | Abre la ventana de configuración al arrancar. |
| `--demo` | Muestra tres equipos inventados con números inventados, al lado de un Faro que ya esté abierto; no mide ni guarda nada. Las imágenes de este README se sacaron con esta opción. |
| `--picture=ARCHIVO` | Dibuja el widget con los equipos inventados de `--demo` en un PNG al doble de tamaño, y termina. |
| `--ping` | Mide este Mac y, si no hay una ventana de 5 horas abierta, envía el ping de sesión; escribe el resultado en `pings.log`. Lo ejecuta el LaunchAgent. |
| `--probe` | Mide este Mac y muestra la respuesta como la muestran los scripts de los otros equipos: una línea de JSON. |
| `--selftest` | Comprueba sin ventana la lectura de las respuestas de las sondas, las horas, los nombres de los planes, los nombres y comandos para ssh, las ventanas de los pings de sesión, su LaunchAgent y su registro, el tamaño de las ventanas, el archivo de configuración, las versiones, los datos de la versión publicada, las firmas y los textos de los tres idiomas. Código de salida = fallas. |
| `--version` | Muestra la versión y termina. |

<!-- end of the user guide -->

## Compilar

Hace falta Xcode 15 o posterior (o sus Command Line Tools, con Swift 5.9 o posterior). Compilado y probado en
macOS 27.2.1 en Apple silicon con Swift 6.4.2; el zip de cada versión trae una sola app para Apple silicon e Intel.

```sh
make            # swift build
make check      # Probes.swift al día, y el self-test de FaroCore
make app        # -> out/Faro.app y out/Faro-<versión>-macOS.zip
make guides     # las guías de usuario (necesita python-docx y LibreOffice)
```

`make app` compila Faro.app para Apple silicon e Intel cuando Xcode puede compilar los dos (si no, para este Mac), lo
firma ad hoc, ejecuta su self-test y arma el zip que descarga el actualizador; después el zip se firma con la llave del
autor como `<zip>.sig`. La versión está escrita solo en `Sources/FaroCore/Version.swift`; `tools/make_app.sh` (para
`Info.plist`) y las guías la leen de ahí. Las dos sondas (`probes/probe_posix.py`, `probes/probe_windows.ps1`) las
mete dentro del programa `tools/embed_probes.py`, que escribe `Sources/FaroCore/Probes.swift`. En Linux,
`swift build` compila solo FaroCore y `faro-selftest` (`swift run faro-selftest`).

## Comprobaciones

| Comprobación | Qué demuestra |
|---|---|
| `Faro --selftest` (o `swift run faro-selftest`) | Las partes que no necesitan red ni ventana: las respuestas de las sondas (buenas, con límites por modelo, sin sesión, errores) y la respuesta propia de este Mac, horas ISO con desfases, nombres de planes, el sistema de un equipo, los nombres permitidos en una línea de ssh (no se puede colar ninguna opción), los pings de sesión (horas sugeridas, ventanas, el próximo ping, uno atrasado, el LaunchAgent, el registro), el tamaño máximo de una ventana, el archivo de configuración, la comparación de versiones, el JSON de la versión publicada, la firma del autor (una firma conocida de cada llave, y un byte cambiado rechazado), y cada texto en los tres idiomas con los mismos formatos. |
| `tools/embed_probes.py --check` | `Sources/FaroCore/Probes.swift` tiene las sondas de `probes/` tal como están ahora. |
| `codesign --verify` | Lo ejecuta `make app`: la firma ad hoc de Faro.app. |

## Licencia

Software libre bajo la **GNU General Public License, versión 2 únicamente** (GPL-2.0-only), sin garantía: ver
[`LICENSE`](LICENSE). © 2026 Gabriel Castiglia. Swift con AppKit, sin código de terceros.
Ícono: un faro dibujado para Faro (2026), bajo la GPL-2.0 como el resto.
