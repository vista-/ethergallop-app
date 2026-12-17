import ActivityKit
import SwiftUI
import WidgetKit

private typealias Status = TesterAttributes.ContentState

private func visibleStatus(_ context: ActivityViewContext<TesterAttributes>) -> Status {
  if #available(iOS 16.2, *), context.isStale {
    let state = context.state
    guard state.dhcpDeadline != nil else { return .expired }
    return Status(
      light: "failed", link: "Up", ping: "—",
      ipv4: "", ipv6: state.ipv6, light6: state.light6,
      ping6: state.ping6, until: nil, dhcpDeadline: nil)
  }
  return context.state
}

private struct Light: View {
  let value: String
  var size: CGFloat = 10
  var logoLink: String?

  private var appearance: (Color, String) {
    switch logoLink {
    case "Offline": return (Color(white: 136.0 / 255), "Tester disconnected")
    case "Down": return (.white, "Ethernet link down")
    case "Disabled": return (.white, "Ethernet disabled")
    default: break
    }
    switch value {
    case "ok": return (.green, "Passed")
    case "failed": return (.red, "Failed")
    case "waiting": return (.yellow, "In progress")
    default: return (.secondary, "Unavailable")
    }
  }

  var body: some View {
    Group {
      if logoLink != nil {
        Image("EtherGallop")
          .resizable()
          .scaledToFit()
          .foregroundStyle(appearance.0)
      } else {
        Circle()
          .fill(appearance.0)
          .overlay(Circle().strokeBorder(.primary.opacity(0.18), lineWidth: 0.75))
      }
    }
    .frame(width: size, height: size)
    .accessibilityLabel(appearance.1)
  }
}

private struct Address: View {
  let family, address, light: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 9) {
      Light(value: light).alignmentGuide(.firstTextBaseline) { $0[.bottom] }
      Text(family).font(.subheadline.weight(.semibold))
      Text(address.isEmpty ? "—" : address)
        .font(.system(.subheadline, design: .monospaced))
        .minimumScaleFactor(0.8)
        .lineLimit(2)
        .privacySensitive()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
  }
}

private struct StatusCard: View {
  let status: Status
  @Environment(\.colorScheme) var scheme
  @Environment(\.dynamicTypeSize) var textSize

  private func pill(_ family: String, configured: Bool) -> some View {
    Text(family)
      .font(.caption.weight(.semibold))
      .foregroundStyle(.white)
      .padding(.horizontal, 9)
      .padding(.vertical, 4)
      .background(configured ? Color(red: 0.02, green: 0.48, blue: 0.24) : Color(white: 0.4), in: Capsule())
      .accessibilityValue(configured ? "Configured" : "Not configured")
  }

  private func metric(_ label: String, _ value: String) -> some View {
    let layout = textSize.isAccessibilitySize
      ? AnyLayout(HStackLayout()) : AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
    return layout {
      Text(label).font(.subheadline).foregroundStyle(.secondary)
        .minimumScaleFactor(0.75).lineLimit(1)
      Text(value).font(.headline).minimumScaleFactor(0.75).lineLimit(1)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  var body: some View {
    let layout = textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 8))
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 7) {
        Light(value: status.light, size: 23, logoLink: status.link)
          .background(scheme == .light ? Color.black : Color.clear,
                      in: RoundedRectangle(cornerRadius: 5))
        Text("EtherGallop").font(.headline).lineLimit(1).minimumScaleFactor(0.75)
        Spacer(minLength: 0)
        if status.link == "Offline" {
          Text(status.until != nil ? "Reconnecting" : "Paused")
            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        } else {
          pill("IPv4", configured: !status.ipv4.isEmpty)
          pill("IPv6", configured: !status.ipv6.isEmpty)
        }
      }
      layout {
        metric("Link", status.link)
        metric("Ping IPv4", status.ping)
        metric("Ping IPv6", status.ping6 ?? "—")
      }
    }
    .padding(.horizontal, 18)
    .padding(.vertical, 14)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .background {
      if status.light == "failed" {
        let orange = Color(red: 0.68, green: 0.24, blue: 0.015)
        LinearGradient(
          stops: [.init(color: orange, location: 0),
                  .init(color: orange.opacity(scheme == .dark ? 0.55 : 0.25), location: 0.32),
                  .init(color: orange.opacity(0), location: 1)],
          startPoint: .bottom, endPoint: .top)
      }
    }
  }
}

@main
struct TesterActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: TesterAttributes.self) { context in
      StatusCard(status: visibleStatus(context))
    } dynamicIsland: { context in
      let status = visibleStatus(context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.center) {
          Text("EtherGallop").font(.headline)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(spacing: 8) {
            Address(family: "IPv4", address: status.ipv4, light: status.light)
            Address(family: "IPv6", address: status.ipv6, light: status.light6)
          }
          .padding(.horizontal, 8)
          .padding(.vertical, 5)
        }
      } compactLeading: {
        Light(value: status.light, size: 23, logoLink: status.link)
      } compactTrailing: {
        EmptyView()
      } minimal: {
        Light(value: status.light, size: 21, logoLink: status.link)
      }
    }
  }
}
