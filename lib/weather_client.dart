import 'dart:convert';

import 'package:http/http.dart' as http;

import 'card_data.dart';

class WeatherClient {
  const WeatherClient(this.client);
  final http.Client client;

  Future<ChatCard> forecast(String city, {int days = 3}) async {
    final name = city.trim();
    if (name.length < 2 || name.length > 80) {
      throw const FormatException('请提供城市名称');
    }
    final forecastDays = days.clamp(1, 16);
    final places = await _get(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': name,
        'count': '1',
        'language': 'zh',
      }),
    );
    final results = places['results'];
    if (results is! List || results.isEmpty) {
      throw const FormatException('没有找到此城市');
    }
    final place = results.first as Map;
    final result = await _get(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${place['latitude']}',
        'longitude': '${place['longitude']}',
        'current': 'temperature_2m,weather_code',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
        'timezone': 'auto',
        'forecast_days': '$forecastDays',
      }),
    );
    final current = result['current'] as Map;
    final daily = result['daily'] as Map;
    final dates = daily['time'] as List;
    final codes = daily['weather_code'] as List?;
    final highs = daily['temperature_2m_max'] as List;
    final lows = daily['temperature_2m_min'] as List;
    return CardRegistry.validate(CardType.weather, {
      'city': place['name'] ?? name,
      'temperature': current['temperature_2m'],
      'code': current['weather_code'],
      'time': current['time'],
      'days': [
        for (var i = 0; i < dates.length; i++)
          {
            'date': dates[i],
            'high': highs[i],
            'low': lows[i],
            if (codes != null && i < codes.length && codes[i] is int)
              'code': codes[i],
          },
      ],
    });
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    final response = await client.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw const FormatException('天气服务暂不可用');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
