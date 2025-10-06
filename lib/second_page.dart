import 'dart:io';
import 'package:app1/constants.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'main.dart';
import 'api_service.dart';
import 'Kyc_page.dart';
import 'package:excel/excel.dart';
import 'package:permission_handler/permission_handler.dart'; // ✅ added
// ✅ added

class SecondPage extends StatefulWidget {
  final String loggedInUser;
  const SecondPage({required this.loggedInUser, super.key});

  @override
  State<SecondPage> createState() => _SecondPageState();
}

class _SecondPageState extends State<SecondPage> {
  List<dynamic> accounts = [];
  Map<String, dynamic>? selectedAccount;
  Map<String, dynamic>? dashboardData;
  bool isLoadingDashboard = true;
  int _selectedIndex = 0;

  DateTime? _startDate;
  DateTime? _endDate;
  bool biometricEnabled = false;

  File? _pickedImage;
  final ImagePicker _picker = ImagePicker();
  final LocalAuthentication auth = LocalAuthentication();

  List<dynamic> pagedTransactions = [];
  int currentPage = 1;
  final int pageSize = 5;
  bool isLoadingTransactions = false;
  bool hasNextPage = false;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
    _loadDashboard();
    _loadBiometricSetting();
  }

  Future<void> _loadAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt("userId") ?? 0;
    if (userId == 0) return;

    final apiService = ApiService();
    final fetchedAccounts = await apiService.getUserAccounts(userId);
    if (fetchedAccounts != null) {
      setState(() => accounts = fetchedAccounts);
    }
  }

  Future<void> _loadBiometricSetting() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      biometricEnabled = prefs.getBool('biometric_enabled') ?? false;
    });
  }

  void _toggleBiometric(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', value);
    setState(() => biometricEnabled = value);
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_user');
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  Future<void> _loadTransactions(int accountId) async {
    setState(() => isLoadingTransactions = true);
    try {
      final result = await ApiService().getTransactions(
        accountId: accountId,
        pageSize: pageSize,
        pageNumber: currentPage,
        startDate: _startDate,
        endDate: _endDate,
      );

      final transactions = result["transactions"] ?? result["Transactions"] ?? [];

      setState(() {
        pagedTransactions = transactions;
        hasNextPage = transactions.length == pageSize;
      });

      if (transactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No transactions found for this account')),
        );
      }
    } catch (e) {
      setState(() {
        pagedTransactions = [];
        hasNextPage = false;
      });
    } finally {
      setState(() => isLoadingTransactions = false);
    }
  }

  void _onAccountTap(Map<String, dynamic> account) async {
    final accountId = account["id"] ?? account["Id"];
    final details = await ApiService().getAccountDetails(accountId.toString());

    if (details != null) {
      setState(() {
        selectedAccount = details;
        _selectedIndex = 1;
        currentPage = 1;
        pagedTransactions = [];
      });
      await _loadTransactions(accountId);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to load account details ❌")),
      );
    }
  }

  Future<void> _loadDashboard() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt("userId") ?? 0;
    if (userId == 0) {
      setState(() => isLoadingDashboard = false);
      return;
    }
    final apiService = ApiService();
    final data = await apiService.dashboardByUserId(userId);
    setState(() {
      dashboardData = data;
      isLoadingDashboard = false;
    });
  }

  void _showTransactionDetails(Map<String, dynamic> tx) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("${tx["type"]} Details"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Type: ${tx["type"]}"),
            Text("Amount: \$${tx["amount"]}"),
            Text("Date: ${tx["date"]}"),
            if (tx.containsKey("location")) Text("Location: ${tx["location"]}"),
            if (tx.containsKey("note")) Text("Note: ${tx["note"]}"),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _buildDateFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ElevatedButton(
            onPressed: () async {
              DateTime? picked = await showDatePicker(
                context: context,
                initialDate: _startDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setState(() => _startDate = picked);
                if (selectedAccount != null) {
                  currentPage = 1;
                  await _loadTransactions(selectedAccount!["id"]);
                }
              }
            },
            child: Text(
              _startDate == null ? 'Select Start Date' : 'Start: ${_startDate!.toLocal().toString().split(' ')[0]}',
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () async {
              DateTime? picked = await showDatePicker(
                context: context,
                initialDate: _endDate ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setState(() => _endDate = picked);
                if (selectedAccount != null) {
                  currentPage = 1;
                  await _loadTransactions(selectedAccount!["id"]);
                }
              }
            },
            child: Text(
              _endDate == null ? 'Select End Date' : 'End: ${_endDate!.toLocal().toString().split(' ')[0]}',
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () async {
              setState(() {
                _startDate = null;
                _endDate = null;
                currentPage = 1;
              });
              if (selectedAccount != null) {
                await _loadTransactions(selectedAccount!["id"]);
              }
            },
            child: const Text('Clear Filter'),
          ),
        ],
      ),
    );
  }

  // ====================
  // ✅ Export Transactions to Excel (updated to save in Documents)
  // ====================
 Future<void> _exportTransactionsToExcel() async {
  if (selectedAccount == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Please select an account first ❌")),
    );
    return;
  }

  try {
    // Request storage permission
    var status = await Permission.manageExternalStorage.request();
    if (!status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("❌ Storage permission denied")),
      );
      return;
    }

    // 🔹 Fetch all transactions for the selected account
    final accountId = selectedAccount!["id"];
    final allTransactions = await ApiService().getTransactions(
      accountId: accountId,
      pageSize: 1000, // fetch a large number, or implement paging
      pageNumber: 1,
      startDate: _startDate,
      endDate: _endDate,
    );

    List<dynamic> transactions =
        allTransactions["transactions"] ?? allTransactions["Transactions"] ?? [];

    if (transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No transactions found to export ❌")),
      );
      return;
    }

    // Debug
    print("Exporting ${transactions.length} transactions");
    print("First transaction keys: ${transactions[0].keys}");

    // Create Excel
    var excel = Excel.createExcel();
    Sheet sheet = excel['Transactions'];

    // Header
    sheet.merge(CellIndex.indexByString("A1"), CellIndex.indexByString("D1"));
      sheet.cell(CellIndex.indexByString("A1")).value = "💰 Transaction Page";
      sheet.cell(CellIndex.indexByString("A1")).cellStyle = CellStyle(
        bold: true,
        fontSize: 18,
        horizontalAlign: HorizontalAlign.Center,
      );
    sheet.appendRow(["Type", "Amount", "Date", "Description"]);

    // Append all transactions
    for (var tx in transactions) {
      sheet.appendRow([
        tx["type"] ?? tx["Type"] ?? "",
        tx["amount"] ?? tx["Amount"] ?? "",
        tx["date"] ?? tx["Date"] ?? "",
        tx["description"] ?? tx["Description"] ?? "",
      ]);
    }

    // Save to Downloads folder
    Directory downloadsDir = Directory("/storage/emulated/0/Download");
    if (!downloadsDir.existsSync()) downloadsDir.createSync(recursive: true);

    final filePath =
        "${downloadsDir.path}/Transaction_Page_${DateTime.now().millisecondsSinceEpoch}.xlsx";
    final file = File(filePath);
    await file.writeAsBytes(excel.encode()!);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("✅ Excel saved in Downloads:\n$filePath")),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("⚠️ Failed to export: $e")),
    );
  }
}

  //====================
  // Tabs
  //====================
  Widget _buildUserList() {
    if (accounts.isEmpty) return const Center(child: Text("No accounts found"));
    return ListView.builder(
      itemCount: accounts.length,
      itemBuilder: (context, index) {
        final account = accounts[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            leading: const Icon(Icons.account_balance_wallet, color: Colors.blueAccent),
            title: Text("Account: ${account["accountNumber"] ?? ""}", style: Theme.of(context).textTheme.bodyMedium),
            subtitle: Text("Balance: \$${account["balance"] ?? 0}", style: Theme.of(context).textTheme.bodyMedium),
            onTap: () => _onAccountTap(account),
          ),
        );
      },
    );
  }

  Widget _buildUserDetails() {
    if (selectedAccount == null) return const Center(child: Text("Select an account from Accounts tab"));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Logged in as: ${widget.loggedInUser}", style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          Text("Account Number: ${selectedAccount?["accountNumber"] ?? ""}", style: Theme.of(context).textTheme.bodyMedium),
          Text("Balance: \$${selectedAccount?["balance"] ?? 0}", style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          _buildDateFilter(),
          const SizedBox(height: 10),
          SizedBox(
            height: 300,
            child: isLoadingTransactions
                ? const Center(child: CircularProgressIndicator())
                : pagedTransactions.isEmpty
                    ? Center(child: Text('No transactions found', style: Theme.of(context).textTheme.bodyMedium))
                    : ListView.builder(
                        itemCount: pagedTransactions.length,
                        itemBuilder: (context, index) {
                          final tx = pagedTransactions[index];
                          final isCredit = tx["type"]?.toLowerCase() == "credit";
                          return ListTile(
                            leading: Icon(isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                                color: isCredit ? Colors.green : Colors.red),
                            title: Text("${isCredit ? "Deposit" : "Withdraw"} \$${tx["amount"]}",
                                style: Theme.of(context).textTheme.bodyMedium),
                            subtitle: Text("${tx["date"]}\n${tx["description"] ?? ""}",
                                style: Theme.of(context).textTheme.bodyMedium),
                            onTap: () => _showTransactionDetails(tx),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ElevatedButton(
                onPressed: currentPage > 1
                    ? () async {
                        setState(() => currentPage--);
                        await _loadTransactions(selectedAccount!["id"]);
                      }
                    : null,
                child: Text("Previous", style: Theme.of(context).textTheme.bodyMedium),
              ),
              ElevatedButton(
                onPressed: hasNextPage
                    ? () async {
                        setState(() => currentPage++);
                        await _loadTransactions(selectedAccount!["id"]);
                      }
                    : null,
                child: Text("Next", style: Theme.of(context).textTheme.bodyMedium),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _exportTransactionsToExcel,
            icon: const Icon(Icons.file_download),
            label: Text("Export to Excel", style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            title: Text("Enable Biometric Login", style: Theme.of(context).textTheme.bodyMedium),
            value: biometricEnabled,
            onChanged: _toggleBiometric,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: Text("Logout", style: Theme.of(context).textTheme.bodyMedium),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final userId = prefs.getInt("userId");
              if (userId != null) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => KycPage(userId: userId)));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("User ID not found ❌")),
                );
              }
            },
            icon: const Icon(Icons.file_copy),
            label: Text("KYC", style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    if (isLoadingDashboard) return const Center(child: CircularProgressIndicator());
    if (dashboardData == null) return const Center(child: Text("No dashboard data found ❌"));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: ListTile(
              leading: const Icon(Icons.person, color: Colors.blue),
              title: Text("User: ${dashboardData!["userName"] ?? ""}", style:AppTextStyles.desgin1),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: ListTile(
              leading: const Icon(Icons.account_balance, color: Colors.green),
              title: Text(
                "Number of Accounts",
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              trailing: Text(
                "${dashboardData!["numberOfAccounts"] ?? 0}",
                style: AppTextStyles.desgin2,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: ListTile(
              leading: const Icon(Icons.monetization_on, color: Colors.orange),
              title:  Text("Total Balance",
              style: Theme.of(context).textTheme.bodyMedium, 
              ),
              trailing: Text("\$${dashboardData!["totalBalance"] ?? 0}",
              style: Theme.of(context).textTheme.bodySmall, 
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: ListTile(
              leading: const Icon(Icons.credit_card, color: Colors.red),
              title: const Text("Loans"),
              subtitle: Text("Outstanding Balance: \$${dashboardData!["outstandingLoanBalance"] ?? 0}"),
              trailing: Text("${dashboardData!["numberOfLoans"] ?? 0}"),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: ListTile(
              leading: const Icon(Icons.history, color: Colors.purple),
              title: const Text("Last Transaction"),
              trailing: Text(
                (dashboardData!["lastTransactionDate"] ?? "no transaction").toString().split("T")[0],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildUserList(),
      _buildUserDetails(),
      _buildSettingsTab(),
      _buildDashboardTab(),
      const Center(child: Text("Notifications Tab")),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text("Bank System")),
      body: tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Colors.blueAccent,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: "Accounts"),
          BottomNavigationBarItem(icon: Icon(Icons.account_circle), label: "Details"),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: "Settings"),
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: "Dashboard"),
          BottomNavigationBarItem(icon: Icon(Icons.notifications), label: "Notifications"),
        ],
      ),
    );
  }
}
