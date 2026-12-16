import 'package:flutter/material.dart';

/// Original concept illustrations. They are not photographs of the named
/// stations; geographic detail belongs to the separate game-map layers.
enum RuinsArt {
  entrance,
  command,
  terminal,
  radio,
  archive,
  medal,
  signalBox,
  supply,
  crew,
  arsenal,
}

class RuinsImage extends StatelessWidget {
  const RuinsImage(
    this.art, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallback,
  });

  final RuinsArt art;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? fallback;

  static String path(RuinsArt art) => 'assets/ui/ruins/${art.name}.webp';

  @override
  Widget build(BuildContext context) => Image.asset(
    path(art),
    fit: fit,
    alignment: alignment,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) =>
        fallback ?? const ColoredBox(color: Color(0xff252720)),
  );
}

/// Quiet illustration header for lists, not a replacement for their titles.
class RuinsBanner extends StatelessWidget {
  const RuinsBanner(this.art, {super.key, this.height = 110});

  final RuinsArt art;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: RuinsImage(art),
    ),
  );
}
