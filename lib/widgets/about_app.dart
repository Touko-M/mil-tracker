import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'open_url.dart';

/// Opens Flutter's standard about dialog: what the app shows, where the
/// data comes from and, through the built-in button, the package licenses.
Future<void> showAboutApp(BuildContext context) async {
  // The version comes from the installed app (set in pubspec.yaml), so it
  // can't get out of step with the real one.
  final info = await PackageInfo.fromPlatform();
  if (!context.mounted) return; // the screen may be gone after the await

  showAboutDialog(
    context: context,
    applicationName: 'Mil Tracker',
    applicationVersion: 'Version ${info.version} (${info.buildNumber})',
    applicationIcon: const _AppIcon(),
    applicationLegalese: 'Student project, TAMK 2026',
    children: const [
      SizedBox(height: 16),
      Text(
        'Shows military aircraft around the world on a map, almost live. '
        'Tap an aircraft to see its details and a photo.',
      ),
      SizedBox(height: 12),
      Text(
        "Positions come from the aircraft's own ADS-B broadcasts or are "
        'calculated by receivers on the ground (MLAT). This is not radar: '
        "aircraft that don't broadcast, such as most fighters on "
        "operations, don't appear.",
      ),
      SizedBox(height: 12),
      _SourceLink(
        name: 'adsb.lol',
        what: 'Aircraft data (ODbL)',
        url: 'https://www.adsb.lol/docs/open-data/api/',
      ),
      _SourceLink(
        name: 'Planespotters.net',
        what: 'Photos, credited per photo',
        url: 'https://www.planespotters.net/',
      ),
      _SourceLink(
        name: 'OpenStreetMap contributors',
        what: 'Map',
        url: 'https://www.openstreetmap.org/copyright',
      ),
    ],
  );
}

/// Same look as the launcher icon (assets/icon/icon.png).
class _AppIcon extends StatelessWidget {
  const _AppIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(12),
      ),
      // Turned 45 degrees, like the launcher icon.
      child: Transform.rotate(
        angle: math.pi / 4,
        child: const Icon(Icons.flight, color: Colors.white, size: 32),
      ),
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({
    required this.name,
    required this.what,
    required this.url,
  });

  final String name;
  final String what;
  final String url;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(name),
      subtitle: Text(what),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () => openUrl(context, url),
    );
  }
}
