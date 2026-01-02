import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

const backendBaseUrl = 'http://192.168.0.103:3000';
const googlePlacesApiKey = 'AIzaSyD-ZJ24BGC2NWqvt7OL9kQO_QBjh8IPgv8';

enum UserRole { admin, driver, client, government }

enum SelectedPointType { pickup, dropoff }

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Moto Ride',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _token;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isLoading = true;
    });
    try {
      final response = await http.post(
        Uri.parse('$backendBaseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
        }),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final token = data['access_token'] as String?;
        if (token != null) {
          final parts = token.split('.');
          if (parts.length == 3) {
            final payloadBase64 = base64Url.normalize(parts[1]);
            final payloadJson = utf8.decode(base64Url.decode(payloadBase64));
            final payload = jsonDecode(payloadJson) as Map<String, dynamic>;
            final roleString = payload['role'] as String? ?? 'client';
            UserRole role;
            switch (roleString) {
              case 'admin':
                role = UserRole.admin;
                break;
              case 'driver':
                role = UserRole.driver;
                break;
              case 'government':
                role = UserRole.government;
                break;
              default:
                role = UserRole.client;
            }
            setState(() {
              _token = token;
            });
            if (!mounted) return;
            _navigateToRoleHome(role, token);
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Login successful')));
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Login failed: ${response.statusCode}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _goToRegister() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Email is required';
                  }
                  if (!value.contains('@')) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password is required';
                  }
                  if (value.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _login,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Login'),
              ),
              TextButton(
                onPressed: _goToRegister,
                child: const Text('Create an account'),
              ),
              if (_token != null) ...[
                const SizedBox(height: 24),
                const Text(
                  'Access token:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SelectableText(_token!, maxLines: 3),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToRoleHome(UserRole role, String token) {
    Widget home;
    switch (role) {
      case UserRole.driver:
        home = DriverHomeScreen(token: token);
        break;
      case UserRole.admin:
        home = AdminHomeScreen(token: token);
        break;
      case UserRole.government:
        home = GovernmentHomeScreen(token: token);
        break;
      case UserRole.client:
      default:
        home = ClientHomeScreen(token: token);
    }
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => home));
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  UserRole _selectedRole = UserRole.client;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isLoading = true;
    });
    try {
      final response = await http.post(
        Uri.parse('$backendBaseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'role': _selectedRole.name,
        }),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration successful')),
        );
        Navigator.of(context).pop();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Registration failed: ${response.statusCode}'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Email is required';
                  }
                  if (!value.contains('@')) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password is required';
                  }
                  if (value.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                initialValue: _selectedRole,
                items: UserRole.values
                    .map(
                      (role) =>
                          DropdownMenuItem(value: role, child: Text(role.name)),
                    )
                    .toList(),
                onChanged: (role) {
                  if (role != null) {
                    setState(() {
                      _selectedRole = role;
                    });
                  }
                },
                decoration: const InputDecoration(labelText: 'Role'),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _register,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Register'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DriverActiveRideScreen extends StatefulWidget {
  final String token;

  const DriverActiveRideScreen({super.key, required this.token});

  @override
  State<DriverActiveRideScreen> createState() => _DriverActiveRideScreenState();
}

class _DriverActiveRideScreenState extends State<DriverActiveRideScreen> {
  bool _loading = true;
  Map<String, dynamic>? _ride;

  @override
  void initState() {
    super.initState();
    _loadActiveRide();
  }

