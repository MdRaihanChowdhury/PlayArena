import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import '../../data/services/turf_service.dart';

class AddTurfScreen extends StatefulWidget {
  const AddTurfScreen({super.key});

  @override
  State<AddTurfScreen> createState() => _AddTurfScreenState();
}

class _AddTurfScreenState extends State<AddTurfScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = TurfService();
  final _imagePicker = ImagePicker();

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationUrlController = TextEditingController();

  // Existing Cloudinary configuration.
  static const String _cloudName = 'pbfeocij';
  static const String _uploadPreset = 'playarena_profile';

  XFile? _selectedImage;
  String? _uploadedImageUrl;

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
  bool _isUploadingImage = false;

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _pickImage() async {
    if (_isSaving) return;

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1200,
      );

      if (image == null || !mounted) return;

      setState(() {
        _selectedImage = image;
        _uploadedImageUrl = null;
      });
    } catch (error) {
      if (!mounted) return;

      _showMessage('Could not select image. Please try again.',
          isError: true);
    }
  }

  Future<String> _uploadImageToCloudinary() async {
    if (_selectedImage == null) {
      throw Exception('Please select a turf image.');
    }

    if (mounted) {
      setState(() => _isUploadingImage = true);
    }

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(
          'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
        ),
      );

      request.fields['upload_preset'] = _uploadPreset;

      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          _selectedImage!.path,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      Map<String, dynamic> responseData;

      try {
        responseData = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        throw Exception('Invalid response from image upload service.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorData = responseData['error'];
        final message = errorData is Map
            ? errorData['message']?.toString()
            : null;

        throw Exception(message ?? 'Image upload failed.');
      }

      final imageUrl = responseData['secure_url']?.toString();

      if (imageUrl == null || imageUrl.isEmpty) {
        throw Exception('Image URL was not returned by Cloudinary.');
      }

      _uploadedImageUrl = imageUrl;
      return imageUrl;
    } finally {
      if (mounted) {
        setState(() => _isUploadingImage = false);
      }
    }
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
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    if (_selectedImage == null) {
      _showMessage('Please select a turf image.', isError: true);
      return;
    }

    if (_selectedSports.isEmpty) {
      _showMessage('Please select at least one sport.', isError: true);
      return;
    }

    if (_formatTime(_openingTime) == _formatTime(_closingTime)) {
      _showMessage(
        'Opening and closing times cannot be the same.',
        isError: true,
      );
      return;
    }

    final price = int.tryParse(_priceController.text.trim());

    if (price == null || price <= 0) {
      _showMessage('Enter a valid hourly price.', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Check owner approval before uploading the image.
      await _service.ensureOwnerApproved();

      // Upload the image or reuse an already uploaded image.
      final imageUrl =
          _uploadedImageUrl ?? await _uploadImageToCloudinary();

      // Save turf details to Firestore.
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
        locationUrl: _locationUrlController.text.trim(),
        images: [imageUrl],
      );

      if (!mounted) return;

      _showMessage('Turf submitted successfully for approval!');

      context.pop();
    } catch (error) {
      if (!mounted) return;

      final errorMessage = error.toString();

      if (errorMessage.contains('not approved yet')) {
        _showMessage(
          'Your owner account is not approved yet. '
              'Please wait for admin approval before submitting a turf.',
          isError: true,
        );
      } else if (errorMessage.contains('Only registered turf owners')) {
        _showMessage(
          'Only registered turf owners can submit a turf.',
          isError: true,
        );
      } else if (errorMessage.contains('Please login first')) {
        _showMessage('Please login first.', isError: true);
      } else {
        _showMessage(
          'Unable to submit turf. Please check your connection and try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Turf Image',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: _isSaving ? null : _pickImage,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF4EC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFB7DCC2),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _selectedImage == null
                ? const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_a_photo_outlined,
                  size: 42,
                  color: Color(0xFF176B43),
                ),
                SizedBox(height: 8),
                Text(
                  'Tap to select turf image',
                  style: TextStyle(
                    color: Color(0xFF176B43),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            )
                : Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(_selectedImage!.path),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 45,
                        color: Color(0xFF176B43),
                      ),
                    );
                  },
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.edit,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_selectedImage != null) ...[
          const SizedBox(height: 6),
          Text(
            _selectedImage!.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
            ),
          ),
        ],
        const SizedBox(height: 5),
        Text(
          'Select a clear photo of your turf. It will appear on the Explore page.',
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 12,
          ),
        ),
      ],
    );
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
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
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
          onSelected: _isSaving
              ? null
              : (value) {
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
        onTap: _isSaving ? null : onTap,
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
              Text(
                label,
                style: const TextStyle(color: Colors.grey),
              ),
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
    _locationUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Turf'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Turf Information',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 18),

              _buildImagePicker(),

              const SizedBox(height: 22),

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

              TextFormField(
                controller: _locationUrlController,
                maxLines: 2,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'Google Maps Link or Location',
                  hintText: 'Paste Google Maps link or location text',
                  helperText:
                  'Optional. Paste a Google Maps share link or location name.',
                  prefixIcon: const Icon(Icons.map_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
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
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              _buildSelectionChips(
                options: _availableSports,
                selected: _selectedSports,
              ),

              const SizedBox(height: 24),

              const Text(
                'Amenities',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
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
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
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
                  onPressed: _isSaving || _isUploadingImage
                      ? null
                      : _submitTurf,
                  child: _isSaving || _isUploadingImage
                      ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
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
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
