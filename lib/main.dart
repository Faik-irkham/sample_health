import 'package:flutter/material.dart';
// Import class HeartRatePage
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
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
      home: HeartRatePage(),
    );
  }
}
