import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../services/journey_trail.dart';
import '../widgets/share_location_sheet.dart';
import 'gallery_image.dart';
import 'gallery_photo.dart';

class PhotoViewer extends StatefulWidget {
  const PhotoViewer({
    super.key,
    required this.photos,
    this.journey,
    this.onSaveToTrip,
    this.onDeletePhoto,
  });
  final List<GalleryPhoto> photos;
  final JourneyTrailController? journey;
  final Future<void> Function(GalleryPhoto photo)? onSaveToTrip;
  final Future<void> Function(GalleryPhoto photo)? onDeletePhoto;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final List<GalleryPhoto> _items = List<GalleryPhoto>.of(widget.photos);

  Future<void> _confirmDelete(int index) async {
    final photo = _items[index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete photo?'),
        content: const Text(
          'This removes the photo from your Map Gallery on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.onDeletePhoto?.call(photo);
    if (!mounted) return;
    setState(() => _items.removeAt(index));
    if (_items.isEmpty) {
      Navigator.pop(context);
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Photo deleted')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final photo = _items[i];
                final canDelete =
                    widget.onDeletePhoto != null && photo.userId == 'me';
                return Stack(
                  children: [
                    Positioned.fill(
                      child: InteractiveViewer(
                        child: GalleryImage(
                          photo.fullUrl,
                          fit: BoxFit.contain,
                          fallbackColor: Colors.white,
                          fallbackSize: 48,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: Wrap(
                        spacing: 8,
                        children: [
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF0E0F0C),
                            ),
                            tooltip: 'Share photo location / QR',
                            icon: const Icon(Icons.qr_code_2_rounded),
                            onPressed: () => showShareLocationSheet(
                              context,
                              point: LatLng(photo.lat, photo.lng),
                              label: 'Photo in ${photo.country}',
                            ),
                          ),
                          if (widget.onSaveToTrip != null)
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF0E0F0C),
                              ),
                              tooltip: 'Save to trip / wishlist',
                              icon: const Icon(Icons.bookmark_add_outlined),
                              onPressed: () async {
                                await widget.onSaveToTrip!(photo);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Saved photo spot to trip'),
                                    ),
                                  );
                                }
                              },
                            ),
                          if (widget.journey != null)
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF0E0F0C),
                              ),
                              tooltip: 'Attach photo to trail',
                              icon: const Icon(Icons.add_location_alt_outlined),
                              onPressed: () async {
                                await widget.journey!.attachPhoto(photo);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        widget.journey!.error ??
                                            'Photo attached to trail',
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                          if (canDelete)
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: cs.error,
                                foregroundColor: cs.onError,
                              ),
                              tooltip: 'Delete photo',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _confirmDelete(i),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            Positioned(
              left: 12,
              top: 12,
              child: Tooltip(
                message: 'Close photos',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0E0F0C),
                  ),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Back to map'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
