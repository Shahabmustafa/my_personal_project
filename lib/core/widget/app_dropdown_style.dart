import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';
import 'package:safishoe_app/core/widget/app_icon.dart';

/// Saare dropdowns ka ek jaisa style — arrow, hover aur khulne wali menu.

const _radius = BorderRadius.all(Radius.circular(10));

/// Chevron arrow (Material wale bhare hue triangle ki jagah).
const appDropdownIcon = AppIcon(
  AppIcons.arrowDropDown,
  size: 16,
  color: Color(0xFF6B7280),
);

/// Package ka grey hover box field ki rounded border se bahar nikalta tha.
const appDropdownClickProps = ClickProps(
  hoverColor: Colors.transparent,
  focusColor: Colors.transparent,
  highlightColor: Colors.transparent,
  splashColor: Colors.transparent,
);

/// Arrow ke peeche grey gola bhi nahi.
const appDropdownButtonProps = DropdownButtonProps(
  iconClosed: appDropdownIcon,
  iconOpened: RotatedBox(quarterTurns: 2, child: appDropdownIcon),
  padding: EdgeInsets.zero,
  constraints: BoxConstraints(minWidth: 28, minHeight: 24),
  visualDensity: VisualDensity.compact,
  hoverColor: Colors.transparent,
  focusColor: Colors.transparent,
  highlightColor: Colors.transparent,
  splashColor: Colors.transparent,
);

const appDropdownSuffixProps = DropdownSuffixProps(
  dropdownButtonProps: appDropdownButtonProps,
);

/// Khulne wali list — safed, gol kone, halki border aur narm shadow.
const appDropdownMenuProps = MenuProps(
  backgroundColor: Colors.white,
  surfaceTintColor: Colors.transparent,
  shadowColor: Color(0x33000000),
  elevation: 8,
  margin: EdgeInsets.only(top: 4),
  clipBehavior: Clip.antiAlias,
  shape: RoundedRectangleBorder(
    borderRadius: _radius,
    side: BorderSide(color: Color(0xFFE5E7EB)),
  ),
);
