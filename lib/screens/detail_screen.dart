import 'package:material_ui/material_ui.dart';

import '../models/aircraft.dart';

/// Stub – filled in in the next step.
class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.aircraft});

  final Aircraft aircraft;

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(aircraft.displayName)));
  }
}
