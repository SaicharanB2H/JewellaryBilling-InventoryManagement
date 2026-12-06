import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../models/inventory_item.dart';
import '../../providers/inventory_provider.dart';
import 'label_preview_screen.dart';

class AddItemScreen extends StatefulWidget {
  final InventoryItem? item;

  const AddItemScreen({super.key, this.item});

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final String _requestId = const Uuid().v4();
  final _formKey = GlobalKey<FormState>();
  final _grossWeightController = TextEditingController();
  final _netWeightController = TextEditingController();
  final _stoneWeightController = TextEditingController();
  final _makingChargeController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _locationController = TextEditingController();

  String _selectedCategory = ItemCategory.ring;
  String _selectedMaterial = ItemMaterial.gold;
  String _selectedPurity = ItemPurity.k22;
  String _selectedStatus = ItemStatus.inStock;
  String? _photoPath;
  bool _photoRemoved = false;
  bool _isLoading = false;

  bool get _isEditing => widget.item != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.item;
    if (existing != null) {
      _selectedCategory = existing.category;
      _selectedMaterial = existing.material;
      _selectedPurity = existing.purity;
      _selectedStatus = existing.status;
      _grossWeightController.text = existing.grossWeight.toString();
      _netWeightController.text = existing.netWeight.toString();
      _stoneWeightController.text = existing.stoneWeight.toString();
      _makingChargeController.text = existing.makingCharge.toString();
      _quantityController.text = existing.quantity.toString();
      _locationController.text = existing.location;
      _photoPath = existing.photoPath;
    } else {
      // Set default purity based on material
      _updatePurityOptions();
    }
  }

  void _updatePurityOptions() {
    final purities = ItemPurity.getPuritiesForMaterial(_selectedMaterial);
    if (purities.isNotEmpty && !purities.contains(_selectedPurity)) {
      _selectedPurity = purities.first;
    }
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      setState(() {
        _photoPath = image.path;
        _photoRemoved = false;
      });
    }
  }

  Future<void> _saveItem() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final provider = Provider.of<InventoryProvider>(context, listen: false);

      final grossWeight = double.parse(_grossWeightController.text.trim());
      final netWeight = double.parse(_netWeightController.text.trim());
      final stoneWeightText = _stoneWeightController.text.trim();
      final stoneWeight = stoneWeightText.isEmpty
          ? 0.0
          : double.parse(stoneWeightText);
      final makingCharge = double.parse(_makingChargeController.text.trim());
      final quantity = int.parse(_quantityController.text.trim());
      final location = _locationController.text.trim();

      if (_isEditing) {
        final existing = widget.item!;
        final success = await provider.updateInventoryItem(
          uid: existing.uid,
          category: _selectedCategory,
          material: _selectedMaterial,
          purity: _selectedPurity,
          grossWeight: grossWeight,
          netWeight: netWeight,
          stoneWeight: stoneWeight,
          makingCharge: makingCharge,
          quantity: quantity,
          location: location,
          status: _selectedStatus,
          photoPath: _photoPath,
          clearPhoto: _photoRemoved,
        );

        if (!mounted) return;

        if (success) {
          InventoryItem? refreshed;
          for (final candidate in provider.items) {
            if (candidate.uid == existing.uid) {
              refreshed = candidate;
              break;
            }
          }
          final updatedItem =
              refreshed ??
              InventoryItem(
                uid: existing.uid,
                sku: existing.sku,
                category: _selectedCategory,
                material: _selectedMaterial,
                purity: _selectedPurity,
                grossWeight: grossWeight,
                netWeight: netWeight,
                stoneWeight: stoneWeight,
                makingCharge: makingCharge,
                quantity: quantity,
                location: location,
                status: _selectedStatus,
                photoPath: _photoRemoved ? null : _photoPath,
                createdAt: existing.createdAt,
                updatedAt: DateTime.now(),
              );

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Item updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, updatedItem);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(provider.error ?? 'Failed to update item'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final item = await provider.createInventoryItem(
        requestId: _requestId,
        category: _selectedCategory,
        material: _selectedMaterial,
        purity: _selectedPurity,
        grossWeight: grossWeight,
        netWeight: netWeight,
        stoneWeight: stoneWeight,
        makingCharge: makingCharge,
        quantity: quantity,
        location: location,
        photoPath: _photoPath,
      );

      if (!mounted) return;

      if (item != null) {
        // Navigate to label preview
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                LabelPreviewScreen(item: item, autoPrint: true),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to create item'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _grossWeightController.dispose();
    _netWeightController.dispose();
    _stoneWeightController.dispose();
    _makingChargeController.dispose();
    _quantityController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = [
      ...ItemCategory.all,
      if (!ItemCategory.all.contains(_selectedCategory)) _selectedCategory,
    ];
    final materials = [
      ...ItemMaterial.all,
      if (!ItemMaterial.all.contains(_selectedMaterial)) _selectedMaterial,
    ];
    final puritiesForMaterial = ItemPurity.getPuritiesForMaterial(
      _selectedMaterial,
    );
    final purities = [
      ...puritiesForMaterial,
      if (!puritiesForMaterial.contains(_selectedPurity)) _selectedPurity,
    ];
    final statuses = [
      ...ItemStatus.all,
      if (!ItemStatus.all.contains(_selectedStatus)) _selectedStatus,
    ];
    final hasLocalPhoto =
        !kIsWeb &&
        _photoPath != null &&
        _photoPath!.isNotEmpty &&
        File(_photoPath!).existsSync();

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Item' : 'Add New Item')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Category Selection
            _buildSectionTitle('Item Details'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isEditing) ...[
                      TextFormField(
                        initialValue: widget.item!.sku,
                        readOnly: true,
                        enabled: false,
                        decoration: const InputDecoration(
                          labelText: 'SKU ID',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lock_outline),
                          helperText: 'SKU ID cannot be changed',
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Category *',
                        border: OutlineInputBorder(),
                      ),
                      items: categories
                          .map(
                            (category) => DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedCategory = value!;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select a category';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedMaterial,
                            decoration: const InputDecoration(
                              labelText: 'Material *',
                              border: OutlineInputBorder(),
                            ),
                            items: materials
                                .map(
                                  (material) => DropdownMenuItem(
                                    value: material,
                                    child: Text(material),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedMaterial = value!;
                                _updatePurityOptions();
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: ValueKey('purity_$_selectedMaterial'),
                            initialValue: _selectedPurity,
                            decoration: const InputDecoration(
                              labelText: 'Purity *',
                              border: OutlineInputBorder(),
                            ),
                            items: purities
                                .map(
                                  (purity) => DropdownMenuItem(
                                    value: purity,
                                    child: Text(purity),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedPurity = value!;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Weight Details
            _buildSectionTitle('Weight Details'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _grossWeightController,
                            decoration: const InputDecoration(
                              labelText: 'Gross Weight (g) *',
                              border: OutlineInputBorder(),
                              suffixText: 'g',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              final parsed = double.tryParse(value.trim());
                              if (parsed == null || parsed <= 0) {
                                return 'Must be > 0';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _netWeightController,
                            decoration: const InputDecoration(
                              labelText: 'Net Weight (g) *',
                              border: OutlineInputBorder(),
                              suffixText: 'g',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              final parsed = double.tryParse(value.trim());
                              if (parsed == null || parsed <= 0) {
                                return 'Must be > 0';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _stoneWeightController,
                      decoration: const InputDecoration(
                        labelText: 'Stone Weight (g)',
                        border: OutlineInputBorder(),
                        suffixText: 'g',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return null;
                        }
                        final parsed = double.tryParse(value.trim());
                        if (parsed == null || parsed < 0) {
                          return 'Invalid number';
                        }
                        final net = double.tryParse(
                          _netWeightController.text.trim(),
                        );
                        if (net != null && parsed > net) {
                          return 'Cannot exceed net weight';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Pricing & Stock
            _buildSectionTitle('Pricing & Stock'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _makingChargeController,
                      decoration: const InputDecoration(
                        labelText: 'Making Charge (₹) *',
                        border: OutlineInputBorder(),
                        prefixText: '₹ ',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Required';
                        }
                        final parsed = double.tryParse(value.trim());
                        if (parsed == null || parsed < 0) {
                          return 'Invalid amount';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _quantityController,
                            decoration: const InputDecoration(
                              labelText: 'Quantity *',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              final parsed = int.tryParse(value.trim());
                              if (parsed == null || parsed <= 0) {
                                return 'Must be > 0';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _locationController,
                            decoration: const InputDecoration(
                              labelText: 'Location *',
                              border: OutlineInputBorder(),
                              hintText: 'e.g., Display-A1',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    if (_isEditing) ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedStatus,
                        decoration: const InputDecoration(
                          labelText: 'Status *',
                          border: OutlineInputBorder(),
                        ),
                        items: statuses
                            .map(
                              (status) => DropdownMenuItem(
                                value: status,
                                child: Text(ItemStatus.getDisplayName(status)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedStatus = value!;
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Photo (Optional)
            _buildSectionTitle('Photo (Optional)'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (hasLocalPhoto)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_photoPath!),
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black54,
                              ),
                              onPressed: () {
                                setState(() {
                                  _photoPath = null;
                                  _photoRemoved = true;
                                });
                              },
                            ),
                          ),
                        ],
                      )
                    else if (_photoPath != null && _photoPath!.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.photo_outlined),
                        title: Text(
                          _photoPath!.split(RegExp(r'[/\\]')).last,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: const Text(
                          'Photo saved on original device',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Remove photo',
                          onPressed: () {
                            setState(() {
                              _photoPath = null;
                              _photoRemoved = true;
                            });
                          },
                        ),
                      ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.add_photo_alternate),
                      label: Text(
                        _photoPath == null || _photoPath!.isEmpty
                            ? 'Add Photo'
                            : 'Change Photo',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Save Button
            ElevatedButton(
              onPressed: _isLoading ? null : _saveItem,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.green,
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      _isEditing
                          ? 'Save Changes'
                          : 'Save Item & Generate Label',
                      style: const TextStyle(fontSize: 16),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}
