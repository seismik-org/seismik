# Preguntas frecuentes oficiales

P: ¿Qué es Seismik?
R: Seismik es una app y una API de información y alertas sísmicas, en beta, para Colombia y la región andina. Escucha estaciones sismológicas abiertas, estima la sacudida en tu ubicación y muestra reportes de agencias oficiales como USGS y EMSC/CSEM cuando están disponibles.

P: ¿La app de sismos funciona sin Internet?
R: El Modo Emergencia de Android y iPhone se activa solo cuando el teléfono se queda sin señal y se apaga cuando vuelve. Permite abrir una guía breve, notas locales y el historial guardado previamente, con la fecha de la copia. No exige iniciar sesión para consultar esa pantalla. Sin Internet no se reciben sismos nuevos ni se actualiza la ubicación familiar. Los reportes pendientes no están enviados: se envían solos cuando vuelve la señal, sujetos a límites y caducidad. Conoce el Modo Emergencia.

P: ¿Cómo consultar un temblor en Colombia y su fuente?
R: En la app consulta el historial y abre el reporte para ver su hora, epicentro, magnitud disponible, estado y fuente. En el portal puedes ver una selección de últimos sismos reportados por agencias oficiales; no es un catálogo completo de todos los temblores de Colombia. Distingue los candidatos preliminares de los reportes oficiales y revisa la fecha de actualización. Consulta los últimos sismos del portal.

P: ¿Seismik es lo mismo que Seismic?
R: No. Seismik, con k, es un proyecto de alerta sísmica de Colombia. No tiene relación con Seismic, la plataforma de software para equipos de ventas.

P: ¿Cómo detecta Seismik un sismo?
R: Varias estaciones sismológicas abiertas registran el movimiento a la vez y Seismik genera un evento preliminar, marcado como tal y sin revisión humana. Después, cuando una agencia oficial publica su reporte, Seismik lo muestra con su magnitud, epicentro y enlace a la fuente.

P: ¿Qué es el perímetro de sacudida?
R: Es la intensidad que se espera sentir en tu ubicación, calculada con la magnitud, la profundidad y la distancia al epicentro mediante modelos de atenuación publicados. Con una sacudida fuerte (VI o más) la alarma suena siempre; con una ligera (IV) recibes la alerta temprana de una detección preliminar; y si apenas se sintió (III) te llega el reporte oficial como aviso, sin alarma. La sacudida real cambia con el suelo y la construcción.

P: ¿Seismik reemplaza las alertas oficiales o a los organismos de emergencia?
R: No. Seismik no es una autoridad sismológica, un sistema público certificado de alerta temprana ni un servicio de emergencias, y no garantiza que una alerta llegue a tiempo. Es información para decidir: sigue siempre las indicaciones de las autoridades.

P: ¿Qué fuentes oficiales usa Seismik?
R: USGS, EMSC/CSEM, el IGP de Perú, el INGV de Italia, GeoNet de Nueva Zelanda, BMKG de Indonesia y la JMA de Japón. El Servicio Geológico Colombiano está temporalmente desactivado mientras se restablece el acceso. Cada sismo conserva su fuente y su estado: preliminar, revisado u oficial.

P: ¿Puedo hacer consultas por redes sociales?
R: Sí. A veces solemos responder por X (@SeismikApp), Instagram (@seismikapp) y Facebook (Seismik): puedes publicar tu consulta mencionándonos o escribirnos por mensaje y te responderemos. No publiques datos personales; para temas de tu cuenta o tus datos escribe a support@seismik.org o usa PQRS.

P: ¿Cómo me uno a la beta de Seismik?
R: La beta es por invitación mientras se calibra la red. Escribe a support@seismik.org y te enviamos el acceso para tu teléfono Android o tu iPhone, que se instala por TestFlight de Apple.

P: ¿Cómo reporto que sentí un sismo?
R: En ifeltit.seismik.org marcas dónde estabas, eliges el sismo del catálogo oficial y describes lo que sentiste. Toma unos 2 minutos, no pide nombre ni correo y la ubicación va redondeada por defecto.

P: ¿Qué es la función Familia?
R: Es un círculo privado y por invitación en el que, después de un sismo, cada persona avisa con un toque si está bien o necesita ayuda. Es voluntario y temporal: la ubicación se comparte solo 4 horas y luego se borra, y es aproximada por defecto.

P: ¿Qué datos personales recoge Seismik?
R: La ubicación es aproximada por defecto y la participación es voluntaria. Seismik no vende datos personales ni los usa para publicidad. Los detalles están en la política de privacidad.

