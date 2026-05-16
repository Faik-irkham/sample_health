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
