export const LEGAL_POLICY_VERSION = '1.0-MX-2026';
export const LEGAL_TERMS_VERSION = '1.0-MX-2026';
export const LEGAL_LAST_UPDATED = '29 de diciembre de 2026';

export const PRIVACY_NOTICE_TITLE = 'Aviso de Privacidad Integral (LFPDPPP México)';

export const PRIVACY_NOTICE_BODY = `AVISO DE PRIVACIDAD INTEGRAL — CONSTRUCTCHECK
Versión: ${LEGAL_POLICY_VERSION} · Última actualización: ${LEGAL_LAST_UPDATED}

1. IDENTIDAD DEL RESPONSABLE Y ROL TECNOLÓGICO
En el modelo B2B de ConstructCheck, la empresa contratante (patrón o contratista que opera la obra y administra la licencia empresarial) funge como el RESPONSABLE del tratamiento de los datos personales de sus trabajadores, supervisores y administradores en términos de la Ley Federal de Protección de Datos Personales en Posesión de los Particulares (LFPDPPP) y su Reglamento. ConstructCheck actúa exclusivamente como ENCARGADO del tratamiento y proveedor de infraestructura SaaS bajo las instrucciones documentadas de la Empresa Cliente.

2. DATOS PERSONALES Y DATOS SENSIBLES RECABADOS
• Datos de identificación y contacto: nombre completo, puesto, cuadrilla, teléfono, dirección, número de seguridad social (IMSS), contacto de emergencia y fotografía de perfil.
• Datos laborales y operativos: obra asignada, horario/jornada, registros de Check-In/Check-Out, tiempo extra, asignación de activos y comprobantes de gastos autorizados.
• Datos biométricos faciales (DATOS PERSONALES SENSIBLES): vectores matemáticos numéricos derivados de geometría facial 3D utilizados exclusivamente para verificación de identidad 1:1 y prueba de vida anti-suplantación. No se capturan huellas dactilares del dispositivo.
• Geolocalización puntual (GPS): coordenadas y distancia al perímetro de geocerca capturadas únicamente al registrar Check-In o Check-Out, sin rastreo continuo en segundo plano.

3. FINALIDADES PRIMARIAS DEL TRATAMIENTO
a) Verificar la identidad presencial del colaborador mediante reconocimiento facial 1:1 y reto activo 3D.
b) Validar que el registro ocurra dentro de la geocerca autorizada de la obra.
c) Generar evidencia auditable de asistencia, retardos, contingencias y tiempo extra.
d) Administrar expedientes operativos, activos, gastos y avances de obra.

4. CONSENTIMIENTO EXPRESO Y TRAZABILIDAD
Conforme al artículo 9 de la LFPDPPP, el tratamiento de datos biométricos faciales requiere consentimiento expreso mediante casillas desmarcadas por defecto, conservando marca de tiempo UTC del servidor y versión aceptada.

5. MEDIDAS DE SEGURIDAD Y AISLAMIENTO MULTI-EMPRESA
Los datos se transmiten cifrados mediante TLS y se almacenan con aislamiento lógico estricto por empresa (companyId), controles RBAC en servidor, App Check y restricción de tipos de archivo (únicamente JPEG/PNG <= 5 MB). Las tipografías se sirven localmente sin peticiones a servidores de fuentes de terceros.

6. DERECHOS ARCO Y ELIMINACIÓN DE CUENTA Y DATOS
El titular puede ejercer sus derechos ARCO (Acceso, Rectificación, Cancelación y Oposición) ante la Empresa Cliente o utilizar directamente la opción "Eliminar mi cuenta y datos" dentro de la aplicación móvil y del portal web para eliminar/anonimizar su cuenta y datos personales asociados.`;

export const TERMS_TITLE = 'Términos y Condiciones de Uso (B2B México)';

export const TERMS_BODY = `TÉRMINOS Y CONDICIONES DE USO — CONSTRUCTCHECK
Versión: ${LEGAL_TERMS_VERSION} · Última actualización: ${LEGAL_LAST_UPDATED}

1. OBJETO DEL SERVICIO
ConstructCheck provee una plataforma SaaS B2B de control operativo de asistencia en obra, validación biométrica 3D, geocerca, expedientes de personal, activos, gastos y avances.

2. DESLINDE DE RESPONSABILIDAD LABORAL, FISCAL Y DE PRIVACIDAD
La Empresa Cliente (licenciataria) reconoce expresamente que:
a) Es el único RESPONSABLE DEL TRATAMIENTO de los datos personales y biométricos de sus trabajadores conforme a la LFPDPPP, obligándose a cumplir sus obligaciones patronales de privacidad y consentimiento.
b) Es la única responsable del cálculo definitivo de nómina, retenciones de ISR, cuotas de IMSS/INFONAVIT, horas extra y cumplimiento de la Ley Federal del Trabajo (LFT). Los módulos de nómina y reportes de ConstructCheck constituyen únicamente herramientas de apoyo operativo y no asesoría contable, fiscal ni legal.

3. LICENCIAMIENTO B2B Y FACTURACIÓN EN MÉXICO
Las licencias se otorgan por empresa (plan contratado, límite de colaboradores activos y vigencia). Toda cotización y resumen de suscripción en el portal web muestra de forma transparente el precio base en MXN más el Impuesto al Valor Agregado (IVA 16%) previo a cualquier contratación. La aplicación móvil Android no contiene pasarelas ni enlaces externos de pago.

4. SEGURIDAD Y USO ACEPTABLE
Se prohíbe intentar burlar geocercas, suplantar rostros, manipular el reloj del dispositivo o acceder a datos de otras empresas.

5. ELIMINACIÓN DE CUENTA
Cualquier usuario puede eliminar o anonimizar su cuenta de autenticación y datos asociados mediante la función "Eliminar mi cuenta y datos", sin perjuicio de las obligaciones legales de conservación patronal de la Empresa Cliente.

6. LEGISLACIÓN APLICABLE
Estos Términos se rigen por las leyes federales de los Estados Unidos Mexicanos.`;
