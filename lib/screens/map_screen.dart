import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../config/app_config.dart';
import '../models/app_settings.dart';
import '../services/weather_service.dart';
import '../utils/app_strings.dart';

class MapPickResult {
  final LatLng location;
  final bool shouldSave;
  final String? placeName;
  final String? country;

  const MapPickResult({
    required this.location,
    this.shouldSave = false,
    this.placeName,
    this.country,
  });
}

class MapScreen extends StatefulWidget {
  final LatLng? initialCenter;
  final AppSettings settings;
  final WeatherService? weatherService;
  final bool allowSaveAction;

  const MapScreen({
    super.key,
    this.initialCenter,
    this.settings = const AppSettings(),
    this.weatherService,
    this.allowSaveAction = true,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const LatLng _defaultVietnamCenter = LatLng(16.0, 106.0);

  late final MapController _mapController;
  late final TextEditingController _searchController;
  late final WeatherService _weatherService;

  late LatLng _selectedLocation;
  String? _selectedPlaceName;
  String? _selectedCountry;

  Timer? _debounce;
  bool _isSearching = false;
  List<GeocodingResult> _searchResults = const [];
  String? _searchError;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _searchController = TextEditingController();
    _weatherService = widget.weatherService ?? WeatherService();
    _selectedLocation = widget.initialCenter ?? _defaultVietnamCenter;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mapController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _searchResults = const [];
        _searchError = null;
        _isSearching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 450), () {
      _performSearch(trimmed);
    });
  }

  Future<void> _performSearch(String query) async {
    if (!mounted) return;
    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await _weatherService.searchCities(query, limit: 5);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } catch (e) {
      AppConfig.safeLog('Map city search failed', e);
      if (!mounted) return;
      setState(() {
        _searchResults = const [];
        _isSearching = false;
        _searchError = AppStrings.of(widget.settings.languageCode).noSearchResults;
      });
    }
  }

  void _selectSearchResult(GeocodingResult result) {
    final point = LatLng(result.lat, result.lon);
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedLocation = point;
      _selectedPlaceName = result.displayName(
        preferVietnamese: widget.settings.isVietnamese,
      );
      _selectedCountry = result.country;
      _searchResults = const [];
      _searchController.text = result.displayName(
        preferVietnamese: widget.settings.isVietnamese,
      );
    });
    _mapController.move(point, 11.0);
  }

  void _confirmSelection({required bool shouldSave}) {
    Navigator.pop(
      context,
      MapPickResult(
        location: _selectedLocation,
        shouldSave: shouldSave,
        placeName: _selectedPlaceName,
        country: _selectedCountry,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(widget.settings.languageCode);
    final initialZoom = widget.initialCenter != null ? 9.0 : 5.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.mapTitle),
        backgroundColor: const Color(0xFF1B2A33),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: strings.viewWeatherHere,
            icon: const Icon(Icons.check),
            onPressed: () => _confirmSelection(shouldSave: false),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLocation,
              initialZoom: initialZoom,
              onTap: (tapPosition, point) {
                FocusScope.of(context).unfocus();
                setState(() {
                  _selectedLocation = point;
                  _selectedPlaceName = null;
                  _selectedCountry = null;
                  _searchResults = const [];
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: AppConfig.osmUserAgent,
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _selectedLocation,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.redAccent,
                      size: 44,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Top Search Bar & Results
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              children: [
                Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _performSearch,
                    decoration: InputDecoration(
                      hintText: strings.searchCityHint,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : (_searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchResults = const [];
                                      _searchError = null;
                                    });
                                  },
                                )
                              : null),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 220),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _searchResults[index];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.place_outlined, color: Colors.blueGrey),
                          title: Text(
                            item.displayName(
                              preferVietnamese: widget.settings.isVietnamese,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${item.lat.toStringAsFixed(3)}, ${item.lon.toStringAsFixed(3)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () => _selectSearchResult(item),
                        );
                      },
                    ),
                  )
                else if (_searchError != null)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _searchError!,
                      style: const TextStyle(color: Colors.black54, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),

          // OpenStreetMap Mandatory Attribution (ODbL)
          Positioned(
            right: 10,
            bottom: 144,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 11, color: Colors.black87),
              ),
            ),
          ),

          // Bottom Coordinate Preview & Action Buttons
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1B2A33).withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.my_location, color: Colors.lightBlueAccent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedPlaceName ?? strings.tapMapHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${strings.selectedCoordinates}: ${_selectedLocation.latitude.toStringAsFixed(4)}, ${_selectedLocation.longitude.toStringAsFixed(4)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _confirmSelection(shouldSave: false),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.lightBlueAccent,
                            foregroundColor: const Color(0xFF0E2433),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                          label: Text(strings.viewWeatherHere),
                        ),
                      ),
                      if (widget.allowSaveAction) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _confirmSelection(shouldSave: true),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                            label: Text(strings.saveAndView),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
