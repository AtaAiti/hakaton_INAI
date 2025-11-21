import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// When calling a server running on the host machine from an Android emulator,
// use 10.0.2.2 instead of 127.0.0.1 (emulator loopback maps host loopback).
// Change to your real backend host/IP if deploying.
const String baseUrl = 'http://10.0.2.2:8000';

Future<Map<String, dynamic>> loginUser(String email, String password,{bool debug=false}) async {
  if (email.isEmpty || password.isEmpty) {
    return {'success': false, 'message': 'Email and password required'};
  }
  final uri = Uri.parse('$baseUrl/auth/login/');
  try {
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email,'password': password}),
    );
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(resp.body);
      final access = data['access'];
      final refresh = data['refresh'];
      if (access is String && refresh is String) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('access_token', access);
        await prefs.setString('refresh_token', refresh);
        return {'success': true,'access': access,'refresh': refresh};
      }
      return {'success': false,'message': 'Missing token pair in response'};
    }
    dynamic data;
    try { data = jsonDecode(resp.body); } catch (_) {}
    String msg = 'Login failed (${resp.statusCode})';
    if (data is Map && data['detail']!=null) {
      msg = data['detail'].toString();
    } else if (data is Map) {
      final buf = StringBuffer();
      data.forEach((k,v){
        if (v is List) {
          for (final item in v) { buf.writeln('$k: $item'); }
        } else { buf.writeln('$k: $v'); }
      });
      if (buf.isNotEmpty) msg = buf.toString().trim();
    } else if (data == null && debug) {
      final snippet = resp.body.substring(0, resp.body.length > 600 ? 600 : resp.body.length);
      msg = 'Login failed (${resp.statusCode}). Body snippet:\n$snippet';
    }
    if (debug) {
      // ignore: avoid_print
      print('Login error ${resp.statusCode}: ${resp.headers}');
    }
    return {'success': false,'message': msg,'status': resp.statusCode};
  } catch (e) {
    return {'success': false,'message': 'Network error: $e'};
  }
}

Future<Map<String, dynamic>> registerUser({
  required String email,
  required String password,
  required String username,
  String? phone,
  bool debug=false,
}) async {
  if ([email, password, username].any((v) => v.isEmpty)) {
    return {'success': false, 'message': 'Email, password, username required'};
  }
  final uri = Uri.parse('$baseUrl/auth/register/');
  try {
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'username': username,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      }),
    );
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return {'success': true};
    }
    dynamic data;
    try { data = jsonDecode(resp.body); } catch (_) {}
    if (debug) { /* ignore: avoid_print */ print('Register raw: $data'); }
    if (data is Map) {
      if (data['detail']!=null) {
        return {'success': false,'message': data['detail'].toString(),'errors': data};
      }
      final buf = StringBuffer();
      data.forEach((k,v){
        if (v is List) {
          for (final item in v) { buf.writeln('$k: $item'); }
        } else { buf.writeln('$k: $v'); }
      });
      final msg = buf.toString().trim();
      return {'success': false,'message': msg.isEmpty ? 'Registration failed (${resp.statusCode})' : msg,'errors': data};
    }
    // Non-JSON (e.g., Django DisallowedHost HTML). For diagnostics include snippet.
    if (debug) {
      final snippet = resp.body.substring(0, resp.body.length > 600 ? 600 : resp.body.length);
      return {'success': false,'message': 'Registration failed (${resp.statusCode})\n$snippet'};
    }
    return {'success': false,'message': 'Registration failed (${resp.statusCode})'};
  } catch (e) {
    return {'success': false, 'message': 'Network error: $e'};
  }
}

Future<Map<String,dynamic>> refreshToken(String refresh,{bool debug=false}) async {
  if (refresh.isEmpty) return {'success': false,'message':'Refresh token required'};
  final uri = Uri.parse('$baseUrl/auth/refresh/');
  try {
    final resp = await http.post(uri,
        headers:{'Content-Type':'application/json'},
        body: jsonEncode({'refresh': refresh}));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final data = jsonDecode(resp.body);
      final access = data['access'];
      if (access is String) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('access_token', access);
        return {'success': true,'access': access};
      }
      return {'success': false,'message':'No access token in response'};
    }
    dynamic data; try { data = jsonDecode(resp.body);} catch(_){ }
    final msg = data is Map && data['detail']!=null ? data['detail'].toString() : 'Refresh failed (${resp.statusCode})';
    return {'success': false,'message': msg};
  } catch(e){
    return {'success': false,'message':'Network error: $e'};
  }
}

Future<Map<String,dynamic>> verifyEmailCode(String email,String code,{bool debug=false}) async {
  if (email.isEmpty || code.isEmpty) {
    return {'success': false,'message':'Email and code required'};
  }
  final uri = Uri.parse('$baseUrl/auth/verify/');
  try {
    final resp = await http.post(uri,
        headers:{'Content-Type':'application/json'},
        body: jsonEncode({'email': email,'code': code}));
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return {'success': true};
    }
    dynamic data; try { data = jsonDecode(resp.body);} catch(_){ }
    final msg = data is Map && data['detail']!=null ? data['detail'].toString() : 'Verification failed (${resp.statusCode})';
    return {'success': false,'message': msg};
  } catch(e){
    return {'success': false,'message':'Network error: $e'};
  }
}