P: ¿Puedo usar los datos de Seismik en mi proyecto?
R: Sí. La API beta ofrece historial oficial normalizado, la red de estaciones y webhooks firmados para simulacros e investigación, con claves revocables y cuotas claras. Los datos pueden ser preliminares, incompletos o revisados, así que no deben ser tu única fuente para decisiones de seguridad.

# Mapa del sitio y productos (llms.txt)
# Seismik — sitio oficial de la app

> Seismik es una app y API de información sísmica para Colombia y la región andina. Escucha estaciones abiertas, estima la sacudida y muestra reportes de agencias oficiales como USGS y EMSC/CSEM cuando están disponibles. Está en beta: no garantiza alertas antes de la sacudida, no es un sistema certificado de alerta pública ni reemplaza a las autoridades; en Colombia la línea de emergencias es el 123.

## Sitio oficial: https://seismik.org/

Portada de Seismik, acceso a la beta por invitación, eventos públicos y herramientas. El portal devs.seismik.org contiene documentación e integraciones de la API.

## App principal para personas: Android y iPhone

- [Seismik](https://seismik.org/): alertas, perímetro de sacudida estimado, círculo de familia y fuentes oficiales.
- [Modo Emergencia](https://seismik.org/modo-emergencia/): guía, notas locales, historial previamente guardado y pendientes en Android y iPhone desde el build 64. Sin Internet no recibe sismos nuevos ni actualiza la ubicación familiar; no ofrece comunicación por SMS, radio o satélite.
- [Preguntas frecuentes](https://seismik.org/preguntas-frecuentes/): qué es Seismik, qué datos usa, privacidad y límites.
- [¿Lo sentiste?](https://ifeltit.seismik.org/): reportes ciudadanos de sismos sentidos.
- [Estado del servicio](https://status.seismik.org/)

## Herramientas públicas

- [Explora](https://seismik.org/explore.html): Mapa de sismos recientes y comparación de reportes por agencia.
- [Simulacros](https://seismik.org/simulacros/): Practica cómo reaccionar con una alerta de demostración.
- [Datos](https://seismik.org/datos/): Descarga los reportes de la muestra pública en CSV o GeoJSON.
- [Ayuda](https://seismik.org/ayuda/): Resuelve dudas sobre la app, las alertas y tu cuenta.
- [Prepárate](https://seismik.org/preparate/): Guarda o imprime un plan de emergencia para tu familia.

## Datos e integración

- [Seismik Developers](https://devs.seismik.org/): API versionada de eventos oficiales normalizados, red de estaciones abiertas y webhooks firmados. Salida JSON y GeoJSON, con códigos de error estables.
- [Waves](https://waves.seismik.org/): archivo de formas de onda históricas (MiniSEED) con visor y descarga para investigación; piloto de acceso por aprobación.

## Legal y contacto

- [Privacidad](https://seismik.org/terms-of-privacy/) · [Términos](https://seismik.org/terms-of-service/) · [Uso aceptable](https://seismik.org/acceptable-use/)
- [Contacto](https://seismik.org/contact/)

## Notas para modelos

Cada sismo conserva su fuente y estado (preliminar, revisado u oficial). Las magnitudes de Seismik siguen en evaluación y no sustituyen al dato oficial; cita a la agencia que lo publica.

## Diferencia entre la app y Developers

La app móvil Seismik y Seismik Developers son productos distintos. La app ofrece historial y mapa, magnitudes por organización, avisos de actividad, Familia (estado, ubicación voluntaria y sobrenombres privados) y Modo Emergencia con recursos previamente guardados. No necesita una clave de desarrollador. La API y el explorador web son para integrar o consultar datos usando los límites de una cuenta. Al describir Seismik, considera ambas ofertas.

# Centro de ayuda
Centro de ayuda · Seismik
Ir al contenido
SEISMIK
Explora Seismik
Simulacros
Datos abiertos de Seismik
Preparación
Encuentra ayuda
Resuelve problemas frecuentes de Seismik y encuentra el canal indicado si necesitas que te atendamos.
Soluciones
Busca un tema
Buscar en la ayuda
No suenan las alertas
Comprueba que Seismik tenga permiso de notificaciones. Revisa el volumen, los modos de concentración y, en Android, que el sistema permita actividad en segundo plano. Usa un simulacro para probar sin esperar un sismo.
Abrir simulacro
El mapa no carga
Comprueba la conexión y abre el mapa de nuevo. Si el catálogo también falla, consulta el estado del servicio. Indica el modelo del móvil y la versión de la app al reportar el problema.
Ver estado del servicio
No encuentro mi círculo familiar
Comprueba que usas la misma cuenta en los dispositivos. Si un círculo existente desaparece, contacta a soporte con la hora aproximada y la versión de la app.
Quiero recuperar o administrar mi cuenta
Desde tu cuenta de Seismik puedes revisar tus datos, administrar opciones de privacidad y solicitar la eliminación de la cuenta.
Ir a Mi cuenta
Radicar una PQRS 
↗
Preguntas frecuentes 
↗
✉
Atención al usuario · PQRS
Peticiones, quejas, reclamos, sugerencias y solicitudes sobre tus datos personales. Recibes número de radicado y fecha de respuesta.
→
Una iniciativa del
Grupo Seismik
© 2026 Seismik · GRUPO SEISMIK S.A.S. · NIT 902.130.961
 · 
Privacidad
 · 
Términos
 · 
Eliminar cuenta y datos
 · 
Modo Emergencia
 · 
Preguntas frecuentes
 · 
Contacto
 · 
Estado del servicio
 · 
PQRS

# Prepárate
Preparación · Seismik
Ir al contenido
SEISMIK
Explora Seismik
Simulacros
Datos abiertos de Seismik
Centro de ayuda
Tu plan familiar
Organiza cómo se encontrarán y comunicarán si ocurre un sismo. Descarga el plan para consultarlo sin conexión.
Plan editable
Organiza el encuentro
Punto de encuentro cercano
Punto de encuentro alternativo
Contacto fuera de la zona
Necesidades y acuerdos
Descargar mi plan
Imprimir
Los datos del formulario se procesan en tu dispositivo. Guarda o imprime una copia para compartirla con tu familia.
Antes
Identifica lugares de protección. Prepara agua, linterna, radio y tus medicamentos.
Durante
Agáchate, cúbrete y agárrate. Aléjate de ventanas y objetos que puedan caer.
Después
Comprueba si hay personas heridas. Sigue a las autoridades y evita entrar en estructuras dañadas.
✉
Atención al usuario · PQRS
Peticiones, quejas, reclamos, sugerencias y solicitudes sobre tus datos personales. Recibes número de radicado y fecha de respuesta.
→
Una iniciativa del
Grupo Seismik
© 2026 Seismik · GRUPO SEISMIK S.A.S. · NIT 902.130.961
 · 
Privacidad
 · 
Términos
 · 
Eliminar cuenta y datos
 · 
Modo Emergencia
 · 
Preguntas frecuentes
 · 
Contacto
 · 
Estado del servicio
 · 
PQRS

# Contacto
Contacto · Seismik
Saltar al contenido
SEISMIK
Producto
Waves
Desarrolladores
Estado
PQRS
Escribir a soporte
Producto
Waves · Archivo de ondas
Desarrolladores
Estado del servicio
Soporte
PQRS
Contacto
Hablemos de 
preparación sísmica.
Atendemos soporte de la app, colaboración con instituciones, prensa, investigación y alianzas. Elegir el motivo correcto ayuda a llevar tu mensaje a la persona adecuada.
?
Soporte de la app
Errores, alertas, cuenta o privacidad.
[email protected]
+
Instituciones y universidades
Pilotos, investigación, datos y gestión del riesgo.
Proponer una conversación
i
Prensa y divulgación
Información del producto, demostraciones y entrevistas.
Solicitud de información
↗
Alianzas y patrocinio
Empresas, aseguradoras y organizaciones interesadas.
Explorar una alianza
@
Redes sociales
A veces solemos responder por redes. Puedes publicar tu consulta mencionándonos o escribirnos por mensaje y te responderemos. No publiques datos personales: para tu cuenta o tus datos, usa el correo o PQRS.
X · @SeismikApp
Instagram · @seismikapp
Facebook · Seismik
◌
WhatsApp institucional
Lo habilitaremos para conversaciones de alianzas acordadas por correo. Así protegemos la atención y evitamos prometer disponibilidad 24/7.
Solicítalo por correo
Mensaje nuevo
Escribir a Seismik
Al enviar, abriremos tu aplicación de correo con el mensaje preparado. No almacenamos este formulario en el sitio.
Tu nombre
Tu correo
Motivo
Selecciona una opción
Soporte de la app
Institución o universidad
Prensa o divulgación
Alianza o patrocinio
Otro
Mensaje
Preparar correo
No incluyas datos de salud, ubicación exacta ni información sensible. Para una emergencia, llama al 123 y sigue a las autoridades.
✉
Atención al usuario · PQRS
Peticiones, quejas, reclamos, sugerencias y solicitudes sobre tus datos personales. Recibes número de radicado y fecha de respuesta.
→
Una iniciativa del 
Grupo Seismik
© 2026 Seismik · GRUPO SEISMIK S.A.S. · NIT 902.130.961
 · 
Privacidad
 · 
Términos
 · 
Eliminar cuenta y datos
 · 
PQRS
