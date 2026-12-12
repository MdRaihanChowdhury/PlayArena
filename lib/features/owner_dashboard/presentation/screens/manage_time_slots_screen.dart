import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../turf/data/services/turf_service.dart';
import '../../../turf/domain/entities/turf.dart';

class ManageTimeSlotsScreen extends StatelessWidget {
  const ManageTimeSlotsScreen({super.key});

  final List<String> _weekdays = const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  TimeOfDay _parseTime(String value, TimeOfDay fallback) {
    final parts = value.split(':');
    if (parts.length != 2) return fallback;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null || minute == null) return fallback;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _editSchedule(
      BuildContext context,
      Turf turf,
      ) async {
    TimeOfDay opening = _parseTime(
      turf.openingTime,
      const TimeOfDay(hour: 9, minute: 0),
    );

    TimeOfDay closing = _parseTime(
      turf.closingTime,
      const TimeOfDay(hour: 22, minute: 0),
    );

    int duration = turf.slotDurationHours;
    final closedDays = <int>{...turf.closedDays};

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickTime(bool isOpening) async {
              final selected = await showTimePicker(
                context: context,
                initialTime: isOpening ? opening : closing,
              );

              if (selected != null) {
                setDialogState(() {
                  if (isOpening) {
                    opening = selected;
                  } else {
                    closing = selected;
                  }
                });
              }
            }

            return AlertDialog(
              title: Text('Schedule - ${turf.name}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Opening time',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () => pickTime(true),
                      icon: const Icon(Icons.access_time),
                      label: Text(_formatTime(opening)),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Closing time',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () => pickTime(false),
                      icon: const Icon(Icons.access_time),
                      label: Text(_formatTime(closing)),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Slot duration',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      initialValue: duration,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 1,
                          child: Text('1 hour'),
                        ),
                        DropdownMenuItem(
                          value: 2,
                          child: Text('2 hours'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => duration = value);
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Weekly closing days',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Select the days when this turf will remain closed.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: List.generate(7, (index) {
                        final day = index + 1;
                        final selected = closedDays.contains(day);

                        return FilterChip(
                          label: Text(_weekdays[index]),
                          selected: selected,
                          onSelected: (value) {
                            setDialogState(() {
                              if (value) {
                                closedDays.add(day);
                              } else {
                                closedDays.remove(day);
                              }
                            });
                          },
                        );
                      }),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final openingMinutes =
                        opening.hour * 60 + opening.minute;
                    final closingMinutes =
                        closing.hour * 60 + closing.minute;

                    if (closingMinutes <= openingMinutes) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Closing time must be later than opening time.',
                          ),
                        ),
                      );
                      return;
                    }

                    if (closingMinutes - openingMinutes < duration * 60) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Operating hours are too short for this duration.',
                          ),
                        ),
                      );
                      return;
                    }

                    Navigator.pop(dialogContext);

                    try {
                      await TurfService().updateTurfSchedule(
                        turfId: turf.id,
                        openingTime: _formatTime(opening),
                        closingTime: _formatTime(closing),
                        slotDurationHours: duration,
                        closedDays: closedDays.toList()..sort(),
                      );

                      if (!context.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Turf schedule updated successfully.'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (error) {
                      if (!context.mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            error.toString().replaceFirst('Exception: ', ''),
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  child: const Text('Save Schedule'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Manage Time Slots',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: StreamBuilder<List<Turf>>(
        stream: TurfService().getOwnerTurfs(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load turfs: ${snapshot.error}'),
            );
          }

          final turfs = snapshot.data ?? [];

          if (turfs.isEmpty) {
            return const Center(
              child: Text('You have not added any turfs yet.'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Set operating hours, booking duration and weekly closing days '
                    'for each of your turfs.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ...turfs.map((turf) {
                final closedNames = turf.closedDays
                    .where((day) => day >= 1 && day <= 7)
                    .map((day) => _weekdays[day - 1])
                    .toList();

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          turf.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${turf.openingTime} - ${turf.closingTime}',
                        ),
                        Text(
                          'Slot duration: ${turf.slotDurationHours} hour(s)',
                        ),
                        Text(
                          'Closed: ${closedNames.isEmpty ? 'None' : closedNames.join(', ')}',
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _editSchedule(context, turf),
                            icon: const Icon(Icons.edit_calendar),
                            label: const Text('Edit Schedule'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
