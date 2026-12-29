/// Textos legales integrales de ConstructCheck para cumplimiento de la
/// Ley Federal de Protección de Datos Personales en Posesión de los Particulares
/// (LFPDPPP — México) y políticas de Google Play Store.
class LegalTextsMx {
  static const String currentPolicyVersion = '1.0-MX-2026';
  static const String currentTermsVersion = '1.0-MX-2026';
  static const String lastUpdatedLabel = '29 de diciembre de 2026';

  static const String privacyNoticeTitle =
      'Aviso de Privacidad Integral (LFPDPPP México)';

  static const String privacyNoticeBody = '''
AVISO DE PRIVACIDAD INTEGRAL — CONSTRUCTCHECK
Versión: $currentPolicyVersion · Última actualización: $lastUpdatedLabel

1. IDENTIDAD DEL RESPONSABLE Y ROL TECNOLÓGICO
En el modelo B2B de ConstructCheck, la empresa contratante (patrón o contratista que opera la obra y administra la licencia empresarial) funge como el RESPONSABLE del tratamiento de los datos personales de sus trabajadores, supervisores y administradores en términos de la Ley Federal de Protección de Datos Personales en Posesión de los Particulares (LFPDPPP) y su Reglamento. ConstructCheck actúa exclusivamente como ENCARGADO del tratamiento y proveedor de infraestructura tecnológica SaaS bajo las instrucciones documentadas de la Empresa Cliente.

2. DATOS PERSONALES Y DATOS SENSIBLES RECABADOS
Para la operación del control de asistencia y gestión de obra, la plataforma puede recabar:
• Datos de identificación y contacto: nombre completo, puesto, cuadrilla, teléfono, dirección, número de seguridad social (IMSS), contacto de emergencia y fotografía de perfil.
• Datos laborales y operativos: obra asignada, horario/jornada, registros de Check-In/Check-Out, tiempo extra, asignación de activos y comprobantes de gastos autorizados.
• Datos biométricos faciales (DATOS PERSONALES SENSIBLES): vectores matemáticos numéricos (descriptores faciales derivados de geometría facial 3D y malla facial) utilizados exclusivamente para verificación de identidad 1:1 y prueba de vida anti-suplantación al registrar asistencia. ConstructCheck NO recaba ni almacena huellas dactilares del dispositivo.
• Geolocalización puntual (GPS): coordenadas de latitud, longitud y distancia al perímetro de la geocerca capturadas únicamente en el instante exacto del Check-In o Check-Out. No se realiza rastreo continuo en segundo plano.

3. FINALIDADES PRIMARIAS DEL TRATAMIENTO
Los datos recabados se utilizan estrictamente para:
a) Verificar la identidad presencial del trabajador mediante reconocimiento facial 1:1 y prueba de vida 3D.
b) Validar que el registro de entrada/salida ocurra dentro de la geocerca autorizada de la obra.
c) Generar comprobantes auditables de asistencia, retardos, contingencias y tiempo extra para revisión del Supervisor y Administrador.
d) Administrar expedientes operativos, activos/maquinaria, avances de obra y comprobaciones de gasto.
e) Mantener la seguridad de la plataforma, prevenir suplantaciones y conservar trazabilidad auditable.

4. CONSENTIMIENTO EXPRESO PARA DATOS BIOMÉTRICOS Y GEOLOCALIZACIÓN
Conforme al artículo 9 de la LFPDPPP, el tratamiento de datos personales sensibles (descriptores biométricos faciales) requiere su consentimiento expreso. Al marcar las casillas de aceptación antes de usar la cámara o el registro, usted otorga su consentimiento expreso e informado, quedando registro de fecha, hora UTC y versión aceptada.

5. MEDIDAS DE SEGURIDAD Y TRANSFERENCIAS
Los datos se transmiten cifrados mediante TLS 1.3 y se almacenan con aislamiento lógico estricto por empresa (companyId) en infraestructura Google Cloud / Firebase con controles de acceso por rol, validación de integridad de aplicación (App Check) y prevención de acceso cruzado entre empresas. No vendemos ni compartimos sus datos con terceros con fines publicitarios ni de perfilamiento comercial.

6. DERECHOS ARCO Y ELIMINACIÓN DE CUENTA Y DATOS
Usted puede ejercer en cualquier momento sus derechos de Acceso, Rectificación, Cancelación y Oposición (ARCO), así como revocar su consentimiento, solicitándolo directamente al área de Recursos Humanos / Administrador de su empresa empleadora o utilizando la función "Eliminar mi cuenta y datos" disponible dentro de la aplicación y del portal web para eliminar/anonimizar su cuenta de autenticación y datos personales asociados.

7. CAMBIOS AL AVISO DE PRIVACIDAD
Cualquier modificación sustancial será notificada dentro de la aplicación y requerirá una nueva confirmación expresa cuando implique cambios en finalidades o datos sensibles.
''';

