import 'package:flutter/material.dart';

import 'academic/campus_source.dart';
import 'blog_surface.dart';
import 'foundation_service_page.dart';
import 'laundry/overview.dart';

/// Wire child pages here so that laundry state never depends on other services.
class LaundryPage extends StatelessWidget {
  const LaundryPage({required this.store, this.mark, super.key});
  final LaundrySource store;
  final WikiPageMark? mark;

  @override
  Widget build(BuildContext context) => LaundryOverview(
    store: store,
    mark: mark,
    queryPage:
        ({
          required resource,
          required title,
          required options,
          returnAfterLaundryLogin = false,
          onLaundryShopSelected,
        }) => FoundationServicePage(
          store: store,
          resource: resource,
          title: title,
          options: options,
          returnAfterLaundryLogin: returnAfterLaundryLogin,
          onLaundryShopSelected: onLaundryShopSelected,
        ),
  );
}
