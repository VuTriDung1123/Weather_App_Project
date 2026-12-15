import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../config/app_config.dart';
import '../controllers/settings_controller.dart';
import '../models/app_settings.dart';
import '../models/weather_bundle.dart';
import '../services/storage_service.dart';
import '../services/weather_service.dart';
import '../utils/app_strings.dart';
import '../utils/asset_helper.dart';
import '../utils/home_widget_utils.dart';
import '../utils/weather_formatter.dart';
import '../widgets/hourly_forecast_strip.dart';
import '../widgets/live_city_clock.dart';
import '../widgets/weather_error_view.dart';
import '../widgets/weather_metrics_grid.dart';
import 'location_list_screen.dart';
import 'map_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final WeatherService? weatherService;
  final StorageService? storageService;
  final SettingsController? settingsController;
  final VoidCallback? onOpenSettings;

  const HomeScreen({
    super.key,
    this.weatherService,
    this.storageService,
    this.settingsController,
    this.onOpenSettings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final WeatherService _weatherService;
  late final StorageService _storageService;
  late final SettingsController _settingsController;
  late final bool _ownsSettingsController;
  late final PageController _pageController;

  WeatherBundle? _bundle;
  bool _isLoading = true;
  WeatherErrorType? _errorType;
  bool _showForecastView = false;
  int _currentIndex = 0;

  double? _selectedLat;
  double? _selectedLon;
  int _activeRequestId = 0;
  String _lastLoadedLanguage = 'vi';

  @override
  void initState() {
    super.initState();
    _weatherService = widget.weatherService ?? WeatherService();
    _storageService = widget.storageService ?? StorageService();
    _ownsSettingsController = widget.settingsController == null;
    _settingsController =
        widget.settingsController ?? SettingsController(storageService: _storageService);
    _settingsController.addListener(_onSettingsChanged);
    _pageController = PageController(initialPage: 0);

    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (_ownsSettingsController) {
      await _settingsController.load();
    }
    _lastLoadedLanguage = _settingsController.settings.languageCode;
    await _loadData();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    final newLang = _settingsController.settings.languageCode;
    setState(() {});
    if (_bundle != null) {
      HomeWidgetUtils.updateWidget(
        _bundle!.current,
        settings: _settingsController.settings,
      );
    }
    // Reload weather descriptions in the newly selected language if language changed
    if (newLang != _lastLoadedLanguage && !_isLoading) {
      _lastLoadedLanguage = newLang;
      _loadData(lat: _selectedLat, lon: _selectedLon);
    }
  }

  @override
  void dispose() {
    _settingsController.removeListener(_onSettingsChanged);
    if (_ownsSettingsController) {
      _settingsController.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadData({
    double? lat,
    double? lon,
    bool showFullLoading = true,
  }) async {
    final requestId = ++_activeRequestId;
    final lang = _settingsController.settings.languageCode;

    if (mounted) {
      setState(() {
        _selectedLat = lat;
        _selectedLon = lon;
        if (showFullLoading || _bundle == null) {
          _isLoading = true;
        }
        _errorType = null;
      });
    }

    try {
      final bundle = await _weatherService.fetchWeatherBundle(
        lat: lat,
        lon: lon,
        lang: lang,
      );
      if (!mounted || requestId != _activeRequestId) return;

      _lastLoadedLanguage = lang;
      setState(() {
        _bundle = bundle;
        _isLoading = false;
        _errorType = null;
        _showForecastView = false;
        _currentIndex = 0;
      });

      _jumpPageSafely(0);
      await _storageService.saveWeatherCache(bundle);
      await HomeWidgetUtils.updateWidget(
        bundle.current,
        settings: _settingsController.settings,
      );
    } on WeatherException catch (e) {
      AppConfig.safeLog('Weather load failed', e);
      await _handleLoadError(e.type, requestId, lat: lat, lon: lon);
    } catch (e) {
      AppConfig.safeLog('Unexpected weather load error', e);
      await _handleLoadError(WeatherErrorType.unknown, requestId, lat: lat, lon: lon);
    }
  }

  Future<void> _handleLoadError(
    WeatherErrorType type,
    int requestId, {
    double? lat,
    double? lon,
  }) async {
    // Try falling back to cached offline weather for connectivity/timeout/server issues
    final canFallbackToCache = type == WeatherErrorType.noInternet ||
        type == WeatherErrorType.timeout ||
        type == WeatherErrorType.serverError ||
        type == WeatherErrorType.rateLimited;

    if (canFallbackToCache) {
      final cached = await _storageService.loadWeatherCache(lat: lat, lon: lon) ??
          await _storageService.loadWeatherCache();
      if (!mounted || requestId != _activeRequestId) return;
      if (cached != null) {
        setState(() {
          _bundle = cached.copyWith(isFromCache: true);
          _isLoading = false;
          _errorType = null;
          _currentIndex = 0;
        });
        _jumpPageSafely(0);
        return;
      }
    }

    if (!mounted || requestId != _activeRequestId) return;
    setState(() {
      _isLoading = false;
      _errorType = type;
    });
  }

  void _jumpPageSafely(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(index);
      }
    });
  }

  Future<void> _openMapPicker() async {
    final currentCenter = _bundle != null
        ? LatLng(_bundle!.current.lat, _bundle!.current.lon)
        : null;
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(
        builder: (context) => MapScreen(
          initialCenter: currentCenter,
          settings: _settingsController.settings,
          weatherService: _weatherService,
        ),
      ),
    );
    if (!mounted || result == null) return;

    if (result is MapPickResult) {
      await _loadData(
        lat: result.location.latitude,
        lon: result.location.longitude,
      );
      if (result.shouldSave && mounted) {
        final strings = AppStrings.of(_settingsController.settings.languageCode);
        final resolvedName = _bundle?.current.cityName.isNotEmpty == true
            ? _bundle!.current.cityName
            : (result.placeName ?? '');
        final resolvedCountry = _bundle?.current.country.isNotEmpty == true
            ? _bundle!.current.country
            : (result.country ?? '');
        final added = await _storageService.addLocation(
          SavedLocation(
            name: resolvedName,
            country: resolvedCountry,
            lat: result.location.latitude,
            lon: result.location.longitude,
          ),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              added ? strings.locationAdded : strings.locationExists,
            ),
          ),
        );
      }
    } else if (result is LatLng) {
      await _loadData(lat: result.latitude, lon: result.longitude);
    }
  }

  Future<void> _openLocationList() async {
    final result = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationListScreen(
          weatherService: _weatherService,
          storageService: _storageService,
          settings: _settingsController.settings,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result is LatLng) {
      await _loadData(lat: result.latitude, lon: result.longitude);
    }
  }

  Future<void> _openSettings() async {
    if (widget.onOpenSettings != null) {
      widget.onOpenSettings!();
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(
          settingsController: _settingsController,
          storageService: _storageService,
        ),
      ),
    );
  }

  Future<void> _refreshCurrent() {
    return _loadData(
      lat: _selectedLat,
      lon: _selectedLon,
      showFullLoading: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settingsController.settings;
    final strings = AppStrings.of(settings.languageCode);
    final days = _bundle?.dailyForecasts ?? const <DailyForecast>[];
    final safeIndex = days.isEmpty ? 0 : _currentIndex.clamp(0, days.length - 1);
    final activeIconCode =
        days.isNotEmpty ? days[safeIndex].representative.iconCode : '01d';
    final cityName = _bundle != null
        ? _bundle!.current.displayCityName
        : (_isLoading ? strings.loading : strings.appTitle);

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        decoration: BoxDecoration(
          gradient: AssetHelper.getBackgroundGradient(activeIconCode),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Column(
              children: [
                _buildHeader(cityName, strings),
                if (_bundle?.isFromCache == true)
                  _buildOfflineBanner(_bundle!, strings),
                const SizedBox(height: 8),
                Expanded(
                  child: _buildBody(days, safeIndex, settings, strings),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineBanner(WeatherBundle bundle, AppStrings strings) {
    final cachedLocal = bundle.fetchedAtUtc
        .toUtc()
        .add(Duration(seconds: bundle.current.timezoneOffsetSeconds));
    final timeStr = WeatherFormatter.formatHourMinute(cachedLocal);

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, color: Colors.amberAccent, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.offlineBanner(timeStr),
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          InkWell(
            onTap: _refreshCurrent,
            child: const Icon(Icons.refresh, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String cityName, AppStrings strings) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.white, size: 15),
                  const SizedBox(width: 4),
                  Text(
                    strings.locationLabel,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
              Text(
                cityName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: strings.tooltipMap,
              onPressed: _openMapPicker,
              icon: const Icon(Icons.map_outlined, color: Colors.white, size: 25),
            ),
            IconButton(
              tooltip: strings.tooltipSavedLocations,
              onPressed: _openLocationList,
              icon: const Icon(Icons.list_alt_rounded, color: Colors.white, size: 25),
            ),
            IconButton(
              tooltip: strings.tooltipMyLocation,
              onPressed: () => _loadData(),
              icon: const Icon(Icons.my_location, color: Colors.white, size: 24),
            ),
            IconButton(
              tooltip: strings.tooltipSettings,
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined, color: Colors.white, size: 24),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBody(
    List<DailyForecast> days,
    int safeIndex,
    AppSettings settings,
    AppStrings strings,
  ) {
    if (_isLoading && _bundle == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_errorType != null && _bundle == null) {
      return WeatherErrorView(
        errorType: _errorType!,
        strings: strings,
        onRetry: () => _loadData(lat: _selectedLat, lon: _selectedLon),
        onPickOnMap: _openMapPicker,
        onOpenLocationSettings: Geolocator.openLocationSettings,
        onOpenAppSettings: Geolocator.openAppSettings,
      );
    }

    if (days.isEmpty) {
      return WeatherErrorView(
        errorType: WeatherErrorType.unknown,
        strings: strings,
        onRetry: () => _loadData(lat: _selectedLat, lon: _selectedLon),
        onPickOnMap: _openMapPicker,
      );
    }

    if (_showForecastView) {
      return _buildForecastListView(days, safeIndex, settings, strings);
    }

    return PageView.builder(
      controller: _pageController,
      itemCount: days.length,
      onPageChanged: (index) {
        if (mounted && index != _currentIndex) {
          setState(() => _currentIndex = index);
        }
      },
      itemBuilder: (context, index) {
        return _buildSingleDayCard(
          days[index],
          isToday: index == 0,
          settings: settings,
          strings: strings,
        );
      },
    );
  }

  Widget _buildSingleDayCard(
    DailyForecast daily, {
    required bool isToday,
    required AppSettings settings,
    required AppStrings strings,
  }) {
    final weather = daily.representative;
    final formattedDate = WeatherFormatter.formatFullDate(
      weather.cityLocalTime,
      isVi: settings.isVietnamese,
    );
    final localIconPath = AssetHelper.getLocalIconPath(weather.iconCode);
    final thermometerPath = AssetHelper.getThermometerIcon(
      weather.temperature,
      hotThresholdC: settings.hotAlertThresholdC,
      coldThresholdC: settings.coldAlertThresholdC,
    );
    final conditionLabel = weather.description.isNotEmpty
        ? WeatherFormatter.capitalizeFirst(weather.description)
        : weather.mainCondition;

    return RefreshIndicator(
      color: const Color(0xFF1E5F8A),
      backgroundColor: Colors.white,
      onRefresh: _refreshCurrent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            const SizedBox(height: 10),
            if (isToday)
              LiveCityClock(
                timezoneOffsetSeconds: weather.timezoneOffsetSeconds,
              )
            else
              Text(
                WeatherFormatter.formatWeekday(
                  weather.cityLocalTime,
                  isVi: settings.isVietnamese,
                ),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w400,
                  color: Colors.white,
                ),
              ),
            const SizedBox(height: 6),
            Text(
              formattedDate,
              style: const TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Image.asset(localIconPath, height: 150),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (thermometerPath != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Image.asset(thermometerPath, height: 64),
                  ),
                Text(
                  WeatherFormatter.formatTemp(
                    weather.temperature,
                    settings.temperatureUnit,
                  ),
                  style: const TextStyle(
                    fontSize: 92,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              conditionLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${strings.feelsLike} ${WeatherFormatter.formatTemp(weather.feelsLike, settings.temperatureUnit, showUnitLetter: true)}  •  H: ${WeatherFormatter.formatTemp(daily.tempMax, settings.temperatureUnit)}  L: ${WeatherFormatter.formatTemp(daily.tempMin, settings.temperatureUnit)}',
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 26),
            HourlyForecastStrip(
              hours: daily.hourly,
              settings: settings,
              isToday: isToday,
            ),
            const SizedBox(height: 24),
            WeatherMetricsGrid(
              weather: weather,
              airQuality: _bundle?.airQuality,
              settings: settings,
              showAirQuality: isToday,
            ),
            const SizedBox(height: 26),
            GestureDetector(
              onTap: () => setState(() => _showForecastView = true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      strings.forecastReport,
                      style: const TextStyle(
                        color: Color(0xFF1E5F8A),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.calendar_month, color: Color(0xFF1E5F8A), size: 20),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildForecastListView(
    List<DailyForecast> days,
    int safeIndex,
    AppSettings settings,
    AppStrings strings,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            setState(() => _showForecastView = false);
            _jumpPageSafely(safeIndex);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.arrow_back_ios, color: Colors.white, size: 17),
                const SizedBox(width: 4),
                Text(
                  strings.back,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          strings.nextDaysTitle(days.length),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: RefreshIndicator(
            color: const Color(0xFF1E5F8A),
            backgroundColor: Colors.white,
            onRefresh: _refreshCurrent,
            child: ListView.builder(
              itemCount: days.length,
              itemBuilder: (context, index) {
                final daily = days[index];
                final day = daily.representative;
                final dayName = index == 0
                    ? strings.today
                    : WeatherFormatter.formatWeekday(
                        day.cityLocalTime,
                        isVi: settings.isVietnamese,
                      );
                final shortDate =
                    WeatherFormatter.formatShortDate(day.cityLocalTime);
                final isSelected = index == safeIndex;
                final popPercent = (daily.maxPop * 100).round();

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _currentIndex = index;
                      _showForecastView = false;
                    });
                    _jumpPageSafely(index);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isSelected
                                      ? const Color(0xFF1E5F8A)
                                      : Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                shortDate,
                                style: TextStyle(
                                  color: isSelected
                                      ? const Color(0xFF1E5F8A)
                                          .withValues(alpha: 0.7)
                                      : Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    Icons.water_drop,
                                    size: 12,
                                    color: isSelected
                                        ? const Color(0xFF1E5F8A)
                                        : Colors.lightBlueAccent,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    popPercent >= 5
                                        ? '$popPercent%'
                                        : '${daily.avgHumidity}%',
                                    style: TextStyle(
                                      color: isSelected
                                          ? const Color(0xFF1E5F8A)
                                          : Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    Icons.air,
                                    size: 12,
                                    color: isSelected
                                        ? const Color(0xFF1E5F8A)
                                        : Colors.white70,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    WeatherFormatter.formatWindCompact(
                                      day.windSpeed,
                                      settings.windSpeedUnit,
                                    ),
                                    style: TextStyle(
                                      color: isSelected
                                          ? const Color(0xFF1E5F8A)
                                          : Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Image.asset(
                          AssetHelper.getLocalIconPath(day.iconCode),
                          width: 38,
                          height: 38,
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 68,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                WeatherFormatter.formatTemp(
                                  daily.tempMax,
                                  settings.temperatureUnit,
                                ),
                                style: TextStyle(
                                  color: isSelected
                                      ? const Color(0xFF1E5F8A)
                                      : Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              Text(
                                WeatherFormatter.formatTemp(
                                  daily.tempMin,
                                  settings.temperatureUnit,
                                ),
                                style: TextStyle(
                                  color: isSelected
                                      ? const Color(0xFF1E5F8A)
                                          .withValues(alpha: 0.65)
                                      : Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