  static const String termsTitle = 'Términos y Condiciones de Uso (B2B México)';

  static const String termsBody = '''
TÉRMINOS Y CONDICIONES DE USO — CONSTRUCTCHECK
Versión: $currentTermsVersion · Última actualización: $lastUpdatedLabel

1. OBJETO DEL SERVICIO
ConstructCheck es una plataforma tecnológica B2B (Software as a Service) diseñada para apoyar a empresas constructoras y contratistas en el registro de asistencia en obra, validación biométrica facial 1:1, control de geocerca, expedientes de personal, control de activos, gastos y avances.

2. DESLINDE DE RESPONSABILIDAD LABORAL, FISCAL Y DE PRIVACIDAD (EMPRESA CLIENTE)
La Empresa Cliente (licenciataria) reconoce y acepta expresamente que:
a) Es el único y exclusivo RESPONSABLE DEL TRATAMIENTO de los datos personales y biométricos de sus trabajadores ante los titulares y ante las autoridades competentes en México conforme a la LFPDPPP, obligándose a poner a disposición su aviso de privacidad patronal y recabar los consentimientos laborales correspondientes.
b) Es la única responsable del cálculo definitivo, determinación de impuestos (ISR), cuotas obrero-patronales (IMSS/INFONAVIT), pago de salarios, horas extra, finiquitos y cumplimiento de la Ley Federal del Trabajo (LFT). Los reportes de asistencia y pre-nómina generados por ConstructCheck tienen carácter meramente informativo y de apoyo operativo, por lo que no constituyen asesoría contable, fiscal ni legal.

3. LICENCIAMIENTO EMPRESARIAL B2B
El acceso a la plataforma se rige por la licencia activa contratada por la Empresa Cliente (plan contratado, fecha de vigencia y límite máximo de colaboradores activos). La administración, contratación y facturación (con desglose transparente de precio base más IVA del 16% conforme a la legislación fiscal mexicana) se gestionan exclusivamente en el portal web corporativo, sin compras ni pasarelas de pago externas dentro de la aplicación móvil Android.

4. USO ACEPTABLE Y SEGURIDAD
Queda estrictamente prohibido intentar eludir controles de geocerca, suplantar identidad mediante fotografías o videos, manipular el reloj del dispositivo para alterar marcas de tiempo, realizar ingeniería inversa o intentar acceder a datos de otras empresas.

5. DISPONIBILIDAD Y MODO OFFLINE
La aplicación móvil cuenta con almacenamiento local cifrado para operar en obras con conectividad intermitente y sincronizar automáticamente al recuperar red. Es responsabilidad del usuario mantener el dispositivo sincronizado y protegido.

6. CANCELACIÓN Y ELIMINACIÓN DE CUENTA
Todo usuario puede solicitar la eliminación o anonimización de su cuenta de acceso y datos personales desde la opción "Eliminar mi cuenta y datos" dentro de la aplicación o el portal web, sin perjuicio de las obligaciones legales de conservación documental que correspondan a la Empresa Cliente como patrón.

7. LEGISLACIÓN APLICABLE Y JURISDICCIÓN
Estos Términos se rigen por las leyes federales aplicables de los Estados Unidos Mexicanos.
''';
}
