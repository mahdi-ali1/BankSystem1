import 'package:flutter/material.dart';
import 'api_service.dart';

class KycPage extends StatefulWidget {
  final int userId; // ✅ now we use int instead of username
  const KycPage({required this.userId, super.key});

  @override
  State<KycPage> createState() => _KycPageState();
}

class _KycPageState extends State<KycPage> with SingleTickerProviderStateMixin {
  TabController? _tabController;

  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _countryController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  DateTime? dob;
  bool isLoading = true;
  bool isLocked = false;
  Map<String, dynamic>? kycData;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadKyc();
  }

  Future<void> _loadKyc() async {
    setState(() => isLoading = true);

    final data = await ApiService().getKycByUserId(widget.userId);

    if (data != null && data['userId'] != null) {
      kycData = data;
      _firstNameController.text = data['firstName'] ?? '';
      _lastNameController.text = data['lastName'] ?? '';
      dob = data['dateOfBirth'] != null
          ? DateTime.tryParse(data['dateOfBirth'])
          : null;
      _dobController.text = dob != null
          ? dob!.toLocal().toString().split(' ')[0]
          : '';
      _countryController.text = data['country'] ?? '';
      _addressController.text = data['address'] ?? '';
      _phoneController.text = data['phoneNumber'] ?? '';
      isLocked = true;
      _tabController!.animateTo(2);
    } else {
      _clearFields();
    }

    setState(() => isLoading = false);
  }

  void _clearFields() {
    _firstNameController.clear();
    _lastNameController.clear();
    _dobController.clear();
    _countryController.clear();
    _addressController.clear();
    _phoneController.clear();
    dob = null;
    kycData = null;
    isLocked = false;
  }

  bool _validateStep1() =>
      _firstNameController.text.isNotEmpty &&
      _lastNameController.text.isNotEmpty &&
      dob != null;

  bool _validateStep2() =>
      _countryController.text.isNotEmpty &&
      _addressController.text.isNotEmpty &&
      _phoneController.text.isNotEmpty;

  Future<void> _submitKyc() async {
    if (_validateStep1() && _validateStep2()) {
      bool success;
      if (kycData != null) {
        // ✅ Update existing KYC
        success = await ApiService().updateKyc(
          widget.userId,
          _firstNameController.text,
          _lastNameController.text,
          dob!.toIso8601String(),
          _countryController.text,
          _addressController.text,
          _phoneController.text,
        );
      } else {
        // ✅ Submit new KYC
        success = await ApiService().submitKyc({
          'UserId': widget.userId,
          'FirstName': _firstNameController.text,
          'LastName': _lastNameController.text,
          'DateOfBirth': dob!.toIso8601String().split('T')[0],
          'Country': _countryController.text,
          'Address': _addressController.text,
          'PhoneNumber': _phoneController.text,
        });
      }

      if (success) {
        await _loadKyc();
        _tabController!.animateTo(2);
      } else {
        _showMessage("Failed to submit KYC");
      }
    } else {
      _showMessage("Please fill all fields");
    }
  }

  Future<void> _updateKyc() async {
    if (kycData != null) {
      _firstNameController.text = kycData!['firstName'] ?? '';
      _lastNameController.text = kycData!['lastName'] ?? '';
      _countryController.text = kycData!['country'] ?? '';
      _addressController.text = kycData!['address'] ?? '';
      _phoneController.text = kycData!['phoneNumber'] ?? '';
      dob = DateTime.tryParse(kycData!['dateOfBirth'] ?? '');
      _dobController.text = dob != null
          ? dob!.toLocal().toString().split(' ')[0]
          : '';

      setState(() {
        isLocked = false;
        _tabController?.animateTo(0);
      });
    }
  }

  _deleteKyc() async {
  final success = await ApiService().deleteKyc(widget.userId);
  if (success) {
    _clearFields();
    _tabController?.animateTo(0);
    setState(() {
      isLocked = false; // unlock tabs
    });
  } else {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text("Failed to delete KYC")));
  }
}


  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("KYC"),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: "Step 1"),
            Tab(text: "Step 2"),
            Tab(text: "Summary"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const NeverScrollableScrollPhysics(),
        children: [_buildStep1(), _buildStep2(), _buildSummary()],
      ),
    );
  }

  Widget _buildStep1() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _firstNameController,
            decoration: const InputDecoration(labelText: "First Name"),
            enabled: !isLocked,
          ),
          TextField(
            controller: _lastNameController,
            decoration: const InputDecoration(labelText: "Last Name"),
            enabled: !isLocked,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  dob != null
                      ? dob!.toLocal().toString().split(' ')[0]
                      : "No date selected",
                ),
              ),
              TextButton(
                onPressed: isLocked
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: dob ?? DateTime(2000, 1, 1),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() {
                            dob = picked;
                            _dobController.text = dob!
                                .toLocal()
                                .toString()
                                .split(' ')[0];
                          });
                        }
                      },
                child: const Text("Pick Date"),
              ),
            ],
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: () {
              if (_validateStep1()) {
                _tabController!.animateTo(1);
              } else {
                _showMessage("Please fill all fields");
              }
            },
            child: const Text("Next"),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _countryController,
            decoration: const InputDecoration(labelText: "Country"),
            enabled: !isLocked,
          ),
          TextField(
            controller: _addressController,
            decoration: const InputDecoration(labelText: "Address"),
            enabled: !isLocked,
          ),
          TextField(
            controller: _phoneController,
            decoration: const InputDecoration(labelText: "Phone Number"),
            enabled: !isLocked,
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _tabController!.animateTo(0),
                  child: const Text("Previous"),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _submitKyc,
                  child: const Text("Submit"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("User ID: ${widget.userId}"),
          Text("First Name: ${_firstNameController.text}"),
          Text("Last Name: ${_lastNameController.text}"),
          Text("Date of Birth: ${_dobController.text}"),
          Text("Country: ${_countryController.text}"),
          Text("Address: ${_addressController.text}"),
          Text("Phone: ${_phoneController.text}"),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _updateKyc,
                  child: const Text("Update"),
                ),
              ),
              const SizedBox(width: 16),
              IconButton(
                onPressed: _deleteKyc,
                icon: const Icon(Icons.clear, color: Colors.red),
                iconSize: 40,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
