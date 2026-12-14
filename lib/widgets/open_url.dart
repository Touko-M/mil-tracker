import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in the browser, or shows a SnackBar if that isn't possible
/// (e.g. no browser installed). Used for the photo credit and the map's
/// attribution links.
Future<void> openUrl(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context); // before the await
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } on Exception {
    // Handled below like `false`.
  }
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't open the link.")),
    );
  }
}
