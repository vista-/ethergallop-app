import ActivityKit
import Foundation

@available(iOS 16.1, *)
struct TesterAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    let light, link, ping, ipv4, ipv6, light6: String
    let ping6, until, dhcpDeadline: String?

    static let expired = Self(
      light: "idle", link: "Offline", ping: "—",
      ipv4: "", ipv6: "", light6: "idle", ping6: "—", until: nil, dhcpDeadline: nil)
  }
}
