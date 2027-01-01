import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../json_types.dart';
import '../responsive_layout.dart';
import 'controls.dart';

class NearbyPlaces extends StatefulWidget {
  const NearbyPlaces(this.data, {super.key});
  final Json data;
  @override
  State<NearbyPlaces> createState() => _NearbyPlacesState();
}

class _NearbyPlacesState extends State<NearbyPlaces>
    with SingleTickerProviderStateMixin {
  final map = MapController();
  late final AnimationController pan;
  @override
  void initState() {
    super.initState();
    pan = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addListener(moveCamera);
  }

  LatLng panFrom = const LatLng(0, 0), panTo = const LatLng(0, 0);
  double fromZoom = 14, toZoom = 14;
  void moveCamera() {
    final t = Curves.easeOutCubic.transform(pan.value);
    map.move(
      LatLng(
        panFrom.latitude + (panTo.latitude - panFrom.latitude) * t,
        panFrom.longitude + (panTo.longitude - panFrom.longitude) * t,
      ),
      fromZoom + (toZoom - fromZoom) * t,
    );
  }

  int place = 0;
  @override
  void dispose() {
    pan.dispose();

    map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final ps = d['places'] as List;
    LatLng loc(dynamic p) => LatLng(p['coordinates'][1], p['coordinates'][0]);
    void choose(int i) {
      setState(() => place = i);
      pan.stop();
      panTo = loc(ps[i]);
      toZoom = (ps[i]['zoom'] as num).toDouble();
      if (MediaQuery.disableAnimationsOf(context)) {
        map.move(panTo, toZoom);
        return;
      }
      panFrom = map.camera.center;
      fromZoom = map.camera.zoom;
      pan.forward(from: 0);
    }

    final tablet = WikiPageWidth.tablet(context);
    return Row(
      children: [
        Expanded(
          flex: 7,
          child: Column(
            children: [
              if (!tablet)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: toolSelect(context, '$place', {
                    for (int i = 0; i < ps.length; i++) '$i': ps[i]['name'],
                  }, (v) => choose(int.parse(v))),
                )
              else
                const SizedBox.shrink(),
              Expanded(
                child: FlutterMap(
                  mapController: map,
                  options: MapOptions(
                    initialCenter: loc(ps[place]),
                    initialZoom: 14,
                    onPositionChanged: (_, gesture) {
                      if (gesture && pan.isAnimating) pan.stop();
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.wustacm.wiki',
                    ),
                    MarkerLayer(
                      markers: [
                        for (final i in [
                          ...Iterable<int>.generate(ps.length)
                              .where((i) => i != place),
                          place,
                        ])
                          Marker(
                            point: loc(ps[i]),
                            width: 40,
                            height: 40,
                            child: Semantics(
                              selected: i == place,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                tooltip: ps[i]['name'],
                                onPressed: () => choose(i),
                                icon: AnimatedScale(
                                  scale: i == place ? 1.18 : .94,
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 260),
                                  curve: Curves.easeOutCubic,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surface,
                                      border: Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(3),
                                      child: Icon(
                                        i == place
                                            ? Icons.place
                                            : Icons.place_outlined,
                                        size: 18,
                                        color: blogTint(
                                          context,
                                          i == place ? 178 : 220,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Align(
                      alignment: Alignment.bottomRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SimpleAttributionWidget(
                          source: Text('OpenStreetMap contributors'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!tablet)
                ContentReveal.grouped(
                  BlogPanel(
                    ListTile(
                      leading: const BlogIcon(Icons.place_outlined, hue: 178),
                      title: ArchivePart(
                        start: .10,
                        end: .78,
                        travel: const Offset(-8, 0),
                        child: Text(ps[place]['name']),
                      ),
                      subtitle: ArchivePart(
                        start: .28,
                        end: 1,
                        travel: const Offset(-5, 0),
                        child: Text(
                          '${ps[place]['area']} · ${ps[place]['category']}',
                        ),
                      ),
                    ),
                    padding: EdgeInsets.zero,
                    hue: 178,
                  ),
                  revision: place,
                ),
            ],
          ),
        ),
        if (tablet)
          Expanded(
            flex: 3,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              children: [
                ExpressiveList(
                  children: [
                    for (final (index, spot) in ps.indexed)
                      ListTile(
                        key: ValueKey('nearby-place-$index'),
                        selected: place == index,
                        selectedTileColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        selectedColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer,
                        title: BalancedText(spot['name']),
                        subtitle: ArchiveText(
                          '${spot['area']} · ${spot['category']}',
                        ),
                        trailing: place == index
                            ? const Icon(Icons.location_on)
                            : null,
                        onTap: () => choose(index),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
