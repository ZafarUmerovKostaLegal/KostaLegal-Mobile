import 'package:flutter_dotenv/flutter_dotenv.dart';

Future<void> loadEnv() => dotenv.load(fileName: '.env');
