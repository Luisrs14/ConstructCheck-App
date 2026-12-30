import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/activo_model.dart';
import '../models/alerta_admin_model.dart';
import '../models/asistencia_model.dart';
import '../models/avance_obra_model.dart';
import '../models/aviso_cambio_model.dart';
import '../models/catalogos_operacion_model.dart';
import '../models/company_license_model.dart';
import '../models/config_notificaciones_model.dart';
import '../models/empleado_model.dart';
import '../models/eventualidad_nota_model.dart';
import '../models/gasto_ticket_model.dart';
import '../models/mensaje_obra_model.dart';
import '../models/obra_model.dart';
import '../models/solicitud_cambio_model.dart';
import '../models/solicitud_tiempo_extra_model.dart';
import '../utils/security_sanitizer.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _obrasRef =>
      _db.collection('obras');
  CollectionReference<Map<String, dynamic>> get _empleadosRef =>
      _db.collection('empleados');
  CollectionReference<Map<String, dynamic>> get _asistenciasRef =>
      _db.collection('asistencias');
  CollectionReference<Map<String, dynamic>> get _activosRef =>
      _db.collection('activos');
  CollectionReference<Map<String, dynamic>> get _gastosRef =>
      _db.collection('gastos_tickets');
  CollectionReference<Map<String, dynamic>> get _avancesRef =>
      _db.collection('avances_obra');
  CollectionReference<Map<String, dynamic>> get _mensajesObraRef =>
      _db.collection('mensajes_obra');
  CollectionReference<Map<String, dynamic>> get _avisosCambioRef =>
      _db.collection('avisos_cambio');
  CollectionReference<Map<String, dynamic>> get _solicitudesRef =>
      _db.collection('solicitudes_cambio');
  CollectionReference<Map<String, dynamic>> get _catalogosRef =>
      _db.collection('catalogos');
  CollectionReference<Map<String, dynamic>> get _alertasRef =>
      _db.collection('alertas_admin');
  CollectionReference<Map<String, dynamic>> get _configNotifRef =>
      _db.collection('config_notificaciones');
  CollectionReference<Map<String, dynamic>> get _eventualidadesNotasRef =>
      _db.collection('eventualidades_notas');
  CollectionReference<Map<String, dynamic>> get _solicitudesTiempoExtraRef =>
      _db.collection('solicitudes_tiempo_extra');
  CollectionReference<Map<String, dynamic>> get _companiesRef =>
      _db.collection('companies');
  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _legalConsentsRef =>
      _db.collection('legal_consents');

  /// Writes immediately to Firestore local cache and resolves promptly even if offline.
  Future<void> _offlineSafeWrite(Future<void> writeFuture) async {
    try {
      await writeFuture.timeout(const Duration(milliseconds: 1200));
    } on TimeoutException {
      // Expected when offline: Firestore has already queued the write locally.
    }
  }

  /// Ensures `obra_01` and 4 initial test workers exist if collections are empty.
  Future<void> seedInitialDataIfNeeded() async {
    try {
      // Ensure default obra_01 exists if `obras` is completely empty.
      final obrasSnap = await _obrasRef
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 5));
      if (obrasSnap.docs.isEmpty) {
        await _offlineSafeWrite(
          _obrasRef.doc(ObraModel.defaultObra.id).set(
                ObraModel.defaultObra.toMap(),
              ),
        );
      }

      // Check if `empleados` collection is empty; if so, seed 4 workers for obra_01.
      final empleadosSnap = await _empleadosRef
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 5));
      if (empleadosSnap.docs.isEmpty) {
        final now = DateTime.now();
        final seedWorkers = [
          EmpleadoModel(
            id: 'emp_01',
            nombre: 'Carlos Mendoza Ruiz',
            puesto: 'Oficial Albañil',
            cuadrilla: 'Cuadrilla A - Obra Negra',
            obraId: 'obra_01',
            fechaAlta: now,
          ),
          EmpleadoModel(
            id: 'emp_02',
            nombre: 'Jorge Luis Ramírez',
            puesto: 'Fierrero',
            cuadrilla: 'Cuadrilla B - Estructura',
            obraId: 'obra_01',
            fechaAlta: now,
          ),
          EmpleadoModel(
            id: 'emp_03',
            nombre: 'Miguel Ángel Torres',
            puesto: 'Operador Maquinaria',
            cuadrilla: 'Cuadrilla C - Maquinaria',
            obraId: 'obra_01',
            fechaAlta: now,
          ),
          EmpleadoModel(
            id: 'emp_04',
            nombre: 'Héctor Iván Gómez',
            puesto: 'Ayudante General',
            cuadrilla: 'Cuadrilla A - Obra Negra',
            obraId: 'obra_01',
            fechaAlta: now,
          ),
        ];

        final batch = _db.batch();
        for (final worker in seedWorkers) {
          batch.set(_empleadosRef.doc(worker.id), worker.toMap());
        }
        await _offlineSafeWrite(batch.commit());
      }
    } catch (_) {
      // If offline on very first run or permissions restricted, local fallback handles UI.
    }
  }

  // -------------------- OBRAS --------------------

  Stream<List<ObraModel>> watchObras() {
    return _obrasRef.snapshots(includeMetadataChanges: true).map((snapshot) {
      return snapshot.docs
          .map((doc) => ObraModel.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  Future<void> saveObra(ObraModel obra) async {
    final docRef = obra.id.isEmpty ? _obrasRef.doc() : _obrasRef.doc(obra.id);
    await _offlineSafeWrite(
      docRef.set(obra.toMap(), SetOptions(merge: true)),
    );
  }

  Future<void> updateObra(ObraModel obra) async {
    await _offlineSafeWrite(
      _obrasRef.doc(obra.id).set(obra.toMap(), SetOptions(merge: true)),
    );
  }

  // -------------------- EMPLEADOS --------------------

  Stream<List<EmpleadoModel>> watchEmpleados() {
    return _empleadosRef.snapshots(includeMetadataChanges: true).map((snapshot) {
      final list = snapshot.docs
          .map((doc) => EmpleadoModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => a.nombre.compareTo(b.nombre));
      return list;
    });
  }

  Future<EmpleadoModel> createEmpleado(EmpleadoModel empleado) async {
    final docRef =
        empleado.id.isEmpty ? _empleadosRef.doc() : _empleadosRef.doc(empleado.id);
    final created = empleado.copyWith(id: docRef.id, fechaAlta: DateTime.now());
    await _offlineSafeWrite(docRef.set(created.toMap()));
    return created;
  }

  Future<void> updateEmpleado(EmpleadoModel empleado) async {
    await _offlineSafeWrite(
      _empleadosRef.doc(empleado.id).set(empleado.toMap(), SetOptions(merge: true)),
    );
  }

  Future<void> deleteEmpleado(String empleadoId) async {
    await _offlineSafeWrite(_empleadosRef.doc(empleadoId).delete());
  }

  // -------------------- ASISTENCIAS --------------------

  Stream<List<AsistenciaModel>> watchAsistencias() {
    return _asistenciasRef
        .orderBy('timestamp', descending: true)
        .limit(300)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      return snapshot.docs.map(AsistenciaModel.fromFirestore).toList();
    });
  }

  Future<AsistenciaModel> createAsistencia(
    AsistenciaModel asistencia, {
    bool useServerTimestamp = true,
  }) async {
    final deterministicId = asistencia.id.isNotEmpty
        ? asistencia.id
        : (asistencia.idempotencyKey != null &&
                asistencia.idempotencyKey!.isNotEmpty)
            ? asistencia.idempotencyKey!
            : SecuritySanitizer.buildAttendanceIdempotencyId(
                companyId: asistencia.companyId,
                empleadoId: asistencia.empleadoId,
                tipo: asistencia.tipo,
                utcTime: asistencia.timestamp.toUtc(),
                esTiempoExtra: asistencia.esTiempoExtra,
              );
    final docRef = _asistenciasRef.doc(deterministicId);
    final toSave = asistencia.copyWith(
      id: docRef.id,
      idempotencyKey: asistencia.idempotencyKey ?? deterministicId,
    );
    // Persist 'SINCRONIZADO' as the server value; while queued offline,
    // Firestore metadata.hasPendingWrites == true automatically marks it PENDIENTE_SYNC.
    final payload = toSave
        .copyWith(estadoSync: 'SINCRONIZADO')
        .toFirestoreMap(useServerTimestamp: useServerTimestamp);
    await _offlineSafeWrite(docRef.set(payload));
    return toSave;
  }

  /// Flushes any locally queued Firestore writes before switching Firebase Auth
  /// accounts so mutations are never stranded in a previous UID's SQLite queue.
  Future<void> flushPendingWrites() async {
    try {
      await _db.enableNetwork().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      await _db.waitForPendingWrites().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Best-effort flush; do not block logout indefinitely if device is offline.
    }
  }

  /// Forces Firestore network reconnection, flushes local offline queue,
  /// and fetches fresh server snapshots.
  Future<
      ({
        List<ObraModel> obras,
        List<EmpleadoModel> empleados,
        List<AsistenciaModel> asistencias,
        List<SolicitudCambioModel> solicitudesCambio,
        List<SolicitudTiempoExtraModel> solicitudesTiempoExtra,
        List<GastoTicketModel> gastosTickets,
      })> forceSyncWithServer({required bool isAdmin}) async {
    await _db.enableNetwork();
    await _db.waitForPendingWrites().timeout(const Duration(seconds: 12));

    const serverOnly = GetOptions(source: Source.server);
    final obrasSnap =
        await _obrasRef.get(serverOnly).timeout(const Duration(seconds: 10));
    final empleadosSnap = await _empleadosRef
        .get(serverOnly)
        .timeout(const Duration(seconds: 10));
    final asistenciasSnap = await _asistenciasRef
        .orderBy('timestamp', descending: true)
        .limit(300)
        .get(serverOnly)
        .timeout(const Duration(seconds: 10));
    final solicitudesSnap = await _solicitudesRef
        .get(serverOnly)
        .timeout(const Duration(seconds: 10));
    final tiempoExtraSnap = await _solicitudesTiempoExtraRef
        .get(serverOnly)
        .timeout(const Duration(seconds: 10));
    final gastosSnap = await _gastosRef
        .get(serverOnly)
        .timeout(const Duration(seconds: 10));

    // If Admin runs manual sync, also clean up any legacy docs whose text field
    // still reads 'PENDIENTE_SYNC' even though they are already on the server.
    if (isAdmin) {
      final batch = _db.batch();
      int legacyFixes = 0;
      for (final doc in asistenciasSnap.docs) {
        if (doc.data()['estadoSync'] == 'PENDIENTE_SYNC') {
          batch.update(doc.reference, {'estadoSync': 'SINCRONIZADO'});
          legacyFixes++;
        }
      }
      if (legacyFixes > 0) {
        await batch.commit().timeout(const Duration(seconds: 8));
      }
    }

    final obras = obrasSnap.docs
        .map((doc) => ObraModel.fromMap(doc.id, doc.data()))
        .toList();
    final empleados = empleadosSnap.docs
        .map((doc) => EmpleadoModel.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
    final asistencias =
        asistenciasSnap.docs.map(AsistenciaModel.fromFirestore).toList();
    final solicitudesCambio = solicitudesSnap.docs
        .map((doc) => SolicitudCambioModel.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => b.fechaSolicitud.compareTo(a.fechaSolicitud));
    final solicitudesTiempoExtra = tiempoExtraSnap.docs
        .map((doc) => SolicitudTiempoExtraModel.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => b.creadoEn.compareTo(a.creadoEn));
    final gastosTickets = gastosSnap.docs
        .map((doc) => GastoTicketModel.fromMap(doc.id, doc.data()))
        .toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));

    return (
      obras: obras,
      empleados: empleados,
      asistencias: asistencias,
      solicitudesCambio: solicitudesCambio,
      solicitudesTiempoExtra: solicitudesTiempoExtra,
      gastosTickets: gastosTickets,
    );
  }

  Future<void> updateAsistenciaAudited({
    required AsistenciaModel original,
    required String newTipo,
    required DateTime newTimestamp,
    required String editadoPor,
    required String motivoAuditoria,
  }) async {
    final updated = original.copyWith(
      tipo: newTipo,
      timestamp: newTimestamp,
      editadoPor: editadoPor,
      motivoAuditoria: motivoAuditoria.trim(),
      fechaEdicion: DateTime.now(),
    );
    await _offlineSafeWrite(
      _asistenciasRef.doc(original.id).set(
            updated.toFirestoreMap(),
            SetOptions(merge: true),
          ),
    );
  }

  Future<void> resolverAuditoriaExcepcion({
    required AsistenciaModel original,
    required String estadoAuditoria, // "APROBADO" o "RECHAZADO"
    required String editadoPor,
    required String motivoAuditoria,
  }) async {
    final updated = original.copyWith(
      estadoAuditoria: estadoAuditoria,
      editadoPor: editadoPor,
      motivoAuditoria: motivoAuditoria.trim(),
      fechaEdicion: DateTime.now(),
    );
    await _offlineSafeWrite(
      _asistenciasRef.doc(original.id).set(
            updated.toFirestoreMap(),
            SetOptions(merge: true),
          ),
    );
  }

  Future<void> deleteAsistencia(String asistenciaId) async {
    await _offlineSafeWrite(_asistenciasRef.doc(asistenciaId).delete());
  }

  // -------------------- ACTIVOS (FLEET & MACHINERY) --------------------

  Stream<List<ActivoModel>> watchActivos() {
    return _activosRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ActivoModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => a.nombre.compareTo(b.nombre));
      return list;
    });
  }

  Future<ActivoModel> saveActivo(ActivoModel activo) async {
    final docRef =
        activo.id.isEmpty ? _activosRef.doc() : _activosRef.doc(activo.id);
    final toSave = activo.copyWith(id: docRef.id, actualizadoEn: DateTime.now());
    await _offlineSafeWrite(docRef.set(toSave.toMap(), SetOptions(merge: true)));
    return toSave;
  }

  Future<void> deleteActivo(String activoId) async {
    await _offlineSafeWrite(_activosRef.doc(activoId).delete());
  }

  // -------------------- GASTOS Y TICKETS DE COMPRA --------------------

  Stream<List<GastoTicketModel>> watchGastosTickets() {
    return _gastosRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => GastoTicketModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.fecha.compareTo(a.fecha));
      return list;
    });
  }

  Future<GastoTicketModel> createGastoTicket(GastoTicketModel ticket) async {
    final docRef =
        ticket.id.isEmpty ? _gastosRef.doc() : _gastosRef.doc(ticket.id);
    final toSave = ticket.copyWith(id: docRef.id);
    await _offlineSafeWrite(docRef.set(toSave.toMap()));
    return toSave;
  }

  Future<void> updateGastoEstado({
    required String ticketId,
    required String estado,
    String? notaAdmin,
  }) async {
    await _offlineSafeWrite(
      _gastosRef.doc(ticketId).set(
        {
          'estado': estado,
          'notaAdmin': ?notaAdmin,
        },
        SetOptions(merge: true),
      ),
    );
  }

  Future<void> deleteGastoTicket(String ticketId) async {
    await _offlineSafeWrite(_gastosRef.doc(ticketId).delete());
  }

  // -------------------- AVANCES DE OBRA Y PLANEACIÓN --------------------

  Stream<List<AvanceObraModel>> watchAvancesObra() {
    return _avancesRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AvanceObraModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.fecha.compareTo(a.fecha));
      return list;
    });
  }

  Future<AvanceObraModel> createAvanceObra(AvanceObraModel avance) async {
    final docRef =
        avance.id.isEmpty ? _avancesRef.doc() : _avancesRef.doc(avance.id);
    final auto = avance.subtareas.isNotEmpty
        ? AvanceObraModel.computeAutoProgress(avance.subtareas)
        : null;
    final saved = AvanceObraModel(
      id: docRef.id,
      obraId: avance.obraId,
      titulo: avance.titulo,
      fasePlaneacion: avance.fasePlaneacion,
      periodo: avance.periodo,
      porcentajeReal: auto?.porcentaje ?? avance.porcentajeReal,
      porcentajePlaneado: avance.porcentajePlaneado,
      descripcion: avance.descripcion,
      reportadoPor: avance.reportadoPor,
      fotoBase64: avance.fotoBase64,
      estado: auto?.estado ?? avance.estado,
      fecha: avance.fecha,
      fechaLimite: avance.fechaLimite,
      subtareas: avance.subtareas,
    );
    await _offlineSafeWrite(docRef.set(saved.toMap()));
    return saved;
  }

  Future<void> updateAvanceObraProgress({
    required String avanceId,
    required String estado,
    required double porcentajeReal,
    String? descripcion,
    String? fotoBase64,
    List<SubtareaAvanceModel>? subtareas,
  }) async {
    final payload = <String, dynamic>{
      'estado': estado,
      'porcentajeReal': porcentajeReal,
      'descripcion': ?descripcion,
      'fotoBase64': ?fotoBase64,
      if (subtareas != null)
        'subtareas': subtareas.map((s) => s.toMap()).toList(),
    };
    await _offlineSafeWrite(
      _avancesRef.doc(avanceId).set(payload, SetOptions(merge: true)),
    );
  }

  Future<void> deleteAvanceObra(String avanceId) async {
    await _offlineSafeWrite(_avancesRef.doc(avanceId).delete());
  }

  // -------------------- CHAT DE OBRA (ADMIN <-> SUPERVISOR) --------------------

  Stream<List<MensajeObraModel>> watchMensajesObra() {
    return _mensajesObraRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => MensajeObraModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => a.fecha.compareTo(b.fecha));
      return list;
    });
  }

  Future<MensajeObraModel> createMensajeObra(MensajeObraModel mensaje) async {
    final docRef = _mensajesObraRef.doc();
    final saved = MensajeObraModel(
      id: docRef.id,
      obraId: mensaje.obraId,
      autorRol: mensaje.autorRol,
      autorNombre: mensaje.autorNombre,
      texto: mensaje.texto,
      fotoBase64: mensaje.fotoBase64,
      fecha: mensaje.fecha,
    );
    await _offlineSafeWrite(docRef.set(saved.toMap()));
    return saved;
  }

  // -------------------- AVISOS OBLIGATORIOS DE CAMBIO --------------------

  Stream<List<AvisoCambioModel>> watchAvisosCambio() {
    return _avisosCambioRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AvisoCambioModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.fecha.compareTo(a.fecha));
      return list;
    });
  }

  Future<AvisoCambioModel> createAvisoCambio(AvisoCambioModel aviso) async {
    final docRef = _avisosCambioRef.doc();
    final saved = AvisoCambioModel(
      id: docRef.id,
      tipo: aviso.tipo,
      obraId: aviso.obraId,
      obraNombre: aviso.obraNombre,
      empleadoId: aviso.empleadoId,
      empleadoNombre: aviso.empleadoNombre,
      titulo: aviso.titulo,
      detalles: aviso.detalles,
      creadoPor: aviso.creadoPor,
      fecha: aviso.fecha,
      requiereSupervisor: aviso.requiereSupervisor,
      requiereTrabajador: aviso.requiereTrabajador,
      leidoPorSupervisor: aviso.leidoPorSupervisor,
      fechaLecturaSupervisor: aviso.fechaLecturaSupervisor,
      leidoPorTrabajador: aviso.leidoPorTrabajador,
      fechaLecturaTrabajador: aviso.fechaLecturaTrabajador,
    );
    await _offlineSafeWrite(
      docRef.set({
        ...saved.toMap(),
        'companyId': SecuritySanitizer.defaultCompanyId,
      }),
    );
    return saved;
  }

  Future<void> marcarAvisoLeidoSupervisor(String avisoId) async {
    await _offlineSafeWrite(
      _avisosCambioRef.doc(avisoId).update({
        'leidoPorSupervisor': true,
        'fechaLecturaSupervisor': DateTime.now().toIso8601String(),
      }),
    );
  }

  Future<void> marcarAvisoLeidoTrabajador(String avisoId) async {
    await _offlineSafeWrite(
      _avisosCambioRef.doc(avisoId).update({
        'leidoPorTrabajador': true,
        'fechaLecturaTrabajador': DateTime.now().toIso8601String(),
      }),
    );
  }

  // -------------------- SOLICITUDES DE CAMBIO (SUPERVISOR -> ADMIN) --------------------

  Stream<List<SolicitudCambioModel>> watchSolicitudesCambio() {
    return _solicitudesRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => SolicitudCambioModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.fechaSolicitud.compareTo(a.fechaSolicitud));
      return list;
    });
  }

  Future<SolicitudCambioModel> createSolicitudCambio(
    SolicitudCambioModel solicitud,
  ) async {
    final docRef = solicitud.id.isEmpty
        ? _solicitudesRef.doc()
        : _solicitudesRef.doc(solicitud.id);
    final toSave = solicitud.copyWith(
      id: docRef.id,
      estado: SolicitudCambioModel.estadoPendiente,
      fechaSolicitud: DateTime.now(),
    );
    try {
      await _db.enableNetwork().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await docRef
        .set(toSave.toFirestoreMap())
        .timeout(const Duration(seconds: 12));
    return toSave;
  }

  /// Resolves a Supervisor change request.
  /// When [aprobar] is true, applies `datosPropuestos` to `obras` or `empleados`
  /// in the same batch as marking the request APROBADA.
  /// When [aprobar] is false, leaves `obras` and `empleados` untouched.
  Future<void> resolverSolicitudCambio({
    required SolicitudCambioModel solicitud,
    required bool aprobar,
    required String resueltoPor,
    String? notaAdmin,
  }) async {
    final batch = _db.batch();
    final now = DateTime.now();

    if (aprobar) {
      final proposed = Map<String, dynamic>.from(solicitud.datosPropuestos);
      switch (solicitud.tipo) {
        case SolicitudCambioModel.tipoObraConfig:
          final obraId =
              solicitud.targetId.isNotEmpty ? solicitud.targetId : solicitud.obraId;
          batch.set(
            _obrasRef.doc(obraId),
            proposed,
            SetOptions(merge: true),
          );
        case SolicitudCambioModel.tipoEmpleadoCrear:
          final newEmpRef = _empleadosRef.doc();
          proposed['activo'] ??= true;
          proposed['fechaAlta'] = Timestamp.fromDate(now);
          batch.set(newEmpRef, proposed);
        case SolicitudCambioModel.tipoEmpleadoEditar:
        case SolicitudCambioModel.tipoEmpleadoBiometria:
          if (solicitud.targetId.isNotEmpty) {
            batch.set(
              _empleadosRef.doc(solicitud.targetId),
              proposed,
              SetOptions(merge: true),
            );
          }
      }
    }

    batch.set(
      _solicitudesRef.doc(solicitud.id),
      {
        'estado': aprobar
            ? SolicitudCambioModel.estadoAprobada
            : SolicitudCambioModel.estadoRechazada,
        'resueltoPor': resueltoPor,
        if (notaAdmin != null && notaAdmin.trim().isNotEmpty)
          'notaAdmin': notaAdmin.trim(),
        'fechaResolucion': Timestamp.fromDate(now),
      },
      SetOptions(merge: true),
    );

    await _offlineSafeWrite(batch.commit());
  }

  // -------------------- CATÁLOGOS MAESTROS (TURNOS, PUESTOS, CUADRILLAS) --------------------

  Stream<CatalogosOperacionModel> watchCatalogosOperacion() {
    return _catalogosRef.doc('operacion').snapshots().map((snap) {
      if (!snap.exists) return CatalogosOperacionModel.defaults;
      return CatalogosOperacionModel.fromMap(snap.data());
    });
  }

  Future<void> saveCatalogosOperacion(
    CatalogosOperacionModel catalogos, {
    String? actualizadoPor,
  }) async {
    await _offlineSafeWrite(
      _catalogosRef
          .doc('operacion')
          .set(catalogos.toMap(actualizadoPor: actualizadoPor)),
    );
  }

  Future<void> deleteObra(String obraId) async {
    await _offlineSafeWrite(_obrasRef.doc(obraId).delete());
  }

  // -------------------- ALERTAS ADMIN (ANOMALÍAS DE COMBUSTIBLE / ACTIVOS) --------------------

  Stream<List<AlertaAdminModel>> watchAlertasAdmin() {
    return _alertasRef.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AlertaAdminModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.fecha.compareTo(a.fecha));
      return list;
    });
  }

  Future<AlertaAdminModel> createAlertaAdmin(AlertaAdminModel alerta) async {
    final docRef =
        alerta.id.isEmpty ? _alertasRef.doc() : _alertasRef.doc(alerta.id);
    final saved = alerta.copyWith(id: docRef.id);
    await _offlineSafeWrite(docRef.set(saved.toMap()));
    return saved;
  }

  Future<void> marcarAlertaLeida(
    String alertaId, {
    required String resueltaPor,
  }) async {
    await _offlineSafeWrite(
      _alertasRef.doc(alertaId).set(
        {
          'leida': true,
          'resueltaPor': resueltaPor,
          'fechaResolucion': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      ),
    );
  }

  // -------------------- VINCULACIÓN 1:1 DE DISPOSITIVO PERSONAL --------------------

  /// One-time self-binding allowed by Firestore Security Rules ONLY when the worker
  /// has no previously linked device.
  Future<void> bindDeviceToEmpleado({
    required String empleadoId,
    required String deviceId,
    required String deviceLabel,
  }) async {
    await _empleadosRef.doc(empleadoId).update({
      'dispositivoVinculadoId': deviceId,
      'dispositivoVinculadoNombre': deviceLabel,
      'dispositivoVinculadoFecha': DateTime.now().toIso8601String(),
    });
  }

  /// Admin-only unbinding so a worker can switch phones safely.
  Future<void> unbindDeviceFromEmpleado(String empleadoId) async {
    await _offlineSafeWrite(
      _empleadosRef.doc(empleadoId).set(
        {
          'dispositivoVinculadoId': null,
          'dispositivoVinculadoNombre': null,
          'dispositivoVinculadoFecha': null,
        },
        SetOptions(merge: true),
      ),
    );
  }

  // -------------------- CONFIGURACIÓN DE NOTIFICACIONES ADMIN --------------------

  Stream<ConfigNotificacionesModel> watchConfigNotificaciones() {
    return _configNotifRef.doc('admin').snapshots().map((snap) {
      if (!snap.exists) return ConfigNotificacionesModel.defaults;
      return ConfigNotificacionesModel.fromMap(snap.data());
    });
  }

  Future<void> saveConfigNotificaciones(
    ConfigNotificacionesModel config, {
    String? actualizadoPor,
  }) async {
    await _offlineSafeWrite(
      _configNotifRef
          .doc('admin')
          .set(config.toMap(actualizadoPor: actualizadoPor)),
    );
  }

  // -------------------- EVENTUALIDADES NOTAS (SUPERVISOR <-> ADMIN) --------------------

  Stream<List<EventualidadNotaModel>> watchEventualidadesNotas() {
    return _eventualidadesNotasRef.snapshots().map((snap) {
      return snap.docs
          .map((d) => EventualidadNotaModel.fromMap(d.id, d.data()))
          .toList();
    });
  }

  Future<void> saveEventualidadNota(
    EventualidadNotaModel nota, {
    bool forSupervisorOnly = false,
  }) async {
    await _offlineSafeWrite(
      _eventualidadesNotasRef
          .doc(nota.eventualidadId)
          .set(nota.toMap(forSupervisorOnly: forSupervisorOnly), SetOptions(merge: true)),
    );
  }

  // -------------------- TIEMPO EXTRA (DETECCIÓN + SUPERVISOR -> ADMIN) --------------------

  Stream<List<SolicitudTiempoExtraModel>> watchSolicitudesTiempoExtra() {
    return _solicitudesTiempoExtraRef.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => SolicitudTiempoExtraModel.fromMap(d.id, d.data()))
          .toList();
      list.sort((a, b) => b.creadoEn.compareTo(a.creadoEn));
      return list;
    });
  }

  Future<SolicitudTiempoExtraModel> crearSolicitudTiempoExtra(
    SolicitudTiempoExtraModel sol,
  ) async {
    final docRef = sol.id.isEmpty
        ? _solicitudesTiempoExtraRef.doc()
        : _solicitudesTiempoExtraRef.doc(sol.id);
    await _offlineSafeWrite(docRef.set(sol.toMap()));
    return SolicitudTiempoExtraModel.fromMap(docRef.id, sol.toMap());
  }

  Future<void> revisarTiempoExtraSupervisor({
    required String solicitudId,
    required String comentarioSupervisor,
    required String revisadoPorSupervisor,
  }) async {
    await _offlineSafeWrite(
      _solicitudesTiempoExtraRef.doc(solicitudId).update({
        'estado': 'PENDIENTE_ADMIN',
        'comentarioSupervisor': comentarioSupervisor.trim(),
        'revisadoPorSupervisor': revisadoPorSupervisor,
        'actualizadoEn': Timestamp.now(),
      }),
    );
  }

  Future<void> resolverTiempoExtraAdmin({
    required String solicitudId,
    bool? aprobar,
    String? nuevoEstado,
    required String resueltoPorAdmin,
    String? comentarioAdmin,
    String? destinatarioComentarioAdmin,
  }) async {
    final estadoFinal =
        nuevoEstado ?? ((aprobar ?? true) ? 'APROBADO' : 'RECHAZADO');
    await _offlineSafeWrite(
      _solicitudesTiempoExtraRef.doc(solicitudId).update({
        'estado': estadoFinal,
        'resueltoPorAdmin': resueltoPorAdmin,
        if (comentarioAdmin != null && comentarioAdmin.trim().isNotEmpty)
          'comentarioAdmin': comentarioAdmin.trim(),
        if (destinatarioComentarioAdmin != null &&
            (destinatarioComentarioAdmin == 'SUPERVISOR' ||
                destinatarioComentarioAdmin == 'TRABAJADOR'))
          'destinatarioComentarioAdmin': destinatarioComentarioAdmin,
        'actualizadoEn': Timestamp.now(),
      }),
    );
  }

  // -------------------- LICENCIAMIENTO B2B Y CUMPLIMIENTO LFPDPPP --------------------

  Stream<CompanyLicenseModel> watchCompanyLicense(String companyId) {
    final safeId =
        companyId.trim().isEmpty ? SecuritySanitizer.defaultCompanyId : companyId.trim();
    return _companiesRef.doc(safeId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) {
        return CompanyLicenseModel.defaultActive(companyId: safeId);
      }
      return CompanyLicenseModel.fromMap(snap.id, snap.data()!);
    });
  }

  Future<void> saveLegalConsent({
    required String uid,
    required String companyId,
    required String userRole,
    required String privacyPolicyVersion,
    required String termsVersion,
    String? empleadoId,
    String platform = 'android',
  }) async {
    await _offlineSafeWrite(
      _legalConsentsRef.add({
        'uid': uid,
        'companyId': companyId,
        if (empleadoId != null && empleadoId.trim().isNotEmpty)
          'empleadoId': empleadoId.trim(),
        'userRole': userRole,
        'privacyPolicyVersion': privacyPolicyVersion,
        'termsVersion': termsVersion,
        'privacyAccepted': true,
        'biometricConsentAccepted': true,
        'acceptedAt': FieldValue.serverTimestamp(),
        'timezoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        'platform': platform,
      }),
    );
  }

  /// Anonymizes the user's profile doc and removes their personal legal_consents
  /// logs prior to Firebase Auth deletion (Google Play Store compliance).
  Future<void> deleteOrAnonymizeUserData(String uid) async {
    try {
      await _usersRef.doc(uid).set(
        {
          'displayName': 'Usuario eliminado',
          'anonymized': true,
          'active': false,
          'deletedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      ).timeout(const Duration(seconds: 6));
    } catch (_) {
      // User doc may not exist for anonymous/legacy accounts
    }
    try {
      final consents = await _legalConsentsRef
          .where('uid', isEqualTo: uid)
          .get()
          .timeout(const Duration(seconds: 6));
      for (final d in consents.docs) {
        await d.reference.delete();
      }
    } catch (_) {}
  }
}
