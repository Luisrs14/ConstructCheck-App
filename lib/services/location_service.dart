import 'package:geolocator/geolocator.dart';

class LocationSnapshot {
  final double? latitud;
  final double? longitud;
  final double? precisionMetros;
  final String? error;
  final bool isSimulated;

  const LocationSnapshot({
    this.latitud,
    this.longitud,
    this.precisionMetros,
    this.error,
    this.isSimulated = false,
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
          );
        }
      } catch (_) {}

      return LocationSnapshot(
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
