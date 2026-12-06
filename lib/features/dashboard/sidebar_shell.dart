import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:safishoe_app/core/widget/app_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/constants/app_constants.dart';

class SidebarItem {
  final String icon;
  final String label;
  final String? group;

  /// Keyboard shortcut (Alt + ...) — "S" ya "Shift+S". Null = koi shortcut nahi.
  final String? shortcut;

  /// Pending/unread count — 0 ho to badge nahi dikhta.
  final int badge;
  const SidebarItem({
    required this.icon,
    required this.label,
    this.group,
    this.shortcut,
    this.badge = 0,
  });

  SidebarItem withBadge(int count) => SidebarItem(
    icon: icon,
    label: label,
    group: group,
    shortcut: shortcut,
    badge: count,
  );

  /// Sidebar mein dikhne wala text, jaise "Alt+Shift+S".
  String? get shortcutLabel => shortcut == null ? null : 'Alt+$shortcut';

  /// "S" / "Shift+S" / "0" -> Alt + key activator.
  SingleActivator? get activator {
    final spec = shortcut;
    if (spec == null) return null;
    final shift = spec.startsWith('Shift+');
    final key = (shift ? spec.substring(6) : spec).toUpperCase();
    final logical = _keys[key];
    if (logical == null) return null;
    return SingleActivator(logical, alt: true, shift: shift);
  }

  static final Map<String, LogicalKeyboardKey> _keys = {
    '0': LogicalKeyboardKey.digit0,
    '1': LogicalKeyboardKey.digit1,
    '2': LogicalKeyboardKey.digit2,
    '3': LogicalKeyboardKey.digit3,
    '4': LogicalKeyboardKey.digit4,
    '5': LogicalKeyboardKey.digit5,
    'A': LogicalKeyboardKey.keyA,
    'B': LogicalKeyboardKey.keyB,
    'C': LogicalKeyboardKey.keyC,
    'G': LogicalKeyboardKey.keyG,
    'H': LogicalKeyboardKey.keyH,
    'I': LogicalKeyboardKey.keyI,
    'J': LogicalKeyboardKey.keyJ,
    'K': LogicalKeyboardKey.keyK,
    'L': LogicalKeyboardKey.keyL,
    'M': LogicalKeyboardKey.keyM,
    'N': LogicalKeyboardKey.keyN,
    'O': LogicalKeyboardKey.keyO,
    'P': LogicalKeyboardKey.keyP,
    'Q': LogicalKeyboardKey.keyQ,
    'R': LogicalKeyboardKey.keyR,
    'S': LogicalKeyboardKey.keyS,
    'T': LogicalKeyboardKey.keyT,
    'U': LogicalKeyboardKey.keyU,
    'V': LogicalKeyboardKey.keyV,
    'W': LogicalKeyboardKey.keyW,
    'X': LogicalKeyboardKey.keyX,
    'Y': LogicalKeyboardKey.keyY,
    'Z': LogicalKeyboardKey.keyZ,
  };
}

