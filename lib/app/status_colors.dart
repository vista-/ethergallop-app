import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Darker green keeps small status text readable on light panels.
Color androidSuccessColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? CupertinoColors.systemGreen.darkColor
    : Colors.green.shade900;
