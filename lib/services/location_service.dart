import 'package:geolocator/geolocator.dart';

class LocationSnapshot {
  final double? latitud;
  final double? longitud;
  final double? precisionMetros;
  final String? error;
  final bool isSimulated;
  final DateTime? updatedAt;

  const LocationSnapshot({
    this.latitud,
    this.longitud,
    this.precisionMetros,
    this.error,
    this.isSimulated = false,
    this.updatedAt,
  });

  bool get hasCoordinates => latitud != null && longitud != null;
}

class LocationService {
  Future<LocationSnapshot> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationSnapshot(
          error: 'El servicio GPS está desactivado en el dispositivo.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationSnapshot(
            error: 'Permiso de ubicación denegado.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationSnapshot(
          error:
              'Permiso de ubicación bloqueado permanentemente. Habilítalo en Ajustes.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return LocationSnapshot(
        latitud: position.latitude,
        longitud: position.longitude,
        precisionMetros: position.accuracy,
        updatedAt: DateTime.now(),
      );
    } catch (e) {
      // Fallback to last known position if current fix timed out
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return LocationSnapshot(
            latitud: last.latitude,
            longitud: last.longitude,
            precisionMetros: last.accuracy,
            updatedAt: DateTime.now(),
          );
        }
      } catch (_) {}

      return LocationSnapshot(
        error: 'Sin señal GPS disponible (${e.runtimeType}).',
      );
    }
  }

  /// Streams continuous high-accuracy GPS updates while the worker check-in
  /// view is active so distance & geofence status update live as they move.
  Stream<LocationSnapshot> watchLocation({
    int distanceFilterMeters = 2,
  }) async* {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        yield const LocationSnapshot(
          error: 'El servicio GPS está desactivado en el dispositivo.',
        );
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          yield const LocationSnapshot(
            error: 'Permiso de ubicación denegado.',
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        yield const LocationSnapshot(
          error:
              'Permiso de ubicación bloqueado permanentemente. Habilítalo en Ajustes.',
        );
        return;
      }

      final stream = Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: distanceFilterMeters,
        ),
      );

      await for (final pos in stream) {
        yield LocationSnapshot(
          latitud: pos.latitude,
          longitud: pos.longitude,
          precisionMetros: pos.accuracy,
          updatedAt: DateTime.now(),
        );
      }
    } catch (e) {
      yield LocationSnapshot(
        error: 'Sin señal GPS disponible (${e.runtimeType}).',
      );
    }
  }

  double calculateDistanceMeters({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }
}
