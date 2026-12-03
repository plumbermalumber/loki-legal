import SwiftUI
import UserNotifications

/// Settings, Notifications: three channels (in LOKI, on the iPhone, email), each with its own
/// "turn off all" button and a switch for each kind, plus one button for everything.
struct NotificationSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var iPhoneAllowed: Bool?

    var body: some View {
        VStack(spacing: 18) {
            everythingCard
            ForEach(AppModel.Channel.allCases) { channel in
                channelCard(channel)
            }
            Text("Voters always stay anonymous: a thumbs up never says who. Notices about your account, like a moderator's decision, always appear in LOKI.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .task { await checkPermission() }
    }

    // MARK: Everything at once

    private var everythingCard: some View {
        let off = model.everythingOff
        return Card {
            HStack(spacing: 12) {
                Image(systemName: off ? "bell.slash.fill" : "bell.badge")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(off ? Color.lokiMuted : Color.lokiAccent)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    Text(off ? "All notifications are off" : "Notifications are on")
                        .font(LokiFont.uiBold(16, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                    Text(off ? "Nothing in LOKI, on your lock screen, or by email." : "Choose below what reaches you, and where.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            Button {
                Task { await model.setEverything(off) }
            } label: {
                Text(off ? "Turn notifications back on" : "Turn off all notifications")
                    .font(LokiFont.uiBold(15))
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .tint(off ? Color.lokiAccent : Color.lokiWarn)
            .accessibilityHint(off ? "Turns on notifications in LOKI and on this iPhone. Email stays as you set it." : "Turns off every notification in LOKI, on this iPhone, and by email.")
        }
    }

    // MARK: One channel

    private func channelCard(_ channel: AppModel.Channel) -> some View {
        let on = model.wants(channel, "all")
        return Card {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: channel.symbol)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(on ? Color.lokiAccent : Color.lokiMuted)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(channel.title).font(LokiFont.uiBold(16, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                    Text(channelDetail(channel))
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if channel == .push && iPhoneAllowed == false {
                VStack(alignment: .leading, spacing: 8) {
                    Text("This iPhone has LOKI's notifications turned off, so nothing will reach your lock screen until you allow them.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiWarn)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open iPhone Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    .font(LokiFont.uiBold(14))
                }
            }

            Button {
                Task {
                    await model.setNotify(channel, "all", !on)
                    if channel == .push && !on { await Push.requestPermission(); await checkPermission() }
                }
            } label: {
                Label(on ? "Turn off all \(short(channel))" : "Turn on \(short(channel))",
                      systemImage: on ? "bell.slash" : "bell")
                    .font(LokiFont.uiBold(14))
                    .frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(.glass)

            VStack(spacing: 0) {
                ForEach(AppModel.NotifyType.allCases) { type in
                    typeRow(channel, type, channelOn: on)
                    if type != AppModel.NotifyType.allCases.last {
                        Divider().overlay(Color.lokiLine).padding(.leading, 36)
                    }
                }
            }
            .opacity(on ? 1 : 0.45)
            .disabled(!on)
            .animation(.smooth(duration: 0.2), value: on)
        }
    }

    private func typeRow(_ channel: AppModel.Channel, _ type: AppModel.NotifyType, channelOn: Bool) -> some View {
        Toggle(isOn: Binding(
            get: { model.wants(channel, type.rawValue) },
            set: { value in Task { await model.setNotify(channel, type.rawValue, value) } }
        )) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: type.symbol)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.lokiBrass)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(type.title).font(LokiFont.ui(15)).foregroundStyle(Color.lokiInk)
                    Text(type.detail).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityLabel("\(type.title), \(channel.title)")
    }

    private func short(_ channel: AppModel.Channel) -> String {
        switch channel {
        case .app: "in LOKI"
        case .push: "lock screen alerts"
        case .email: "emails"
        }
    }

    private func channelDetail(_ channel: AppModel.Channel) -> String {
        if channel == .email, let email = model.email {
            return "Sent to \(email). Off until you turn it on. Every email has a link to stop it."
        }
        return channel.detail
    }

    private func checkPermission() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        iPhoneAllowed = status == .notDetermined ? nil : (status == .authorized || status == .provisional || status == .ephemeral)
    }
}
