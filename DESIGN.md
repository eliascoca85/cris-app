---
name: CRISOY App
description: Sistema visual de la app móvil CRISOY — verde bosque, oro y tinta sobre blanco verdoso, con la autenticación esculpida en neomorfismo de luz.
colors:
  verde-bosque: "#0D3B23"
  verde-vivo: "#17573A"
  oro: "#F5C211"
  ambar: "#B7791F"
  tomate: "#D4291E"
  tinta: "#1D2A20"
  tinta-suave: "#4A5A4D"
  crema: "#FBF6E8"
  suelo: "#F1F4EA"
  suelo-centro: "#F7F9F2"
  suelo-borde: "#E9EDE2"
  blanco: "#FFFFFF"
typography:
  display:
    fontFamily: "Roboto"
    fontSize: "30px"
    fontWeight: 700
    lineHeight: 1.1
    letterSpacing: "-0.6px"
  body:
    fontFamily: "Roboto"
    fontSize: "16px"
    fontWeight: 500
  subtitle:
    fontFamily: "Roboto"
    fontSize: "14.5px"
    letterSpacing: "0.2px"
  label:
    fontFamily: "Roboto"
    fontSize: "15px"
  label-flotante:
    fontFamily: "Roboto"
    fontSize: "13.5px"
    fontWeight: 600
rounded:
  pozo: "22px"
  boton: "22px"
  alerta: "16px"
  tarjeta: "14px"
  campo: "12px"
spacing:
  columna: "28px"
  entre-pozos: "18px"
  pre-boton: "36px"
  titulos: "42px"
components:
  pozo-campo:
    backgroundColor: "{colors.suelo}"
    textColor: "{colors.tinta}"
    rounded: "{rounded.pozo}"
    padding: "18px horizontal"
  boton-primario:
    backgroundColor: "{colors.verde-bosque}"
    textColor: "{colors.crema}"
    rounded: "{rounded.boton}"
    height: "58px"
  boton-primario-presionado:
    backgroundColor: "{colors.verde-bosque}"
    textColor: "{colors.crema}"
    rounded: "{rounded.boton}"
    height: "58px"
  alerta-error:
    backgroundColor: "{colors.tomate}"
    textColor: "{colors.tomate}"
    rounded: "{rounded.alerta}"
    padding: "16px 13px"
---

# Design System: CRISOY App

## Overview

**Creative North Star: "Piedra esculpida por luz"**

CRISOY es una herramienta de trabajo para vendedores, repartidores y almaceneros que la usan con un pulgar en la calle: cada pantalla es primero una tarea, y la marca vive en detalles precisos, no en ornamentación. El sistema general de la app es sobrio: fondo crema, tarjetas blancas con hairline verde, appbar verde bosque. La pantalla de autenticación estrena el mundo neomórfico de la marca: una superficie blanca verdosa esculpida únicamente por luz y sombra — pozos hundidos donde se escribe, un medallón extruido que sostiene el logo, y un único bloque verde profundo que es la única acción.

El neomorfismo aquí no es decoración: la profundidad comunica affordance (lo hundido se toca, lo extruido se ve). El oro es escaso por diseño — solo marca foco y progreso —, así el amarillo significa atención. El negro verdoso de la tinta tipográfica mantiene el aire de paleta verde/blanco/amarillo/negro sin gris neutro alguno.

**Key Characteristics:**
- Elementos del color del suelo: la profundidad nace de doble sombra, nunca de bordes o rellenos distintos.
- Un solo elemento saturado por viewport: el botón verde profundo.
- El oro (acento) solo aparece en estados: foco de campo, progreso de envío, detalles del logo.
- Sin greys neutros: todo tono secundario hereda el verde de la marca.

## Colors

La paleta es de bosque: verdes profundos casi negros, un oro cálido, tinta verdosa y suelos blancos verdosos; el tomate se reserva para error.

