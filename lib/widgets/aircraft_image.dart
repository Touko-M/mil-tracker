import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/api_config.dart';
import '../data/photo_repository.dart';
import '../models/aircraft.dart';
import 'category_style.dart';

/// The image area at the top of the detail screen: a Planespotters photo
/// with the photographer credit, or a placeholder.
///
/// The photo lookup is local to this widget (a FutureBuilder), not part of
/// the global AircraftController: no other screen needs it, and it goes
/// away when the detail screen closes. The repository caches results, so
/// opening the same aircraft again doesn't send new requests.
class AircraftImage extends StatefulWidget {
  const AircraftImage({super.key, required this.aircraft});

  final Aircraft aircraft;

  @override
  State<AircraftImage> createState() => _AircraftImageState();
}

class _AircraftImageState extends State<AircraftImage> {
  late Future<AircraftPhoto?> _photo;

  @override
  void initState() {
    super.initState();
    // Start the lookup once, here, not in build: build runs every second on
    // the detail screen, and FutureBuilder restarts when given a new Future.
    _photo = _lookUp();
  }

  @override
  void didUpdateWidget(AircraftImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A refresh gives a new Aircraft object for the same hex: keep the
    // photo. Only a different aircraft needs a new lookup.
    if (oldWidget.aircraft.hex != widget.aircraft.hex) _photo = _lookUp();
  }

  Future<AircraftPhoto?> _lookUp() => context.read<PhotoRepository>().findPhoto(
    hex: widget.aircraft.hex,
    registration: widget.aircraft.registration,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AircraftPhoto?>(
      future: _photo,
      builder: (context, snapshot) {
        final photo = snapshot.data;
        // Still loading -> loading placeholder. Error or no photo ->
        // the normal placeholder; a missing photo is not worth an error.
        if (snapshot.connectionState != ConnectionState.done) {
          return _Placeholder(aircraft: widget.aircraft, loading: true);
        }
        if (photo == null) return _Placeholder(aircraft: widget.aircraft);
        return _PhotoWithCredit(photo: photo, aircraft: widget.aircraft);
      },
    );
  }
}

class _PhotoWithCredit extends StatelessWidget {
  const _PhotoWithCredit({required this.photo, required this.aircraft});

  final AircraftPhoto photo;
  final Aircraft aircraft;

  Future<void> _openPhotoPage(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context); // before the await
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(photo.pageUrl),
        mode: LaunchMode.externalApplication,
      );
    } on Exception {
      // e.g. no browser installed; handled below like `false`.
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't open the photo page.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: GestureDetector(
            onTap: () => _openPhotoPage(context),
            child: Image.network(
              photo.thumbnailUrl,
              headers: const {'User-Agent': userAgent},
              // Photos have different shapes (420x280, 498x280, ...):
              // fill the 16:9 box and crop the edges.
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : _Placeholder(aircraft: aircraft, loading: true),
              errorBuilder: (context, error, stackTrace) =>
                  _Placeholder(aircraft: aircraft),
            ),
          ),
        ),
        // Required credit: photographer + Planespotters, linking to the
        // photo's page.
        InkWell(
          onTap: () => _openPhotoPage(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Text(
                    'Photo © ${photo.photographer} / Planespotters.net',
                    style: textTheme.bodySmall,
                  ),
                ),
                const Icon(Icons.open_in_new, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.aircraft, this.loading = false});

  final Aircraft aircraft;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final category = aircraft.category;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.grey.shade300,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(category.icon, size: 64, color: category.color),
            const SizedBox(height: 8),
            Text(
              loading ? 'Loading photo…' : 'No photo available',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }
}
