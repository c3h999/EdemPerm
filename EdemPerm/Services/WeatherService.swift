import Foundation

struct WeatherInfo: Equatable {
    let temperatureC: Int
    let windKmh: Int
    let weatherCode: Int
    let cityName: String

    var symbolName: String {
        switch weatherCode {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    var descriptionRu: String {
        switch weatherCode {
        case 0: return "Ясно"
        case 1, 2: return "Переменная облачность"
        case 3: return "Пасмурно"
        case 45, 48: return "Туман"
        case 51...57: return "Морось"
        case 61...67, 80...82: return "Дождь"
        case 71...77, 85, 86: return "Снег"
        case 95...99: return "Гроза"
        default: return "Облачно"
        }
    }

    var formattedTemp: String {
        temperatureC > 0 ? "+\(temperatureC)°" : "\(temperatureC)°"
    }
}

final class WeatherService {
    static let shared = WeatherService()

    private struct OpenMeteoResponse: Decodable {
        let current: Current?
        struct Current: Decodable {
            let temperature_2m: Double?
            let weather_code: Int?
            let wind_speed_10m: Double?
        }
    }

    func fetchPermWeather() async -> WeatherInfo? {
        // Polazna / Perm corridor coordinates
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=58.15&longitude=56.34&current=temperature_2m,weather_code,wind_speed_10m&timezone=Asia%2FYekaterinburg") else {
            return nil
        }

        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 10
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            guard let cur = decoded.current, let temp = cur.temperature_2m else {
                return nil
            }
            return WeatherInfo(
                temperatureC: Int(temp.rounded()),
                windKmh: Int((cur.wind_speed_10m ?? 0).rounded()),
                weatherCode: cur.weather_code ?? 3,
                cityName: "Пермь / Полазна"
            )
        } catch {
            return nil
        }
    }
}
