# PREGUNTAS FRECUENTES OFICIALES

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

# MAPA DEL SITIO Y PRODUCTOS (llms.txt)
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

# MODO EMERGENCIA (https://seismik.org/modo-emergencia/)
Modo de emergencia · Seismik 
 Saltar al contenido 
 Funcionalidad de la app · Android y iPhone · Beta
 Modo Emergencia: recursos para sismos sin conexión.
 Un terremoto puede interrumpir Internet. Por eso Seismik pasa sola al Modo Emergencia cuando el teléfono se queda sin señal y vuelve a la normalidad cuando regresa: una franja roja arriba de la app abre una guía breve, tus notas y la información sísmica que ya haya guardado. Disponible desde la versión 65 de las apps en beta.
 Prepáralo antes de perder la señal
 Instala la versión actual de la beta de Android o iPhone (la 65 o una posterior) y abre la app mientras tengas conexión, para que guarde el historial.
 En Configuración, abre Modo de emergencia sin conexión y revisa la fecha de la copia guardada.
 Escribe tus notas: por ejemplo, el punto de encuentro acordado con tu familia. Se guardan en ese teléfono, no se envían al círculo familiar.
 No tienes que activar nada: si pierdes la señal, el modo se enciende solo en unos segundos y se apaga solo cuando vuelve, y entonces se envía lo pendiente. Si la señal es tan débil que nada carga, puedes dejarlo fijo con Mantener activo aunque haya señal .
 La pantalla de emergencia no exige iniciar sesión. Sin embargo, no omite la autenticación ni los permisos que requieren los reportes y las funciones familiares.
 Qué puedes consultar sin Internet
 Guía breve: texto incluido en la app; no necesita descargar una página para abrirse.
 Notas locales: hasta 1.000 caracteres para tu plan de encuentro. No escribas contraseñas ni información sensible innecesaria.
 Historial guardado: los eventos descargados previamente, con la fecha de la copia. Una instalación sin historial no inventa datos.
 Pendientes: consulta cuántos reportes esperan envío. Guardado no significa recibido por Seismik ni por tu familia.
 Si tienes una conexión muy lenta
 La app adapta las consultas según su respuesta: reduce los lotes de eventos, espacia las actualizaciones y permite cargar mapas bajo demanda. Esto reduce transferencias, pero no garantiza funcionar con cualquier señal 2G o 3G: también importan la cobertura, la latencia y que la conexión HTTPS se complete. El modo sabe que hay red por lo que ve el teléfono: un Wi-Fi sin salida a Internet puede no activarlo, y entonces conviene dejarlo fijo.
 Qué no funciona sin conexión
 No se reciben sismos nuevos ni se actualiza la ubicación familiar sin Internet. La copia del historial no es un monitor en vivo. Los mapas externos pueden necesitar red; no se descargan mapas completos para uso offline. La app no envía mensajes por SMS, radio o satélite.
 El modo pausa la consulta del historial y el envío de pendientes, pero no apaga las radios del teléfono ni desactiva las notificaciones push: si existe conexión, estas siguen dependiendo del sistema, los permisos y el servicio. Los pendientes se envían solos cuando el modo se apaga porque vuelve la señal, y respetan los límites y la caducidad de la app; no se garantiza su entrega.
 Preparación sísmica y fuentes
 La guía breve de la app se basa en las recomendaciones de los CDC sobre seguridad ante terremotos . Consulta esa fuente mientras tengas conexión y acuerda tu plan con las personas de tu hogar. Sigue las indicaciones de las autoridades locales para tu situación.
 Seismik es independiente y no representa a ninguna entidad pública. No es un sistema público certificado de alerta temprana ni sustituye a los servicios de emergencia. No garantiza avisar antes de la sacudida. En Colombia, la línea de emergencias es el 123; una llamada también depende de la disponibilidad de la red telefónica.
 Pedir acceso a la app beta Preguntas sobre sismos y alertas

# ELIMINAR CUENTA (https://seismik.org/delete-account/)
Eliminar cuenta y datos · Seismik 
 SEISMIK · PRIVACIDAD
 Eliminar tu cuenta y tus datos.
 Si inicias sesión, eliminamos tu cuenta y tus datos al instante. Si no puedes, solicita la eliminación con el formulario, sin necesidad de usar la aplicación.
 Eliminar ahora mismo
 Comprobando tu sesión…
 Si puedes iniciar sesión en Seismik, esta es la forma más rápida: confirmas que eres tú y eliminamos tu cuenta al instante, sin esperar una revisión.
 Iniciar sesión para eliminar 
 Si no puedes iniciar sesión, usa el formulario de abajo.
 Sesión iniciada como . 
 Al confirmar se elimina de inmediato, sin posibilidad de recuperarla:
 Se conserva:
 Por seguridad, tu inicio de sesión debe ser de los últimos 10 minutos. Volver a iniciar sesión 
 Para confirmar escribe ELIMINAR 
 Eliminar mi cuenta y mis datos 
 Tu cuenta y tus datos fueron eliminados. La sesión se cerró en este navegador. Las sesiones abiertas en tus teléfonos dejan de funcionar; si quieres, desinstala la app.
 Los registros contables de facturación, si existían, se conservan por obligación legal.
 Un paso externo quedó pendiente y lo completamos nosotros: no tienes que hacer nada más.
 Si no puedes iniciar sesión: solicitar eliminación
 Escribe el correo con el que iniciaste sesión en Seismik. Verificaremos razonablemente que la solicitud proviene de la persona titular antes de aplicar cualquier cambio, y te escribiremos a ese mismo correo para confirmarlo.
 Correo asociado a tu cuenta 
 ¿Qué quieres eliminar? 
 Mi cuenta completa 
Perfil, dispositivos, círculo familiar y reportes asociados. 
 Sólo datos concretos 
Indica cuáles abajo; la cuenta sigue activa. 
 Detalles (opcional) 
 Al enviar te pediremos una verificación de seguridad con Google reCAPTCHA (o Cloudflare Turnstile si no carga).
 Enviar solicitud 
 ¿Prefieres escribir tú mismo? Envía un correo a [email protected] con el asunto Solicitud de eliminación de cuenta Seismik .
 Qué eliminamos
 Tras verificar razonablemente que la solicitud proviene de la persona titular, eliminamos o desvinculamos, según corresponda:
 el perfil de autenticación y el correo asociado;
 registros de dispositivos, tokens de notificaciones y preferencias de alertas;
 membresías de círculos familiares y ubicaciones compartidas que aún estén vigentes;
 reportes voluntarios y comentarios que puedan asociarse razonablemente a tu cuenta.
 Datos que podemos conservar
 Podemos conservar durante el tiempo estrictamente necesario registros mínimos de seguridad, prevención de fraude y cumplimiento de obligaciones legales. Las observaciones y métricas que ya fueron anonimizadas o agregadas para investigación, fiabilidad sísmica o estadística no permiten identificarte y pueden conservarse. Si existen copias de respaldo, no se restaurarán para reactivar una cuenta eliminada y se depurarán conforme a su ciclo operativo de seguridad.
 Plazo
 La eliminación con sesión iniciada es inmediata. Con el formulario, confirmaremos la recepción y, si hace falta, pediremos información adicional para verificar la solicitud. Procuramos completar solicitudes verificadas en un plazo de hasta 30 días calendario, salvo que una obligación legal requiera otra conservación. También puedes pedir acceso, corrección, revocación de autorización o eliminación parcial usando el mismo formulario o el mismo correo.
 Si no puedes acceder al correo
 Escribe a [email protected] con el asunto No puedo acceder a mi correo de Seismik . Te indicaremos una forma proporcional de verificar la titularidad sin pedir información sensible innecesaria.

# CÍRCULO DE FAMILIA Y GRUPOS (https://seismik.org/grupo/)
Grupo Seismik 
 Saltar al contenido 
 Grupo Seismik
 Ideas que conectan
con la vida. 
 Creamos experiencias y soluciones para las personas. Somos Grupo Seismik: un punto de encuentro entre los momentos que compartimos, la vida en comunidad y la tecnología que nos informa.
 Conoce nuestras iniciativas Hablemos 
 Experiencias Momentos que compartimos 
 Comunidad Soluciones cotidianas 
 Tecnología Información que acerca 
 Nuestras marcas Grupo Seismik 
 Jade Events & Experiences 
 PortiPaq Paquetes en tu conjunto 
 Seismik Información sísmica y tecnología 
 LiveAhora Deporte que nos conecta 
 Cuatro iniciativas. Una visión centrada en las personas.
 Lo que nos mueve
 Cuatro iniciativas. Un mismo impulso.
 Diferentes formas de aportar algo útil a tu día a día.
 Experiencias
 Jade Events & Experiences 
 Momentos que nos reúnen.
 Eventos y experiencias que ponen a las personas en el centro. Un espacio del Grupo Seismik para dar vida a los momentos que queremos compartir.
 Explora Jade 
 Comunidad
 PortiPaq
 Tus paquetes, más cerca.
 Una iniciativa para facilitar la recogida de paquetes en conjuntos residenciales. Pensada alrededor de una necesidad cotidiana: recoger tus entregas en el lugar donde vives.
 Explora PortiPaq 
 Tecnología
 Seismik
 Entender la tierra que habitamos.
 Información sísmica para Colombia y la región andina, aplicaciones móviles y una API para desarrolladores. Reúne catálogos con atribución de fuentes, reportes ciudadanos y recursos de emergencia sin conexión.
 Explora Seismik 
 Deportes
 LiveAhora
 El deporte se vive juntos.
 El espacio deportivo del Grupo Seismik. Transmisiones con derechos emitidos por CSN (Creator Sports Network).
 Explora LiveAhora 
 Seismik está en beta. No predice terremotos ni garantiza alerta temprana. Sin conexión, los recursos de emergencia no reciben nuevos sismos.
 Nuestro punto en común
 Las personas primero.
Las ideas, en movimiento.
 Un evento que reúne. Un paquete que recoges en tu conjunto. Información para comprender un sismo. Un encuentro deportivo que compartimos. Nuestras iniciativas trabajan en ámbitos distintos y comparten una intención: acercar soluciones a situaciones reales.
 El ecosistema Seismik
 Encuentra el portal que necesitas.
 Información sísmica, herramientas para construir y canales para participar.
 Sigamos conectando
 Toda buena idea empieza
con una conversación.
 Contacta al grupo

