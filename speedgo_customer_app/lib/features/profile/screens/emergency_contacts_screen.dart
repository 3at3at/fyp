import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../config/api_constants.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  List<Map<String, dynamic>> _contacts = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _loadEmergencyContacts();
    _testHttpMethods(); // Add this line to test HTTP methods
  }

  Future<void> _loadEmergencyContacts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        print('Token found: ${token.substring(0, 20)}...');
        final response = await http.get(
          Uri.parse('${ApiConstants.baseUrl}/emergency-contacts'),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        );
        print('Response status: ${response.statusCode}');
        print('Response body: ${response.body}');

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          setState(() {
            _contacts = List<Map<String, dynamic>>.from(data['contacts'] ?? []);
            _isLoading = false;
          });
        } else {
          final errorData = jsonDecode(response.body);
          setState(() {
            _error =
                'Failed to load emergency contacts: ${errorData['message'] ?? 'Unknown error'} (Status: ${response.statusCode})';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() {
        _error = 'Error loading emergency contacts: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF121212)
              : const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E1E1E)
                : Colors.white,
        elevation: 0,
        title: Text(
          'Emergency Contacts',
          style: TextStyle(
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF2C3E50),
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(
            Icons.arrow_back,
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF2C3E50),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _showAddContactDialog(),
            icon: const Icon(Icons.add, color: Color(0xFF3498DB)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body:
          _isLoading
              ? _buildLoadingState()
              : _error.isNotEmpty
              ? _buildErrorState()
              : _buildContactsList(),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3498DB)),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFE74C3C).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline,
              color: Color(0xFFE74C3C),
              size: 48,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Error',
            style: TextStyle(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : const Color(0xFF2C3E50),
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error,
            style: TextStyle(
              color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withOpacity(0.7)
                      : const Color(0xFF7F8C8D),
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadEmergencyContacts,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3498DB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Try Again',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactsList() {
    if (_contacts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF7F8C8D).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.contacts,
                color: Color(0xFF7F8C8D),
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Emergency Contacts',
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : const Color(0xFF2C3E50),
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add emergency contacts for safety',
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : const Color(0xFF7F8C8D),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showAddContactDialog(),
                  icon: const Icon(Icons.add, color: Colors.white),
                  label: const Text(
                    'Add Contact',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3498DB),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadEmergencyContacts,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _contacts.length,
        itemBuilder: (context, index) {
          final contact = _contacts[index];
          return _buildContactCard(contact, index);
        },
      ),
    );
  }

  Widget _buildContactCard(Map<String, dynamic> contact, int index) {
    print('Building contact card: $contact');
    final name = contact['name'] ?? 'Unknown';
    final phone = contact['phone'] ?? 'No phone';
    final relationship = contact['relationship'] ?? 'Contact';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E1E1E)
                : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.black.withOpacity(0.3)
                    : const Color(0xFF2C3E50).withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFE74C3C).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.emergency,
            color: Color(0xFFE74C3C),
            size: 24,
          ),
        ),
        title: Text(
          name,
          style: TextStyle(
            color:
                Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF2C3E50),
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              phone,
              style: TextStyle(
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : const Color(0xFF7F8C8D),
                fontSize: 14,
              ),
            ),
            Text(
              relationship,
              style: const TextStyle(
                color: Color(0xFF3498DB),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Call button
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF27AE60),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF27AE60).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(Icons.call, color: Colors.white, size: 22),
                onPressed: () => _makePhoneCall(phone),
                tooltip: 'Call $name',
                style: IconButton.styleFrom(padding: const EdgeInsets.all(12)),
              ),
            ),
            const SizedBox(width: 8),
            // More options menu
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withOpacity(0.7)
                        : const Color(0xFF7F8C8D),
              ),
              onSelected: (value) {
                print(
                  'Menu item selected: $value for contact: ${contact['id']}',
                );
                if (value == 'edit') {
                  _showEditContactDialog(contact, index);
                } else if (value == 'delete') {
                  _showDeleteContactDialog(contact, index);
                }
              },
              itemBuilder:
                  (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit, color: Color(0xFF3498DB), size: 20),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete,
                            color: Color(0xFFE74C3C),
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text('Delete'),
                        ],
                      ),
                    ),
                  ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddContactDialog() {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final relationshipController = TextEditingController();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Add Emergency Contact',
            style: TextStyle(
              color: Color(0xFF2C3E50),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Name *',
                  border: OutlineInputBorder(),
                  hintText: 'Enter full name',
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  border: OutlineInputBorder(),
                  hintText: 'e.g., 03 123 456',
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: relationshipController,
                decoration: const InputDecoration(
                  labelText: 'Relationship',
                  border: OutlineInputBorder(),
                  hintText: 'e.g., Father, Mother, Friend',
                ),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF7F8C8D)),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _addContact(
                  nameController.text,
                  phoneController.text,
                  relationshipController.text,
                );
              },
              child: const Text(
                'Add',
                style: TextStyle(
                  color: Color(0xFF3498DB),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showEditContactDialog(Map<String, dynamic> contact, int index) {
    print('Showing edit dialog for contact: ${contact['id']}');
    final nameController = TextEditingController(text: contact['name']);
    final phoneController = TextEditingController(text: contact['phone']);
    final relationshipController = TextEditingController(
      text: contact['relationship'],
    );

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Edit Emergency Contact',
            style: TextStyle(
              color: Color(0xFF2C3E50),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Name *',
                  border: OutlineInputBorder(),
                  hintText: 'Enter full name',
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  border: OutlineInputBorder(),
                  hintText: 'e.g., 03 123 456',
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: relationshipController,
                decoration: const InputDecoration(
                  labelText: 'Relationship',
                  border: OutlineInputBorder(),
                  hintText: 'e.g., Father, Mother, Friend',
                ),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF7F8C8D)),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _updateContact(
                  contact['id'],
                  nameController.text,
                  phoneController.text,
                  relationshipController.text,
                );
              },
              child: const Text(
                'Update',
                style: TextStyle(
                  color: Color(0xFF3498DB),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteContactDialog(Map<String, dynamic> contact, int index) {
    print('Showing delete dialog for contact: ${contact['id']}');
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Delete Contact',
            style: TextStyle(
              color: Color(0xFFE74C3C),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Are you sure you want to delete ${contact['name']}?',
            style: const TextStyle(color: Color(0xFF2C3E50), fontSize: 16),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF7F8C8D)),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteContact(contact['id']);
              },
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Color(0xFFE74C3C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addContact(
    String name,
    String phone,
    String relationship,
  ) async {
    // Flutter validation
    if (name.trim().isEmpty) {
      _showError('Please enter a name');
      return;
    }

    if (phone.trim().isEmpty) {
      _showError('Please enter a phone number');
      return;
    }

    // Basic phone number validation
    String cleanPhone = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleanPhone.length < 8) {
      _showError('Please enter a valid phone number');
      return;
    }

    // Name length validation
    if (name.trim().length > 255) {
      _showError('Name is too long (maximum 255 characters)');
      return;
    }

    // Relationship length validation
    if (relationship.trim().length > 100) {
      _showError('Relationship is too long (maximum 100 characters)');
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        print('Adding contact with token: ${token.substring(0, 20)}...');
        final requestBody = jsonEncode({
          'name': name.trim(),
          'phone': phone.trim(),
          'relationship':
              relationship.trim().isEmpty ? 'Contact' : relationship.trim(),
        });
        print('Request body: $requestBody');

        final response = await http.post(
          Uri.parse('${ApiConstants.baseUrl}/emergency-contacts'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: requestBody,
        );
        print('Add contact response status: ${response.statusCode}');
        print('Add contact response body: ${response.body}');

        if (response.statusCode == 201) {
          _showSuccess('Contact added successfully');
          _loadEmergencyContacts();
        } else {
          final data = jsonDecode(response.body);
          _showError(
            'Failed to add contact: ${data['message'] ?? 'Unknown error'} (Status: ${response.statusCode})',
          );
        }
      }
    } catch (e) {
      _showError('Error adding contact: $e');
    }
  }

  Future<void> _updateContact(
    dynamic id,
    String name,
    String phone,
    String relationship,
  ) async {
    // Flutter validation
    if (name.trim().isEmpty) {
      _showError('Please enter a name');
      return;
    }

    if (phone.trim().isEmpty) {
      _showError('Please enter a phone number');
      return;
    }

    // Basic phone number validation
    String cleanPhone = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleanPhone.length < 8) {
      _showError('Please enter a valid phone number');
      return;
    }

    // Name length validation
    if (name.trim().length > 255) {
      _showError('Name is too long (maximum 255 characters)');
      return;
    }

    // Relationship length validation
    if (relationship.trim().length > 100) {
      _showError('Relationship is too long (maximum 100 characters)');
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        print('Updating contact with ID: $id');
        print('Update contact token: ${token.substring(0, 20)}...');

        final requestBody = jsonEncode({
          'name': name.trim(),
          'phone': phone.trim(),
          'relationship':
              relationship.trim().isEmpty ? 'Contact' : relationship.trim(),
        });
        print('Update request body: $requestBody');

        print(
          'Sending PUT request to: ${ApiConstants.baseUrl}/emergency-contacts/$id',
        );
        final response = await http.put(
          Uri.parse('${ApiConstants.baseUrl}/emergency-contacts/$id'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: requestBody,
        );
        print('Update contact response status: ${response.statusCode}');
        print('Update contact response body: ${response.body}');

        if (response.statusCode == 200) {
          _showSuccess('Contact updated successfully');
          _loadEmergencyContacts();
        } else {
          final data = jsonDecode(response.body);
          _showError(
            'Failed to update contact: ${data['message'] ?? 'Unknown error'} (Status: ${response.statusCode})',
          );
        }
      }
    } catch (e) {
      _showError('Error updating contact: $e');
    }
  }

  Future<void> _deleteContact(dynamic id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token != null) {
        print('Deleting contact with ID: $id');
        print('Delete contact token: ${token.substring(0, 20)}...');

        // Test authentication first
        try {
          final authTestResponse = await http.get(
            Uri.parse('${ApiConstants.baseUrl}/test-auth'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          );
          print(
            'Auth test response: ${authTestResponse.statusCode} - ${authTestResponse.body}',
          );
        } catch (e) {
          print('Auth test error: $e');
        }

        print(
          'Sending DELETE request to: ${ApiConstants.baseUrl}/emergency-contacts/$id',
        );
        final response = await http.delete(
          Uri.parse('${ApiConstants.baseUrl}/emergency-contacts/$id'),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        );
        print('Delete contact response status: ${response.statusCode}');
        print('Delete contact response body: ${response.body}');

        if (response.statusCode == 200) {
          _showSuccess('Contact deleted successfully');
          _loadEmergencyContacts();
        } else {
          final data = jsonDecode(response.body);
          _showError(
            'Failed to delete contact: ${data['message'] ?? 'Unknown error'} (Status: ${response.statusCode})',
          );
        }
      }
    } catch (e) {
      _showError('Error deleting contact: $e');
    }
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF27AE60),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFE74C3C),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // Make phone call method
  Future<void> _makePhoneCall(String phoneNumber) async {
    // Validate phone number
    if (phoneNumber.isEmpty) {
      _showError('Phone number is empty');
      return;
    }

    // Show confirmation dialog
    bool? shouldCall = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF27AE60).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.emergency,
                  color: Color(0xFF27AE60),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Call Emergency Contact',
                  style: TextStyle(
                    color: Color(0xFF2C3E50),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Are you sure you want to call this emergency contact?',
                style: TextStyle(color: Color(0xFF2C3E50), fontSize: 16),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE9ECEF)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.phone, color: Color(0xFF27AE60), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      phoneNumber,
                      style: const TextStyle(
                        color: Color(0xFF2C3E50),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF7F8C8D)),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.call, color: Colors.white),
              label: const Text(
                'Call Now',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF27AE60),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldCall != true) return;

    try {
      // Format the phone number
      String formattedNumber = _formatPhoneNumber(phoneNumber);

      print('Attempting to call: $formattedNumber');

      // Create the phone URI
      final Uri phoneUri = Uri.parse('tel:$formattedNumber');

      // Try to launch the phone dialer directly
      final bool launched = await launchUrl(phoneUri);

      if (launched) {
        print('Phone dialer launched successfully');
        return;
      } else {
        print('Failed to launch phone dialer');
        _showCallFallbackDialog(formattedNumber);
      }
    } catch (e) {
      print('Call error: $e');
      _showError('Error making phone call: $e');
    }
  }

  // Format phone number for local dialing (without country code)
  String _formatPhoneNumber(String phoneNumber) {
    String formattedNumber = phoneNumber.trim();

    // Remove any spaces, dashes, or other characters first
    formattedNumber = formattedNumber.replaceAll(RegExp(r'[\s\-\(\)]'), '');

    // Handle different formats and return local number
    if (formattedNumber.startsWith('+')) {
      // If it has a country code, remove it and return local number
      if (formattedNumber.startsWith('+961')) {
        return formattedNumber.substring(4); // Remove +961
      } else {
        return formattedNumber.substring(1); // Remove + and return rest
      }
    } else if (formattedNumber.startsWith('00')) {
      // If it starts with 00, remove it
      return formattedNumber.substring(2);
    } else if (formattedNumber.startsWith('961')) {
      // If it starts with 961, remove it
      return formattedNumber.substring(3);
    } else if (formattedNumber.startsWith('0')) {
      // If it starts with 0, keep it as is (local format)
      return formattedNumber;
    } else {
      // Otherwise, return as is
      return formattedNumber;
    }
  }

  // Show fallback dialog when call fails
  void _showCallFallbackDialog(String phoneNumber) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE74C3C).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.warning,
                  color: Color(0xFFE74C3C),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Call Failed',
                  style: TextStyle(
                    color: Color(0xFF2C3E50),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unable to launch phone dialer automatically.',
                style: TextStyle(color: Color(0xFF2C3E50), fontSize: 16),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE9ECEF)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.phone, color: Color(0xFF3498DB), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        phoneNumber,
                        style: const TextStyle(
                          color: Color(0xFF2C3E50),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        // Copy to clipboard
                        Clipboard.setData(ClipboardData(text: phoneNumber));
                        _showSuccess('Phone number copied to clipboard');
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.copy, color: Color(0xFF3498DB)),
                      tooltip: 'Copy number',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Please copy the number and call manually, or try again.',
                style: TextStyle(color: Color(0xFF7F8C8D), fontSize: 14),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Close',
                style: TextStyle(color: Color(0xFF7F8C8D)),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                // Try one more time with a different approach
                _tryAlternativeCall(phoneNumber);
              },
              icon: const Icon(Icons.refresh, color: Colors.white),
              label: const Text(
                'Try Again',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3498DB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Alternative call method
  Future<void> _tryAlternativeCall(String phoneNumber) async {
    try {
      print('Trying alternative call method with: $phoneNumber');

      final Uri phoneUri = Uri.parse('tel:$phoneNumber');
      final bool launched = await launchUrl(phoneUri);

      if (launched) {
        print('Alternative method succeeded');
        return;
      } else {
        print('Alternative method failed');
        _showError(
          'Unable to launch phone dialer. Please call manually: $phoneNumber',
        );
      }
    } catch (e) {
      print('Alternative call failed: $e');
      _showError(
        'Unable to launch phone dialer. Please call manually: $phoneNumber',
      );
    }
  }

  // Test HTTP methods
  Future<void> _testHttpMethods() async {
    try {
      print('Testing HTTP methods...');

      // Test PUT
      final putResponse = await http.put(
        Uri.parse('${ApiConstants.baseUrl}/test-put'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'test': 'data'}),
      );
      print(
        'PUT test response: ${putResponse.statusCode} - ${putResponse.body}',
      );

      // Test DELETE
      final deleteResponse = await http.delete(
        Uri.parse('${ApiConstants.baseUrl}/test-delete'),
        headers: {'Accept': 'application/json'},
      );
      print(
        'DELETE test response: ${deleteResponse.statusCode} - ${deleteResponse.body}',
      );

      // Test emergency contacts routes
      final emergencyUpdateResponse = await http.put(
        Uri.parse('${ApiConstants.baseUrl}/test-emergency-update/123'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'name': 'Test', 'phone': '1234567890'}),
      );
      print(
        'Emergency update test response: ${emergencyUpdateResponse.statusCode} - ${emergencyUpdateResponse.body}',
      );

      final emergencyDeleteResponse = await http.delete(
        Uri.parse('${ApiConstants.baseUrl}/test-emergency-delete/123'),
        headers: {'Accept': 'application/json'},
      );
      print(
        'Emergency delete test response: ${emergencyDeleteResponse.statusCode} - ${emergencyDeleteResponse.body}',
      );
    } catch (e) {
      print('HTTP method test error: $e');
    }
  }
}
