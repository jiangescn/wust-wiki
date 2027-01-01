import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'archive_motion.dart';
import 'academic/models.dart';
import 'balanced_text.dart';
import 'expressive.dart';
import 'personal_schedule.dart';
import 'wiki_motion.dart';
import 'wiki_style.dart';

typedef _Tone = ({Color fill, Color text});
const _lightCourseColors = [
  (0xff2478af, 0xffffffff),
  (0xff83cfd6, 0xff13383e),
  (0xfff1a1aa, 0xff482333),
  (0xffbaa3de, 0xff312249),
  (0xff87bff0, 0xff173750),
  (0xff99d2b9, 0xff183c33),
  (0xfff0c089, 0xff462d21),
  (0xff9daee4, 0xff252e50),
];

// Catppuccin Mocha accents softened against the Wiki dark surface.
const _mochaAccents = [
  Color(0xff89b4fa), // Blue
  Color(0xff94e2d5), // Teal
  Color(0xffeba0ac), // Maroon
  Color(0xffcba6f7), // Mauve
  Color(0xff89dceb), // Sky
  Color(0xffa6e3a1), // Green
  Color(0xfffab387), // Peach
  Color(0xfff5c2e7), // Pink
  Color(0xfff9e2af), // Yellow
  Color(0xffb4befe), // Lavender
];

_Tone _classicTone(int index, bool dark) {
  final hue = (index * 137.508) % 360;
  if (dark) {
    final accent = index < _mochaAccents.length
        ? _mochaAccents[index]
        : HSLColor.fromAHSL(1, hue, .55, .80).toColor();
    return (
      fill: Color.lerp(const Color(0xff232329), accent, .28)!,
      text: Color.lerp(accent, Colors.white, .59)!,
    );
  }
  if (index < _lightCourseColors.length) {
    final (fill, text) = _lightCourseColors[index];
    return (fill: Color(fill), text: Color(text));
  }
  return (
    fill: HSLColor.fromAHSL(1, hue, .60, .77).toColor(),
    text: const Color(0xff202638),
  );
}

Color _nightSwatch(int rgb) {
  final hue = HSLColor.fromColor(opaque(rgb));
  final light = (.265 + (hue.lightness - .81) * .48).clamp(.21, .32);
  return hue
      .withLightness(light)
      .withSaturation(.24 + .23 * hue.saturation)
      .toColor();
}

Color _tonalInk(Color fill, {bool deep = false}) {
  final hue = HSLColor.fromColor(fill);
  final onLight = fill.computeLuminance() > .179;
  final ink = hue
      .withSaturation(
        hue.saturation < .04 ? 0 : (hue.saturation + .20).clamp(.48, .82),
      )
      .withLightness(onLight ? (deep ? .18 : .26) : (deep ? .93 : .84));
  return readableAccent(fill, ink.toColor());
}

/// The grid, preview, home accent and day details share the same course order.
({Color fill, Color text, Color accent}) coursePaletteTone(
  ColorScheme scheme,
  int index,
  CoursePreferences prefs, {
  required bool classic,
}) {
  final dark = scheme.brightness == Brightness.dark;
  final palette = prefs.palette;
  final slot = index % CoursePreferences.count;
  if (palette == CoursePalette.original ||
      palette == CoursePalette.custom &&
          prefs.swatches.length != CoursePreferences.count) {
    if (!classic) return courseTone(scheme, index);
    final base = _classicTone(index, dark);
    return (fill: base.fill, text: base.text, accent: base.fill);
  }
  final fill = switch (palette) {
    CoursePalette.theme => Color.alphaBlend(
      scheme.primary.withValues(
        alpha: const [.20, .34, .13, .28, .16, .31, .23, .10][slot],
      ),
      scheme.surface,
    ),
    CoursePalette.custom => opaque(prefs.swatches[slot]),
    _ =>
      dark
          ? _nightSwatch(palette.swatches[slot])
          : opaque(palette.swatches[slot]),
  };
  final accent = palette == CoursePalette.theme
      ? scheme.primary
      : _tonalInk(fill);
  return (fill: fill, text: readableAccent(fill, accent), accent: accent);
}

AreaColors courseCellColors(
  WikiDesign design,
  ColorScheme scheme,
  String name,
  int index, {
  required bool classic,
}) {
  final base = coursePaletteTone(
    scheme,
    index,
    design.courses,
    classic: classic,
  );
  return design.resolve(
    WikiDesign.course(name),
    scheme,
    parent: ColorZone.lessons,
    fill: base.fill,
    ink: base.text,
    fallbackAccent: base.accent,
  );
}

