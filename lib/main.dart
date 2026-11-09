import 'package:flutter/material.dart';
import 'auth_pages.dart';
import 'theme.dart';

void main() => runApp(const NestFinderApp());

class NestFinderApp extends StatelessWidget {
  const NestFinderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'NestFinder',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const LoginPage(),
      );
}
