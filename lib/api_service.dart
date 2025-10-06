import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  final String baseUrl ="http://192.168.10.50:5000"; // Change to your API base URL
  //===============================f
  // Login API
  //===============================
  Future<String?> login(String username, String password) async {
    final url = Uri.parse("$baseUrl/api/Login/Post");
    print("Sending login request...");
    print("URL: $url");
    print("Body: ${jsonEncode({"username": username, "password": password})}");
    print("Headers: ${{"Content-Type": "application/json"}}");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"username": username, "password": password}),
    );

    print("Response code: ${response.statusCode}");
    print("Response body: ${response.body}");

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final token = data["token"];
      final userId = data["userId"];
      // Save token and username locally
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString("token", token);
      await prefs.setString("username", username);
      await prefs.setInt("userId", userId);

      return token;
    } else {
      return null;
    }
  }

  //===============================
  // Accounts APIs
  //===============================
  Future<List<dynamic>?> getAllAccounts() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";
    final url = Uri.parse("$baseUrl/api/Accounts"); // Get all accounts
    final response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );
    if (response.statusCode == 200) return jsonDecode(response.body);
    return null;
  }
  // Optional: fetch account by username (if needed)

  Future<Map<String, dynamic>?> getAccountDetails(String accountId) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";
    final url = Uri.parse("$baseUrl/api/Accounts/GetAccount/$accountId");

    final response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    print("Account Details Status: ${response.statusCode}");
    print("Account Details Body: ${response.body}");

    if (response.statusCode == 200) {
      Map<String, dynamic> data = jsonDecode(response.body);

      // Ensure 'transactions' key is lowercase for Flutter UI
      if (data.containsKey("Transactions")) {
        data["transactions"] = data["Transactions"];
      }

      return data;
    }

    return null;
  }

  Future<List<dynamic>?> getUserAccounts(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");

    if (token == null) return null;

    final url = Uri.parse("$baseUrl/api/Accounts/ByUser/$userId");
    final response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body); // List of accounts
    } else if (response.statusCode == 404) {
      // No accounts found
      return [];
    } else {
      throw Exception("Failed to load accounts: ${response.body}");
    }
  }

  Future<void> loadUserAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt("userId") ?? 0;

    if (userId == 0) {
      print("No userId found in storage!");
      return;
    }

    final accounts = await ApiService().getUserAccounts(userId);

    if (accounts != null && accounts.isNotEmpty) {
      print("User Accounts: $accounts");
    } else {
      print("No accounts found for this user");
    }
  }

  //===============================
  // Transaction API
  //===============================
  Future<Map<String, dynamic>> getTransactions({
    required int accountId,
    int pageSize = 5,
    int pageNumber = 1,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    if (token.isEmpty) {
      throw Exception("No token found. Please login first.");
    }

    // Build query parameters
    final Map<String, String> queryParams = {
      "accountId": accountId.toString(),
      "pageSize": pageSize.toString(),
      "pageNumber": pageNumber.toString(),
    };
    if (startDate != null) {
      queryParams["startDate"] = startDate.toIso8601String();
    }
    if (endDate != null) queryParams["endDate"] = endDate.toIso8601String();

    final url = Uri.parse(
      "$baseUrl/api/Transaction/GetTransactions",
    ).replace(queryParameters: queryParams);

    print("Calling API: $url");
    print("Authorization: Bearer $token");

    final response = await http.get(
      url,
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    print("Status code: ${response.statusCode}");
    print("Response body: ${response.body}");

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      // If API returns a list instead of an object, wrap it
      if (data is List) {
        return {
          "transactions": data,
          "totalCount": data.length,
          "hasNextPage": false,
        };
      }

      if (data is Map<String, dynamic>) {
        return data;
      }

      throw Exception("Unexpected response format");
    } else if (response.statusCode == 401) {
      throw Exception("Unauthorized: Invalid or expired token");
    } else {
      throw Exception(
        "Failed to fetch transactions: ${response.statusCode} - ${response.body}",
      );
    }
  }

  //===============================
  // KYC API
  //===============================

  Future<bool> canSubmitKyc(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/kyc/CanSubmitKyc?userId=$userId");

    final response = await http.get(
      url,
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['canSubmit'] ?? false;
    }
    return false;
  }

  Future<bool> submitKyc(Map<String, dynamic> kycData) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/kyc/SubmitKyc");

    final response = await http.post(
      url,
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "UserId": kycData["UserId"],
        "FirstName": kycData["FirstName"],
        "LastName": kycData["LastName"],
        "DateOfBirth": kycData["DateOfBirth"],
        "Country": kycData["Country"],
        "Address": kycData["Address"],
        "PhoneNumber": kycData["PhoneNumber"],
      }),
    );

    return response.statusCode == 200;
  }

  Future<List<dynamic>> getAllKyc() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/kyc/AllKyc");

    final response = await http.get(
      url,
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return [];
  }

  Future<Map<String, dynamic>?> getKycByUserId(int userId) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/kyc/GetKycByUserId?userId=$userId");

    final response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else if (response.statusCode == 404) {
      return {"message": "KYC not found for this user."};
    } else {
      throw Exception("Failed to fetch KYC: ${response.statusCode}");
    }
  }

  Future<bool> updateKyc(
    int userId,
    String firstName,
    String lastName,
    String dob,
    String country,
    String address,
    String phoneNumber,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/kyc/UpdateKyc");

    final response = await http.put(
      url,
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "UserId": userId,
        "FirstName": firstName,
        "LastName": lastName,
        "DateOfBirth": dob.split("T")[0],
        "Country": country,
        "Address": address,
        "PhoneNumber": phoneNumber,
      }),
    );

    return response.statusCode == 200;
  }

  Future<bool> deleteKyc(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/kyc/DeleteKyc?userId=$userId");

    final response = await http.delete(
      url,
      headers: {"Authorization": "Bearer $token"},
    );

    return response.statusCode == 200;
  }
  //===============================
  // Dashboard API
  //===============================

  Future<Map<String, dynamic>?> dashboardByUserId(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/api/User/DashboardById?id=$userId");

    final response = await http.get(
      url,
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data is List && data.isNotEmpty) {
        return data[0]; // because your C# returns List<Dashboard>
      }
      return null;
    } else {
      print("Failed to fetch dashboard: ${response.statusCode}");
      return null;
    }
  }
}
