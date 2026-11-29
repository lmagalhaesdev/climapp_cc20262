import 'package:climapp_cc20262/src/controller/list_city_controller.dart';
import 'package:climapp_cc20262/src/models/weather_forecast_model.dart';
import 'package:climapp_cc20262/src/database/city_local_repository.dart';
import 'package:climapp_cc20262/src/screens/welcome_screen.dart';
import 'package:climapp_cc20262/src/screens/weather_city_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:climapp_cc20262/src/services/device_info_service.dart';
import 'package:climapp_cc20262/src/services/notification_service.dart';
import 'package:climapp_cc20262/src/services/weather_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint("Background Handler ID: ${message.messageId}");

  // The operating system displays notification payloads in background.
  // Data-only messages need a local notification.
  if (message.notification == null) {
    final notifications = FlutterLocalNotificationsPlugin();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await notifications.initialize(settings: settings);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'fcm_background_channel',
        'Notificacoes em segundo plano',
        channelDescription: 'Mensagens recebidas com o app em segundo plano',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await notifications.show(
      id: message.messageId.hashCode,
      title: message.data['title']?.toString() ?? 'Climapp',
      body: message.data['body']?.toString() ?? 'Nova atualizacao do clima.',
      notificationDetails: details,
      payload: (message.data['city'] ?? message.data['cityName'])?.toString(),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: ".env"); // Carrega o arquivo .env se existir
  } catch (e) {
    debugPrint("Aviso: .env não carregado: $e");
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  await NotificationService().initialize();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final notificationService = NotificationService();

  @override
  void initState() {
    super.initState();
    notificationService.setCityHandler(_openCityFromNotification);
  }

  Future<void> _openCityFromNotification(String cityName) async {
    for (var attempt = 0; attempt < 20; attempt++) {
      final context = notificationService.navigatorKey.currentContext;
      if (context == null || !context.mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        continue;
      }

      final controller = Provider.of<ListCityController>(
        context,
        listen: false,
      );
      final weatherService = Provider.of<WeatherService>(
        context,
        listen: false,
      );
      if (controller.isLoading) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        continue;
      }

      final normalizedName = cityName.trim().toLowerCase();
      WeatherForecastModel? city;
      for (final forecast in controller.allCities) {
        if (forecast.cityName.toLowerCase() == normalizedName ||
            forecast.city.toLowerCase() == normalizedName) {
          city = forecast;
          break;
        }
      }

      if (city == null) {
        try {
          final fetched = await weatherService.getWeatherForecast([cityName]);
          if (fetched.isNotEmpty) city = fetched.first;
        } catch (error) {
          debugPrint('Nao foi possivel abrir a cidade da notificacao: $error');
        }
      }

      if (!mounted) return;
      if (city != null) {
        final selectedCity = city;
        notificationService.navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) =>
                WeatherCityScreen(weatherForecastModel: selectedCity),
          ),
        );
      } else {
        notificationService.scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('Nao foi possivel carregar $cityName.')),
        );
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<WeatherService>(create: (_) => WeatherService()),
        Provider<DeviceInfoService>(create: (_) => DeviceInfoService()),
        Provider<CityLocalRepository>(create: (_) => CityLocalRepository()),
        ChangeNotifierProvider(
          create: (context) => ListCityController(
            weatherService: context.read<WeatherService>(),
            deviceInfoService: context.read<DeviceInfoService>(),
            localRepository: context.read<CityLocalRepository>(),
          )..loadCities(),
        ),
      ],
      child: MaterialApp(
        title: 'Climapp',
        navigatorKey: notificationService.navigatorKey,
        scaffoldMessengerKey: notificationService.scaffoldMessengerKey,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          textTheme: GoogleFonts.montserratTextTheme(
            Theme.of(context).textTheme,
          ),
        ),
        home: const WelcomeScreen(),
      ),
    );
  }
}