# POLÍTICA DE PRIVACIDAD (https://seismik.org/terms-of-privacy/)
Política de privacidad · Seismik 
 SEISMIK · POLÍTICA DE PRIVACIDAD
 Qué datos usa Seismik y qué control tienes.
 Esta política explica qué datos personales trata Seismik, para qué, con quién los comparte y cómo ejercer tus derechos. Seismik es un servicio de GRUPO SEISMIK S.A.S. en etapa beta; no es una entidad pública ni representa a ninguna. Actualizada el 18 de diciembre de 2026 ( qué cambió ). Los nuevos plazos máximos de conservación se aplican desde el 11 de diciembre de 2026; las funciones opcionales nuevas requieren tu autorización antes de usarlas. Consulta el resumen de esta actualización .
 1. Responsable y contacto
 El responsable del tratamiento es GRUPO SEISMIK S.A.S. , sociedad por acciones simplificada colombiana identificada con NIT 902.130.961, con domicilio en Bogotá D.C. (dirección Diagonal 46 n.º 76-39, Bogotá D.C., teléfono 311 852 5129) y matrícula mercantil 04182784 de la Cámara de Comercio de Bogotá. Opera Seismik y los demás servicios del Grupo Seismik (Waves, I Felt It, LiveAhora, JADE Eventos y PortiPaq). En esta política, «Seismik» y «nosotros» se refieren a esa sociedad. Correo: [email protected] .
 Para consultas, reclamos o ejercicio de tus derechos usa pqrs.seismik.org , el canal de peticiones, quejas, reclamos y sugerencias del Grupo Seismik, o escribe a [email protected] . Cada solicitud recibe un número de radicado y la fecha límite de respuesta. Si no estás de acuerdo con nuestra respuesta, puedes acudir a la Superintendencia de Industria y Comercio de Colombia.
 2. A qué se aplica
 A los sitios seismik.org, auth.seismik.org, myaccount.seismik.org, devs.seismik.org, waves.seismik.org, status.seismik.org, pqrs.seismik.org y el formulario «¿Lo sentiste?»; a la API api.seismik.org; y a las aplicaciones de Seismik para Android, iPhone y Wear OS.
 3. Qué datos tratamos
 Datos del dispositivo: un identificador aleatorio de instalación, versión de la app, sistema operativo, idioma, país según la configuración del teléfono, preferencias de alertas y el token con el que Google o Apple entregan notificaciones. No pedimos tu número de teléfono, tus contactos ni tu identidad civil para usar la app.
 Verificación de la app: usamos Firebase App Check, con Play Integrity en Android y la verificación de Apple en iPhone, para comprobar que las solicitudes vienen de una app genuina. Google y Apple reciben datos técnicos del dispositivo para emitirla.
 Ubicación: solo si concedes el permiso. La app envía a nuestros servidores la ubicación que el sistema le entrega, precisa o aproximada según el permiso que hayas dado, junto con tus preferencias, para calcular la distancia a un sismo y decidir si te avisamos. Se actualiza cada vez que la app se registra. Puedes retirar el permiso en cualquier momento desde el sistema operativo.
 Detección colaborativa: mientras la app está abierta, usa el acelerómetro y, si detecta un movimiento compatible con un sismo, envía la aceleración máxima, la hora y tu ubicación. Puedes desactivarla en Ajustes. Si activas además el modo en segundo plano, que viene apagado, la app lo hace también con la pantalla apagada mediante un servicio en primer plano con notificación visible.
 Reportes voluntarios: tus respuestas de «Sismo sentido» y de daños, un comentario opcional, el momento observado y la ubicación que elijas, que si es aproximada se redondea a unos 1 km. Cada reporte desde la app queda asociado al identificador de tu dispositivo. No pedimos fotos, videos ni audio. El formulario «¿Lo sentiste?» de la web no pide nombre ni correo.
 Cuenta: si inicias sesión con Google, GitHub, Apple o con correo y contraseña mediante Firebase Authentication, recibimos tu dirección de correo y tu nombre. Los accesos con contraseña se validan directamente con Firebase; no recibimos las contraseñas de Google, GitHub ni Apple.
 Círculos familiares: un alias que eliges, tu pertenencia a un círculo creado por invitación y la ubicación que decidas compartir. La ubicación aproximada se redondea a unos 1 km antes de guardarse; la precisa exige tu consentimiento expreso. Compartes tu ubicación de tres maneras: a mano, durante 15 minutos a 4 horas; junto con un aviso de «estoy bien» o «necesito ayuda», durante 4 horas por defecto y hasta 12; o de forma automática, solo si activas esa opción: cuando se emite una alerta, compartimos con tu círculo tu última ubicación aproximada registrada en la última hora, durante 1 hora. Puedes dejar de compartir en cualquier momento. Solo las personas que aceptaron una invitación a tu mismo círculo pueden consultar una ubicación vigente. Los círculos no hacen rastreo continuo.
 Mensajes familiares: texto, alias, identificadores de conversación, emisor y destinatario, y fechas de envío, recepción y caducidad. Los mensajes del círculo los consultan sus integrantes; los privados solo sus participantes mediante los controles del servidor. No tienen cifrado de extremo a extremo: Seismik puede procesar su contenido para prestar la función. No incluyas documentos, contraseñas ni información sensible innecesaria. Puedes bloquear mensajes de un integrante y comunicar abusos a soporte; el bloqueo no oculta los avisos de seguridad familiares.
 Reportes de abuso: si reportas un abuso en abuse.seismik.org o desde la app, la conversación con el asistente, un resumen, la categoría y la urgencia, el contacto opcional que dejes y, si llegas desde la app, identificadores internos del círculo de quien reporta y de la persona señalada (no sus nombres ni correos). Si el caso lo exige, también los mensajes del chat familiar que sustentan el análisis y la decisión tomada. No guardamos tu dirección IP en este canal. Cómo funciona se explica en la sección 11 .
 Autorizaciones: decisiones sobre funciones opcionales, versión del aviso, fecha registrada por el servidor y huella del texto mostrado. Para menores: franja de edad, referencia de solicitud, datos de contacto del representante verificado, funciones elegidas, declaración y revisión de representación. El panel registra método, fecha y huella de la evidencia; no recoge copias de documentos de identidad. La declaración de mayoría de edad de un adulto es una declaración propia, no una verificación documental.
 Portal de desarrolladores y Waves: en el portal de desarrolladores, tu correo, tu perfil básico, las claves de API que crees, sus permisos y métricas mínimas de uso. En Waves, el acceso exige un correo autorizado, y de cada descarga guardamos el identificador del archivo y una huella parcial del correo, no el correo.
 Cookies necesarias: usamos la sesión central de Seismik y un identificador aleatorio de navegador para seguridad del acceso y para evitar avisos repetidos. No se usan para publicidad.
 Registros técnicos: nuestros servidores registran la dirección IP, la fecha y hora y la dirección solicitada de cada petición, para seguridad y para limitar abusos. Como el tráfico pasa por Cloudflare, nuestros servidores reciben de Cloudflare la dirección IP real de quien visita, para ese mismo fin.
 Solicitudes PQRS: en pqrs.seismik.org pedimos tu nombre, tu correo y, si quieres, tu teléfono; el tipo y número de documento cuando la solicitud es sobre datos personales, porque la ley nos pide identificar al titular; si actúas por otra persona, el nombre de esa persona y tu calidad (representante, apoderado o causahabiente); el servicio, el asunto, lo que nos cuentas y los documentos que adjuntes, tú o nuestro equipo. También guardamos el número de radicado, las fechas, el estado del trámite y el país aproximado de la conexión. Solo los usamos para tramitar y responder la solicitud, acreditar que la atendimos y mejorar la atención. El expediente y los adjuntos se guardan en Google Cloud y las comunicaciones salen desde [email protected] mediante Resend. El enlace de seguimiento que te enviamos es personal: guardamos solo una huella de cada enlace, no el enlace.
 Verificación de edad: si la información de edad que comparten Google Play o Apple con la app indica que podrías ser menor de 18 años, o si verificas tu identidad como representante, puedes verificarte con nuestro proveedor Didit. Didit trata una selfie, una prueba de vida y, si hace falta, tu documento; estimar la edad a partir del rostro es un dato sensible. Seismik no recibe esas imágenes: solo el resultado (edad confirmada, menor de edad o no concluyente), la franja de edad cuando eres menor y una huella del identificador de la sesión. De Google Play y Apple, la app evalúa tu rango de edad en tu propio teléfono y solo nos informa si indica que eres menor de 18 años (sí o no), cuando ese resultado cambia o cuando indica un menor, para decidir si pedir la verificación; no guardamos el rango ni tu edad. Las versiones anteriores de la app enviaban el tope del rango; tampoco se guardaba.
 Formularios web y acciones delicadas: para distinguir a las personas de los programas automáticos usamos Cloudflare Turnstile en los formularios y, antes de eliminar datos o tu cuenta, quitar un acceso o gestionar claves de API y webhooks, Google reCAPTCHA o Cloudflare Turnstile, según el que elijas en Mi cuenta (Google reCAPTCHA por defecto; si uno no carga, ofrecemos el otro). El verificador recibe datos técnicos del navegador y del dispositivo, la dirección IP y su interacción con la prueba; Google puede usar cookies propias para ello. Seismik solo recibe el resultado de la verificación y guarda en tu cuenta qué verificador prefieres. El correo que escribes en el formulario de eliminación se usa para verificar tu solicitud y enviarte el acuse, y se guarda en nuestra cola de solicitudes de eliminación, que descarta primero las más antiguas.
 Se quedan solo en tu teléfono las notas del Modo Emergencia, la copia del historial para consultar sin conexión y los reportes pendientes de envío.
 No usamos publicidad, no vendemos datos y no incluimos herramientas de analítica ni de reporte de fallos de terceros.
 4. Para qué los usamos
 Para registrar tu dispositivo y entregarte alertas; estimar la sacudida donde estás; recibir y sincronizar reportes, también los hechos sin conexión; permitir el inicio de sesión y los círculos familiares; operar el portal de desarrolladores y Waves; prevenir fraude y abuso; atender reportes de abuso y proteger a las personas de los círculos familiares; mejorar la calidad de la detección; atender solicitudes de soporte; y enviar comunicaciones necesarias sobre tu cuenta, seguridad y cambios sustanciales en los documentos del servicio. Las señales y los reportes pueden usarse de forma agregada o anonimizada para investigación y evaluación de riesgo.
 5. Autorización
 Informamos de las funciones y sus datos antes de habilitarlas. La consulta pública no requiere cuenta, ubicación ni sensores, aunque la infraestructura procesa datos técnicos necesarios de la solicitud. Las versiones con los nuevos controles permiten elegir entre consulta pública y funciones personales. La detección colaborativa y su modo en segundo plano están apagados inicialmente: requieren una decisión afirmativa sobre el aviso específico. Una preferencia antigua activada por defecto no se convierte en autorización nueva.
 El permiso de ubicación del sistema operativo es adicional y no sustituye la autorización informada para cada finalidad. Puedes retirar permisos y desactivar funciones en Ajustes. Revocar la participación con sensores no desactiva por sí mismo las alertas. Para retirar otros tratamientos, consultar pruebas o pedir eliminación usa Mi cuenta o soporte. Las funciones de cuenta, seguridad y comunicaciones necesarias se limitan a las finalidades informadas y al fundamento que corresponda; no implican aceptar publicidad.
 6. Con quién compartimos datos
 No vendemos datos personales. Usamos proveedores para operar Seismik, bajo medidas de seguridad apropiadas:
 Google Cloud Platform (GCP): proveedor principal de alojamiento, procesamiento y almacenamiento de Seismik, incluida la infraestructura de sus sitios, API, cuentas y funciones de la app. Google presta estos servicios por cuenta de GRUPO SEISMIK S.A.S., que sigue a cargo del tratamiento y de atender tus derechos. La infraestructura principal contratada en GCP está configurada en Estados Unidos; los servicios globales de Google pueden implicar tratamiento en otros países conforme a sus condiciones aplicables. También usamos Firebase para autenticación, notificaciones y verificación de la app, además de Play Integrity, mapas e inicio de sesión de Google.
 Google Vertex AI (modelos Gemini): el asistente del buzón de abuso usa un modelo de Google dentro de Google Cloud, con la cuenta de servicio de Seismik. Recibe el texto de la conversación y, cuando corresponde, los mensajes que se analizan; la función de razonamiento extendido está apagada. Según las condiciones de Google Cloud para sus clientes, Google no usa estos datos para entrenar sus modelos sin autorización del cliente. Seismik no envía a Vertex AI tu nombre, correo ni ubicación.
 Apple: notificaciones, verificación de la app e inicio de sesión.
 Google reCAPTCHA: verificación de que una acción delicada la pide una persona, prestada por Google como parte de Google Cloud. Se carga solo cuando haces una de esas acciones, no al visitar las páginas. Se rige además por la Política de privacidad y los Términos de Google.
 Cloudflare: gestiona el DNS de seismik.org, emite los certificados de seguridad (TLS), entrega el tráfico de este sitio y de la mayoría de sus subdominios (portales y API) como intermediario antes de que llegue a Google Cloud, y presta la verificación antiabuso Turnstile y las reglas de protección contra abuso. Por eso Cloudflare procesa la dirección IP y los datos técnicos de cada petición. Según su política de privacidad actualizada, vigente desde el 15 de enero de 2027, Cloudflare trata los «datos de red» de la visita (por ejemplo dirección IP, tipo de navegador, identificadores de dispositivo, páginas vistas y páginas de referencia) como responsable independiente, para detectar y prevenir amenazas y mejorar sus servicios; Cloudflare indica que esto no cambia la información que recoge. Seismik no controla ese tratamiento. Puedes consultar la Política de privacidad de Cloudflare . Cloudflare puede tratar datos en Estados Unidos y otros países.
 GitHub: inicio de sesión, si lo eliges.
 Didit: verificación de edad y de identidad del representante, como encargado del tratamiento, con datos alojados en la Unión Europea (Irlanda). Didit no usa los datos de Seismik para entrenar modelos y Seismik pide borrar cada sesión en Didit en cuanto guarda el resultado.
 Google Play y Apple: si compartes tu rango de edad con la app, la tienda se lo entrega a la app y esta solo nos informa si indica que eres menor de 18 años, para decidir si pedir la verificación de edad. Lo decides tú en el aviso del sistema.
 Resend: envío de comunicaciones de cuenta: verificación de correo, recuperación de contraseña, avisos de acceso, confirmaciones de eliminación, constancias de radicación de PQRS y cambios sustanciales de los documentos del servicio, desde servidores en São Paulo, Brasil. Recibe tu correo y el texto del mensaje, y no rastrea aperturas ni clics. También avisa al equipo de soporte de cada reporte de abuso, con el resumen del caso y sin tu dirección IP.
 Estos proveedores pueden tratar datos fuera de Colombia, entre otros países en Estados Unidos y Brasil. Las transmisiones y transferencias que correspondan deben realizarse con los mecanismos y garantías exigidos por la normativa colombiana. El uso de un proveedor no autoriza finalidades distintas de las informadas; cuando un nuevo tratamiento requiera autorización adicional, la solicitaremos antes de aplicarlo.
 Si abres un formulario de una entidad externa (por ejemplo, el SGC o el USGS), ese trámite se rige por la política de esa entidad; Seismik no envía automáticamente tus reportes a ninguna entidad. Podemos revelar datos cuando una autoridad competente lo exija conforme a la ley.
 7. Cuánto tiempo los conservamos
 Ubicación compartida con tu familia: hasta el tiempo que elijas (de 15 minutos a 12 horas según la función; 1 hora la automática), o hasta que dejes de compartir.
 Pertenencia a un círculo: hasta 365 días sin actividad. Estado familiar: 3 días. Código de invitación: 24 horas.
 Sesión del dispositivo: 30 días. Sesión de cuenta móvil: 90 días. Sesión web: 24 horas.
 Registro del dispositivo (identificador, token, preferencias y última ubicación enviada): hasta su eliminación o 365 días sin registro ni sesión vigente. Retiramos el token cuando Google o Apple lo declaran inválido. No borramos por esta regla las cuentas ni los círculos familiares.
 Señales colaborativas: unos segundos para agruparlas; solo se conservan métricas agregadas durante 35 días.
 Reportes voluntarios: hasta 365 días desde la recepción, salvo que pidas antes su eliminación; los límites de capacidad pueden retirar primero los más antiguos.
 Mensajes familiares en el sistema activo: hasta 24 horas desde su aceptación por el servidor, o antes al eliminar los datos correspondientes. Las copias y pendientes del teléfono están cifrados por su almacenamiento seguro, no se envían a otro círculo o cuenta y pueden requerir abrir la app, cancelar los pendientes o eliminar sus datos locales para retirarlos; una orden web no puede borrar a distancia un teléfono sin conexión.
 Reportes de abuso: hasta dos años desde el reporte, tras los cuales se suprimen automáticamente, salvo que el caso involucre a un menor, una investigación o un requerimiento de una autoridad, en cuyo caso podemos conservarlo mientras sea necesario. Las pausas de seguridad duran como máximo 72 horas; el contador de pausas previas de una cuenta, 180 días; la protección de quien reportó contra represalias, 30 días; el enlace firmado desde la app, 15 minutos; y los límites antiabuso del buzón, 24 horas, solo en memoria y sin guardar la dirección IP. La clave de seguimiento se guarda únicamente como huella.
 Autorizaciones: las últimas 20 decisiones por instalación mientras siga registrada. Solicitudes parentales sin aprobar: siete días. Autorizaciones revisadas: hasta 365 días, con renovación para seguir usando las funciones. Al borrar la cuenta del representante se retiran su nombre y correo de estos registros; la prueba mínima y las restricciones de revocación pueden conservarse hasta su caducidad para acreditar y respetar la decisión. Los bloqueos de mensajes conservan identificadores de seguridad hasta 365 días, sin publicar quién bloqueó a quién.
 Verificación de edad: el resultado «edad confirmada» se conserva dos años; «menor de edad», hasta seis años o hasta que verifiques tu mayoría de edad; el indicio pendiente, hasta que se resuelva. En Didit, Seismik pide borrar cada sesión en cuanto guarda el resultado.
 Copias y prevención de reaparición: el borrado actúa sobre el sistema activo. Las copias automáticas se limitan a 32 días y pueden quedar siete días adicionales bajo recuperación del proveedor. Las copias manuales de investigación de incidentes tienen acceso restringido y revisión documentada; no se deben restaurar como cuentas vigentes sin aplicar las eliminaciones posteriores. Una bitácora privada conserva huellas de identificadores y el alcance y fecha de eliminaciones hasta 365 días, más el plazo de recuperación del proveedor, para impedir que reaparezcan al restaurar. No contiene mensajes, correos ni ubicaciones.
 Registros técnicos del servidor: 30 días. Los registros que mantiene Cloudflare se rigen por su propia política.
 Avisos de cambios: conservamos la versión del documento, la fecha de aceptación del envío por el proveedor y una huella del correo para evitar duplicados, hasta 12 meses o hasta la eliminación de la cuenta. No guardamos el contenido de tus mensajes para esta finalidad. El identificador de navegador para avisos de acceso dura hasta 90 días.
 Cuenta y claves de API: mientras la cuenta exista o hasta que pidas su eliminación.
 Solicitudes PQRS: hasta cinco años después de cerrada la solicitud, para acreditar que la atendimos dentro del plazo; después se suprimen. Los contadores antiabuso del formulario duran dos horas.
 Datos anonimizados o agregados: pueden conservarse para investigación y fiabilidad, porque ya no te identifican.
 8. Seguridad
 Usamos HTTPS en las conexiones públicas, controles de acceso, cifrado de almacenamiento del proveedor y separación de credenciales. Las conexiones de la API, el dispatcher y el mantenimiento a Redis utilizan TLS con validación del certificado, autenticación y red privada. Esto no convierte los mensajes familiares en cifrado de extremo a extremo. Ninguna medida elimina por completo el riesgo; evita incluir en tus reportes datos sensibles, documentos, direcciones exactas innecesarias o información de terceros.
 9. Tus derechos
 Puedes conocer, actualizar y rectificar tus datos; pedir prueba de tu autorización; pedir información sobre el uso que les damos; revocar tu autorización; solicitar su supresión; y presentar quejas ante la Superintendencia de Industria y Comercio. Con tu cuenta iniciada puedes ver todos los datos que Seismik guarda de ella, descargarlos, administrar tus formas de acceso y borrar una parte de ellos en myaccount.seismik.org . Para eliminar tu cuenta o tus datos usa el formulario de eliminación o escribe a [email protected] . Si inicias sesión en esa página y confirmas, procesamos el borrado de los datos correspondientes en el sistema activo e invalidamos las sesiones anteriores; te indicamos si hay pasos externos pendientes y enviamos una confirmación. Las excepciones mínimas y las copias se rigen por los plazos indicados arriba. Si no puedes iniciar sesión, una persona de nuestro equipo revisa tu solicitud y verifica razonablemente que viene del titular antes de borrar, y te enviamos un acuse de recibo; nuestro objetivo interno es completarla en 10 días calendario, sin ampliar los plazos legales aplicables. Respondemos las consultas en un máximo 

