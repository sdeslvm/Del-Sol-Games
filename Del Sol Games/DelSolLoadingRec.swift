import Combine
import SwiftUI
import WebKit

// MARK: - Протоколы для улучшения расширяемости

protocol WebStatusComparable {
    func isEquivalent(to other: Self) -> Bool
}

// MARK: - Перечисление статусов веб-соединения

/// Перечисление статусов веб-соединения с расширенной функциональностью
enum DelSolWebStatus: Equatable, WebStatusComparable {
    case standby
    case progressing(progress: Double)
    case finished
    case failure(reason: String)
    case noConnection

    // MARK: - Пользовательские методы сравнения

    /// Проверка эквивалентности статусов с точным сравнением
    func isEquivalent(to other: DelSolWebStatus) -> Bool {
        switch (self, other) {
        case (.standby, .standby),
            (.finished, .finished),
            (.noConnection, .noConnection):
            return true
        case let (.progressing(a), .progressing(b)):
            return abs(a - b) < 0.0001
        case let (.failure(reasonA), .failure(reasonB)):
            return reasonA == reasonB
        default:
            return false
        }
    }

    // MARK: - Вычисляемые свойства

    /// Текущий прогресс подключения
    var progress: Double? {
        guard case let .progressing(value) = self else { return nil }
        return value
    }

    /// Индикатор успешного завершения
    var isSuccessful: Bool {
        switch self {
        case .finished: return true
        default: return false
        }
    }

    /// Индикатор наличия ошибки
    var hasError: Bool {
        switch self {
        case .failure, .noConnection: return true
        default: return false
        }
    }

    /// Безопасное извлечение причины ошибки
    var errorReason: String? {
        guard case let .failure(reason) = self else { return nil }
        return reason
    }

    // MARK: - Реализация Equatable

    static func == (lhs: DelSolWebStatus, rhs: DelSolWebStatus) -> Bool {
        lhs.isEquivalent(to: rhs)
    }
}

// MARK: - Протоколы

/// Протокол для управления состоянием веб-загрузки
protocol WebLoadable: AnyObject {
    var state: DelSolWebStatus { get set }
    func setConnectivity(_ available: Bool)
}

/// Протокол для мониторинга прогресса загрузки
protocol ProgressMonitoring {
    func observeProgression()
    func monitor(_ webView: WKWebView)
}

// MARK: - Основной загрузчик веб-представления

/// Класс для управления загрузкой и состоянием веб-представления
final class DelSolWebLoader: NSObject, ObservableObject, WebLoadable, ProgressMonitoring {
    // MARK: - Свойства

    @Published var state: DelSolWebStatus = .standby

    let resource: URL
    private var cancellables = Set<AnyCancellable>()
    private var progressPublisher = PassthroughSubject<Double, Never>()
    private var webViewProvider: (() -> WKWebView)?

    // MARK: - Инициализация

    init(resourceURL: URL) {
        self.resource = resourceURL
        super.init()
        observeProgression()
    }

    // MARK: - Публичные методы

    /// Привязка веб-представления к загрузчику
    func attachWebView(factory: @escaping () -> WKWebView) {
        webViewProvider = factory
        triggerLoad()
    }

    /// Установка доступности подключения
    func setConnectivity(_ available: Bool) {
        switch (available, state) {
        case (true, .noConnection):
            triggerLoad()
        case (false, _):
            state = .noConnection
        default:
            break
        }
    }

    // MARK: - Приватные методы загрузки

    /// Запуск загрузки веб-представления
    private func triggerLoad() {
        guard let webView = webViewProvider?() else { return }

        let request = URLRequest(url: resource, timeoutInterval: 12)
        state = .progressing(progress: 0)

        webView.navigationDelegate = self
        webView.load(request)
        monitor(webView)
    }

    // MARK: - Методы мониторинга

    /// Наблюдение за прогрессом загрузки
    func observeProgression() {
        progressPublisher
            .removeDuplicates()
            .sink { [weak self] progress in
                guard let self else { return }
                self.state = progress < 1.0 ? .progressing(progress: progress) : .finished
            }
            .store(in: &cancellables)
    }

    /// Мониторинг прогресса веб-представления
    func monitor(_ webView: WKWebView) {
        webView.publisher(for: \.estimatedProgress)
            .sink { [weak self] progress in
                self?.progressPublisher.send(progress)
            }
            .store(in: &cancellables)
    }
}

// MARK: - Расширение для обработки навигации

extension DelSolWebLoader: WKNavigationDelegate {
    /// Обработка ошибок при навигации
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    /// Обработка ошибок при provisional навигации
    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    // MARK: - Приватные методы обработки ошибок

    /// Обобщенный метод обработки ошибок навигации
    private func handleNavigationError(_ error: Error) {
        state = .failure(reason: error.localizedDescription)
    }
}

// MARK: - Расширения для улучшения функциональности

extension DelSolWebLoader {
    /// Создание загрузчика с безопасным URL
    convenience init?(urlString: String) {
        guard let url = URL(string: urlString) else { return nil }
        self.init(resourceURL: url)
    }
}
