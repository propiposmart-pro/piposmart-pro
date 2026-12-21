import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppVersionText extends StatelessWidget {
  const AppVersionText({
    super.key,
    this.style,
    this.showBuildNumber = false,
    this.prefix = 'v.',
  });

  final TextStyle? style;
  final bool showBuildNumber;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final info = snapshot.data;
        final version = info?.version;
        final buildNumber = info?.buildNumber;
        final text = version == null || version.isEmpty
            ? '$prefix-'
            : showBuildNumber && buildNumber != null && buildNumber.isNotEmpty
            ? '$prefix$version ($buildNumber)'
            : '$prefix$version';

        return Text(text, style: style);
      },
    );
  }
}