# TÉRMINOS DE SERVICIO (https://seismik.org/terms-of-service/)
Términos de servicio · Seismik 
 SEISMIK · TÉRMINOS DE SERVICIO
 Información para decidir, no promesas de seguridad.
 Estos términos regulan el uso de Seismik, sus aplicaciones, sitio web y API beta. Actualizados el 19 de diciembre de 2026. Consulta el resumen de esta actualización .
 1. Aceptación y alcance
 Seismik, sus aplicaciones, sitios y API son prestados por GRUPO SEISMIK S.A.S. , sociedad por acciones simplificada colombiana identificada con NIT 902.130.961, con domicilio en Bogotá D.C. (dirección Diagonal 46 n.º 76-39, Bogotá D.C., teléfono 311 852 5129) y matrícula mercantil 04182784 de la Cámara de Comercio de Bogotá. En estos términos, «Seismik» y «nosotros» se refieren a esa sociedad.
 Al usar Seismik aceptas estos términos y la Política de privacidad . Si usas Seismik en nombre de una organización, declaras tener autorización para obligarla. Si no estás de acuerdo, no uses el servicio ni la API.
 2. Naturaleza experimental y seguridad personal
 Seismik está en beta y combina señales técnicas, fuentes abiertas, reportes comunitarios y, cuando estén disponibles, actualizaciones de entidades oficiales. Un evento candidato puede ser ruido, estar incompleto, ser corregido o no convertirse en un sismo confirmado.
 Seismik no es una autoridad sismológica, un sistema público certificado de alerta temprana ni un servicio de emergencias. No garantiza que una alerta llegue antes del movimiento, que se entregue a todos los dispositivos, ni que una alerta incluya parámetros finales correctos. Ante una emergencia, sigue a las autoridades competentes y usa los números oficiales de emergencia, como el 123 en Colombia cuando aplique.
 3. Uso permitido de la aplicación
 Puedes usar la app para información, investigación, participación voluntaria y preparación personal. Debes proporcionar reportes de buena fe, no interferir con la aplicación, no crear dispositivos falsos, no intentar evadir controles de seguridad y no usar la app mientras conduces o de manera que ponga a alguien en riesgo.
 Los reportes comunitarios no son peritajes, órdenes de evacuación ni confirmación oficial de daño. No incluyas datos personales de terceros, material ilegal, contenido engañoso o información cuya divulgación pueda aumentar un riesgo.
 La función “Búsqueda de familiares” es un círculo privado de ubicación temporal y voluntaria; no es rastreo continuo, una central de emergencias ni una garantía de localización. Sólo puedes invitar o consultar a personas que hayan dado su autorización. No la uses para supervisar, acosar o localizar a una persona sin su conocimiento y consentimiento.
 Los chats del círculo familiar son para comunicarte con personas que aceptaron estar en él. No los uses para amenazar, acosar, extorsionar, suplantar a alguien, enviar contenido sexual ni poner en riesgo a un menor. Si recibes o presencias algo así, puedes reportarlo, incluso de forma anónima, en abuse.seismik.org o desde la app.
 Para proteger a las personas, Seismik puede pausar de forma temporal, hasta por 72 horas, el chat familiar o toda la cuenta de quien sea señalado en un reporte de abuso, mientras nuestro equipo de soporte lo revisa y habla con la persona afectada. La decisión la toma un asistente de inteligencia artificial que analiza únicamente los mensajes relevantes para el caso, con reglas fijas: no pausa si el reporte no se sustenta, y la pausa de cuenta se reserva para amenazas, extorsión, contenido sexual o un menor en riesgo. Durante una pausa de cuenta siguen funcionando las alertas sísmicas, el estado “Estoy bien / Necesito ayuda” y la eliminación de tus datos. La pausa termina sola al vencer el plazo o antes, si soporte la levanta. Nunca revelamos quién reportó, y no se permiten represalias: quien reporta queda protegido durante 30 días frente a pausas automáticas por reportes de represalia, y solo se actúa si ambas personas comparten un círculo familiar. Si consideras que la medida fue un error, pide una revisión humana en pqrs.seismik.org o en [email protected] . El detalle de los datos que se revisan y su conservación está en la Política de privacidad .
 4. Fuentes, atribución y reportes oficiales
 Las referencias a SGC, USGS u otras entidades se presentan con fines de atribución y verificación. Sus marcas, datos y formularios pertenecen a sus respectivos titulares. Seismik no los representa ni afirma una alianza, aprobación o aval salvo que exista una comunicación institucional escrita que lo indique.
 Desde noviembre de 2026 el SGC no es una fuente de Seismik; consulta el comunicado oficial .
 5. Términos de la API Seismik
 Durante la beta, la API está disponible sin costo para investigación, educación, evaluación y prototipos responsables. La consulta pública identificada como Always Free se puede usar sin registro ni clave. Para las rutas que requieren clave, cada persona u organización debe generar la suya en devs.seismik.org y aceptar la versión vigente de estos términos. Protege tu clave y evita publicarla, venderla o compartirla.
 Usa HTTPS, respeta los límites de cada ruta y conserva los nombres y enlaces de las fuentes oficiales. Podemos limitar el tráfico, restringir temporalmente el acceso por cuenta de desarrollador o dirección IP y revocar claves en los casos previstos por la Política de uso aceptable de la API . Esa política detalla las medidas, el procedimiento de aviso y las vías de revisión.
 Sección actualizada el 8 de diciembre de 2026.
 Los datos de la API pueden ser preliminares, incompletos, retrasados, deduplicados o revisados. No deben usarse como única fuente para decisiones de vida, seguridad, emergencia, seguros, salud, inversión, evacuación, operación industrial o control de infraestructura.
 6. Webhooks, organizaciones e IoT
 Los webhooks institucionales disponibles durante la beta operan exclusivamente en modo de simulación . No autorizan ni deben utilizarse para abrir/cerrar gas, agua, energía, puertas, ascensores, maquinaria ni ningún sistema físico o de seguridad humana.
 Cualquier eventual integración operacional requerirá contrato escrito, análisis de riesgos, controles de autorización, redundancia, modo seguro ante fallo, auditoría, pruebas controladas, revisión científica y las certificaciones o aprobaciones que correspondan. Ninguna función futura se considerará autorizada por estos términos por defecto.
 7. Disponibilidad, cambios y propiedad intelectual
 La beta se ofrece “tal cual” y puede modificarse, pausarse o terminarse. Procuraremos comunicar cambios materiales cuando sea razonable, pero no garantizamos disponibilidad continua. El código fuente visible se rige por la licencia del repositorio, respetando los permisos de versiones anteriores y de terceros; su publicación no autoriza libremente a replicar el servicio ni a usar la marca Seismik.
 La infraestructura principal de alojamiento, procesamiento y almacenamiento se presta mediante Google Cloud Platform (GCP). Cloudflare gestiona el DNS, los certificados de seguridad y la entrega del tráfico de seismik.org y de la mayoría de sus subdominios, y presta la verificación antiabuso de Turnstile; se rige por sus propias condiciones, cuya versión actualizada aplica desde el 15 de enero de 2027. GRUPO SEISMIK S.A.S. está a cargo de la operación del servicio y de atender las solicitudes sobre las cuentas, que se radican en pqrs.seismik.org ; los datos y proveedores se describen en la Política de privacidad .
 8. Exclusión y límite de responsabilidad
 En la máxima medida permitida por la ley, Seismik no responde por decisiones tomadas con base en una alerta, ausencia de alerta, retraso, dato preliminar, pérdida de conectividad, falla de dispositivo, fuente externa o uso indebido de la API. Nada de estos términos excluye derechos que la ley aplicable no permita excluir.
 9. Ley aplicable, cambios y contacto
 Estos términos se interpretan conforme a la legislación colombiana, sin perjuicio de normas imperativas aplicables al usuario. Si una cláusula resulta inválida, las demás continúan vigentes. Publicaremos la fecha de vigencia y un resumen de los cambios. Cuando sean sustanciales para tus derechos, obligaciones o el tratamiento de tus datos, enviaremos un aviso de servicio al correo verificado de tu cuenta y lo anunciaremos en el sitio o la app, antes de implementar los cambios sustanciales cuando la normativa lo requiera. Si no disponemos de un correo válido, mantendremos el aviso visible y procuraremos notificarte al volver a acceder. Cuando sea necesaria una autorización adicional, la solicitaremos expresamente; el aviso por correo no la sustituye. Contacto: [email protected] .
 Actualización del 19 de diciembre de 2026
 Incluimos en el uso permitido los chats del círculo familiar y los reportes de abuso, y explicamos que una cuenta o un chat pueden pausarse hasta 72 horas por seguridad mientras soporte revisa el caso, con las garantías contra represalias. No cambian la API, las cuotas ni la validez de las claves existentes.
 Consultar los términos ante

