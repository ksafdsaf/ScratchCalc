import Foundation
import Combine

@MainActor
final class CurrencyService: ObservableObject {
    @Published private(set) var rates: [String: Double]
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isUpdating: Bool = false
    @Published var statusMessage: String? = nil

    private let persistence = PersistenceService.shared

    init() {
        var merged = CurrencyData.defaultRates
        if let cached = persistence.loadCachedRates() {
            for (k, v) in cached.rates {
                merged[k.uppercased()] = v
            }
            self.lastUpdated = cached.updatedAt
        } else {
            self.lastUpdated = nil
        }
        self.rates = merged
    }

    private struct APIResponse: Decodable {
        let result: String?
        let rates: [String: Double]
    }

    func updateRates() async {
        guard !isUpdating else { return }
        isUpdating = true
        statusMessage = "正在更新汇率…"
        defer { isUpdating = false }

        guard let url = URL(string: "https://open.er-api.com/v6/latest/USD") else {
            statusMessage = "汇率地址无效，已使用本地缓存"
            return
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 12
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                statusMessage = "网络请求失败，已保留离线汇率"
                return
            }
            let decoded = try JSONDecoder().decode(APIResponse.self, from: data)
            guard !decoded.rates.isEmpty else {
                statusMessage = "汇率数据为空，已保留离线汇率"
                return
            }
            var merged = CurrencyData.defaultRates
            for (k, v) in decoded.rates {
                merged[k.uppercased()] = v
            }
            let now = Date()
            self.rates = merged
            self.lastUpdated = now
            persistence.saveCachedRates(merged, updatedAt: now)
            statusMessage = "汇率已更新（共 \(merged.count) 种货币）"
        } catch {
            statusMessage = "离线状态，已使用本地汇率"
        }
    }
}
