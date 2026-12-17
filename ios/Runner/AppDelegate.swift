import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    FlutterMethodChannel(name: "horse.ip.ethergallop/dns", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "lookupIPv6" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let host = call.arguments as? String, (1...253).contains(host.utf8.count),
              !host.utf8.contains(0) else {
          result(FlutterError(code: "invalid_host", message: "Invalid hostname", details: nil))
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let addresses = lookupIPv6(host)
          DispatchQueue.main.async { result(addresses) }
        }
      }
    if #available(iOS 16.1, *) {
      LiveStatus().register(with: messenger)
    }
  }
}

private func lookupIPv6(_ host: String) -> [String] {
  var hints = addrinfo()
  hints.ai_family = AF_INET6
  hints.ai_socktype = SOCK_STREAM
  // The tester can use IPv6 even when the phone has no IPv6 route.
  hints.ai_flags = AI_UNUSABLE
  var head: UnsafeMutablePointer<addrinfo>?
  guard getaddrinfo(host, nil, &hints, &head) == 0, let first = head else { return [] }
  defer { freeaddrinfo(first) }

  var addresses: [String] = []
  var entry = head
  while let info = entry?.pointee {
    var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
    if getnameinfo(info.ai_addr, info.ai_addrlen, &buffer, socklen_t(buffer.count),
                   nil, 0, NI_NUMERICHOST) == 0 {
      addresses.append(String(cString: buffer))
    }
    entry = info.ai_next
  }
  return addresses
}