Color courseLetterColor(
  AreaColors tones,
  CoursePreferences prefs, {
  bool label = false,
}) => switch (prefs.ink) {
  CourseInk.mono => readableInk(tones.fill, Colors.black),
  CourseInk.color => readableAccent(
    tones.fill,
    tones.accentChanged ? tones.accent : opaque(prefs.color),
  ),
  CourseInk.tonal => _tonalInk(tones.fill, deep: true),
  CourseInk.original =>
    label && tones.accentChanged ? tones.emphasis : tones.ink,
};

final _fiveHan = RegExp(r'^[\u3400-\u9fff]{5}$');
final _shortRoom = RegExp(r'^[\u3400-\u9fff]{2}[楼区馆]\u200b?[A-Za-z0-9]{3}$');
final _campusTag = RegExp(r'\s*[（(](?:青山|洪山)(?:校区)?[）)]$');

// When a building name won't fit, preserve the room number at the end.
String _roomSuffix(String place) {
  final building = place.trim().replaceFirst(_campusTag, '');
  if (building.isNotEmpty && building != place.trim()) return building;
  final suffix = RegExp(r'[A-Za-z]*[0-9]+[A-Za-z0-9-]*$').firstMatch(place);
  return suffix?.group(0) ?? place;
}

/// The editor uses this exact tile with interactions disabled.
class CourseTile extends StatelessWidget {
  const CourseTile({
    super.key,
    required this.course,
    required this.colorIndex,
    this.grey = false,
    this.alternate = false,
    this.extra = 0,
    this.open,
    this.onLongPress,
    this.onHighlightChanged,
    this.onTapCancel,
  });
  final Lesson course;
  final int colorIndex, extra;
  final bool grey, alternate;
  final VoidCallback? open, onLongPress, onTapCancel;
  final ValueChanged<bool>? onHighlightChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final dark = colors.brightness == Brightness.dark;
    final design = context.design;
    final prefs = design.courses;
    final courseColors = courseCellColors(
      design,
      colors,
      course.name,
      colorIndex,
      classic: classic,
    );
    final bg = grey
        ? (dark ? const Color(0xff323844) : const Color(0xffdce1e5))
        : courseColors.fill;
    final fg = grey
        ? (dark ? const Color(0xffb4beca) : const Color(0xff586370))
        : courseLetterColor(courseColors, prefs);
    final labelInk = grey
        ? fg
        : courseLetterColor(courseColors, prefs, label: true);
    final place = course.timetablePlace;
    final parts = [
      if (design.showRooms && place.isNotEmpty) place,
      if (design.showTeachers) course.data['teacher']?.toString().trim() ?? '',
      if (prefs.sections && course.sections?.isNotEmpty == true)
        '${formatNumberRanges(course.sections!)}节',
    ].where((s) => s.isNotEmpty).toList();
    final showName = prefs.showName || parts.isEmpty;
    final title = showName
        ? (prefs.aliases[course.name] ?? course.name.trim())
        : parts.removeAt(0);
    final separate = prefs.wrap == CourseWrap.separate;
    final single = prefs.wrap == CourseWrap.compact;
    final details = parts.join(separate ? '\n' : ' · ');
    final label = [
      course.name,
      details,
      if (course case final PersonalLesson personal) personal.sourceLabel,
      if (grey) '其他周',
      if (extra > 0) '本周另有 $extra 门课',
      if (alternate) '其他周还有其他课程',
    ].where((s) => s.isNotEmpty).join('，');
    final content = Semantics(
      button: true,
      label: label,
      onTap: open,
      onLongPress: onLongPress,
      child: ExcludeSemantics(
        child: Material(
          color: bg,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            splashFactory: WikiMotion.reduced(context)
                ? NoSplash.splashFactory
                : InkRipple.splashFactory,
            splashColor: fg.withValues(alpha: .22),
            highlightColor: Colors.transparent,
            onHighlightChanged: onHighlightChanged,
            onTapCancel: onTapCancel,
            onLongPress: onLongPress,
            onTap: open,
            child: LayoutBuilder(
              builder: (context, bounds) {
                final systemScale = MediaQuery.textScalerOf(context);
                // Keep two Chinese characters across the narrowest columns. Full course
                // details below use the system scale without a cap.
                final cellScaler = systemScale.clamp(
                  maxScaleFactor: math
                      .max(1.0, (bounds.maxWidth - 9) / 27)
                      .clamp(1, 1.25)
                      .toDouble(),
                );
                final pad = alternate || extra > 0 ? 7.0 : 4.0;
                const gap = 4.0;
                final spacious =
                    bounds.maxWidth >= 118 && bounds.maxHeight >= 76;
                final nameStyle = TextStyle(
                  fontSize: spacious ? 15 : 12.5,
                  height: 1.18,
                  color: labelInk,
                  fontWeight: grey
                      ? FontWeight.w500
                      : classic
                      ? FontWeight.w600
                      : FontWeight.w700,
                );
                final placeStyle = TextStyle(
                  fontSize: spacious ? 13 : 11.5,
                  height: 1.18,
                  color: fg,
                  fontWeight: FontWeight.w400,
                );
                final room = details.replaceAllMapped(
                  RegExp(r'([楼区馆])(?=[A-Za-z0-9])'),
                  (m) => '${m[0]}​',
                );
                final nameLine =
                    cellScaler.scale(nameStyle.fontSize!) * nameStyle.height!;
                final roomLine =
                    cellScaler.scale(placeStyle.fontSize!) * placeStyle.height!;
                final available = bounds.maxHeight - 2 * pad - 3;
                final roomCapacity = math.max(
                  0,
                  (available - (single ? 1 : 2) * nameLine - gap) ~/ roomLine,
                );
                final roomLimit = math.min(roomCapacity, single ? 1 : 3);
                var roomLines = 0;
                var visibleRoom = room;
                if (roomLimit > 0 && room.isNotEmpty) {
                  if (separate) {
                    visibleRoom = parts.take(roomLimit).join('\n');
                    roomLines = math.min(parts.length, roomLimit);
                  } else if (single) {
                    roomLines = 1;
                  } else {
                    final painter = TextPainter(
                      text: TextSpan(text: room, style: placeStyle),
                      textDirection: Directionality.of(context),
                      textScaler: cellScaler,
                      maxLines: roomLimit,
                    )..layout(maxWidth: math.max(0, bounds.maxWidth - 6));
                    roomLines = painter.computeLineMetrics().length.clamp(
                      1,
                      roomLimit,
                    );
                    if (painter.didExceedMaxLines &&
                        !(roomLimit >= 2 && _shortRoom.hasMatch(room)) &&
                        showName &&
                        design.showRooms &&
                        place.isNotEmpty) {
                      visibleRoom = [
                        _roomSuffix(place),
                        ...parts.skip(1),
                      ].join(' · ');
                    }
                    painter.dispose();
                  }
                }
                final nameSpace =
                    available -
                    (roomLines == 0 ? 0 : gap + roomLines * roomLine);
                final nameLines = single
                    ? 1
                    : (nameSpace ~/ nameLine).clamp(1, roomLines > 0 ? 3 : 4);

                Widget centered(String text, TextStyle style, int lines) {
                  // Fit a five-character title or a building and room number
                  // into two balanced lines on the narrowest phones.
                  if (lines >= 2 &&
                      (_fiveHan.hasMatch(text) || _shortRoom.hasMatch(text)) &&
                      bounds.maxWidth - 6 <
                          4 * cellScaler.scale(style.fontSize!)) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: cellScaler.scale(style.fontSize!) * 3.15,
                        child: ArchiveText(
                          text,
                          style: style,
                          textScaler: cellScaler,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  // Three Han glyphs do not divide evenly in a narrow column.
                  if (text.length == 3 &&
                      !text.contains(' ') &&
                      !text.contains('\n')) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ArchiveText(
                        text,
                        style: style,
                        textScaler: cellScaler,
                        maxLines: 1,
                      ),
                    );
                  }
                  return BalancedText(
                    text,
                    textScaler: cellScaler,
                    textAlign: TextAlign.center,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                    strutStyle: StrutStyle.fromTextStyle(
                      style,
                      forceStrutHeight: true,
                    ),
                  );
                }

                return Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: pad,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            centered(
                              single ? title.replaceAll('\n', ' ') : title,
                              nameStyle,
                              nameLines,
                            ),
                            if (roomLines > 0) ...[
                              const SizedBox(height: gap),
                              if (separate)
                                for (final field in parts.take(roomLines))
                                  centered(field, placeStyle, 1)
                              else
                                centered(visibleRoom, placeStyle, roomLines),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (alternate)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CustomPaint(
                          key: const ValueKey('other-week-corner'),
                          painter: _OtherWeekCorner(
                            dark
                                ? const Color(0xffe9e6ef)
                                : Color.lerp(bg, fg, .68)!,
                          ),
                          size: const Size.square(8),
                        ),
                      ),
                    if (extra > 0)
                      Positioned(
                        left: 2,
                        top: 1,
                        child: ArchiveText(
                          '+$extra',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: 9,
                            height: 1,
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    return content;
  }
}

class _OtherWeekCorner extends CustomPainter {
  const _OtherWeekCorner(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final triangle = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(triangle, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_OtherWeekCorner oldDelegate) =>
      oldDelegate.color != color;
}
