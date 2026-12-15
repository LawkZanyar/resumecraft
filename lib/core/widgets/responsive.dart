import 'package:flutter/material.dart';

/// Width of a tablet-sized window: list and details side by side, side
/// navigation.
const wideWidth = 840.0;

/// A phone turned sideways: wider than tall and short.
bool isLandscapePhone(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height && size.height < 500 && size.width >= 560;
}

/// True on landscape phones and on wide screens: navigation moves to a side
/// rail so the content keeps the full height.
bool useSideNavigation(BuildContext context) =>
    isLandscapePhone(context) || MediaQuery.sizeOf(context).width >= wideWidth;

/// True when there is room for a list and its details side by side.
bool useTwoPanes(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return width >= wideWidth || (isLandscapePhone(context) && width >= 700);
}

/// A list on the left and the selected item on the right. On narrow screens
/// only [list] is shown (the details open as their own page).
class TwoPane extends StatelessWidget {
  const TwoPane({super.key, required this.list, required this.details, this.listWidth = 340});

  final Widget list;
  final Widget details;
  final double listWidth;

  @override
  Widget build(BuildContext context) {
    if (!useTwoPanes(context)) return list;
    return Row(
      children: [
        SizedBox(width: listWidth, child: list),
        const VerticalDivider(width: 1),
        Expanded(child: details),
      ],
    );
  }
}

/// Keeps forms and reading text at a comfortable width on wide screens.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.width = 720});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );
}
