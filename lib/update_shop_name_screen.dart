import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'database/database_helper.dart';
import 'models/shop_settings.dart';

class UpdateShopNameScreen extends StatefulWidget {
  const UpdateShopNameScreen({super.key});

  @override
  State<UpdateShopNameScreen> createState() => _UpdateShopNameScreenState();
}

class _UpdateShopNameScreenState extends State<UpdateShopNameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  bool _isLoading = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _loadCurrentShopSettings();
  }

  Future<void> _loadCurrentShopSettings() async {
    try {
      final shopSettings = await DatabaseHelper().getShopSettingsAsObject();
      if (shopSettings != null) {
        setState(() {
          _shopNameController.text = shopSettings.shopName;
          _phoneController.text = shopSettings.phone;
          _emailController.text = shopSettings.email ?? '';
        });
      }
    } catch (e) {
      setState(() {
        _message = 'Error loading current settings: $e';
      });
    }
  }

  Future<void> _updateShopName() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _message = '';
      });

      try {
        final dbHelper = DatabaseHelper();
        final currentSettings = await dbHelper.getShopSettingsAsObject();
        
        if (currentSettings != null) {
          final updatedSettings = currentSettings.copyWith(
            shopName: _shopNameController.text,
            phone: _phoneController.text,
            email: _emailController.text.isEmpty ? null : _emailController.text,
            updatedAt: DateTime.now(),
          );
          
          final result = await dbHelper.updateShopSettings(updatedSettings.toMap());
          
          if (result > 0) {
            setState(() {
              _message = 'Shop name updated successfully!';
            });
            
            // Show success message for 2 seconds then pop
            await Future.delayed(const Duration(seconds: 2));
            if (mounted) {
              Navigator.of(context).pop(true); // Return true to indicate success
            }
          } else {
            setState(() {
              _message = 'Failed to update shop name';
            });
          }
        } else {
          setState(() {
            _message = 'No shop settings found';
          });
        }
      } catch (e) {
        setState(() {
          _message = 'Error: $e';
        });
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Update Shop Name'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _shopNameController,
                decoration: const InputDecoration(
                  labelText: 'Shop Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a shop name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email (Optional)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 24),
              if (_message.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _message.contains('Error') || _message.contains('Failed') 
                        ? Colors.red.shade100 
                        : Colors.green.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _message,
                    style: TextStyle(
                      color: _message.contains('Error') || _message.contains('Failed') 
                          ? Colors.red 
                          : Colors.green,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isLoading ? null : _updateShopName,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : const Text(
                        'Update Shop Name',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}