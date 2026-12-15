import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../formatting.dart';

/// "Updated 12 s ago", counting up on its own.
///
/// Has its own one-second timer so that only this small Text rebuilds every
/// second, not the whole screen (and certainly not the map).
class UpdatedAgoText extends StatefulWidget {
  const UpdatedAgoText({
    super.key,
    required this.updatedAt,
    this.prefix = '',
    this.style,
  });

  final DateTime updatedAt;

  /// Put in front of "Updated ...", e.g. "Military aircraft · ".
  final String prefix;
  final TextStyle? style;

  @override
  State<UpdatedAgoText> createState() => _UpdatedAgoTextState();
}

class _UpdatedAgoTextState extends State<UpdatedAgoText> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    // The empty setState callback just means "build again": the text is
    // computed from DateTime.now() in build.
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final age = DateTime.now().difference(widget.updatedAt);
    return Text(
      '${widget.prefix}Updated ${formatAgo(age)}',
      style: widget.style,
    );
  }
}