  Future<void> _loadActiveRide() async {
    setState(() {
      _loading = true;
    });
    try {
      final response = await http.get(
        Uri.parse('$backendBaseUrl/rides/driver/active'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = response.body.trim();
        if (body.isEmpty || body == 'null') {
          setState(() {
            _ride = null;
          });
        } else {
          final data = jsonDecode(body) as Map<String, dynamic>;
          setState(() {
            _ride = data;
          });
        }
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load active ride')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _startRide() async {
    final ride = _ride;
    if (ride == null) return;
    final id = ride['id']?.toString();
    if (id == null) return;
    try {
      final response = await http.post(
        Uri.parse('$backendBaseUrl/rides/$id/start'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        await _loadActiveRide();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to start ride')));
    }
  }

  Future<void> _completeRide() async {
    final ride = _ride;
    if (ride == null) return;
    final id = ride['id']?.toString();
    if (id == null) return;
    try {
      final response = await http.post(
        Uri.parse('$backendBaseUrl/rides/$id/complete'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        await _loadActiveRide();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to complete ride')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = _ride;
    final status = ride != null ? ride['status']?.toString() ?? '' : '';
    final canStart = status == 'accepted';
    final canComplete = status == 'in_progress';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Active Ride'),
        actions: [
          IconButton(
            onPressed: _loadActiveRide,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ride == null
          ? const Center(child: Text('No active ride'))
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${ride['pickupLocation']} → ${ride['dropoffLocation']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Status: $status'),
                  const SizedBox(height: 8),
                  if (ride['fare'] != null) Text('Fare: ${ride['fare']}'),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: canStart ? _startRide : null,
                          child: const Text('Start ride'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: canComplete ? _completeRide : null,
                          child: const Text('Complete ride'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

class ClientHomeScreen extends StatelessWidget {
  final String token;

  const ClientHomeScreen({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return ClientHomePage(token: token);
  }
}

class ClientHomePage extends StatefulWidget {
  final String token;

  const ClientHomePage({super.key, required this.token});

  @override
  State<ClientHomePage> createState() => _ClientHomePageState();
}

class _ClientHomePageState extends State<ClientHomePage> {
  final _pickupController = TextEditingController();
  final _dropoffController = TextEditingController();
  bool _isRequesting = false;
  String? _statusText;
  List<dynamic> _pickupSuggestions = [];
  List<dynamic> _dropoffSuggestions = [];
  double? _pickupLat;
  double? _pickupLng;
  double? _dropoffLat;
  double? _dropoffLng;
  GoogleMapController? _mapController;
  static const LatLng _defaultCenter = LatLng(-6.7924, 39.2083);
  double? _distanceKm;
  int? _etaMinutes;
  int? _estimatedFareTzs;
  SelectedPointType _selectedPointType = SelectedPointType.pickup;
  List<LatLng> _routePoints = [];

  @override
  void initState() {
    super.initState();
    _setCurrentLocationAsPickup();
  }

  @override
  void dispose() {
    _pickupController.dispose();
    _dropoffController.dispose();
    super.dispose();
  }

  Future<void> _setCurrentLocationAsPickup() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location services are disabled')),
        );
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied')),
          );
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permission permanently denied'),
          ),
        );
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!mounted) return;
      setState(() {
        _pickupLat = position.latitude;
        _pickupLng = position.longitude;
        _pickupController.text = 'Current location';
        _selectedPointType = SelectedPointType.dropoff;
      });
      final target = LatLng(position.latitude, position.longitude);
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, 15));
      _recalculateRouteInfo();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not get current location: $e')),
      );
    }
  }

  Future<void> _requestRide(BuildContext context) async {
    if (_pickupController.text.isEmpty || _dropoffController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter pickup and destination')),
      );
      return;
    }
    setState(() {
      _isRequesting = true;
    });
    try {
      final response = await http.post(
        Uri.parse('$backendBaseUrl/rides'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'pickupLocation': _pickupController.text.trim(),
          'dropoffLocation': _dropoffController.text.trim(),
          'pickupLat': _pickupLat,
          'pickupLng': _pickupLng,
          'dropoffLat': _dropoffLat,
          'dropoffLng': _dropoffLng,
        }),
      );
      if (!mounted) return;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        setState(() {
          _statusText = 'Ride requested, searching for driver...';
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ride requested')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Request failed: ${response.statusCode}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isRequesting = false;
        });
      }
    }
  }

  Future<void> _onPickupChanged(String value, BuildContext context) async {
    setState(() {
      _pickupLat = null;
      _pickupLng = null;
    });
    if (value.length < 3) {
      setState(() {
        _pickupSuggestions = [];
      });
      _recalculateRouteInfo();
      return;
    }
    await _fetchAutocomplete(value, true, context);
  }

  Future<void> _onDropoffChanged(String value, BuildContext context) async {
    setState(() {
      _dropoffLat = null;
      _dropoffLng = null;
    });
    if (value.length < 3) {
      setState(() {
        _dropoffSuggestions = [];
      });
      _recalculateRouteInfo();
      return;
    }
    await _fetchAutocomplete(value, false, context);
  }

  Future<void> _fetchAutocomplete(
    String input,
    bool isPickup,
    BuildContext context,
  ) async {
    if (googlePlacesApiKey.isEmpty) {
      return;
    }
    try {
      final uri = Uri.https(
        'maps.googleapis.com',
        '/maps/api/place/autocomplete/json',
        {
          'input': input,
          'key': googlePlacesApiKey,
          'language': 'en',
          'components': 'country:tz',
        },
      );
      final response = await http.get(uri);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final status = data['status']?.toString() ?? 'UNKNOWN';
        if (status == 'OK') {
          final predictions =
              (data['predictions'] as List<dynamic>? ?? <dynamic>[]);
          setState(() {
            if (isPickup) {
              _pickupSuggestions = predictions;
            } else {
              _dropoffSuggestions = predictions;
            }
          });
        } else {
          setState(() {
            if (isPickup) {
              _pickupSuggestions = [];
            } else {
              _dropoffSuggestions = [];
            }
          });
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Places error: $status')));
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _selectPickupSuggestion(
    Map<String, dynamic> suggestion,
    BuildContext context,
  ) async {
    final description = suggestion['description']?.toString() ?? '';
    final placeId = suggestion['place_id']?.toString() ?? '';
    setState(() {
      _pickupController.text = description;
      _pickupSuggestions = [];
    });
    await _fetchPlaceDetails(placeId, true, context);
  }

  Future<void> _selectDropoffSuggestion(
    Map<String, dynamic> suggestion,
    BuildContext context,
  ) async {
    final description = suggestion['description']?.toString() ?? '';
    final placeId = suggestion['place_id']?.toString() ?? '';
    setState(() {
      _dropoffController.text = description;
      _dropoffSuggestions = [];
    });
    await _fetchPlaceDetails(placeId, false, context);
  }

  Future<void> _fetchPlaceDetails(
    String placeId,
    bool isPickup,
    BuildContext context,
  ) async {
    if (placeId.isEmpty) {
      return;
    }
    if (googlePlacesApiKey.isEmpty ||
        googlePlacesApiKey == 'YOUR_GOOGLE_PLACES_API_KEY') {
      return;
    }
    try {
      final uri = Uri.https(
        'maps.googleapis.com',
        '/maps/api/place/details/json',
        {'place_id': placeId, 'key': googlePlacesApiKey, 'fields': 'geometry'},
      );
      final response = await http.get(uri);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final result = data['result'] as Map<String, dynamic>? ?? {};
        final geometry = result['geometry'] as Map<String, dynamic>? ?? {};
        final location = geometry['location'] as Map<String, dynamic>? ?? {};
        final lat = (location['lat'] as num?)?.toDouble();
        final lng = (location['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) {
          return;
        }
        setState(() {
          if (isPickup) {
            _pickupLat = lat;
            _pickupLng = lng;
          } else {
            _dropoffLat = lat;
            _dropoffLng = lng;
          }
        });
        final target = LatLng(lat, lng);
        _mapController?.animateCamera(CameraUpdate.newLatLng(target));
        _recalculateRouteInfo();
      }
    } catch (_) {}
  }

  void _recalculateRouteInfo() {
    if (_pickupLat == null ||
        _pickupLng == null ||
        _dropoffLat == null ||
        _dropoffLng == null) {
      setState(() {
        _distanceKm = null;
        _etaMinutes = null;
        _estimatedFareTzs = null;
      });
      return;
    }
    final distance = _calculateDistanceKm(
      _pickupLat!,
      _pickupLng!,
      _dropoffLat!,
      _dropoffLng!,
    );
    final fare = (distance * 700).round();
    final eta = (distance * 2).round();
    setState(() {
      _distanceKm = distance;
      _etaMinutes = eta;
      _estimatedFareTzs = fare;
    });
    _fetchRoute();
  }

  Future<void> _fetchRoute() async {
    if (_pickupLat == null ||
        _pickupLng == null ||
        _dropoffLat == null ||
        _dropoffLng == null) {
      return;
    }
    if (googlePlacesApiKey.isEmpty) {
      return;
    }
    try {
      final uri =
          Uri.https('maps.googleapis.com', '/maps/api/directions/json', {
            'origin': '$_pickupLat,$_pickupLng',
            'destination': '$_dropoffLat,$_dropoffLng',
            'mode': 'driving',
            'key': googlePlacesApiKey,
          });
      final response = await http.get(uri);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final routes = data['routes'] as List<dynamic>? ?? <dynamic>[];
        if (routes.isNotEmpty) {
          final route = routes.first as Map<String, dynamic>;
          final legs = route['legs'] as List<dynamic>? ?? <dynamic>[];
          if (legs.isNotEmpty) {
            final leg = legs.first as Map<String, dynamic>;
            final distance =
                leg['distance'] as Map<String, dynamic>? ?? <String, dynamic>{};
            final duration =
                leg['duration'] as Map<String, dynamic>? ?? <String, dynamic>{};
            final distanceMeters = (distance['value'] as num?)?.toDouble();
            final durationSeconds = (duration['value'] as num?)?.toDouble();
            if (distanceMeters != null && durationSeconds != null) {
              final distanceKm = distanceMeters / 1000.0;
              final etaMinutes = (durationSeconds / 60).round();
              final fare = (distanceKm * 700).round();
              setState(() {
                _distanceKm = distanceKm;
                _etaMinutes = etaMinutes;
                _estimatedFareTzs = fare;
              });
            }
          }
          final overviewPolyline =
              route['overview_polyline'] as Map<String, dynamic>? ??
              <String, dynamic>{};
          final encodedPoints = overviewPolyline['points']?.toString();
          if (encodedPoints != null && encodedPoints.isNotEmpty) {
            final decodedPoints = _decodePolyline(encodedPoints);
            setState(() {
              _routePoints = decodedPoints;
            });
          }
        }
      }
    } catch (_) {}
  }

  List<LatLng> _decodePolyline(String encoded) {
    final List<LatLng> points = [];
    int index = 0;
    int lat = 0;
    int lng = 0;
    while (index < encoded.length) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final int dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;
      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final int dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  double _calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double deg) {
    return deg * (math.pi / 180);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Client Home'),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ClientRideHistoryScreen(token: widget.token),
                ),
              );
            },
            icon: const Icon(Icons.history),
          ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ClientActiveRideScreen(token: widget.token),
                ),
              );
            },
            icon: const Icon(Icons.directions_bike),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _defaultCenter,
                  zoom: 13,
                ),
                onMapCreated: (controller) {
                  _mapController = controller;
                },
                onTap: (position) {
                  setState(() {
                    if (_selectedPointType == SelectedPointType.pickup) {
                      _pickupLat = position.latitude;
                      _pickupLng = position.longitude;
                    } else {
                      _dropoffLat = position.latitude;
                      _dropoffLng = position.longitude;
                    }
                  });
                  _recalculateRouteInfo();
                },
                markers: {
                  if (_pickupLat != null && _pickupLng != null)
                    Marker(
                      markerId: const MarkerId('pickup'),
                      position: LatLng(_pickupLat!, _pickupLng!),
                    ),
                  if (_dropoffLat != null && _dropoffLng != null)
                    Marker(
                      markerId: const MarkerId('dropoff'),
                      position: LatLng(_dropoffLat!, _dropoffLng!),
                    ),
                },
                polylines: {
                  if (_routePoints.isNotEmpty)
                    Polyline(
                      polylineId: const PolylineId('route'),
                      color: Colors.blue,
                      width: 4,
                      points: _routePoints,
                    ),
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: true,
                zoomControlsEnabled: true,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('Pickup'),
                  selected: _selectedPointType == SelectedPointType.pickup,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _selectedPointType = SelectedPointType.pickup;
                    });
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Destination'),
                  selected: _selectedPointType == SelectedPointType.dropoff,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _selectedPointType = SelectedPointType.dropoff;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_distanceKm != null && _estimatedFareTzs != null) ...[
              Text(
                'Distance: ${_distanceKm!.toStringAsFixed(2)} km',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                'Price: $_estimatedFareTzs TZS',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              if (_etaMinutes != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Approx. time: $_etaMinutes min',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
              const SizedBox(height: 8),
            ],
            if (_statusText != null) ...[
              Text(
                _statusText!,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _pickupController,
              decoration: const InputDecoration(labelText: 'Pickup location'),
              onChanged: (value) => _onPickupChanged(value, context),
            ),
            if (_pickupSuggestions.isNotEmpty)
              SizedBox(
                height: 150,
                child: ListView.builder(
                  itemCount: _pickupSuggestions.length,
                  itemBuilder: (context, index) {
                    final suggestion =
                        _pickupSuggestions[index] as Map<String, dynamic>;
                    final description =
                        suggestion['description']?.toString() ?? '';
                    return ListTile(
                      title: Text(description),
                      onTap: () => _selectPickupSuggestion(suggestion, context),
                    );
                  },
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _dropoffController,
              decoration: const InputDecoration(labelText: 'Destination'),
              onChanged: (value) => _onDropoffChanged(value, context),
            ),
            if (_dropoffSuggestions.isNotEmpty)
              SizedBox(
                height: 150,
                child: ListView.builder(
                  itemCount: _dropoffSuggestions.length,
                  itemBuilder: (context, index) {
                    final suggestion =
                        _dropoffSuggestions[index] as Map<String, dynamic>;
                    final description =
                        suggestion['description']?.toString() ?? '';
                    return ListTile(
                      title: Text(description),
                      onTap: () =>
                          _selectDropoffSuggestion(suggestion, context),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isRequesting ? null : () => _requestRide(context),
              child: _isRequesting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Request Ride'),
            ),
          ],
        ),
      ),
    );
  }
}

class ClientRideHistoryScreen extends StatefulWidget {
  final String token;

  const ClientRideHistoryScreen({super.key, required this.token});

  @override
  State<ClientRideHistoryScreen> createState() =>
      _ClientRideHistoryScreenState();
}

class _ClientRideHistoryScreenState extends State<ClientRideHistoryScreen> {
  bool _loading = true;
  List<dynamic> _rides = [];

  @override
  void initState() {
    super.initState();
    _loadRides();
  }

  Future<void> _loadRides() async {
    setState(() {
      _loading = true;
    });
    try {
      final response = await http.get(
        Uri.parse('$backendBaseUrl/rides/client'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as List<dynamic>;
        setState(() {
          _rides = data;
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load rides: ${response.statusCode}'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ride History')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _rides.length,
              itemBuilder: (context, index) {
                final ride = _rides[index] as Map<String, dynamic>;
                final pickup = ride['pickupLocation']?.toString() ?? '';
                final dropoff = ride['dropoffLocation']?.toString() ?? '';
                final status = ride['status']?.toString() ?? '';
                final createdAt = ride['created_at']?.toString() ?? '';
                final fare = ride['fare'];
                return ListTile(
                  title: Text('$pickup → $dropoff'),
                  subtitle: Text(
                    'Status: $status'
                    '${fare != null ? '\nFare: $fare' : ''}'
                    '\n$createdAt',
                  ),
                );
              },
            ),
    );
  }
}

class ClientActiveRideScreen extends StatefulWidget {
  final String token;

  const ClientActiveRideScreen({super.key, required this.token});

  @override
  State<ClientActiveRideScreen> createState() => _ClientActiveRideScreenState();
}

class _ClientActiveRideScreenState extends State<ClientActiveRideScreen> {
  bool _loading = true;
  Map<String, dynamic>? _ride;

  @override
  void initState() {
    super.initState();
    _loadActiveRide();
  }

  Future<void> _loadActiveRide() async {
    setState(() {
      _loading = true;
    });
    try {
      final response = await http.get(
        Uri.parse('$backendBaseUrl/rides/client/active'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = response.body.trim();
        if (body.isEmpty || body == 'null') {
          setState(() {
            _ride = null;
          });
        } else {
          final data = jsonDecode(body) as Map<String, dynamic>;
          setState(() {
            _ride = data;
          });
        }
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load active ride')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = _ride;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Active Ride'),
        actions: [
          IconButton(
            onPressed: _loadActiveRide,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ride == null
          ? const Center(child: Text('No active ride'))
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${ride['pickupLocation']} → ${ride['dropoffLocation']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Status: ${ride['status']}'),
                  const SizedBox(height: 8),
                  if (ride['fare'] != null) Text('Fare: ${ride['fare']}'),
                  const SizedBox(height: 8),
                  Text('Created: ${ride['created_at']}'),
                ],
              ),
            ),
    );
  }
}

class DriverHomeScreen extends StatelessWidget {
  final String token;

  const DriverHomeScreen({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return DriverHomePage(token: token);
  }
}

class DriverHomePage extends StatefulWidget {
  final String token;

  const DriverHomePage({super.key, required this.token});

  @override
  State<DriverHomePage> createState() => _DriverHomePageState();
}

class _DriverHomePageState extends State<DriverHomePage> {
  bool _loading = true;
  List<dynamic> _rides = [];

  @override
  void initState() {
    super.initState();
    _loadOpenRides();
  }

  Future<void> _loadOpenRides() async {
    setState(() {
      _loading = true;
    });
    try {
      final response = await http.get(
        Uri.parse('$backendBaseUrl/rides/open'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body) as List<dynamic>;
        setState(() {
          _rides = data;
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load rides: ${response.statusCode}'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _acceptRide(String id) async {
    try {
      final response = await http.post(
        Uri.parse('$backendBaseUrl/rides/$id/accept'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ride accepted')));
        await _loadOpenRides();
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DriverActiveRideScreen(token: widget.token),
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to accept ride: ${response.statusCode}'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Home'),
        actions: [
          IconButton(
            onPressed: _loadOpenRides,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DriverActiveRideScreen(token: widget.token),
                ),
              );
            },
            icon: const Icon(Icons.directions_bike),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rides.isEmpty
          ? const Center(child: Text('No open rides'))
          : ListView.builder(
              itemCount: _rides.length,
              itemBuilder: (context, index) {
                final ride = _rides[index] as Map<String, dynamic>;
                final id = ride['id']?.toString() ?? '';
                final pickup = ride['pickupLocation']?.toString() ?? '';
                final dropoff = ride['dropoffLocation']?.toString() ?? '';
                final createdAt = ride['created_at']?.toString() ?? '';
                return ListTile(
                  title: Text('$pickup → $dropoff'),
                  subtitle: Text(createdAt),
                  trailing: TextButton(
                    onPressed: () => _acceptRide(id),
                    child: const Text('Accept'),
                  ),
                );
              },
            ),
    );
  }
}

class AdminHomeScreen extends StatelessWidget {
  final String token;

  const AdminHomeScreen({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Home')),
      body: const Center(child: Text('Admin home placeholder')),
    );
  }
}

class GovernmentHomeScreen extends StatelessWidget {
  final String token;

  const GovernmentHomeScreen({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Government Home')),
      body: const Center(child: Text('Government home placeholder')),
    );
  }
}
