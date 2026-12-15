import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/asistencia_model.dart';
import '../models/empleado_model.dart';
import '../models/obra_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _obrasRef =>
      _db.collection('obras');
  CollectionReference<Map<String, dynamic>> get _empleadosRef =>
      _db.collection('empleados');
  CollectionReference<Map<String, dynamic>> get _asistenciasRef =>
      _db.collection('asistencias');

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

  Future<AsistenciaModel> createAsistencia(AsistenciaModel asistencia) async {
    final docRef = asistencia.id.isEmpty
        ? _asistenciasRef.doc()
        : _asistenciasRef.doc(asistencia.id);
    final toSave = asistencia.copyWith(id: docRef.id);
    // Persist 'SINCRONIZADO' as the server value; while queued offline,
    // Firestore metadata.hasPendingWrites == true automatically marks it PENDIENTE_SYNC.
    final payload = toSave.copyWith(estadoSync: 'SINCRONIZADO').toFirestoreMap();
    await _offlineSafeWrite(docRef.set(payload));
    return toSave;
  }

  /// Forces Firestore network reconnection, flushes local offline queue,
  /// and fetches fresh server snapshots.
  Future<({List<ObraModel> obras, List<EmpleadoModel> empleados, List<AsistenciaModel> asistencias})>
      forceSyncWithServer({required bool isAdmin}) async {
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

    return (obras: obras, empleados: empleados, asistencias: asistencias);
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
}
