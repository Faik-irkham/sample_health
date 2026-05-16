# Tutorial: Aplikasi Monitor Detak Jantung (Flutter + Health)

## Ringkasan

Aplikasi ini membaca data detak jantung (heart rate) dari Health Connect (Android) atau Apple Health (iOS), lalu menampilkan daftar data pada layar. Sumber data menggunakan package `health`.

## Prasyarat

- Flutter stable dengan Dart 3.11+
- Android: perangkat fisik dengan Health Connect terpasang
- iOS: perangkat fisik dengan Apple Health (HealthKit)

## 1. Buat project Flutter

```bash
flutter create sample_health
cd sample_health
```

## 2. Tambahkan dependency

Tambahkan package `health`.

```bash
flutter pub add health
```

Atau edit `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  health: ^13.3.1
```

Lalu jalankan:

```bash
flutter pub get
```

## 3. Konfigurasi Android

### 3.1. Set minSdk 26

Buka `android/app/build.gradle.kts` dan pastikan `minSdk` bernilai 26.

```kotlin
defaultConfig {
    minSdk = 26
}
```

### 3.2. Tambahkan permission dan Health Connect queries

Edit `android/app/src/main/AndroidManifest.xml` dan gabungkan bagian berikut.

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.ACTIVITY_RECOGNITION" />
    <uses-permission android:name="android.permission.health.READ_HEART_RATE" />
    <uses-permission android:name="android.permission.health.WRITE_HEART_RATE" />

    <application ...>
        <activity ...>
            <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" />
            </intent-filter>
        </activity>

        <activity-alias
            android:name="ViewPermissionUsageActivity"
            android:exported="true"
            android:targetActivity=".MainActivity"
            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
            <intent-filter>
                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE" />
                <category android:name="android.intent.category.HEALTH_PERMISSIONS" />
            </intent-filter>
        </activity-alias>
    </application>

    <queries>
        <package android:name="com.google.android.apps.healthdata" />
        <intent>
            <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" />
        </intent>
    </queries>
</manifest>
```

Catatan: pastikan Health Connect sudah terpasang di perangkat Android.

## 4. Konfigurasi iOS (opsional)

### 4.1. Tambahkan HealthKit usage description

Edit `ios/Runner/Info.plist` dan tambahkan:

```xml
<key>NSHealthShareUsageDescription</key>
<string>Aplikasi ini membaca data detak jantung Anda.</string>
<key>NSHealthUpdateUsageDescription</key>
<string>Aplikasi ini dapat menulis data detak jantung Anda.</string>
```

### 4.2. Aktifkan HealthKit capability

Buka `ios/Runner.xcworkspace` di Xcode, lalu:

- Target Runner
- Signing & Capabilities
- Tambahkan `HealthKit`

## 5. Buat HealthRepository

Buat file `lib/features/heart_rate_tracking/data/health_repository.dart`:

```dart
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
```

## 6. Buat halaman HeartRatePage

Buat file `lib/features/heart_rate_tracking/presentation/pages/heart_rate_page.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'package:sample_health/features/heart_rate_tracking/data/health_repository.dart';

class HeartRatePage extends StatefulWidget {
  const HeartRatePage({super.key});

  @override
  State<HeartRatePage> createState() => _HeartRatePageState();
}

class _HeartRatePageState extends State<HeartRatePage> {
  // 1. Panggil Repository (HealthRepository)
  final HealthRepository _repository = HealthRepository();

  // 2. Siapkan wadah untuk status dan data (sebagai pengganti State BLoC)
  bool _isLoading = false;
  String _statusMessage = "0";
  List<HealthDataPoint> _heartRateData = [];

  // Fungsi untuk mengambil data saat tombol ditekan
  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true; // Munculkan efek loading
      _statusMessage = "Meminta izin & mengambil data...";
    });

    // Langkah 1: Minta Izin
    bool hasPermission = await _repository.requestPermissions();

    if (hasPermission) {
      // Langkah 2: Tentukan rentang waktu (misal: 24 jam terakhir)
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));

      // Langkah 3: Ambil data dari Repository
      List<HealthDataPoint> data = await _repository.fetchHeartRateData(
        yesterday,
        now,
      );

      setState(() {
        _heartRateData = data;
        _isLoading = false; // Matikan efek loading

        if (data.isEmpty) {
          _statusMessage = "0";
        } else {
          _statusMessage = "Berhasil mengambil ${data.length} data!";
        }
      });
    } else {
      setState(() {
        _isLoading = false;
        _statusMessage =
            _repository.lastErrorMessage ??
            "Izin akses ditolak atau Health Connect belum tersedia.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final showStatus = _statusMessage != "0" || _heartRateData.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text("Monitor Detak Jantung")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tampilan Status / Tombol
            ElevatedButton(
              onPressed: _isLoading ? null : _fetchData,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                elevation: 3,
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isLoading
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text("Memuat data..."),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.favorite_border),
                        SizedBox(width: 10),
                        Text("Ambil Data Detak Jantung"),
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            if (showStatus)
              Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            const Divider(),

            // Tampilan List Data (Etalase)
            Expanded(
              child: _heartRateData.isEmpty
                  ? _buildEmptyState(context)
                  : ListView.builder(
                      itemCount: _heartRateData.length,
                      itemBuilder: (context, index) {
                        final dataPoint = _heartRateData[index];
                        // Ekstrak angka BPM dari raw data
                        final bpm = (dataPoint.value as NumericHealthValue)
                            .numericValue;

                        return Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.favorite,
                              color: Colors.red,
                            ),
                            title: Text("${bpm.toStringAsFixed(0)} BPM"),
                            subtitle: Text(
                              "Terekam pada: ${dataPoint.dateFrom}",
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 360),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              colorScheme.primary.withOpacity(0.12),
              colorScheme.secondary.withOpacity(0.08),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colorScheme.primary.withOpacity(0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.favorite, size: 44, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(
              "0",
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w700,
                color: colorScheme.primary,
              ),
            ),
            Text(
              "BPM",
              style: TextStyle(
                letterSpacing: 2,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "Tarik data terbaru dengan tombol di atas.",
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurface.withOpacity(0.7)),
            ),
          ],
        ),
      ),
    );
  }
}
```

## 7. Update main.dart

Edit `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:sample_health/features/heart_rate_tracking/presentation/pages/heart_rate_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Belajar Flutter Health',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const HeartRatePage(),
    );
  }
}
```

## 8. Jalankan aplikasi

```bash
flutter run
```

- Android: pastikan Health Connect terpasang, lalu berikan izin saat diminta.
- iOS: buka Apple Health, lalu izinkan akses saat dialog muncul.

## 9. Cara kerja singkat

- Tombol "Ambil Data Detak Jantung" memicu `_fetchData()`.
- Repository meminta izin, lalu menarik data 24 jam terakhir.
- Data ditampilkan sebagai list BPM dengan waktu pengukuran.

## 10. Troubleshooting

- Izin ditolak: buka Health Connect/Apple Health dan izinkan akses.
- Data kosong: pastikan ada data detak jantung di perangkat.
- Android build gagal: pastikan `minSdk` 26 dan Health Connect terpasang.
- iOS tidak bisa akses: pastikan HealthKit capability aktif dan Info.plist sudah diisi.
