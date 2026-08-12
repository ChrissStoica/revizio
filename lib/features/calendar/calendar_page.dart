import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../navigation/app_router.dart';

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key});

  @override
  Widget build(BuildContext context) {
    final padding = contentPaddingFor(context);

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: const [
          PageHeader(
            title: 'Calendar',
            subtitle: 'Vizualizarea pe calendar va fi disponibilă în următoarea etapă.',
          ),
          SizedBox(height: 24),
          SectionCard(
            child: EmptyState(
              icon: Icons.calendar_month_outlined,
              title: 'Calendar – în curând',
              subtitle:
                  'Aici vei vedea reviziile programate pe luni și săptămâni.',
            ),
          ),
        ],
      ),
    );
  }
}
