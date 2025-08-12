import Foundation
import SwiftUI

struct DelSolEntryScreen: View {
    @StateObject private var loader: DelSolWebLoader

    init(loader: DelSolWebLoader) {
        _loader = StateObject(wrappedValue: loader)
    }

    var body: some View {
        ZStack {
            DelSolWebViewBox(loader: loader)
                .opacity(loader.state == .finished ? 1 : 0.5)
            switch loader.state {
            case .progressing(let percent):
                DelSolProgressIndicator(value: percent)
            case .failure(let err):
                DelSolErrorIndicator(err: err)  // err теперь String
            case .noConnection:
                DelSolOfflineIndicator()
            default:
                EmptyView()
            }
        }
    }
}

private struct DelSolProgressIndicator: View {
    let value: Double
    var body: some View {
        GeometryReader { geo in
            DelSolLoadingOverlay(progress: value)
                .frame(width: geo.size.width, height: geo.size.height)
                .background(Color.black)
        }
    }
}

private struct DelSolErrorIndicator: View {
    let err: String  // было Error, стало String
    var body: some View {
        Text("Ошибка: \(err)").foregroundColor(.red)
    }
}

private struct DelSolOfflineIndicator: View {
    var body: some View {
        Text("Нет соединения").foregroundColor(.gray)
    }
}
