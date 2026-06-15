import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_weather/Service/weather_api_service.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen>
    with TickerProviderStateMixin {
  final TextEditingController _cityController = TextEditingController();
  Map<String, dynamic>? _weatherData;
  String? _errorMessage;
  bool _isLoading = false;

  late AnimationController _bgColorController;
  late AnimationController _tempAnimationController;
  late AnimationController _iconAnimationController;
  late AnimationController _cloudAnimationController;
  late AnimationController _cardSlideAnimationController;

  late Animation<double> _tempScaleAnimation;
  late Animation<double> _tempFadeAnimation;
  late Animation<double> _iconBounceAnimation;
  late Animation<double> _iconRotationAnimation;

  @override
  void initState() {
    super.initState();

    _bgColorController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );

    _tempAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _tempScaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _tempAnimationController,
        curve: Curves.elasticOut,
      ),
    );
    _tempFadeAnimation = CurvedAnimation(
      parent: _tempAnimationController,
      curve: Curves.easeIn,
    );

    _iconAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _iconBounceAnimation = Tween<double>(begin: 0.0, end: 15.0).animate(
      CurvedAnimation(
        parent: _iconAnimationController,
        curve: Curves.easeInOut,
      ),
    );
    _iconRotationAnimation = Tween<double>(begin: -0.08, end: 0.08).animate(
      CurvedAnimation(
        parent: _iconAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _cloudAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 35),
    )..repeat();

    _cardSlideAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _cityController.dispose();
    _bgColorController.dispose();
    _tempAnimationController.dispose();
    _iconAnimationController.dispose();
    _cloudAnimationController.dispose();
    _cardSlideAnimationController.dispose();
    super.dispose();
  }

  void _searchWeather() async {
    final city = _cityController.text.trim();
    if (city.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await fetchWeather(city);
      setState(() => _weatherData = data);

      if (data['cod'] == 200) {
        _bgColorController.forward(from: 0);
        _tempAnimationController.forward(from: 0);
        _cardSlideAnimationController.forward(from: 0);
      }
    } catch (e) {
      setState(() => _errorMessage = 'Failed to fetch weather: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Color _backgroundColor() {
    if (_weatherData == null || _weatherData!['cod'] != 200) {
      return const Color(0xFF6366F1);
    }
    final temp = _weatherData!['main']['temp'] as num;
    if (temp <= 0) return const Color(0xFF93C5FD);
    if (temp <= 15) return const Color(0xFF60A5FA);
    if (temp <= 25) return const Color(0xFFFBBF24);
    return const Color(0xFFFB923C);
  }

  bool _isCloudy() {
    if (_weatherData == null || _weatherData!['cod'] != 200) return false;
    final weatherList = _weatherData!['weather'] as List<dynamic>;
    for (var w in weatherList) {
      final main = (w['main'] ?? '').toString().toLowerCase();
      final desc = (w['description'] ?? '').toString().toLowerCase();
      if (main.contains('cloud') || desc.contains('cloud')) return true;
    }
    return false;
  }

  bool _isRainy() {
    if (_weatherData == null || _weatherData!['cod'] != 200) return false;
    final weatherList = _weatherData!['weather'] as List<dynamic>;
    for (var w in weatherList) {
      final main = (w['main'] ?? '').toString().toLowerCase();
      if (main.contains('rain')) return true;
    }
    return false;
  }

  Widget _buildRainOverlay() {
    return IgnorePointer(
      ignoring: true,
      child: CustomPaint(size: Size.infinite, painter: _RainPainter()),
    );
  }

  /// 🩵 Cloud builder
  Widget _buildCloud(
    double alignmentX,
    double top,
    double size,
    double opacity,
  ) {
    return AnimatedBuilder(
      animation: _cloudAnimationController,
      builder: (context, child) {
        final screenWidth = MediaQuery.of(context).size.width;
        final movement = _cloudAnimationController.value * screenWidth;
        return Positioned(
          top: top,
          left: (alignmentX * screenWidth + movement) % screenWidth - size,
          child: Opacity(
            opacity: opacity,
            child: Icon(
              Icons.cloud,
              color: Colors.white.withValues(alpha: 0.8),
              size: size,
            ),
          ),
        );
      },
    );
  }

  Widget _buildWeatherDetails() {
    if (_weatherData == null || _weatherData!['cod'] != 200) {
      return const SizedBox.shrink();
    }

    final main = _weatherData!['main'];
    final wind = _weatherData!['wind'];
    final sys = _weatherData!['sys'];
    final humidity = main['humidity'];
    final windSpeed = wind['speed'];
    final pressure = main['pressure'];
    final feelsLike = main['feels_like'];

    final sunrise = DateTime.fromMillisecondsSinceEpoch(
      sys['sunrise'] * 1000,
      isUtc: true,
    ).toLocal();
    final sunset = DateTime.fromMillisecondsSinceEpoch(
      sys['sunset'] * 1000,
      isUtc: true,
    ).toLocal();
    final format = DateFormat('hh:mm a');

    final chanceOfRain = _weatherData!['rain'] != null
        ? (_weatherData!['rain']['1h'] ?? _weatherData!['rain']['3h'] ?? 0)
              .toString()
        : "0";

    return FadeTransition(
      opacity: _cardSlideAnimationController,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: _cardSlideAnimationController,
                curve: Curves.easeOutCubic,
              ),
            ),
        child: Container(
          margin: const EdgeInsets.only(top: 24),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Wrap(
                spacing: 30,
                runSpacing: 20,
                alignment: WrapAlignment.center,
                children: [
                  _buildDetailItem(Icons.water_drop, 'Humidity', '$humidity%'),
                  _buildDetailItem(Icons.air, 'Wind', '$windSpeed m/s'),
                  _buildDetailItem(Icons.speed, 'Pressure', '$pressure hPa'),
                  _buildDetailItem(
                    Icons.thermostat,
                    'Feels Like',
                    '$feelsLike°C',
                  ),
                  _buildDetailItem(
                    Icons.grain_rounded,
                    'Rain',
                    '$chanceOfRain mm',
                  ),
                  _buildDetailItem(
                    Icons.wb_sunny_outlined,
                    'Sunrise',
                    format.format(sunrise),
                  ),
                  _buildDetailItem(
                    Icons.nightlight_round,
                    'Sunset',
                    format.format(sunset),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: 28),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _backgroundColor();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 800),
      color: bgColor,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            'Weather Forecast',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
        ),
        body: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bgColor, Colors.black.withValues(alpha: 0.6)],
                ),
              ),
            ),
            if (_isRainy()) _buildRainOverlay(),
            if (_isCloudy()) ...[
              _buildCloud(0.1, 100, 80, 0.3),
              _buildCloud(0.5, 150, 100, 0.2),
              _buildCloud(0.8, 50, 60, 0.4),
              _buildCloud(0.3, 200, 90, 0.25),
              _buildCloud(0.7, 250, 70, 0.35),
            ],
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    _buildSearchBar(),
                    const SizedBox(height: 15),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                      onPressed: _isLoading ? null : _searchWeather,
                      icon: const Icon(
                        Icons.cloud_outlined,
                        color: Colors.white,
                      ),
                      label: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              "Get Weather",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                    const SizedBox(height: 25),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_errorMessage != null)
                              Text(
                                _errorMessage!,
                                style: const TextStyle(color: Colors.redAccent),
                              ),
                            if (_weatherData != null &&
                                _weatherData!['cod'] == 200) ...[
                              _buildWeatherInfo(),
                              _buildWeatherDetails(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _cityController,
      onSubmitted: (_) => _searchWeather(),
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: 'Search city...',
        hintStyle: const TextStyle(color: Colors.white70),
        prefixIcon: const Icon(Icons.search, color: Colors.white),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.2),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildWeatherInfo() {
    final weather = _weatherData!['weather'][0];
    final main = _weatherData!['main'];
    final city = _weatherData!['name'];
    final temp = main['temp'].round();
    final icon = weather['icon'];
    final desc = weather['description'];

    return Column(
      children: [
        Text(
          city,
          style: const TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: _iconAnimationController,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -_iconBounceAnimation.value),
            child: Transform.rotate(
              angle: _iconRotationAnimation.value,
              child: child,
            ),
          ),
          child: Image.network(
            'https://openweathermap.org/img/wn/$icon@4x.png',
            width: 120,
          ),
        ),
        FadeTransition(
          opacity: _tempFadeAnimation,
          child: ScaleTransition(
            scale: _tempScaleAnimation,
            child: Text(
              '$temp°C',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 64,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Text(
          desc.toString().toUpperCase(),
          style: const TextStyle(color: Colors.white70, fontSize: 18),
        ),
      ],
    );
  }
}

/// 🌧 Rain Painter
class _RainPainter extends CustomPainter {
  final Random _random = Random();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 80; i++) {
      final x = _random.nextDouble() * size.width;
      final y = _random.nextDouble() * size.height;
      canvas.drawLine(Offset(x, y), Offset(x + 2, y + 10), paint);
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}