### Primary
- **Verde bosque** (#0D3B23): acción principal (relleno del botón Ingresar), extremo del degradado del botón, appbar del resto de la app.
- **Verde vivo** (#17573A): inicio del degradado del botón primario; etiqueta flotante de campo enfocado.

### Secondary
- **Oro** (#F5C211): acento de estado — borde y aura del pozo con foco, arco de progreso del medallón, spinner del botón. Nunca como relleno de superficies grandes ni como texto sobre suelo claro.
- **Ámbar** (#B7791F): advertencias legibles (texto e icono sobre suelo claro, p. ej. falta de configuración del servidor); el oro puro no contrasta como texto.

### Tertiary
- **Tomate** (#D4291E): errores y alertas destructivas; icono y texto en pozos de alerta, snackbar de error.

### Neutral
- **Tinta** (#1D2A20): negro verdoso de titulares y texto principal.
- **Tinta suave** (#4A5A4D): subtítulos, iconos prefijo, etiquetas de campo en reposo.
- **Suelo** (#F1F4EA): relleno de pozos, medallón y tarjetas neomórficas sobre el login.
- **Suelo centro** (#F7F9F2) / **Suelo borde** (#E9EDE2): centro y borde de la viñeta radial del fondo de autenticación.
- **Crema** (#FBF6E8): texto del botón primario; fondo del resto de la app.
- **Blanco** (#FFFFFF): highlight de las sombras neumórficas; tarjetas del sistema general.

### Named Rules
**La Regla del Oro Escaso.** El oro solo existe en estados (foco, progreso) y en el logo. Si aparece en reposo, el amarillo dejó de significar atención.
**La Regla del Único Verde.** Un solo elemento verde saturado por viewport: la acción principal. Todo lo demás se expresa en luz y sombra.

## Typography

**Display Font:** Roboto (fuente del sistema en Android)
**Body Font:** Roboto

**Character:** Trabajo sin ornamento: pesos firmes (w500–w700), tracking ligeramente cerrado en display, sin cursivas ni mayúsculas sostenidas.

### Hierarchy
- **Display** (700, 30px, altura 1.1, tracking −0.6px): "Bienvenido" en el login; títulos de pantalla grandes.
- **Subtitle** (400, 14.5px, tracking 0.2px): línea descriptiva bajo el display.
- **Body/Entrada de campo** (500, 16px): texto escrito por el usuario en pozos.
- **Label** (400, 15px): etiqueta de campo en reposo (tinta suave).
- **Label flotante** (600, 13.5px, verde vivo): etiqueta elevada con el campo enfocado o lleno.
- **Botón** (700, 16.5px, crema, tracking 0.3px): rótulo de acción principal.
- **Sección** (700, 12px, mayúsculas, tracking 0.8px): títulos de sección del resto de la app (componente Titulo).

## Layout

Columna única centrada, ancho máximo 400 en cualquier viewport; en móvil ocupa el ancho con 28px de aire lateral. El contenido de autenticación se centra verticalmente con scroll de respaldo para pantallas bajas. Ritmo vertical del login: medallón (136px) → 34px → display → 7px → subtítulo → 42px → campos (pozos de 64–68px separados 18px) → 36px → botón (58px). El resto de la app usa listas con tarjetas blancas (Bloque, radio 14px) y barra de acción fija al pie.

## Elevation & Depth

Dos sistemas de profundidad conviven deliberadamente: el sistema general de la app usa tarjetas planas con hairline verde; el mundo neomórfico del login esculpe por luz con doble sombra — nada de bordes, nada de rellenos ajenos al suelo.

### Shadow Vocabulary
- **Extruida** (oscura: tinta al 16%, offset 13px, blur 28px; clara: blanca pura, offset −13px, blur 28px): medallón y elementos que sobresalen.
- **Hundida/pozo** (interna: trazo tinta al 14% arriba-izquierda, trazo blanco al 90% abajo-derecha, blur 5px, recortado al radio): campos de texto y alertas.
- **Asiento del botón** (verde bosque al 32%, offset (0,10), blur 22, spread −4): sombra proyectada del botón primario; al pulsar se recoge a (0,3) blur 10.
- **Aura de foco** (oro al 22%, offset (0,5), blur 16, spread 1 + borde oro 1.4px): único resplandor del sistema, siempre ligado al foco de campo.

### Named Rules
**La Regla de la Luz Única.** La luz viene siempre de arriba-izquierda: sombra oscura abajo-derecha, highlight arriba-izquierda, también dentro de los pozos (invertido: oscuridad arriba-izquierda). Nunca dos luces.
**La Regla del Pozo.** Lo que se escribe se hunde; lo que se lee u observa sobresale. La profundidad es affordance, no adorno.

## Shapes

Radios generosos y coherentes: pozos y botón comparten 22px (la acción y la entrada son la misma familia), el medallón es círculo perfecto, las alertas 16px (un paso más discretas). El sistema general mantiene tarjetas de 14px y campos de 12px. Sin pills de contenido, sin esquinas duras en el mundo neomórfico.

## Components

### Buttons
- **Shape:** radio 22px, altura 58px, ancho completo de columna.
- **Primary:** degradado diagonal verde vivo → verde bosque; texto crema 16.5px w700; sombra de asiento verde.
- **Pressed:** escala 0.985, relleno verde bosque plano, sombra recogida — el botón se hunde como piedra.
- **Loading:** spinner oro 24px sobre el mismo verde; sin texto.
- **Hover/Focus:** sin anillos de focus decorativos; en móvil el hundimiento ES el feedback.

### Inputs / Fields (pozo)
- **Style:** relleno del color del suelo con degradado sutil (tinta 4.5% arriba → blanco 60% abajo), sombra interna pintada, radio 22px, icono prefijo tenue (tinta suave), etiqueta que flota.
- **Focus:** borde oro 1.4px + aura oro; etiqueta flotante verde vivo w600.
- **Error:** texto tomate w600 12.5px dentro del pozo; el pozo no cambia de color (el texto y la alerta portan el estado).
- **Suffix:** conmutador de visibilidad de contraseña en tinta suave.

### Cards / Containers
- **Sistema general:** tarjeta blanca plana, radio 14px, hairline verde al 8%, sin sombra (Bloque).
- **Mundo neomórfico:** contenedor = color del suelo + doble sombra; nunca borde + sombra juntos (regla de la puerta fantasma).

### Alerts
- **Error:** pozo hundido tintado (tomate al 7% de relleno, sombra interna tintada), icono y texto tomate.
- **Warning:** mismo pozo en ámbar al 10%; icono ámbar, texto tinta (legibilidad sobre suelo claro).

### Medallón (firma)
- Círculo extruido de 136px con el logo a 27px de aire; durante el envío de credenciales un arco de oro de 2.5px orbita su borde a razón de una vuelta cada 1.5s — el único movimiento autónomo de la superficie, y significa progreso.

### Navigation
- Sistema general: appbar verde bosque con texto blanco, títulos alineados a la izquierda; snackbar flotante.

## Do's and Don'ts

### Do:
- **Do** usar el oro solo para foco, progreso y detalles del logo (Regla del Oro Escasco).
- **Do** esculpir por doble sombra: elemento del color del suelo, luz de arriba-izquierda.
- **Do** mantener un solo elemento saturado por viewport (Regla del Único Verde).
- **Do** tintar todo texto secundario del verde de la marca (tinta suave), nunca gris neutro.
- **Do** traducir estado a profundidad: pulsado = hundido, foco = aura, envío = arco de oro.

### Don't:
- **Don't** combinar borde y sombra amplia en la misma superficie (puerta fantasma).
- **Don't** usar el oro como texto o relleno sobre suelos claros (falla 4.5:1); para advertencias usar ámbar #B7791F.
- **Don't** añadir kickers/eyebrows sobre los títulos; el display carga su propio peso.
- **Don't** meter gradientes, glass ni blur decorativos; la superficie es mate y esculpida.
- **Don't** suavizar la paleta con grises: el sistema es verde/blanco/amarillo/negro verdoso.

## Actualización de interfaz · 23 de octubre de 2026

Esta sección registra la especificación vigente para el tema y los componentes
compartidos. Sustituye los valores anteriores de fondo, cabecera, tarjetas,
foco y movimiento; el resto del documento conserva el contexto de la primera
iteración del login. Modo **Operate**: completar las mismas tareas con mayor
claridad, conservando permisos, peticiones, validaciones y destinos.

- **Superficies:** fondo `#F5F7F2`, paneles `#FAFCF8`, blanco para la luz;
  verde bosque y verde vivo existentes para texto, iconos y acciones.
  El amarillo original se mantiene en selección, venta rápida, avatar y progreso.
  Ámbar de texto `#805611` para estados pendientes legibles.
- **Profundidad:** tarjetas de radio 14 con sombra oscura `(3,4)`, desenfoque 12,
  y luz blanca `(-3,-3)`, desenfoque 10; sin borde añadido. Neomorfismo moderado
  también en los estados vacíos. Se conserva el logo original sin nuevos assets.
- **Tipografía:** Roboto del sistema y escala Material; títulos de pantalla 22/700,
  secciones 16/700 en caja natural, cuerpo 14–16 con interlineado 1.45.
  Los estilos conservan familia y color heredados. Cifras tabulares en `Dato`.
- **Campos y acciones:** campos de radio 14, contorno de foco verde de 2 dp;
  botones de radio 16, mínimo 48–52 dp. El login conserva su radio 22 y botón
  mínimo 58 dp, que crece con el texto. Las ayudas y errores admiten varias líneas.
- **Navegación:** cabecera clara con título verde y cuenta accesible. Barra Material
  inferior en móvil; rail con etiquetas a partir de 840 dp de ancho y 480 de alto.
  Los mismos destinos y la acción Vender conservan permisos y callbacks. El cuerpo
  de Inicio limita su ancho a 1040 dp; cambio de contraseña a 560 dp; barra de
  acciones a 760 dp. Las pestañas conservan su estado al cambiar de tamaño.
- **Texto ampliado:** los módulos de Almacén y los datos etiqueta/valor se apilan
  para aprovechar todo el ancho. Los selectores de productos se apilan en móvil
  compacto; botones de cantidad de al menos 48 dp con nombres accesibles.
- **Movimiento:** crossfade de 200 ms en títulos de sección y 180 ms entre texto
  y progreso del login. Hero `modulo-existencias` entre Almacén y Existencias,
  sin modificar las rutas. `disableAnimations` elimina estos efectos y detiene
  el arco del logo. Se conserva el feedback de progreso y la navegación nativa.
- **Coste:** sin paquetes, fuentes remotas ni imágenes nuevas. Tickers de pestañas
  ocultas desactivados; el logo está separado del repintado del arco de progreso.
  No se ha medido el tiempo de carga ni los FPS en un dispositivo real.

### Evidencia de revisión

Renderizados de widgets Flutter en `.impeccable/review/`, con Roboto, iconos
Material y sombras reales activadas: login, Almacén móvil/amplio, texto al 200%,
cantidades y formulario de contraseña. Son capturas de pruebas locales, no de un
teléfono: no había ningún dispositivo Android conectado durante esta revisión.
Los datos de sesión de las pruebas son ficticios y no se incorporan a la app.

`test/interfaz_test.dart` comprueba conservación de búsqueda y consultas al
redimensionar, acción Vender, navegación Hero/volver, login con texto ampliado,
límites del contador y validaciones existentes de contraseña. Las pruebas
anteriores de formatos y login se conservan. La integración con el servidor y
el rendimiento en hardware no forman parte de esta evidencia.

## Menú y KPI con mayor énfasis · segunda revisión

Por indicación del usuario, se amplía el uso del verde y amarillo a superficies
principales. Esta revisión sustituye la cabecera clara y la selección tenue de
la actualización anterior en Inicio; las pantallas secundarias conservan sus
cabeceras claras.

- Cabecera, navegación inferior y rail en verde bosque; selección amarilla,
  iconos inactivos blancos y acción Vender con disco amarillo en ambos tamaños.
  La navegación inferior tiene esquinas superiores de 24 dp y sombra suave.
- Existencias ocupa un acceso verde y Producción uno amarillo. Ambos conservan
  sus permisos y rutas, y se presentan en dos columnas cuando caben; en móvil
  estrecho o con texto ampliado se apilan. Los demás módulos se agrupan en una
  lista blanca con separadores, sin multiplicar tarjetas de idéntico peso.
- Los indicadores `Vendido`, `En el vehículo`, `QR por verificar` y `Total de
  ventas` usan los importes, condiciones y cálculos que ya tenía cada pantalla.
  No se añaden peticiones, métricas inventadas ni agregaciones entre módulos.
  Valores de 30 sp con cifras tabulares, etiqueta e icono reconocible; vendido
  y total en verde, paquetes y QR pendiente en amarillo. El QR solo se muestra
  cuando el importe existente es mayor que cero. El total de ventas sigue
  respondiendo a los filtros existentes y aparece cuando hay resultados.
- Se conserva el Hero de Existencias y las preferencias de movimiento reducido.
  No se incorporan paquetes ni assets nuevos. La familia tipográfica de los
  filtros se hereda de la escala Material para evitar sustituciones de fuente.

Capturas: `almacen-movil.png`, `almacen-amplio.png`, `almacen-texto-grande.png`,
`jornada-kpi.png`, `jornada-qr.png` y `ventas-kpi.png`, en `.impeccable/review/`.
Los importes mostrados en estas capturas son fixtures exclusivos de las pruebas;
la app muestra los datos reales de su API. Se conserva la limitación de validación
en hardware indicada arriba.