# USO ACEPTABLE (https://seismik.org/acceptable-use/)
Uso aceptable de la API · Seismik 
 SEISMIK · API
 Uso aceptable de la API.
 Reglas de uso de la API, límites de acceso y cómo pedir una revisión. Actualizada el 8 de diciembre de 2026.
 1. Alcance
 Esta política aplica al uso de la API con clave, a la consulta pública de Always Free sin clave , a los webhooks institucionales y a las integraciones que consuman datos de Seismik. Complementa los Términos de servicio .
 2. Qué sí puedes hacer
 Consultar, mostrar y redistribuir los datos oficiales con atribución a la agencia ( agency ) y enlace a su fuente ( official_url ); construir tableros, alertas internas, investigación, educación, periodismo y prototipos; y usar la API Always Free para probarla o para un widget público de bajo tráfico, sin registro.
 3. Qué no aceptamos
 Compartir o exponer la clave. No la publiques en un repositorio, una app cliente, el navegador o cualquier lugar donde un tercero pueda leerla. No la vendas, alquiles ni se la transfieras a otra organización sin avisarnos.
 Evadir la autenticación o la cuota. Nada de scraping del sitio o del panel para saltarte la clave, rotar claves para esquivar un límite, ni automatizar su creación.
 Quitar la atribución. Presentar un dato de Seismik sin agency ni official_url , o dar a entender que Seismik —o tú— es la fuente sismológica primaria.
 Suplantar o insinuar una alianza. Usar el nombre, el logotipo o los datos de Seismik, del SGC, USGS u otra agencia para dar la impresión de una afiliación, aprobación o aval que no existe.
 Tratar la API como única fuente de decisiones críticas. Vida, seguridad, emergencia, evacuación, seguros, salud, inversión, operación industrial o control de infraestructura. Los datos pueden ser preliminares, incompletos o estar pendientes de revisión.
 Controlar infraestructura física con un webhook. Gas, agua, energía, puertas, ascensores o cualquier maquinaria. Los webhooks institucionales operan sólo en modo de simulación; ver la sección 6 de los Términos de servicio .
 Sobrecargar el servicio o explotar fallas. Las pruebas que puedan afectar al servicio requieren autorización previa por escrito. Reporta las fallas a [email protected] .
 Reidentificar personas. Cruzar datos agregados o reportes ciudadanos con otra fuente para identificar a quien los envió.
 Usos ilegales o dañinos. Desinformación presentada como dato oficial, acoso, vigilancia no consentida de una persona, o cualquier actividad contraria a la ley aplicable.
 4. Cuándo restringimos el acceso
 Bloqueamos, de forma proporcional a lo ocurrido, por alguna de estas razones:
 Incumplir cualquier punto de la sección 3.
 Riesgo de seguridad: una clave filtrada, tráfico que sugiere que fue robada, o un patrón compatible con un ataque.
 Consumo anómalo que arriesgue la disponibilidad del servicio para el resto de quienes lo usan.
 Datos de registro falsos o una cuenta creada para evadir un bloqueo anterior.
 Uso comercial fuera de lo que permite la beta, sin haberlo conversado antes con nosotros.
 Un uso que ponga en riesgo real a una persona, por ejemplo presentarse como un sistema oficial de alerta.
 Una obligación legal o una orden vinculante de una autoridad competente.
 Una necesidad operativa transitoria, como un incidente de disponibilidad. Retiramos la medida cuando deja de ser necesaria o llega su fecha de vencimiento.
 5. Cómo lo hacemos
 Cuando es posible, avisamos antes de actuar: te escribimos al correo de tu cuenta explicando qué vimos y te damos oportunidad de corregirlo. La respuesta es proporcional:
 Límites automáticos de cuota según el plan o la consulta pública. Alcanzar un límite genera un rechazo temporal y no supone por sí solo un incumplimiento.
 Restricción temporal del acceso por cuenta de desarrollador, dirección IP o ambas. El equipo revisa las señales antes de aplicar esta medida. Una IP compartida puede corresponder a más de una persona.
 Revocación de una clave cuando esté comprometida o el incumplimiento justifique retirarla.
 Podemos actuar primero ante un riesgo de seguridad activo o cuando lo exija la ley. Si hay un contacto identificado y la ley lo permite, explicaremos después el motivo y cómo pedir una revisión. Los límites automáticos de cuota se comunican en la respuesta de la API.
 6. Apelaciones y plazo máximo de respuesta
 Para pedir la revisión de una restricción o reportar un abuso, escribe a [email protected] con el asunto Apelación o reporte - Uso de la API Seismik .
 Acuse de recibo: en un plazo máximo de 3 días hábiles .
 Resolución: en 15 días hábiles desde el acuse de recibo, salvo que comuniquemos una prórroga justificada antes de que venza el plazo.
 Si el caso necesita más tiempo —por ejemplo, investigar un reporte de seguridad—, te decimos por qué antes de que venza el plazo, con una nueva fecha.
 Si aplicamos un bloqueo por un riesgo activo, explicaremos la medida dentro de los 5 días hábiles siguientes cuando podamos identificar un contacto y la ley permita avisarle.
 Estos plazos son un compromiso de atención, no una promesa de resultado: podemos mantener un bloqueo tras revisarlo, si corresponde.
 7. Relación con otros documentos
 Esta política complementa los Términos de servicio para el uso de la API. Si ambos documentos entran en conflicto, prevalecen los Términos de servicio. La Política de privacidad describe cómo se tratan los datos personales.
 8. Cambios y contacto
 Podemos actualizar esta política al evolucionar la API o la normativa aplicable. Publicaremos una nueva fecha de vigencia ante cualquier cambio material. Consultas: [email protected] .

# CONTACTO (https://seismik.org/contact/)
Contacto · Seismik 
 Saltar al contenido 
 Contacto
 Hablemos de preparación sísmica. 
 Atendemos soporte de la app, colaboración con instituciones, prensa, investigación y alianzas. Elegir el motivo correcto ayuda a llevar tu mensaje a la persona adecuada.
 ? Soporte de la app Errores, alertas, cuenta o privacidad. [email protected] 
 + Instituciones y universidades Pilotos, investigación, datos y gestión del riesgo. Proponer una conversación 
 i Prensa y divulgación Información del producto, demostraciones y entrevistas. Solicitud de información 
 ↗ Alianzas y patrocinio Empresas, aseguradoras y organizaciones interesadas. Explorar una alianza 
 @ Redes sociales A veces solemos responder por redes. Puedes publicar tu consulta mencionándonos o escribirnos por mensaje y te responderemos. No publiques datos personales: para tu cuenta o tus datos, usa el correo o PQRS. X · @SeismikApp Instagram · @seismikapp Facebook · Seismik 
 ◌ WhatsApp institucional Lo habilitaremos para conversaciones de alianzas acordadas por correo. Así protegemos la atención y evitamos prometer disponibilidad 24/7. Solicítalo por correo 
 Mensaje nuevo
 Escribir a Seismik
 Al enviar, abriremos tu aplicación de correo con el mensaje preparado. No almacenamos este formulario en el sitio.
 Tu nombre 
 Tu correo 
 Motivo Selecciona una opción Soporte de la app Institución o universidad Prensa o divulgación Alianza o patrocinio Otro 
 Mensaje 
 Preparar correo 
 No incluyas datos de salud, ubicación exacta ni información sensible. Para una emergencia, llama al 123 y sigue a las autoridades.

# CENTRO DE AYUDA (https://ayuda.seismik.org/)
Centro de ayuda · Seismik Ir al contenido Encuentra ayuda
 Resuelve problemas frecuentes de Seismik y encuentra el canal indicado si necesitas que te atendamos.
 Soluciones Busca un tema
 Buscar en la ayuda 
 No suenan las alertas Comprueba que Seismik tenga permiso de notificaciones. Revisa el volumen, los modos de concentración y, en Android, que el sistema permita actividad en segundo plano. Usa un simulacro para probar sin esperar un sismo.
 Abrir simulacro El mapa no carga Comprueba la conexión y abre el mapa de nuevo. Si el catálogo también falla, consulta el estado del servicio. Indica el modelo del móvil y la versión de la app al reportar el problema.
 Ver estado del servicio No encuentro mi círculo familiar Comprueba que usas la misma cuenta en los dispositivos. Si un círculo existente desaparece, contacta a soporte con la hora aproximada y la versión de la app.
 Quiero recuperar o administrar mi cuenta Desde tu cuenta de Seismik puedes revisar tus datos, administrar opciones de privacidad y solicitar la eliminación de la cuenta.
 Ir a Mi cuenta 
 Radicar una PQRS ↗ Preguntas frecuentes ↗

# PREPÁRATE (https://seismik.org/preparate/)
Preparación · Seismik Ir al contenido Tu plan familiar
 Organiza cómo se encontrarán y comunicarán si ocurre un sismo. Descarga el plan para consultarlo sin conexión.
 Plan editable Organiza el encuentro
 Punto de encuentro cercano Punto de encuentro alternativo Contacto fuera de la zona Necesidades y acuerdos Descargar mi plan Imprimir Los datos del formulario se procesan en tu dispositivo. Guarda o imprime una copia para compartirla con tu familia.
 Antes
 Identifica lugares de protección. Prepara agua, linterna, radio y tus medicamentos.
 Durante
 Agáchate, cúbrete y agárrate. Aléjate de ventanas y objetos que puedan caer.
 Después
 Comprueba si hay personas heridas. Sigue a las autoridades y evita entrar en estructuras dañadas.

# SEISMIK DEVELOPERS (https://devs.seismik.org/)
Seismik Developers | Documentación de la API sísmica 
 Saltar al contenido 
 Beta Plan Free · sin tarjeta
 Datos sísmicos oficiales, listos para tu código. 
 Ir al sitio oficial de la app Seismik 
 Una sola API para el historial normalizado de siete agencias, la red de estaciones abiertas y webhooks firmados. Claves revocables, cuotas claras y la fuente citada en cada evento.
 Crear una clave gratuita 
 Leer la documentación 
 Autenticación Clave API · OAuth 2.0 
 Formato JSON sobre HTTPS 
 Fuentes SGC, USGS y 5 más 
 GET /v1/events/history 
 200 OK 
 # Solicitud 
 curl "https://api.seismik.org/v1/events/history?days=7&minimum_magnitude=4" \
 -H "X-Seismik-API-Key: sk_live_…" 
 # Respuesta (ejemplo) 
{
 "events" : [{
 "event_id" : "sgc_colombia:SGC2026abcxyz" ,
 "origin_time" : "2026-09-17T01:12:47Z" ,
 "magnitude" : 4.6 ,
 "magnitude_type" : "Mw" ,
 "depth_km" : 142.0 ,
 "place" : "Los Santos, Santander" ,
 "agency" : "Servicio Geológico Colombiano" ,
 "review_status" : "reviewed" ,
 "official_url" : "https://www.sgc.gov.co/…" 
 }],
 "errors" : [],
 "cached" : false 
} 
 Productos
 Empieza con lo esencial.
 Cada producto es un permiso de la clave: das sólo el acceso que tu integración necesita.
 Eventos sísmicos
 Historial oficial consolidado con magnitud, profundidad, epicentro, agencia, estado de revisión y enlace a la fuente.
 events:read 
 Red de estaciones
 Metadatos geográficos de las estaciones sismológicas abiertas y el proveedor SeedLink de cada una.
 stations:read 
 Webhooks institucionales
 Eventos preliminares u oficiales, firmados con HMAC y entregados desde una cola durable, para simulacros e investigación.
 simulation_only 
 Documentación
 Tu primera solicitud en tres pasos.
 1 
 Crea una clave
 Entra con tu cuenta, elige los permisos y guarda la clave: sólo se muestra una vez.
 2 
 Envía el encabezado
 Cada solicitud lleva X-Seismik-API-Key . Nunca la pongas en una app pública ni en el navegador.
 3 
 Cita la fuente
 Cada evento trae agency y official_url . Muéstralos: Seismik agrega, la agencia informa.
 Endpoints
 GET /v1/public/showcase-events Always Free · sin clave 
 Los últimos sismos oficiales de magnitud considerable (M ≥ 4.5 fija). Es lo que muestra el panel en vivo de seismik.org : pruébala sin crear cuenta.
 limit 1–20 · 6 por defecto 
 format json (por defecto) o geojson 
 Sin encabezado. Límite: 30 solicitudes/min por IP. 
 GET /v1/events/history 
 Historial oficial consolidado y filtrable.
 days 1–30 · 7 por defecto 
 minimum_magnitude 0–10 · 2.5 por defecto 
 limit 1–500 · 200 por defecto 
 sources sgc_colombia,usgs_global … 
 format json (por defecto) o geojson 
 Requiere events:read 
 GET /v1/events/recent 
 Eventos oficiales recientes, de baja latencia.
 format json (por defecto) o geojson 
 Requiere events:read 
 GET /v1/network/stations 
 Catálogo geográfico de estaciones abiertas.
 format json (por defecto) o geojson 
 Requiere stations:read 
 Pruébalo
 cURL Copiar 
 curl "https://api.seismik.org/v1/events/history?days=7&minimum_magnitude=4" \
 -H "X-Seismik-API-Key: sk_test_TU_CLAVE" 
 GeoJSON
 Los cuatro endpoints de datos devuelven una FeatureCollection ( RFC 7946 ) con format=geojson , lista para QGIS, Leaflet, Mapbox o geopandas. El cupo y los permisos son los mismos que con JSON.
 cURL 
 curl "https://api.seismik.org/v1/events/history?days=7&minimum_magnitude=4&format=geojson" \
 -H "X-Seismik-API-Key: sk_test_TU_CLAVE" 
 Respuesta · application/geo+json 
 {
 "type": "FeatureCollection",
 "features": [{
 "type": "Feature",
 "id": "usgs_global:us7000abcd",
 "geometry": { "type": "Point", "coordinates": [-73.12, 6.72] },
 "properties": {
 "magnitude": 5.1, "magnitude_type": "mww", "depth_km": 142.0,
 "origin_time": "2026-09-20T01:12:47+00:00",
 "place": "Los Santos, Santander", "agency": "USGS"
 }
 }],
 "metadata": { "sources": [...], "errors": [], "cached": false, "generated_at": "..." }
} 
 Coordenadas [longitud, latitud] en WGS 84, siempre dos valores. 
 Profundidad En properties.depth_km . No va como tercera coordenada: en RFC 7946 sería altitud. 
 Sin ubicación El evento no se omite: sale con "geometry": null . 
 Campos Los mismos que en JSON, sin latitude ni longitude . id es el event_id (o el station_id ). 
 Metadatos Fuentes, errors parciales y caché, en el miembro metadata de la colección. 
 Tipo Content-Type: application/geo+json . Otro valor de format responde 422 . 
 Python · geopandas 
 import geopandas as gpd, requests
