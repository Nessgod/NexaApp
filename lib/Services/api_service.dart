import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  final Dio _dio;

  ApiService._internal(this._dio);

  static Future<ApiService> validarToken() async {
    await dotenv.load(fileName: ".env");
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final tokenDate = prefs.getString('token_date');

    if (token == null || _esTokenExpirado(tokenDate)) {
      await _obtenerYAlmacenarToken();
    }

    final options = BaseOptions(
      baseUrl: dotenv.env['BASE_URL'] ?? '',
      headers: {
        'Authorization': '${prefs.getString('token')}',
      },
    );

    final dio = Dio(options);
    return ApiService._internal(dio);
  }

  Dio get dio => _dio;

  static Future<void> _obtenerYAlmacenarToken() async {
    await dotenv.load(fileName: ".env");
    final options = BaseOptions(
      baseUrl: dotenv.env['BASE_URL'] ?? '',
    );
    final dio = Dio(options);
    final url = '/auth/authenticate';

    try {
      final response = await dio.post(url, data: {
        'Username': dotenv.env['USERNAME'],
        'Password': dotenv.env['PASSWORD'],
      });

      if (response.statusCode == 200) {
        final data = response.data[0];
        final token = data['Token'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token);
        await prefs.setString('token_date', DateTime.now().toIso8601String());

        print('Token almacenado correctamente');
      } else {
        print('Error al obtener el token: ${response.statusCode}');
      }
    } catch (e) {
      print('Error al conectar con la API: $e');
    }
  }

  static bool _esTokenExpirado(String? tokenDate) {
    if (tokenDate == null) return true;
    final date = DateTime.parse(tokenDate);
    final difference = DateTime.now().difference(date);
    return difference.inHours >= 8;
  }

    ///  Limpia el token (logout manual)
  static Future<void> eliminarToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('token_date');
  }


  // Función para manejar errores de Dio
  String excepcionDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.badResponse:
        switch (error.response?.statusCode) {
          case 400:
            return 'Solicitud incorrecta';
          case 401:
            return 'No autorizado';
          case 403:
            return 'Prohibido';
          case 404:
            return 'No encontrado';
          case 500:
            return 'Error interno del servidor';
          default:
            return 'Código de estado inválido recibido: ${error.response?.statusCode}';
        }
      case DioExceptionType.connectionTimeout:
        return 'Tiempo de conexión agotado';
      case DioExceptionType.sendTimeout:
        return 'Tiempo de envío agotado';
      case DioExceptionType.receiveTimeout:
        return 'Tiempo de recepción agotado';
      case DioExceptionType.cancel:
        return 'Solicitud cancelada';
      case DioExceptionType.unknown:
        return 'Error inesperado: ${error.message}';
      default:
        return 'Error desconocido';
    }
  }
}