/// Sidebar item ke sath chhota orange count pill.
class _SidebarBadge extends StatelessWidget {
  final int count;
  const _SidebarBadge(this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFE56A00),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class SidebarShell extends StatefulWidget {
  final List<SidebarItem> navItems;
  final List<Widget> pages;
  final int selectedIndex;
  final String userName;
  final String userRole;

  /// Header ke neeche wala text. Null ho to "Admin Panel".
  final String? headerSubtitle;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  const SidebarShell({
    super.key,
    required this.navItems,
    required this.pages,
    required this.selectedIndex,
    required this.userName,
    required this.userRole,
    this.headerSubtitle,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  State<SidebarShell> createState() => _SidebarShellState();
}

class _SidebarShellState extends State<SidebarShell> {
  // Dark blue sidebar — _textDark ab "active/primary" (safed) text hai.
  static const _bg = Color(0xFF061A3D);
  static const _line = Color(0x1FFFFFFF);
  static const _accent = Color(0xFF7FA2FF);
  static const _accentSoft = Color(0x24FFFFFF);
  static const _textDark = Color(0xFFFFFFFF);
  static const _textDim = Color(0xFFFFFFFF);

  static const double _expandedWidth = 250;
  static const double _collapsedWidth = 76;

  bool _collapsed = false;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    // Alt + key — sidebar ke har item ke liye (kisi bhi screen se).
    final bindings = <ShortcutActivator, VoidCallback>{
      for (var i = 0; i < widget.navItems.length; i++)
        if (widget.navItems[i].activator != null)
          widget.navItems[i].activator!: () => widget.onSelect(i),
    };
    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(autofocus: true, child: _buildShell(context)),
    );
  }

  Widget _buildShell(BuildContext context) {
    final safeIndex = widget.selectedIndex < widget.pages.length
        ? widget.selectedIndex
        : 0;
    final isMobile =
        MediaQuery.of(context).size.width < AppConstants.mobileMaxWidth;

    if (isMobile) {
      return Scaffold(
        key: _scaffoldKey,
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          foregroundColor: _textDark,
          elevation: 0.5,
          surfaceTintColor: _bg,
          titleSpacing: 4,
          title: Text(
            widget.navItems.isNotEmpty ? widget.navItems[safeIndex].label : '',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
          ),
          iconTheme: const IconThemeData(color: _textDark),
        ),
        drawer: Drawer(
          backgroundColor: _bg,
          child: SafeArea(
            child: _sidebarContent(
              collapsed: false,
              safeIndex: safeIndex,
              onSelect: (i) {
                Navigator.of(context).pop();
                widget.onSelect(i);
              },
            ),
          ),
        ),
        body: widget.pages[safeIndex],
      );
    }

    final railWidth = _collapsed ? _collapsedWidth : _expandedWidth;
    return Scaffold(
      body: Stack(
        children: [
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                width: railWidth,
                decoration: const BoxDecoration(
                  color: _bg,
                  border: Border(right: BorderSide(color: _line)),
                ),
                // Driven by the box's actual (mid-animation) width rather
                // than `_collapsed` directly, so the content never renders
                // wider than the space the AnimatedContainer has reached.
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final collapsed =
                        constraints.maxWidth <
                        (_expandedWidth + _collapsedWidth) / 2;
                    return _sidebarContent(
                      collapsed: collapsed,
                      safeIndex: safeIndex,
                      onSelect: widget.onSelect,
                    );
                  },
                ),
              ),
              // Page
              Expanded(child: widget.pages[safeIndex]),
            ],
          ),

          // Collapse/expand toggle — sidebar ke edge par, page ke upar
          // (Stack ka last child) taake collapsed mode mein bhi dikhe/click ho.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            top: 24,
            left: railWidth - 14,
            child: Tooltip(
              message: _collapsed ? 'Expand' : 'Collapse',
              child: Material(
                color: _accent,
                shape: const CircleBorder(
                  side: BorderSide(color: Colors.white, width: 2),
                ),
                elevation: 3,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _collapsed = !_collapsed),
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: Center(
                      child: AppIcon(
                        _collapsed
                            ? AppIcons.chevronRight
                            : AppIcons.chevronLeft,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Full sidebar body — brand header, nav tree, user footer. Shared by the
  // desktop rail (collapsible) and the mobile Drawer (always expanded).
  Widget _sidebarContent({
    required bool collapsed,
    required int safeIndex,
    required ValueChanged<int> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Brand
        Padding(
          // Collapsed rail sirf 76px hai — 20+20 padding + 40 logo overflow
          // karta tha, is liye wahan horizontal padding nahi.
          padding: EdgeInsets.fromLTRB(
            collapsed ? 0 : 20,
            24,
            collapsed ? 0 : 20,
            20,
          ),
          child: Row(
            mainAxisAlignment: collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              // Login screen jaisa filter — logo ka off-white background
              // white ho jata hai (black/red waise hi rehte hain).
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(<double>[
                    1.0494, 0, 0, 0, 0, //
                    0, 1.0494, 0, 0, 0, //
                    0, 0, 1.0494, 0, 0, //
                    0, 0, 0, 1, 0,
                  ]),
                  child: Image.asset(
                    'assets/images/safi.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              if (!collapsed) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Safi Shoes',
                        style: TextStyle(
                          color: _textDark,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        widget.headerSubtitle ?? 'Admin Panel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _textDim, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(color: _line, height: 1),

        if (!collapsed)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Text(
              'MENU',
              style: TextStyle(
                color: _textDim,
                fontSize: 11,
                letterSpacing: 0.8,
              ),
            ),
          )
        else
          const SizedBox(height: 12),

        // Nav items — scrollable so grouped/expanded items never
        // overflow the sidebar's fixed height.
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: collapsed
                  ? _buildNavTreeCollapsed(safeIndex, onSelect)
                  : _buildNavTree(safeIndex, onSelect),
            ),
          ),
        ),
        const Divider(color: _line, height: 1),

        // User info + logout
        Padding(
          padding: const EdgeInsets.all(16),
          child: collapsed
              ? Column(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: _accentSoft,
                      child: Text(
                        widget.userName.isNotEmpty
                            ? widget.userName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: _accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Tooltip(
                      message: 'Logout',
                      child: InkWell(
                        onTap: widget.onLogout,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEECEC),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const AppIcon(
                            AppIcons.logout,
                            size: 16,
                            color: Color(0xFFC62828),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: _accentSoft,
                      child: Text(
                        widget.userName.isNotEmpty
                            ? widget.userName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: _accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.userName,
                            style: const TextStyle(
                              color: _textDark,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            widget.userRole,
                            style: const TextStyle(
                              color: _textDim,
                              fontSize: 11,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: 'Logout',
                      child: InkWell(
                        onTap: widget.onLogout,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEECEC),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const AppIcon(
                            AppIcons.logout,
                            size: 16,
                            color: Color(0xFFC62828),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  // Consecutive items sharing the same `group` are bundled into one
  // ExpansionTile; ungrouped items render as flat tiles like before.
  List<Widget> _buildNavTree(int safeIndex, ValueChanged<int> onSelect) {
    final widgets = <Widget>[];
    int i = 0;
    while (i < widget.navItems.length) {
      final group = widget.navItems[i].group;
      if (group == null) {
        widgets.add(_navTile(i, safeIndex, onSelect));
        i++;
      } else {
        final start = i;
        while (i < widget.navItems.length &&
            widget.navItems[i].group == group) {
          i++;
        }
        final indices = List.generate(i - start, (k) => start + k);
        widgets.add(_groupTile(group, indices, safeIndex, onSelect));
      }
    }
    return widgets;
  }

  // Collapsed rail: every item (grouped or not) renders as a single
  // icon-only tile so nothing depends on expandable width.
  List<Widget> _buildNavTreeCollapsed(
    int safeIndex,
    ValueChanged<int> onSelect,
  ) {
    return List.generate(
      widget.navItems.length,
      (i) => _navTileCollapsed(i, safeIndex, onSelect),
    );
  }

  Widget _navTileCollapsed(int i, int safeIndex, ValueChanged<int> onSelect) {
    final item = widget.navItems[i];
    final active = i == safeIndex;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Tooltip(
        message: item.shortcutLabel == null
            ? item.label
            : '${item.label} (${item.shortcutLabel})',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => onSelect(i),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: active ? _accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: active
                      ? _accent.withValues(alpha: 0.25)
                      : Colors.transparent,
                ),
              ),
              alignment: Alignment.center,
              child: Badge(
                isLabelVisible: item.badge > 0,
                backgroundColor: const Color(0xFFE56A00),
                label: Text('${item.badge}'),
                child: AppIcon(
                  item.icon,
                  size: 19,
                  color: _textDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navTile(int i, int safeIndex, ValueChanged<int> onSelect) {
    final item = widget.navItems[i];
    final active = i == safeIndex;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => onSelect(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: active ? _accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: active
                    ? _accent.withValues(alpha: 0.25)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                AppIcon(
                  item.icon,
                  size: 19,
                  color: _textDark,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active ? _textDark : _textDim,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      // Shortcut naam ke neeche (lambe naam ke sath bhi dikhe).
                      if (item.shortcutLabel != null && !_isMobile(context))
                        Text(
                          item.shortcutLabel!,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ),
                if (item.badge > 0) ...[
                  const SizedBox(width: 8),
                  _SidebarBadge(item.badge),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < AppConstants.mobileMaxWidth;

  Widget _groupTile(
    String group,
    List<int> indices,
    int safeIndex,
    ValueChanged<int> onSelect,
  ) {
    final containsActive = indices.contains(safeIndex);
    return Theme(
      data: ThemeData(dividerColor: Colors.transparent),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: ExpansionTile(
          initiallyExpanded: containsActive,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.only(left: 8),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: _textDark,
          collapsedIconColor: _textDim,
          leading: AppIcon(
            widget.navItems[indices.first].icon,
            size: 19,
            color: _textDark,
          ),
          title: Text(
            group,
            style: TextStyle(
              color: containsActive ? _textDark : _textDim,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          children: indices
              .map((i) => _navTile(i, safeIndex, onSelect))
              .toList(),
        ),
      ),
    );
  }
}