r = requests.get("https://api.seismik.org/v1/events/history",
 params={"days": 7, "format": "geojson"},
 headers={"X-Seismik-API-Key": "sk_test_TU_CLAVE"})
sismos = gpd.GeoDataFrame.from_features(r.json()["features"], crs="EPSG:4326") 
 Errores
 Los errores HTTP controlados y de parámetros de la API incluyen detail y code : una cadena estable para que tu código decida qué hacer. Las respuestas de Cloudflare, del proxy o de fallos no controlados pueden tener otro formato; comprueba también el estado HTTP.
 HTTP 429 
 { "detail": "Daily AP

# WAVES (https://waves.seismik.org/)
Waves · Seismik 
 Ir al contenido 
 ARCHIVO HISTÓRICO · PILOTO
 Las ondas detrás
de cada cálculo.
 Waves es el archivo de formas de onda de Seismik: grabaciones sísmicas históricas, organizadas y verificables, para explorar señales, comparar resultados y repetir una investigación con la procedencia de los datos siempre a la vista.
 Acceder al piloto ↗ Qué es Waves 
 Para investigación. No es una red de alerta temprana ni un servicio de emergencia.
 SEÑAL / ILUSTRACIÓN 3 COMPONENTES 
 MiniSEED + StationXML TRAZABILIDAD, NO CAJAS NEGRAS 
 — grabaciones archivadas 
 — datos en el archivo 
 Histórico sin streaming en vivo 
 Privado acceso por aprobación 
 QUÉ ES WAVES
 El archivo de señales detrás de Seismik.
 Un sismógrafo no registra «un temblor»: registra la forma de onda , cómo se mueve el suelo en cada instante. De esas curvas salen la hora de llegada de las ondas, la magnitud y la ubicación de un sismo.
 Waves reúne las grabaciones que Seismik usa para evaluar sus propios cálculos —sobre todo la magnitud, que sigue en evaluación— y las deja consultables: cada archivo tiene un identificador, un tamaño y una huella SHA-256 para comprobar que no cambió.
 No es un catálogo de sismos ni una fuente oficial. Para el dato oficial de un evento, consulta al Servicio Geológico Colombiano y a las demás agencias; Waves guarda la señal que sirve para estudiarlo.
 Formato MiniSEED, el estándar de la sismología para intercambiar señales continuas y por eventos. 
 Instantánea Base del 10 de octubre de 2026 y suplemento del 18 de octubre. No es un flujo en vivo. 
 Validación Material de investigación, sin validación científica independiente. 
 Original Los originales permanecen privados; sólo se descargan con una sesión aprobada. 
 MEMORIA SÍSMICA · COLOMBIA Y EL MUNDO
 Grandes terremotos, lecciones vigentes.
 Del Pacífico colombiano, Popayán y el Eje Cafetero a Valdivia, Alaska, Sumatra, Japón, Haití y Türkiye. Referencias históricas para comprender las señales y sus consecuencias.
 Fichas documentales de fuentes oficiales. No son eventos en vivo, magnitudes de Seismik ni una promesa de grabaciones disponibles.
 Región Colombia y el mundo Colombia Mundo 
 Cargando las referencias históricas…
 Consulta las referencias originales en el Sistema de Sismicidad Histórica del SGC y la selección de grandes terremotos del USGS .
 QUÉ HAY DENTRO
 Señales y recursos con procedencia.
 Archivo base del 10 de octubre y suplemento del 18 de octubre de 2026: grabaciones, ventanas de auditoría, respuestas instrumentales y estudios de estaciones. Los archivos sólo se ven con acceso aprobado.
 Cargando el contenido del archivo…
 DE LA SEÑAL A LA EVIDENCIA
 Cómo se usa.
 01 / ENTRAR Tu cuenta Seismik
 Inicias sesión en auth.seismik.org , el mismo acceso de los demás portales de Seismik, y vuelves aquí. No creas otra contraseña.
 02 / APROBACIÓN Piloto con cupo
 Iniciar sesión identifica tu cuenta, pero no te incorpora al piloto. Cada acceso lo aprueba Seismik y se comprueba en el servidor.
 03 / EXPLORAR Busca y mira las ondas
 Busca por lugar, magnitud o conjunto, abre una grabación y mira sus formas de onda estación por estación, con la huella de integridad de cada archivo.
 04 / VERIFICAR Cita con procedencia
 La huella SHA-256 identifica la grabación exacta que usaste. Cada fuente conserva sus condiciones de uso y su atribución.
 ALCANCE DEL PILOTO
 Qué es y qué no es, por ahora.
 Sí incluye
 Catálogo privado con búsqueda, filtros y paginación.
 Visor de formas de on

# PQRS (https://pqrs.seismik.org/)
PQRS · Grupo Seismik 
 Saltar al contenido 
 Atención al usuario · Grupo Seismik
 Peticiones, quejas, reclamos y sugerencias
 Un solo lugar para todos los servicios del grupo: la app y la web de Seismik, Waves, I Felt It, LiveAhora, la API, JADE Eventos y PortiPaq. También aquí ejerces tus derechos sobre tus datos personales.
 Número de radicado al instante
 Fecha límite de respuesta
 Constancia en tu correo
 Plazos de respuesta
 10 días hábiles Consultas sobre tus datos personales: qué datos tenemos, para qué los usamos y la prueba de tu autorización.
 15 días hábiles Reclamos sobre tus datos (corregir, borrar, revocar la autorización) y peticiones, quejas, reclamos o sugerencias sobre cualquier servicio.
 Los días se cuentan desde el día hábil siguiente a la radicación, sin sábados, domingos ni festivos de Colombia. Si no alcanzamos a responder, te avisamos antes del vencimiento con los motivos y la nueva fecha: hasta 5 días hábiles más en consultas y hasta 8 en reclamos de datos (Ley 1581 de 2012, arts. 14 y 15).
 Radicar una solicitud 
 Consultar estado 
 1 ¿Qué necesitas? 
 Tipo de solicitud
 Elige una opción 
 Petición: pedir información o un servicio 
 Queja: inconformidad con la atención 
 Reclamo: algo no funcionó como debía 
 Sugerencia: una idea para mejorar 
 Consulta sobre mis datos personales 
 Reclamo sobre mis datos personales 
 Servicio
 Elige el servicio 
 Seismik (app de alertas) 
 seismik.org 
 Mi cuenta de Seismik 
 Waves 
 I Felt It (reportes de sismos) 
 LiveAhora 
 API y portal de desarrolladores 
 JADE Eventos 
 PortiPaq 
 Otro / no sé 
 ¿Qué quieres hacer con tus datos?
 Elige una opción 
 Conocer qué datos tienen sobre mí 
 Saber para qué se usan mis datos 
 Pedir prueba de la autorización que di 
 Actualizar o corregir mis datos 
 Suprimir (borrar) mis datos 
 Revocar la autorización que di 
 Informar un incumplimiento de la política 
 Si tienes cuenta de Seismik, también puedes descargar o borrar tus datos tú mismo en Mi cuenta .
 2 ¿Quién la presenta? 
 Presento esta solicitud como
 Titular (es sobre mí) 
 Representante de un menor o de una persona a mi cargo 
 Apoderado 
 Causahabiente (heredero) 
 Nombre de la persona a quien se refiere
 Nombre completo
 Correo para la respuesta
 Tipo de documento (opcional) 
 Sin documento 
 Cédula de ciudadanía 
 Cédula de extranjería 
 Tarjeta de identidad 
 Pasaporte 
 Permiso por protección temporal 
 NIT 
 Otro 
 Número de documento (opcional) 
 Teléfono (opcional) 
 Para solicitudes sobre datos personales la ley nos pide identificarte. Si actúas por otra persona, te pediremos por correo el documento que acredita la representación antes de entregar o cambiar información.
 3 Cuéntanos 
 Asunto
 Descripción
 Adjuntos (opcional, hasta 3 archivos de 5 MB: PDF, imagen, Word, Excel o texto) 
 No escribas contraseñas, códigos de acceso ni datos de tarjetas. No adjuntes documentos de identidad salvo que sean necesarios para tu solicitud.
 Sitio web 
 Autorizo al Grupo Seismik a usar los datos de este formulario solo para tramitar y responder mi solicitud y guardar la constancia, según la Política de privacidad . 
 Radicar solicitud 
 Solicitud radicada
 Guarda este número. Te enviamos desde [email protected] una constancia con tu enlace personal de seguimiento; si no la ves, revisa la carpeta de spam.
 Ver el seguimiento Radicar otra solicitud 
 Escribe el radicado y el correo con el que lo presentaste para ver su estado. Para leer nuestras respuestas, descargar documentos 

# REPORTAR ABUSO (https://abuse.seismik.org/)
Reportar un abuso · Seismik 
 Reportar un abuso
 Cuéntanos qué pasó. Un asistente te acompaña las 24 horas y una persona del equipo revisa cada caso.
 ✔ Llegaste desde la app. El asistente sabe en qué chat ocurrió, sin ver tu nombre.
 Tu mensaje 
 ¿Quieres que soporte te contacte? (opcional) 
 Correo o teléfono para seguimiento 
 Solo lo ve soporte. Nunca se comparte con la persona reportada.
 Reporte enviado
 Guarda este código y esta clave para consultar el estado. No los mostraremos otra vez.
 · 
 Tu reporte está protegido
 No revelamos quién reportó a la persona reportada ni a tu familia.
 Puedes reportar sin dejar tus datos ; recibes un código para ver el estado.
 Si hay riesgo, el asistente revisa los mensajes y puede pausar temporalmente el chat o la cuenta de la otra persona (máximo 72 horas) hasta que soporte revise. No es una sanción definitiva y no afecta tus alertas.
 Es un asistente automático: no da asesoría legal. En emergencias llama al 123 .
 Consultar un reporte
 Consultar

# NOTAS DE PRODUCTO DE LA APP (uso interno: explica el comportamiento en lenguaje sencillo, no cites nombres técnicos, builds ni infraestructura)

## mobile-customer-settings-2026-10-10.md
# Ajustes para clientes — 10 de octubre de 2026

- Android y SwiftUI iOS: se retiraron etiquetas de build/beta del encabezado y
  diagnóstico, sin alterar la clasificación científica de eventos preliminares
  ni la evaluación de ML. Se conservan los avisos de independencia y seguridad.
- Android: botones de Google, Apple, GitHub y correo mediante el flujo existente
  del navegador con PKCE. El endpoint público de disponibilidad confirmó los
  tres proveedores habilitados; esto no sustituye un login real con cada cuenta.
- Ambas plataformas: acceso al formulario de eliminación de cuenta de Seismik,
  independiente del proveedor con el que se inició sesión. No elimina la cuenta
  de Apple, GitHub o Google; abre la solicitud de eliminación de Seismik.
- Android: términos, privacidad, código fuente/licencia (no «código abierto»).
- iOS: fuentes originales SGC, USGS, IGP, INGV, GeoNet, BMKG, JMA y EMSC,
  con aviso visible de no afiliación gubernamental.
- Material You: Android 14+ lee los roles de color dinámico resueltos del sistema
  (incluidos fondos y contenedores) sin regenerarlos desde una semilla ni una
  tabla fija de tonos. Android 12–13 conservan la compatibilidad de dynamic_color;
  sistemas anteriores usan el tema de respaldo. Se refresca al volver a la app.
  Los colores semánticos de peligro no se sustituyen por colores decorativos.

Referencias técnicas:
https://developer.android.com/reference/android/R.color
https://developer.android.com/develop/ui/views/theming/dynamic-colors

Verificación local: 644 pruebas de Python, 151 de Flutter, Ruff, mypy y análisis
de Dart aprobados. Las pruebas incluyen preservación exacta de colores nativos,
respuesta incompleta de la plataforma y los flujos PKCE de Apple/GitHub.
La compilación de comprobación Android (`flutter build apk --debug --no-pub`)
finalizó correctamente. El APK de depuración no es un release de distribución
ni se instaló sobre la aplicación de Google Play.

Pendiente para distribución: pruebas físicas de paleta clara/oscura y cambio de
fondo en Samsung y Pixel; login/retorno y formulario de eliminación; compilación
SwiftUI en macOS/Xcode. Cambiar textos no certifica el detector ni publica una
versión en las tiendas. No se modifica la firma ni la configuración Firebase.


## mobile-offline-emergency-build64.md
# Build 64 — Modo de emergencia sin conexión

Incluye `c8cbb02`: epicentros locales y conectividad adaptativa, más pantalla
offline accesible desde Monitor y Configuración sin autenticación.

Guía de seguridad incluida en el binario, con fuente CDC accesible y aviso de
independencia; copia del historial con fecha explícita; notas/punto de encuentro
locales de hasta 1000 caracteres; indicador de reportes pendientes no entregados;
opción persistente para posponer historial y reportes y sincronización manual.
No corta Internet ni desactiva push, sensores autorizados o el registro seguro.

Android encola reportes antes de llamar a HTTP cuando se activa el modo. iOS
encola el cuerpo exacto antes de registrar o enviar y devuelve `queued`, nunca
`sent`. La sincronización automática respeta la opción; la acción «Buscar
conexión» la desactiva expresamente antes de intentar enviar.

iOS restaura eventos y fecha local inmediatamente, antes de esperar a la red.
No se conservan nuevas ubicaciones familiares ni se presenta a nadie como a
salvo a partir de datos antiguos. Notas locales no se envían a Seismik ni a la
familia automáticamente; pueden estar incluidas en respaldos del sistema.
No hay mapas descargables ni comunicación SMS/radio/satélite en este build.

Fuente de la guía: https://www.cdc.gov/earthquakes/safety/index.html
El modo no confirma sismos ni predice nuevos eventos offline. Sin transporte
disponible los reportes permanecen pendientes y no llegan a destinatarios.

Pruebas nuevas: persistencia de modo/notas, apertura sin sesión/red/caché y
encolado con cero llamadas HTTP. Mantiene `report_id` y las políticas previas de
consentimiento, caducidad, límite e idempotencia de las colas.

Distribución prevista: Play prueba interna existente y TestFlight, con
Critical Alerts aprobado. No promoción de producción. Verificar CI nativa de
iOS antes de disparar el workflow firmado y confirmar por separado procesamiento
de Apple y disponibilidad en Play.


## mobile-emergency-auto-build65.md
# Build 65 — Modo de emergencia automático y rediseñado

El modo de emergencia deja de ser un botón sobre el mapa: **se enciende solo cuando el
teléfono se queda sin señal y se apaga solo cuando la señal vuelve**, en iPhone y en Android.

## Cómo funciona

- **Sin señal:** pasados ~4 s sin ninguna red, el modo se activa. Un corte breve (un túnel, un cambio
  de antena) no lo activa. Una franja roja aparece arriba de toda la app, fuera del mapa
  («Sin señal · Modo de emergencia activo»); tocarla abre la guía.
- **Con señal:** ~1,5 s después de volver la red el modo se apaga, la franja desaparece y se sincroniza
  lo pendiente (registro, historial, reportes en cola, alertas perdidas).
- **Fijarlo:** «Mantener activo aunque haya señal» (al final de la guía) lo deja fijo para señales
  tan débiles que nada carga. Sólo la persona lo apaga. «Buscar señal y sincronizar» apaga lo fijado si
  el sistema ve red; si no, lo dice con claridad.
- El modo ya **no se hereda** de la última vez: arranca sólo si la persona lo fijó.
- iPhone usa `NWPathMonitor`; Android usa `connectivity_plus`. «Hay red» significa que el sistema
  ve una interfaz con conexión: no detecta un Wi-Fi con portal cautivo o sin salida a internet; para eso
  está la opción de fijarlo.

## La pantalla

Tarjetas en lugar de una lista de textos: estado (con el botón de buscar señal), «Si está temblando»
(Agáchate · Cúbrete · Sujétate), «Cuando pare», punto de encuentro y notas (sólo en el teléfono),
reportes pendientes, últimos sismos guardados y opciones. Mantiene la guía de los CDC, el aviso de
independencia y que nada de lo guardado confirma que alguien esté a salvo.

## No cambia

- No se corta Internet ni se desactivan las alertas push, los sensores autorizados o el registro seguro.
- Los reportes sin señal quedan en cola con su `report_id`, como en el build 64.


## mobile-alert-family-critical-alerts-2026-10-09.md
# Android alarms, automatic family location, and iOS Critical Alerts

Implementation published 2026-10-09; status updated 2026-10-10.
Build 61 is available to Google Play internal testers and the internal TestFlight
group. Signed iOS provisioning and application entitlements were verified in
GitHub. The compatible API and dispatcher were deployed and readiness checked.
This is not an external TestFlight review, general-store promotion or scientific validation.

## Android

- Critical FCM messages remain high-priority data-only. The background handler
  posts the alarm on receipt; tapping does not replay it.
- Local notifications use FLAG_INSISTENT, alarm audio usage, a 60-second timeout
  and a `Silenciar` notification action. Android can stop insistent audio when
  the notification panel is opened. User permission, volume, channel choices,
  force-stop restrictions and OEM battery rules still apply.
- New sound channel `seismic_critical_alarm_v2`; legacy muted/lowered channels
  remain respected. No change to server push targeting or critical policy.
- Remember an alert only after successful notification submission. The full-screen
  close button says `SILENCIAR`, not an unsubmitted safety confirmation.

## Family consent and semantics

- Account-authenticated PUT `/v1/family/automatic-location` requires an actual
  boolean and membership. Default off; disabling stops future automatic shares
  and removes the currently automatic location, without deleting a manual share.
  DELETE `/v1/family/location` also revokes the preference.
- Only real critical push attempts in production trigger the helper. Local tests,
  flagged simulations, dry-runs, unlinked phones and registrations older than one
  hour do not. No family sharing from noncritical reports.
- Uses the last coordinates registered by a linked target phone, rounded to two
  decimals, for one hour. **Registration time is not a GPS observation timestamp.**
  It does not establish the person's current position or confirm receipt of the
  alert. UI labels it as last registered location, not live GPS.
- No coordinates go into the family push. A member retrieves them through the
  private circle endpoint. Notice status is `location_only`; it never claims safe
  or need_help. Older check-ins for another event are hidden; newer manual check-ins
  retain priority even when they use an official catalog ID.
- Reuses the existing family stream/dispatcher; no new service or paid dependency.
  Requires deployment of the compatible API and dispatcher before mobile rollout.

## iOS

- Optional family automatic-location control, with the same consent and limitations.
- Critical Alert permission status (refreshed on app resume), shortcut to system
  settings, magnitude threshold, and a local delayed notification test to allow
  locking the phone. The test neither creates an earthquake nor contacts family.
- Apple approved Critical Alerts for `com.seismik.app` per the owner's email.
  This is an entitlement approval, not approval of this build or scientific validation.
- TestFlight workflow checks that a regenerated App Store distribution profile
  contains `com.apple.developer.usernotifications.critical-alerts=true`, then checks
  the actual signed application's entitlement. Set `critical_alerts_approved=true`
  only for a matching profile; do not merely reuse an old profile.

## Verification and release gates

- Backend pytest suite passed after installing missing test-environment dependencies
  (google-cloud-pubsub, requests-oauthlib, fakeredis Lua support). Ruff and mypy pass.
- Android debug APK compiled; all 146 Flutter tests pass. Analysis passes. The notification mock verifies the
  repeating flag, timeout and silence action. Mock tests cannot prove physical sound.
- No Android was connected via adb. Still need delivery with screen locked, app
  backgrounded, silence/close, duplicate and permission-denied tests on a real device.
- macOS GitHub builds and native tests passed; the provisioning profile was regenerated
  after enabling Critical Alerts and the signed entitlement was checked.
  Still need a real iPhone test (silent mode/Focus, permission enabled and denied).
- Mobile changes were integrated with the other-PC authentication updates in an
  isolated release branch. Never push an old divergent primary tree wholesale.

UniCaldas/UNAL review should receive a clearly labeled experimental build and test
evidence, not a claim of guaranteed early warning or emergency-service replacement.


## family-messages-and-public-access-2026-11-01.md
# Familia y acceso público alternativo

## Mensajes de Familia

`POST /v1/family/messages` y `GET /v1/family/messages` exigen la sesión de la cuenta y pertenencia activa al círculo. Cada envío conserva su UUID en los reintentos y declara círculo y remitente público: el servidor contrasta ambos con la sesión, para no enviar un pendiente de otra cuenta o familia. El texto tiene un máximo de 280 caracteres. No admite adjuntos, coordenadas ni campos de estado de seguridad.

Los textos aceptados vencen en Redis en 24 horas. La lectura se limita a los 50 más recientes, con un máximo de 500 mensajes aceptados por círculo en 24 horas y 12 envíos nuevos por persona y minuto. El límite por círculo se comprueba dentro de la transacción para acotar también el texto almacenado, no sólo el índice; nunca impide usar los avisos de estado. `Cache-Control: no-store` protege las respuestas. La aceptación no acredita entrega ni lectura. No se envían a los streams de detección, integración, alertas críticas ni push; las apps consultan al abrir Familia y cada 30 segundos mientras la vista está activa. No se anuncia recepción instantánea en segundo plano.

Android y el iPhone nativo guardan la cola por cuenta y círculo en el almacén seguro del dispositivo. También conservan una lista de integrantes para volver a abrir Familia después de reiniciar sin conexión: esa lista excluye ubicaciones y estados antiguos. Fallos de conexión conservan el UUID y el texto. Los pendientes de más de 24 horas no se transmiten: permanecen visibles para revisar o cancelar. Se admiten hasta 50 pendientes, sin descartar los anteriores al llenarse. Las respuestas rápidas incluyen avisos de punto de encuentro y dificultad para llamar. Un mensaje no marca a nadie como a salvo.

El botón SMS abre el compositor del sistema: la persona elige destinatario y confirma. No pide permisos de lectura/envío automático de SMS, no sincroniza conversaciones SMS y no puede enviar sin cobertura móvil. Puede generar cargos del operador. El chat de Seismik usa Internet y autenticación de cuenta; no es una implementación de SMS, WhatsApp, malla Bluetooth ni cifrado de extremo a extremo. Debe reflejarse el tratamiento de texto familiar en las declaraciones de privacidad de las tiendas antes de publicar una nueva versión.

## Continuidad pública

`deploy/continuity-wrapper.mjs` se renderiza como gateway independiente delante de los Workers existentes de Seismik, JADE y PortiPaq. Usa una vinculación de servicio al Worker original, conservando sus recursos y autenticación. Las rutas añadidas son sólo la portada, `/sw.js` y `/__continuity/*` de los hosts públicos. No reemplaza las rutas privadas.

Accesos de lectura:

- `https://seismik-access.todozhop.workers.dev/`
- `https://seismik-access.todozhop.workers.dev/liveahora/`
- `https://jade-access.todozhop.workers.dev/`
- `https://portipaq-access.todozhop.workers.dev/`

En estos hosts alternativos sólo se permite GET/HEAD de información pública y recursos estáticos. Se eliminan credenciales entrantes y cookies de respuesta, formularios y scripts. Se aplica `noindex`, CSP sin conexiones ni ejecución de scripts, y una advertencia visible de que no hay actualizaciones en vivo ni operaciones privadas. Los dominios alternativos no trasladan sesiones.

El service worker guarda una página informativa autocontenida y sólo la usa como respaldo de navegación a páginas públicas expresamente enumeradas. Nunca guarda respuestas de cuenta, API, administración o explorador. Requiere una visita previa con almacenamiento permitido. No puede corregir una primera resolución DNS fallida ni garantizar acceso si también se bloquea workers.dev, falla Cloudflare o no hay conectividad.

## Despliegue conservador

El sitio y la API se construyen como capas sobre las imágenes que ya estaban publicadas el 1 de noviembre, para conservar LiveAhora y otros cambios hechos desde el otro PC. El archivo `family.py` de esa imagen se comparó con la base local antes de modificarlo. Sólo se actualiza ese módulo en la API; el dispatcher y el detector permanecen intactos.

Las fuentes completas de LiveAhora de la imagen actual todavía no están integradas en esta rama: se preservan en la imagen base. No sustituir producción con una reconstrucción ciega de main. Los respaldos y comprobantes del despliegue se conservan localmente en `work/audits/family-web-20261101` y `work/deploy-family-web-20261101`.

Producción: `seismik-api-family-1101-bounded` (imagen `sha256:08b1ce567f356fbcb13976a27cdb44a43fff8d2b55f147cc71fe444c1fd63e47`) y `seismik-web-family-1101-final` (imagen `sha256:6ca819179126d0a5e2889ab205436e9f74cd2d961b15367b395c07ee441ab007`). Se comprobaron primero con etiquetas sin tráfico y se retiraron esas etiquetas al terminar. Reversión: API `seismik-api-liveahora-1031-r4`; web `seismik-web-liveahora-1031-r1`.

Los gateways `jade-access`, `portipaq-access` y `seismik-access` tienen como único binding su servicio `ORIGIN`. Las rutas añadidas y las versiones originales de los Workers están respaldadas en el informe local. Los Workers originales quedaron con su código original, sus bindings y assets conservados. Un primer intento de envolverlos directamente dio errores por el tipo MIME de los módulos y se revirtió; los gateways independientes se probaron después antes de enlazar las rutas públicas. El Worker temporal de comprobación se eliminó.


## mobile-first-run-permissions-2026-10-11.md
# Permisos críticos de entrada y simulacros en iPhone (build 63)

## Por qué los simulacros no llegaban al iPhone

Había **dos** causas, una de servidor y una de la app:

1. **APNs rechazaba el aviso** (`403 InvalidProviderToken` en los registros del dispatcher: `aioapns ... is 403`).
   El dispatcher tenía `SEISMIK_APNS_KEY_ID=QGN8M6TWM6`, que es la clave de *Sign in with Apple*
   y no sirve para APNs. La clave de APNs/DeviceCheck del equipo `ZW23DHZDGB` es `8CUMWT56JZ`.
   Se corrigió en el servicio `seismik-dispatcher` (revisión `00053`). Los avisos a Android seguían
   saliendo (`attempted=3 succeeded=2`), por eso sólo fallaba iOS.
2. **iOS nunca pedía el permiso de notificaciones en el primer arranque.** Se pedía sólo al pulsar
   «Activar alertas» en Configuración; sin él, el aviso llega al teléfono pero iOS no lo muestra, y el
   dispatcher lo trataba como un teléfono sin alertas críticas (`critical_alerts_authorized=false`).

## Qué cambia en la app (build 63)

- **iPhone:** la primera pantalla es una bienvenida (`PermissionsOnboardingView`) que pide de entrada
  notificaciones con alertas críticas y la ubicación mientras se usa la app. «Ahora no» la cierra y vuelve a
  aparecer en la siguiente apertura mientras la persona no haya decidido; si ya negó algo, no se le insiste.
  Configuración > Alertas críticas sigue permitiendo cambiarlo.
- **iPhone:** un simulacro (`drill-…`) suena como alarma pero ya no se guarda en el historial.
- **Android:** al abrir por primera vez, después de los diálogos de notificaciones y ubicación, se lleva
  a la persona a la página «Permitir alertas a pantalla completa» (Android 14+), una sola vez. Antes estaba
  sólo en Configuración. La pantalla se marca como mostrada antes de abrirse (`FirstRunPermissions`).

## Qué no cambia

- No se añade la capacidad *Time Sensitive Notifications*: exige regenerar el perfil de distribución y, si el
  perfil no la trae, rompe la firma. Sin ella, un simulacro crítico en un iPhone que **no** concedió alertas
  críticas llega como aviso normal. Con el permiso concedido llega como alerta crítica con sonido.
- Android no pide todavía «No molestar» ni la exención de batería: necesitan código nativo.

## Cómo comprobarlo

1. Instalar la build 63 en un iPhone **nuevo o con la app borrada** (los permisos ya negados no se vuelven a pedir).
2. Abrir: aparece la bienvenida; «Activar ahora» muestra notificaciones, alertas críticas y ubicación.
3. En el panel admin > Pruebas, inscribir el teléfono y enviar un simulacro crítico: debe sonar con el
   teléfono en silencio. Un `403 InvalidProviderToken` en los registros del dispatcher significa que la clave
   APNs y su identificador no coinciden (revisar `SEISMIK_APNS_KEY_ID` y el secreto `seismik-apns-private-key`).


## mobile-adaptive-connectivity.md
# Epicentro local y conectividad adaptativa — Android / iOS

## Presentación del epicentro

`place` sigue guardando la atribución original. Todas las vistas de detalle,
historial, selección para reportar, familia, marcadores y alarma dentro de la app
usan `displayPlace`: calcula la referencia desde las coordenadas en Colombia.
La notificación local crítica de Android utiliza también ese formateador.

El catálogo incluido contiene 1190 referencias (incluye variantes de nombres),
no 1190 municipios oficiales. Procede del snapshot de GeoNames existente en el
proyecto: GeoNames, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/),
[fuente](https://www.geonames.org/), generado el 2026-10-04; SHA-256 de la entrada:
`9d4b82b6de0ea929a7ba004a8e878fb97a49ee94bb792163db7e1ca85ac22ceb`.
Se adaptó el catálogo a tablas locales Dart/Swift. No se pide geocodificación a
Google/Apple ni se hace otra llamada de red por sismo.

No se confunde una cabecera municipal con límites administrativos: a más de
3 km se indica distancia y rumbo **desde** la población de referencia. Se usa
una referencia cercana (máximo 30 km para fuentes generales; hasta 120 km para
SGC/Colombia). Sin referencia fiable se conservan las coordenadas o se adapta
el texto disponible, sin inventar un municipio. Fuera de Colombia se normalizan
direcciones, «near/of», separadores y mayúsculas; no hay geocodificador mundial
offline. Sin coordenadas ni texto se muestra «Epicentro en revisión».

## Transporte

Se utilizan endpoints existentes: no requiere desplegar una API nueva ni
cambiar claves, Firebase, políticas de push o el cálculo de magnitudes.

- Arranque: solicita hasta 50 eventos, en vez de 200.
- Dos transferencias rápidas: hasta 200 eventos.
- Fallo de transporte, respuesta 429/5xx o transferencia >=5 segundos: hasta
  30 eventos, sin reducir el umbral de magnitud ni cambiar las fuentes elegidas.
- Tres transferencias rápidas consecutivas recuperan el perfil completo.
- `Accept-Encoding: gzip`: utiliza compresión de respuesta si el servidor/CDN
  la ofrece; el cliente HTTP/URLSession descomprime. No se comprime ni modifica
  el cuerpo firmado de los reportes: conserva HMAC y el `report_id` idempotente.
- Solicitudes de historial/reportes toleran una conexión lenta (25/40 s según
  perfil); el cliente Android espera hasta 20 s para establecer conexión.
- Reportes pendientes y recuperación de alertas van antes del catálogo de
  estaciones. En modo lento el catálogo se lee de caché, no se descarga.
- Caché de estaciones iOS: 12 horas; Android ya tenía la misma política.
- En modo lento se pospone el mapa del monitor; la persona puede cargarlo
  expresamente. Los mapas abiertos expresamente, incluido el del detalle,
  siguen dependiendo del proveedor y no tienen garantía de mapas offline.
- Actualización automática **sólo en primer plano**: 60 s normales / 180 s
  limitados, sin descargas simultáneas del historial. Al volver a la app o tirar
  para actualizar sigue siendo inmediata. Push permanece independiente de
  este intervalo; no se retrasa la emisión de alertas.
- Las últimas respuestas correctas y los reportes encolados sobreviven a
  reinicios. Una copia offline no se presenta como sincronizada.

30 frente a 200 reduce el máximo de eventos transmitidos un 85%, no garantiza
un 85% menos bytes: las estaciones, metadatos, TLS, tamaño variable de eventos
y compresión también influyen. No hay protocolo SMS/satelital ni garantía de
entrega instantánea con 2G/3G congestionada o infraestructura móvil caída.

## Verificación

`flutter test --no-pub`: 160 pruebas pasaron, incluidas calidad/degradación,
historial ligero, compresión solicitada, autenticación intacta, nombres locales,
atribución preservada, cola offline y concurrencia de sincronización.
Hay pruebas XCTest equivalentes para resolución de epicentro y calidad. Xcode
y pruebas nativas de iOS necesitan un Mac/runner de GitHub; no se ejecutaron en
este Windows. La prueba real con latencia/pérdida de paquetes y los teléfonos
del piloto aún es necesaria antes de prometer tiempos de entrega.

No se publicó en Play Store/TestFlight ni se desplegaron servicios durante
esta tarea. El cambio de apps debe incluirse en el próximo build.


## mobile-v72-maps-and-family-continuity-2026-11-04.md
# Android v72: Maps y continuidad de Familia

## Corrección de Maps

El AAB de v71 contenía la entrada `com.google.android.geo.API_KEY` vacía. La compilación directa con Flutter podía omitir el control del script de firma.

Gradle ahora rechaza una compilación release distribuible sin `SEISMIK_GOOGLE_MAPS_API_KEY`. La excepción de CI existente permite exclusivamente una comprobación sin keystore de producción; ese artefacto no debe distribuirse.

`tools/build-signed-release.ps1` carga la clave desde una copia DPAPI fuera del repositorio cuando no se ha definido en el entorno. `tools/verify_android_maps_bundle.py` comprueba el manifest protobuf del AAB real, el paquete `com.seismik.app` y la coincidencia exacta de la clave. No imprime su valor.

La clave existente proporcionada por el usuario coincide con «Seismik Android Maps» en GCP. Se mantuvieron sus restricciones: Maps SDK for Android y aplicaciones Android. La huella SHA-1 del certificado de distribución descargado de Play Console (`20:52:37:2B:C3:7E:40:A5:95:5B:6D:A5:DB:42:99:A0:91:BB:9A:59`) ya estaba autorizada. No se sustituyó ninguna clave ni certificado.

## Artefacto verificado

- Versión: `1.0.0+72`.
- AAB SHA-256: `DCDA0ED90F755C05807637DD7610C0B803D39F89BA0272DE64C3C93BC4B462EC`.
- Certificado de subida SHA-256: `83:27:89:71:F1:D8:7C:3E:FC:CC:DD:17:98:D2:C6:5C:6D:F8:C1:20:BB:8E:2B:16:EA:42:17:E3:9E:F6:BE:E0`.
- `jarsigner -verify`: firma verificada; certificado de subida autofirmado, como el original.
- Verificador del AAB: PASS con la clave esperada. AAB anterior v71: rechazado por clave vacía.
- Prueba negativa de Gradle sin clave: rechazo en `preReleaseBuild`.
- 200 pruebas Flutter y análisis sin incidencias; 798 pruebas Python del trabajo de continuidad aprobadas. Ruff del verificador y sintaxis PowerShell aprobados.

No había ningún dispositivo ADB conectado. La configuración y el artefacto están comprobados; la carga visual de los mapas en un teléfono aún requiere validación real después de actualizar desde el canal interno, conservando los datos de la app.

## Publicación

Google Play confirmó el 4 de noviembre de 2026 a las 12:01 de Colombia la versión «72 - Maps y continuidad familiar» como **Disponible para verificadores internos**, en el canal interno existente. Release 13, track `4701297958425543883`. Producción continúa inactiva. No se reemplazó ni eliminó la versión histórica 71.

## Protección de Familia

El cliente distingue la ausencia explícita de un círculo de un 404 genérico. Conserva la última lista local cuando el servidor no encuentra el círculo y evita ofrecer crear/unirse ante un error de consulta. El servidor incluye un modo de recuperación que impide cambios en Familia y devuelve 503 autenticado.

Estas medidas NO recuperan los círculos históricos. El examen previo de Redis no encontró círculos ni una copia histórica utilizable. La copia nueva creada durante el incidente conserva únicamente el estado actual. La activación final del modo de recuperación en producción y la operación de persistencia RDB requieren contrastar el resultado actual de GCP; no deben darse por confirmadas por la mera existencia del código o de una revisión preparada.

## Manejo local de la clave

La copia DPAPI pertenece al usuario y equipo Windows actuales. El archivo de entrada en Bloc de notas sigue pendiente de retirada manual por el usuario; no se incluyó en Git, informes ni artefactos de transferencia. No copiar secretos a documentación ni a comandos de publicación.


## REPORTES_CIUDADANOS.md
# Reportes ciudadanos y agencias oficiales

Seismik admite dos reportes firmados:

- `POST /v1/reports/felt`: percepción e intensidad MMI estimada.
- `POST /v1/reports/damage`: severidad, peligros, heridos o atrapados.

Ambos exigen un dispositivo registrado, `X-Seismik-Timestamp` y
`X-Seismik-Signature`. Se almacenan en Streams separados, tienen rate limiting e
idempotencia por `report_id`. La ubicación es aproximada por defecto: el backend
redondea latitud y longitud a dos decimales y elimina la precisión del sensor.

Si la persona da consentimiento, la respuesta ofrece enlaces a formularios del
SGC (Colombia), IGN (España), NRCan (Canadá) y USGS DYFI (global). Son formularios
externos: Seismik no simula una integración ni los envía automáticamente. La app
explica esto antes de abrir el navegador.

Un reporte de daños no es una solicitud de rescate. Heridos, atrapados, incendio,
fuga de gas, colapso o peligro inmediato activan una advertencia para contactar a
los servicios locales de emergencia.

## Plausibilidad y revisión

Cada reporte (app, web y daños) guarda `plausibility`, calculada en
`src/reporting/plausibility.py` con el sismo indicado: distancia al epicentro,
radio en el que suele sentirse (`10^(0.42·M + 0.2)` km) e intensidad esperada
(`1 + 1,5·M − 3·log10(distancia hipocentral)`). Es `implausible` si alguien dice
haberlo sentido a más del doble de ese radio, si la intensidad supera la esperada
en más de 3 grados o si la hora es anterior al sismo; `unknown` si no hay sismo
del catálogo con el que comparar. Es orientativa y nunca rechaza un envío.

## admin.seismik.org

Panel interno con tres pestañas: **Resumen** (cuentas, dispositivos, claves y
sesiones contadas en Redis; entradas totales, de 24 h y de 7 días de cada stream),
**Reportes** (app y web con su sismo, distancia, plausibilidad recalculada al
consultar y revisión) y **Registros** (últimas entradas de cada stream permitido,
con tokens, firmas, secretos e IP ocultos por la API). Entran sólo los correos de
`SEISMIK_ADMIN_EMAILS` (separados por comas, variable del servicio `seismik-api`
en Cloud Run) con la sesión de auth.seismik.org; sin la variable responde 403 a
todos. «Iniciar sesión» deja la cookie `seismik_after_login=admin` (10 minutos)
y `_finish_login` vuelve a `admin_portal_url` en lugar del portal de
desarrolladores. El Worker enruta `admin.seismik.org/v1/*` a la API y `/` a
`web/admin/`; necesita el registro DNS proxied y la ruta `admin.seismik.org/*`
del Worker `seismik`. API: `GET /v1/admin/me`, `/v1/admin/overview`,
`/v1/admin/records/{nombre}`.

En producción, la API exige además la guardia de origen autenticada y la
cabecera del host admin que el Worker reemplaza; no acepta la suministrada por
el visitante. La sesión debe haberse iniciado en las últimas ocho horas y se
limita a 120 consultas por minuto. Las revisiones exigen `Origin` del panel y
`X-Seismik-Admin: 1` contra CSRF, incluidos otros subdominios. Cada revisión y
su deshacer dejan una entrada de auditoría. Los CSV neutralizan fórmulas; la
API oculta también credenciales anidadas en los reportes. Al salir se limpian
las tablas y al volver desde el historial se comprueba otra vez el acceso.

La revisión de reportes: Marcar un reporte como válido o descartado lo guarda
en el hash `seismik:reports:review` con el correo y la fecha; el reporte original
no se modifica ni se borra del stream. API: `GET /v1/reports/admin/reports` y
`POST /v1/reports/admin/reports/{felt|damage}/{stream_id}/review`.

Antes de producción se necesita una política de retención, borrado, acceso,
moderación, antiabuso y cumplimiento jurídico por país. No deben hacerse públicos
reportes individuales ni coordenadas sin agregación y evaluación de privacidad.


## IFELTIT.md
# Reporte web «¿Lo sentiste?»

La web se publica en `https://ifeltit.seismik.org/`. Usa el stream
`SEISMIK_FELT_REPORTS_STREAM` de los reportes voluntarios de la app, con
`source=web`, `device_id=web-unverified` e `integrity_verified=false`. No registra
dispositivos ni evita la atestación de `/v1/reports/felt`. Los consumidores deben
conservar esta procedencia y no interpretar un reporte web como un dispositivo
verificado. `report_id` conserva el UUID del formulario; el `event_id` del bus
lleva el prefijo `web:` para evitar colisiones con los IDs móviles. La ventana
de deduplicación es la existente (`SEISMIK_WEBHOOK_IDEMPOTENCY_SECONDS`).

El formulario tiene tres pasos. Duración, movimiento, actividad, tipo y altura
del edificio, piso, reacción, otras personas, ruido, ventanas, lámparas y muebles
son opcionales. Por defecto el servidor redondea las coordenadas a dos decimales
y elimina `location_accuracy_m`; la ubicación exacta requiere una elección.
No recoge nombre, correo ni archivos. Tampoco permite comentarios libres.
Los enlaces oficiales se muestran después del envío si el visitante los elige:
ningún organismo recibe información hasta que complete su formulario externo.

Las respuestas se conservan en memoria después de un fallo de red y se reutiliza
el identificador al reintentar sin cambios. Cualquier edición crea otro ID.
Cerrar o recargar la pestaña pierde las respuestas. Sólo un 202 con aceptación
o duplicado del mismo `report_id` confirma el envío. Cada reintento con Turnstile
requiere una nueva verificación; el token nunca se publica en el stream.

## Activación en producción

1. Desplegar API y web mediante los jobs existentes `deploy-api` y `deploy-web`
   de `.github/workflows/ci.yml`. La API incluye `/v1/reports/web/config` y
   `/v1/reports/web/felt`; `Dockerfile.web` incluye `web/ifeltit.*` y versiona
   sus recursos. Los despliegues manuales usan `deploy/cloudbuild.api.yaml`
   y `deploy/cloudbuild.worker.yaml` con `_DOCKERFILE=Dockerfile.web`, seguidos
   de `gcloud run services update` de cada servicio. Usar `--update-env-vars`
   y `--update-secrets` para conservar la configuración existente.
2. Autorizar `ifeltit.seismik.org` en el widget Turnstile existente.
   Configurar `SEISMIK_TURNSTILE_SITE_KEY` y `SEISMIK_TURNSTILE_SECRET_KEY` en
   la API; almacenar la clave secreta en Secret Manager. Configurar
   `SEISMIK_FELT_WEB_HOSTNAME=ifeltit.seismik.org`. El servidor exige la
   acción `felt_report` y ese hostname. Fuera de development, la falta de
   cualquiera de las dos claves produce 503. El endpoint config publica
   únicamente la clave pública y el estado de disponibilidad.
3. Crear el registro DNS proxied y la ruta del Worker
   `ifeltit.seismik.org/*`. Verificar el certificado activo para
   `*.seismik.org`, que cubre este hostname de un nivel. No contratar ACM
   ni utilizar `ifeltit.api.seismik.org`: ese hostname anidado necesitaría
   cobertura adicional.
4. Publicar `deploy/cloudflare-edge-router.js` (idéntico a
   `edge-worker/worker.js`) con sus imports. El Worker sirve `/` desde
   `/ifeltit.html`, dirige `/v1/reports/*` a la API y habilita geolocalización
   sólo para este host. Conservar iguales `EDGE_ORIGIN_SECRET` del Worker y
   `SEISMIK_EDGE_ORIGIN_SECRET` de la API, con una versión fija al rotarlos.
   El Worker reemplaza `X-Seismik-Client-IP` por `CF-Connecting-IP`; sólo la
   guardia autenticada habilita su uso en el backend. Redis conserva únicamente
   el hash de la IP en claves de límite con vencimiento de 120 segundos; la IP
   no forma parte del reporte. Los Caddy alternativos también incluyen el host;
   envían la IP del par de conexión, no cabeceras arbitrarias del visitante.
5. Comprobar HTTPS y el certificado del hostname, configuración pública,
   Turnstile real, un POST aceptado con 202 y lectura del stream autorizado.
   Repetir el mismo `report_id` dentro de la ventana de deduplicación con un
   token Turnstile nuevo: debe responder `duplicate=true` sin un segundo
   registro. Comprobar `source`, `device_id`, `integrity_verified`, ubicación
   redondeada y ausencia de `turnstile_token`. Probar también ubicación exacta
   elegida, token inválido y acceso directo al origen sin su secreto (403).

## Verificación local

```bash
python -m pytest tests/test_web_reporting.py tests/test_reporting.py tests/test_web_hardening.py tests/test_web_assets.py
node --test tests/web_fallback.test.mjs
```

Para probar la interfaz con la API bajo el mismo origen, configurar Redis de
desarrollo mediante `SEISMIK_REDIS_URL`, `SEISMIK_ENVIRONMENT=development` y
ejecutar `python tools/serve_ifeltit.py`. Abrir `http://127.0.0.1:8080` o
`http://localhost:8080`. Se omite Turnstile sólo si ambas claves están vacías;
con una sola clave, también development falla cerrado. No usar el servidor
local para producción. Las verificaciones locales no certifican DNS, TLS ni
Turnstile reales.


## Sismo seleccionado y mapa

El primer paso exige elegir un evento del catálogo oficial reciente: `/v1/reports/web/events`
publica hasta 200 eventos de los últimos siete días, sin piso de magnitud, y conserva la
última revisión por identificador. El servidor valida `earthquake_event_id` y deriva
`official_event_id` del evento seleccionado. Un identificador ausente, desconocido o
incompatible no publica el reporte.

La ubicación se elige tocando Google Maps, arrastrando el punto azul, usando el GPS o
moviendo el mapa y pulsando «Marcar el centro del mapa». El epicentro nunca se usa como
ubicación del visitante. No hay campos visibles de latitud o longitud. Los países se
muestran por nombre y, si el Geocoder de Google responde, se preseleccionan a partir del
punto elegido; sin Geocoding API el visitante lo elige a mano.
Se mantiene el redondeo en el servidor y la precisión exacta requiere elección explícita.

El mapa muestra a la vez al visitante (azul) y el epicentro del sismo elegido (rojo, con
un círculo orientativo del radio en el que suele sentirse) y encuadra ambos. La 

## developer-plans.md
# Planes por cuenta de desarrollador

El catálogo público en `/v1/developer/config` contiene Always Free,
Pay-as-you-go, Pro, Max, Ultra y Enterprise. El endpoint público sin clave
sigue separado. Precios USD antes de impuestos; los cobros están desactivados.

| Plan | Precio | Minuto / día / mes / claves |
| --- | --- | --- |
| Always Free | US$0 | 60 / 10.000 / 30.000 / 3 (minuto, día y claves configurables) |
| Pay-as-you-go | saldo US$5, US$25 o US$100; eventos US$0,0005 y estaciones US$0,001 por consulta | 300 / 100.000 / 1.000.000 / 10 |
| Pro | US$19/mes | 120 / 10.000 / 50.000 / 5 |
| Max | US$49/mes | 240 / 20.000 / 150.000 / 10 |
| Ultra | US$129/mes | 360 / 40.000 / 400.000 / 20 |
| Enterprise | acuerdo personalizado | acordadas; sin overrides usa límites gratuitos finitos |

Las suscripciones incluyen consultas de ambos productos dentro de sus cuotas;
no se aplican tarifas Pay-as-you-go automáticamente. Al superar cualquier
cuota la API devuelve 429. Los días reinician a las 00:00 UTC y los meses el
día 1 a las 00:00 UTC; no se acumulan consultas sin usar. Cambiar el plan no
reinicia el medidor. El cupo mensual se reserva atómicamente entre claves y
workers. Free no descuenta saldo; Pay-as-you-go tampoco lo descuenta durante
la beta: el débito comercial y el checkout están pendientes de integración.

`POST /v1/developer/plan-selection` exige identidad del propietario y recibe
`plan_id`. Guarda `selected_plan_id` en su perfil y `/account` lo devuelve.
Elegir un plan no concede cuotas, activa una suscripción ni cobra. El portal
muestra la selección persistente y el contacto para acordar la activación.
El identificador interno `pay_as_you_use` se conserva por compatibilidad con
las cuentas existentes; su nombre público ahora es Pay-as-you-go.

Polar almacena el catálogo comercial; hasta integrar y probar webhooks firmados,
renovaciones, cancelaciones y conciliación, el portal NO ofrece checkout. Crear un
producto no habilita pagos ni convierte una cuenta en un plan de pago. Los límites se suman
entre todas las claves de la cuenta y los diarios reinician a las 00:00 UTC.

`GET /v1/developer/account` exige sesión del portal o identidad Firebase verificada.
Devuelve solamente el plan y consumo del usuario autenticado; no permite elegir
otro UID ni modificar planes. Las cuentas existentes y nuevas sin asignación
administrativa usan `free`. El registro autoritativo es el perfil Redis de la
cuenta; todas sus claves reflejan ese plan, incluso las emitidas antes del cambio.

Las cuotas por minuto y día se comparten entre las claves de una cuenta. El
explorador de `/explore` también comparte estas cuotas y el medidor mensual:
consulta por sesión en `/v1/developer/explore/history`, sin crear o exponer
una API key. Cada búsqueda admitida cuenta como `events:read`; filtrar los
resultados cargados o mover el mapa no consume otra consulta. Véase
`developer-explore-2026-10-26.md`.

El
inventario conserva también el consumo de cada clave. Los planes activados
administrativamente usan sus cuotas publicadas salvo límites expresamente
acordados. La selección del catálogo no concede privilegios ni abre un checkout.

## Activación administrativa

Ejecutar sólo en un entorno administrativo con el Redis correcto configurado,
tras confirmar las condiciones con el cliente. Ejemplo, no ejecutar a ciegas:

```powershell
$env:PYTHONPATH = "src"
python -m api.developer_plans UID_VERIFICADO pro --actor ADMIN_IDENTIFICADO --reason "Piloto aprobado" --requests-per-minute 120 --requests-per-day 10000 --requests-per-month 50000 --max-active-keys 5
```

No usar un correo como UID salvo que ese sea realmente el identificador de la
sesión. La operación se registra en `stream:seismik:developer-plan-audit`. Redis
necesita persistencia y respaldos: no sustituye una futura base contractual.
Al reasignar un plan se eliminan límites especiales anteriores; volver a `free`
restaura las cuotas gratuitas. Las claves ya existentes no se revocan por un
cambio de plan, pero la cuenta no puede crear nuevas sobre el límite activo.

El desarrollo local no equivale a un despliegue: publicar frontend y backend
juntos para que `/account` y el catálogo estén disponibles antes de usar la UI.

