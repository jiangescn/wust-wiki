import 'package:flutter/material.dart';

import 'academic/controller.dart';
import 'blog_surface.dart';
import 'countdown.dart';
import 'foundation_service_page.dart';
import 'laundry_page.dart';

class FoundationResourcePage extends StatelessWidget {
  const FoundationResourcePage(
    this.store,
    this.resource,
    this.title, {
    this.mark,
    super.key,
  });
  final AcademicController store;
  final String resource, title;
  final WikiPageMark? mark;
  @override
  Widget build(BuildContext context) => resource == 'exams'
      ? CountdownPage(store: store, mark: mark)
      : resource == 'laundry-shops'
      ? LaundryPage(store: store, mark: mark)
      : FoundationServicePage(
          store: store,
          resource: resource,
          title: title,
          mark: mark,
        );
}
