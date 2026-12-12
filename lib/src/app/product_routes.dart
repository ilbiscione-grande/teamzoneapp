part of 'teamzone_app.dart';

String _initialProductLocation(String platformRoute) {
  return ProductRouteContract.canonicalInitialLocation(platformRoute);
}

class _Destination {
  const _Destination(this.path, this.icon);

  final String path;
  final IconData icon;
}

const _destinations = [
  _Destination(ProductRouteContract.home, Icons.home_outlined),
  _Destination(ProductRouteContract.team, Icons.groups_outlined),
  _Destination(ProductRouteContract.calendar, Icons.calendar_month_outlined),
  _Destination(ProductRouteContract.inbox, Icons.inbox_outlined),
  _Destination(ProductRouteContract.workspaces, Icons.dashboard_outlined),
];

_Destination _destinationFor(String path) =>
    _destinations.firstWhere((item) => item.path == path);

// The phone bottom bar keeps Home in the visual center. Four buttons are the
// same for everyone; the fifth, "Meny" (UI-06, step 7), opens the same
// navigation panel as the desktop sidebar: Tränarzonen, Klubben and Min zon
// by role, in the same order. The panel follows reading order (Home first).
const _menuPath = 'teamzone:menu';
const _bottomNavOrder = [
  ProductRouteContract.team,
  ProductRouteContract.calendar,
  ProductRouteContract.home,
  ProductRouteContract.inbox,
  _menuPath,
];

const _drawerMainOrder = [
  ProductRouteContract.home,
  ProductRouteContract.calendar,
  ProductRouteContract.team,
  ProductRouteContract.inbox,
];
