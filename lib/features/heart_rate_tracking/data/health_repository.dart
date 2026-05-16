import 'dart:io';

import 'package:health/health.dart';

class HealthRepository {
  // Inisialisasi package Health
  final Health _health = Health();

  // Simpan pesan error terakhir agar UI bisa menampilkan penyebabnya
  String? lastErrorMessage;

  // Contoh Menggunakan Heart Rate, definisikan tipe datanya secara Spesifik
  final List<HealthDataType> _types = [HealthDataType.HEART_RATE];

  // Definisikan juga hak akses (READ untuk baca, WRITE untuk menyimpan)
  final List<HealthDataAccess> _permissions = [HealthDataAccess.READ];

  // 1. Meminta Izin ke pengguna (Membuka dialog Health Connect / Apple Health)
  Future<bool> requestPermissions() async {
    try {
      lastErrorMessage = null;
      await _health.configure();

      if (Platform.isAndroid) {
        final status = await _health.getHealthConnectSdkStatus();
        if (status != HealthConnectSdkStatus.sdkAvailable) {
          lastErrorMessage =
              "Health Connect belum tersedia. Silakan install/aktifkan dulu.";
          await _health.installHealthConnect();
          return false;
        }
      }

      // Minta izin medis via Health Connect / Apple Health
      final hasPermissions =
          await _health.hasPermissions(_types, permissions: _permissions) ??
          false;

      if (!hasPermissions) {
        final isAuthorized = await _health.requestAuthorization(
          _types,
          permissions: _permissions,
        );

        if (!isAuthorized) {
          lastErrorMessage = "Izin akses kesehatan ditolak.";
        }

        return isAuthorized;
      }

      return true;
    } catch (e) {
      lastErrorMessage = "Gagal meminta izin akses kesehatan: $e";
      print("Gagal meminta izin akses kesehatan: $e");
      return false;
    }
  }

  // 2. Membaca data Detal Jantung (contoh: dalam rentang waktu tertentu)
  Future<List<HealthDataPoint>> fetchHeartRateData(
    DateTime startTime,
    DateTime endTime,
  ) async {
    try {
      final data = await _health.getHealthDataFromTypes(
        types: _types,
        startTime: startTime,
        endTime: endTime,
      );
      return _health.removeDuplicates(data);
    } catch (e) {
      print('Gagal mengambil data detak jantung; $e');
      return [];
    }
  }

  // 3. Menulis/Menyimpan Data Detak Jantung ke sistem OS
  Future<bool> writeHeartRate(double bpmValue) async {
    try {
      final now = DateTime.now();
      bool success = await _health.writeHealthData(
        value: bpmValue,
        type: HealthDataType.HEART_RATE,
        startTime: now,
        endTime: now,
      );
      return success;
    } catch (e) {
      print('Gagal menyimpan data detak jantung: $e');
      return false;
    }
  }
}
