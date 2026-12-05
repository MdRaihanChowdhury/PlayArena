import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../data/services/turf_service.dart';

class AddTurfScreen extends StatefulWidget {
  const AddTurfScreen({super.key});

  @override
  State<AddTurfScreen> createState() => _AddTurfScreenState();
}

class _AddTurfScreenState extends State<AddTurfScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = TurfService();

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();

  final List<String> _availableSports = [
    'Football',
    'Cricket',
    'Badminton',
    'Basketball',
    'Tennis',
  ];

  final List<String> _availableAmenities = [
    'Parking',
    'Washroom',
    'Changing Room',
    'Floodlights',
    'Seating Area',
    'Drinking Water',
  ];

  final Set<String> _selectedSports = {};
  final Set<String> _selectedAmenities = {};

  TimeOfDay _openingTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _closingTime = const TimeOfDay(hour: 23, minute: 0);

  bool _isSaving = false;

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _selectTime(bool isOpening) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: isOpening ? _openingTime : _closingTime,
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (isOpening) {
        _openingTime = selected;
      } else {
        _closingTime = selected;
      }
    });
  }

  Future<void> _submitTurf() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSports.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one sport.')),
      );
      return;
    }

    if (_formatTime(_openingTime) == _formatTime(_closingTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Opening and closing times cannot be the same.'),
        ),
      );
      return;
    }

    final price = int.tryParse(_priceController.text.trim());

    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid hourly price.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _service.createTurf(
        name: _nameController.text,
        address: _addressController.text,
        city: _cityController.text,
        description: _descriptionController.text,
        sports: _selectedSports.toList(),
        amenities: _selectedAmenities.toList(),
        pricePerHour: price,
        openingTime: _formatTime(_openingTime),
        closingTime: _formatTime(_closingTime),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Turf submitted successfully for approval!'),
          backgroundColor: Colors.green,
        ),
      );

      context.pop();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String validationMessage,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return validationMessage;
        }
        return null;
      },
    );
  }

  Widget _buildSelectionChips({
    required List<String> options,
    required Set<String> selected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: options.map((option) {
        final isSelected = selected.contains(option);

        return FilterChip(
          label: Text(option),
          selected: isSelected,
          onSelected: (value) {
            setState(() {
              if (value) {
                selected.add(option);
              } else {
                selected.remove(option);
              }
            });
          },
        );
      }).toList(),
    );
  }

  Widget _buildTimeTile({
    required String label,
    required TimeOfDay time,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.access_time, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    time.format(context),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add New Turf')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Turf Information',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 18),
              _buildTextField(
                label: 'Turf Name',
                controller: _nameController,
                validationMessage: 'Enter turf name',
              ),
              const SizedBox(height: 14),
              _buildTextField(
                label: 'Full Address',
                controller: _addressController,
                validationMessage: 'Enter turf address',
              ),
              const SizedBox(height: 14),
              _buildTextField(
                label: 'City',
                controller: _cityController,
                validationMessage: 'Enter city',
              ),
              const SizedBox(height: 14),
              _buildTextField(
                label: 'Description',
                controller: _descriptionController,
                validationMessage: 'Enter turf description',
                maxLines: 4,
              ),
              const SizedBox(height: 24),
              const Text(
                'Available Sports',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              _buildSelectionChips(
                options: _availableSports,
                selected: _selectedSports,
              ),
              const SizedBox(height: 24),
              const Text(
                'Amenities',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              _buildSelectionChips(
                options: _availableAmenities,
                selected: _selectedAmenities,
              ),
              const SizedBox(height: 24),
              _buildTextField(
                label: 'Price Per Hour (BDT)',
                controller: _priceController,
                validationMessage: 'Enter hourly price',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 24),
              const Text(
                'Operating Hours',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildTimeTile(
                    label: 'Opening Time',
                    time: _openingTime,
                    onTap: () => _selectTime(true),
                  ),
                  const SizedBox(width: 12),
                  _buildTimeTile(
                    label: 'Closing Time',
                    time: _closingTime,
                    onTap: () => _selectTime(false),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _isSaving ? null : _submitTurf,
                  child: _isSaving
                      ? const CircularProgressIndicator()
                      : const Text(
                          'Submit Turf for Approval',
                          style: TextStyle(fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Your turf will remain pending until an administrator approves it.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
