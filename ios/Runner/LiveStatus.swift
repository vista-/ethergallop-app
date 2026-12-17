import ActivityKit
import Flutter
import UIKit

@available(iOS 16.1, *)
@MainActor
final class LiveStatus {
  typealias Tester = Activity<TesterAttributes>
  private var current: Tester?
  private var pending: Task<Void, Never>?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "horse.ip.ethergallop/live_status", binaryMessenger: messenger)
    channel.setMethodCallHandler { [self] call, result in
      // An older async update must finish before a disconnect or tester swap.
      pending = Task { @MainActor [pending] in
        await pending?.value
        do {
          switch call.method {
          case "stop":
            for activity in Tester.activities {
              await activity.end(using: .expired, dismissalPolicy: .immediate)
            }
            current = nil
          case "update":
            let data = try JSONSerialization.data(withJSONObject: call.arguments ?? [:])
            let state = try JSONDecoder().decode(TesterAttributes.ContentState.self, from: data)
            try await update(state)
          default:
            result(FlutterMethodNotImplemented)
            return
          }
          result(nil)
        } catch {
          result(FlutterError(code: "activity", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private func update(_ state: TesterAttributes.ContentState) async throws {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    if current?.activityState == .dismissed { return }
    let existing = Tester.activities
    current = existing.first
    for extra in existing.dropFirst() {
      await extra.end(using: .expired, dismissalPolicy: .immediate)
    }
    let foreground = UIApplication.shared.applicationState == .active
    let attributes = TesterAttributes()
    if #available(iOS 16.2, *) {
      let deadline = (state.until ?? state.dhcpDeadline)
        .flatMap(Double.init).map { Date(timeIntervalSince1970: $0 / 1000) }
      let content = ActivityContent(state: state, staleDate: deadline)
      if let current {
        await current.update(content)
      } else if foreground {
        current = try Tester.request(attributes: attributes, content: content)
      }
    } else if let current {
      await current.update(using: state)
    } else if foreground {
      current = try Tester.request(attributes: attributes, contentState: state)
    }
  }
}
