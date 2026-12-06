import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// Displays the VT Rides logo alongside the app title in screen headers.
class BrandHeaderTitle extends StatelessWidget {
  const BrandHeaderTitle({
    super.key,
    this.title = AppConstants.appBarTitle,
    this.textStyle,
    this.logoHeight = 26,
  });

  final String title;
  final TextStyle? textStyle;
  final double logoHeight;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/icons/t-logo.png',
          width: logoHeight,
          height: logoHeight,
          fit: BoxFit.contain,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textStyle,
          ),
        ),
      ],
    );
  }
}
