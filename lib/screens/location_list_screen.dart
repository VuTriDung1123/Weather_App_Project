import 'dart:async';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../config/app_config.dart';
import '../models/app_settings.dart';
import '../models/weather_model.dart';
import '../services/storage_service.dart';
import '../services/weather_service.dart';
import '../utils/app_strings.dart';
import '../utils/asset_helper.dart';
import '../utils/weather_formatter.dart';
import 'map_screen.dart';

class _LocationWeatherState {
  final bool isLoading;
  final WeatherModel? weather;
  final bool hasError;

  const _LocationWeatherState({
    this.isLoading = false,
    this.weather,
    this.hasError = false,
  });
}

class LocationListScreen extends StatefulWidget {
  final WeatherService? weatherService;
  final StorageService? storageService;
  final AppSettings settings;

  const LocationListScreen({
    super.key,
    this.weatherService,
    this.storageService,
    this.settings = const AppSettings(),
  });

  @override
  State<LocationListScreen> createState() => _LocationListScreenState();
}

class _LocationListScreenState extends State<LocationListScreen> {
  late final StorageService _storageService;
  late final WeatherService _weatherService;

  List<SavedLocation> _locations = [];
  final Map<String, _LocationWeatherState> _weatherByLocationId = {};
  bool _isInitialLoading = true;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? StorageService();
    _weatherService = widget.weatherService ?? WeatherService();
    _loadLocationsAndWeather();
  }

  Future<void> _loadLocationsAndWeather() async {
    final list = await _storageService.getSavedLocations();
    if (!mounted) return;
    setState(() {
      _locations = list;
      _isInitialLoading = false;
      for (final loc in list) {
        _weatherByLocationId.putIfAbsent(
          loc.id,
          () => const _LocationWeatherState(isLoading: true),
        );
      }
    });

    await _fetchAllWeather(list);
  }

  Future<void> _fetchAllWeather(List<SavedLocation> list) async {
    await Future.wait(list.map(_fetchWeatherForLocation));
  }

  Future<void> _fetchWeatherForLocation(SavedLocation location) async {
    if (mounted) {
      setState(() {
        final prev = _weatherByLocationId[location.id];
        _weatherByLocationId[location.id] = _LocationWeatherState(
          isLoading: true,
          weather: prev?.weather,
          hasError: false,
        );
      });
    }

    try {
      final weather = await _weatherService.getWeather(
        lat: location.lat,
        lon: location.lon,
        lang: widget.settings.languageCode,
      );
      if (!mounted) return;
      setState(() {
        _weatherByLocationId[location.id] = _LocationWeatherState(
          isLoading: false,
          weather: weather,
          hasError: false,
        );
      });
    } catch (e) {
      AppConfig.safeLog('Saved location weather fetch failed', e);
      // Fallback to cached weather for this coordinate if available
      final cached = await _storageService.loadWeatherCache(
        lat: location.lat,
        lon: location.lon,
      );
      if (!mounted) return;
      if (cached != null) {
        setState(() {
          _weatherByLocationId[location.id] = _LocationWeatherState(
            isLoading: false,
            weather: cached.current,
            hasError: false,
          );
        });
      } else {
        setState(() {
          _weatherByLocationId[location.id] = const _LocationWeatherState(
            isLoading: false,
            hasError: true,
          );
        });
      }
    }
  }

  Future<void> _addFromMap() async {
    final strings = AppStrings.of(widget.settings.languageCode);
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(
        builder: (context) => MapScreen(
          settings: widget.settings,
          weatherService: _weatherService,
          allowSaveAction: false,
        ),
      ),
    );
    if (!mounted || result == null) return;

    LatLng? picked;
    String? hintedName;
    String? hintedCountry;
    if (result is MapPickResult) {
      picked = result.location;
      hintedName = result.placeName;
      hintedCountry = result.country;
    } else if (result is LatLng) {
      picked = result;
    }
    if (picked == null) return;

    await _saveCoordinates(
      picked.latitude,
      picked.longitude,
      fallbackName: hintedName,
      fallbackCountry: hintedCountry,
      strings: strings,
    );
  }

  Future<void> _openCitySearchSheet() async {
    final strings = AppStrings.of(widget.settings.languageCode);
    final selected = await showModalBottomSheet<GeocodingResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1F2D35),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _CitySearchSheet(
        weatherService: _weatherService,
        settings: widget.settings,
      ),
    );

    if (!mounted || selected == null) return;
    await _saveCoordinates(
      selected.lat,
      selected.lon,
      fallbackName: widget.settings.isVietnamese &&
              selected.localNameVi != null &&
              selected.localNameVi!.isNotEmpty
          ? selected.localNameVi
          : selected.name,
      fallbackCountry: selected.country,
      strings: strings,
    );
  }

  Future<void> _saveCoordinates(
    double lat,
    double lon, {
    String? fallbackName,
    String? fallbackCountry,
    required AppStrings strings,
  }) async {
    try {
      final weather = await _weatherService.getWeather(
        lat: lat,
        lon: lon,
        lang: widget.settings.languageCode,
      );
      final resolvedName = weather.cityName.isNotEmpty
          ? weather.cityName
          : (fallbackName ?? '');
      final resolvedCountry = weather.country.isNotEmpty
          ? weather.country
          : (fallbackCountry ?? '');
      final newLoc = SavedLocation(
        name: resolvedName,
        country: resolvedCountry,
        lat: lat,
        lon: lon,
      );
      final added = await _storageService.addLocation(newLoc);
      if (!mounted) return;

      if (added) {
        setState(() {
          _locations = [..._locations, newLoc];
          _weatherByLocationId[newLoc.id] = _LocationWeatherState(
            isLoading: false,
            weather: weather,
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.locationAdded)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.locationExists)),
        );
      }
    } catch (e) {
      AppConfig.safeLog('Failed to add location', e);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.failedFetchLocation)),
      );
    }
  }

  void _deleteLocation(int index) {
    final strings = AppStrings.of(widget.settings.languageCode);
    final removed = _locations[index];
    final removedWeather = _weatherByLocationId[removed.id];

    // CRITICAL FIX (BUG-02): Mutate `_locations` synchronously inside setState so
    // Flutter never throws "A dismissed Dismissible widget is still part of the tree".
    setState(() {
      _locations.removeAt(index);
      _weatherByLocationId.remove(removed.id);
    });

    _storageService.saveLocations(_locations);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings.locationRemoved(removed.displayName)),
          action: SnackBarAction(
            label: strings.undo,
            onPressed: () {
              if (!mounted) return;
              final insertIdx = index.clamp(0, _locations.length);
              setState(() {
                _locations.insert(insertIdx, removed);
                if (removedWeather != null) {
                  _weatherByLocationId[removed.id] = removedWeather;
                }
              });
              _storageService.saveLocations(_locations);
            },
          ),
        ),
      );
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = _locations.removeAt(oldIndex);
      _locations.insert(newIndex, item);
    });
    _storageService.saveLocations(_locations);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(widget.settings.languageCode);

    return Scaffold(
      backgroundColor: const Color(0xFF1C2A32),
      appBar: AppBar(
        title: Text(strings.savedLocationsTitle),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: strings.addBySearch,
            icon: const Icon(Icons.search),
            onPressed: _openCitySearchSheet,
          ),
          IconButton(
            tooltip: strings.addFromMap,
            icon: const Icon(Icons.map_outlined),
            onPressed: _addFromMap,
          ),
        ],
      ),
      body: _isInitialLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _locations.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_city_outlined,
                          size: 64,
                          color: Colors.white38,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings.noSavedLocations,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: _openCitySearchSheet,
                              icon: const Icon(Icons.search),
                              label: Text(strings.addBySearch),
                            ),
                            OutlinedButton.icon(
                              onPressed: _addFromMap,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white54),
                              ),
                              icon: const Icon(Icons.map_outlined),
                              label: Text(strings.addFromMap),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _fetchAllWeather(_locations),
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: _locations.length,
                    onReorder: _onReorder,
                    proxyDecorator: (child, index, animation) => Material(
                      color: Colors.transparent,
                      elevation: 6,
                      child: child,
                    ),
                    itemBuilder: (context, index) {
                      final location = _locations[index];
                      return Dismissible(
                        key: ValueKey(location.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
                        ),
                        onDismissed: (_) => _deleteLocation(index),
                        child: _buildLocationCard(location, strings),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        tooltip: strings.addFromMap,
        onPressed: _addFromMap,
        backgroundColor: const Color(0xFF2980B9),
        child: const Icon(Icons.add_location_alt_outlined, color: Colors.white),
      ),
    );
  }

  Widget _buildLocationCard(SavedLocation location, AppStrings strings) {
    final state =
        _weatherByLocationId[location.id] ?? const _LocationWeatherState();
    final w = state.weather;

    final String temp = w != null
        ? WeatherFormatter.formatTemp(
            w.temperature,
            widget.settings.temperatureUnit,
          )
        : '--';
    final String status = w != null
        ? WeatherFormatter.capitalizeFirst(
            w.description.isNotEmpty ? w.description : w.mainCondition,
          )
        : (state.hasError ? strings.tapToRetry : strings.loading);
    final String iconPath = w != null
        ? AssetHelper.getLocalIconPath(w.iconCode)
        : 'assets/icons/sun.png';
    final String wind = w != null
        ? WeatherFormatter.formatWind(w.windSpeed, widget.settings.windSpeedUnit)
        : '-';
    final String humid = w != null ? '${w.humidity}%' : '-';
    final String localTimeStr = w != null
        ? WeatherFormatter.formatHourMinute(
            DateTime.now()
                .toUtc()
                .add(Duration(seconds: w.timezoneOffsetSeconds)),
          )
        : '';

    return GestureDetector(
      onTap: () {
        if (state.hasError && w == null) {
          _fetchWeatherForLocation(location);
          return;
        }
        Navigator.pop(context, LatLng(location.lat, location.lon));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          location.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (localTimeStr.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          localTimeStr,
                          style: const TextStyle(
                            color: Colors.lightBlueAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: state.hasError && w == null
                          ? Colors.amberAccent
                          : Colors.white70,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.air, color: Colors.white60, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        wind,
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.water_drop,
                        color: Colors.lightBlueAccent,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        humid,
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (state.isLoading && w == null)
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white70,
                ),
              )
            else if (state.hasError && w == null)
              const Icon(Icons.refresh, color: Colors.amberAccent, size: 28)
            else
              Column(
                children: [
                  Image.asset(iconPath, width: 46, height: 46),
                  Text(
                    temp,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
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

class _CitySearchSheet extends StatefulWidget {
  final WeatherService weatherService;
  final AppSettings settings;

  const _CitySearchSheet({
    required this.weatherService,
    required this.settings,
  });

  @override
  State<_CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<_CitySearchSheet> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  List<GeocodingResult> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _results = const [];
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _loading = true);
      try {
        final found = await widget.weatherService.searchCities(value.trim());
        if (!mounted) return;
        setState(() {
          _results = found;
          _loading = false;
        });
      } catch (e) {
        AppConfig.safeLog('City search sheet error', e);
        if (!mounted) return;
        setState(() {
          _results = const [];
          _loading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(widget.settings.languageCode);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          TextField(
            controller: _controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: strings.searchCityHint,
              hintStyle: const TextStyle(color: Colors.white54),
              prefixIcon: const Icon(Icons.search, color: Colors.white70),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Colors.white),
            )
          else if (_results.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _results.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.1),
                ),
                itemBuilder: (context, index) {
                  final item = _results[index];
                  return ListTile(
                    leading: const Icon(Icons.place, color: Colors.lightBlueAccent),
                    title: Text(
                      item.displayName(
                        preferVietnamese: widget.settings.isVietnamese,
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      '${item.lat.toStringAsFixed(3)}, ${item.lon.toStringAsFixed(3)}',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    onTap: () => Navigator.pop(context, item),
                  );
                },
              ),
            )
          else if (_controller.text.trim().length >= 2)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                strings.noSearchResults,
                style: const TextStyle(color: Colors.white60),
              ),
            ),
        ],
      ),
    );
  }
}
