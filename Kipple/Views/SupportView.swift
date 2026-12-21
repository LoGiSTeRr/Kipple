import SwiftUI
import AppKit
import KippleCore

/// "Talk to Daniel": open it and type. No account, no form, the message box is already focused.
struct SupportView: View {
    @Environment(AppModel.self) private var model
    @FocusState private var writing: Bool

    private var support: SupportModel { model.support }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 16)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        greeting
                        ForEach(support.messages) { message in
                            bubble(message).id(message.id)
                        }
                        if !support.messages.isEmpty && support.messages.allSatisfy(\.isMine) {
                            Label("Sent. Daniel usually replies within a day\(support.email.isEmpty ? ", right here" : ", here and by email").",
                                  systemImage: "checkmark.circle.fill")
                                .font(.caption).foregroundStyle(Paper.accent)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 20)
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                }
                // A long conversation opens at its end, where Daniel's latest reply is.
                .onAppear {
                    if let last = support.messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
                .onChange(of: support.messages.count) { _, _ in
                    if let last = support.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                    if NSApp.isActive { support.markSeen() }
                }
            }
            Divider()
            composer(support)
                .padding(.horizontal, 28)
                .padding(.vertical, 16)
                .frame(maxWidth: 816)
                .frame(maxWidth: .infinity)
        }
        .background(Paper.background)
        .navigationTitle("Talk to Daniel")
        .onAppear {
            writing = true
            support.markSeen()
        }
        .task {
            // While the tab is open and Kipple is in front, replies show up by themselves. In the background it
            // doesn't poll (the app checks when it comes back, and every 15 minutes while waiting), and a reply
            // nobody has looked at stays unread.
            while !Task.isCancelled {
                if NSApp.isActive {
                    await support.refresh()
                    support.markSeen()
                }
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            FounderAvatar(size: 50)
            VStack(alignment: .leading, spacing: 6) {
                (Text("Talk to ") + Text("Daniel").foregroundStyle(Paper.accent))
                    .font(.serif(28)).foregroundStyle(Paper.ink)
                FactRow(facts: [
                    Fact("person.fill", "The founder, not a bot"),
                    Fact("clock.fill", "Replies within a day"),
                    Fact("lock.fill", "No account needed"),
                ])
            }
            Spacer(minLength: 0)
        }
    }

    /// The first thing you see: Daniel saying hi, and one-click starts.
    private var greeting: some View {
        HStack(alignment: .top, spacing: 10) {
            FounderAvatar(size: 30)
            VStack(alignment: .leading, spacing: 10) {
                Text("Hi, I'm Daniel. I made Kipple. Found a bug, missing something, or just stuck? Tell me here. I read every message myself.")
                    .fixedSize(horizontal: false, vertical: true)
                if support.messages.isEmpty {
                    HStack(spacing: 8) {
                        starter("ladybug.fill", "Report a bug", "Something went wrong: ")
                        starter("lightbulb.fill", "Suggest an idea", "An idea: ")
                        starter("questionmark.bubble.fill", "Ask a question", "Quick question: ")
                        starter("hand.wave.fill", "Say hi", "Hi Daniel! ")
                    }
                }
            }
            .padding(14)
            .background(Paper.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Paper.line))
            Spacer(minLength: 60)
        }
    }

    private func starter(_ symbol: String, _ title: String, _ text: String) -> some View {
        Button {
            // A chip starts the message; it never replaces what's already written.
            let old = model.support.draft.trimmingCharacters(in: .whitespacesAndNewlines)
            model.support.draft = old.isEmpty ? text : text + old
            writing = true
        } label: {
            Label(title, systemImage: symbol)
                .font(.callout.weight(.medium))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Paper.accent.opacity(0.1), in: Capsule())
                .overlay(Capsule().strokeBorder(Paper.accent.opacity(0.25)))
                .foregroundStyle(Paper.ink)
        }
        .buttonStyle(.plain)
    }

    private func bubble(_ m: SupportMessage) -> some View {
        // Daniel's face sits beside his words, not beside the time under them.
        HStack(alignment: .top, spacing: 10) {
            if m.isMine { Spacer(minLength: 80) } else { FounderAvatar(size: 30) }
            VStack(alignment: m.isMine ? .trailing : .leading, spacing: 4) {
                Text(m.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .foregroundStyle(m.isMine ? Paper.onAccent : Paper.ink)
                    .background(m.isMine ? AnyShapeStyle(Paper.accent) : AnyShapeStyle(Paper.card),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        if !m.isMine { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Paper.line) }
                    }
                if let date = m.date {
                    Text(date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption2).foregroundStyle(Paper.muted)
                }
            }
            if !m.isMine { Spacer(minLength: 80) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(m.isMine ? "You" : "Daniel") said: \(m.text)"
                            + (m.date.map { ", " + $0.formatted(date: .abbreviated, time: .shortened) } ?? ""))
        .accessibilityAction(named: "Copy") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(m.text, forType: .string)
        }
    }

    private func composer(_ model: SupportModel) -> some View {
        @Bindable var support = model
        return VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topLeading) {
                if support.draft.isEmpty {
                    Text("Write to Daniel…").foregroundStyle(Paper.muted).padding(.top, 8).padding(.leading, 9)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $support.draft)
                    .accessibilityLabel("Message to Daniel")
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.never)   // no empty scroller track in a short message
                    .focused($writing)
                    .frame(minHeight: 64, maxHeight: 150)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(4)
            }
            .background(Paper.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(writing ? Paper.accent.opacity(0.6) : Paper.line, lineWidth: writing ? 1.5 : 1))

            HStack(spacing: 10) {
                Image(systemName: "envelope").foregroundStyle(Paper.muted)
                TextField("Your email, to get replies there too (optional)", text: $support.email)
                    .textFieldStyle(.plain)
                    .frame(maxWidth: 300)
                    .foregroundStyle(support.emailLooksValid ? Paper.ink : Paper.red)
                Button {
                    model.attachDetails.toggle()
                } label: {
                    FactChip(fact: Fact(support.attachDetails ? "checkmark.circle.fill" : "circle",
                                        support.attachDetails ? "Mac details attached" : "No Mac details",
                                        tint: support.attachDetails ? Paper.accent : Paper.muted))
                }
                .buttonStyle(.plain)
                .help(support.details.map { "\($0.0): \($0.1)" }.joined(separator: "\n") + (support.attachDetails ? "\n\nClick to leave these out." : "\n\nNot sent. Click to include them."))
                Spacer()
                if support.sending { ProgressView().controlSize(.small) }
                Button {
                    Task { await model.send() }
                } label: {
                    Label(support.isLive ? "Send" : "Send by Email", systemImage: "paperplane.fill").padding(.horizontal, 4)
                }
                .buttonStyle(InkButtonStyle(fill: Paper.accent))
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!support.canSend)
                .help("⌘Return")
            }
            .font(.callout)

            if support.tooLong {
                Label("\(support.draftLength) of \(SupportModel.maxLength) characters: a little shorter, please.",
                      systemImage: "exclamationmark.circle.fill")
                    .font(.callout).foregroundStyle(Paper.amber)
            }
            if !support.emailLooksValid {
                Label("That email address doesn't look right. Fix it, or leave it empty: replies still appear here.",
                      systemImage: "envelope.badge.fill")
                    .font(.callout).foregroundStyle(Paper.amber)
            }
            if let error = support.error {
                HStack(spacing: 10) {
                    Label(error, systemImage: "exclamationmark.circle.fill").font(.callout).foregroundStyle(Paper.red)
                        .fixedSize(horizontal: false, vertical: true)
                    if support.isLive && !support.tooLong {
                        Button("Send by Email Instead") { support.sendByEmail() }
                            .buttonStyle(LineButtonStyle(compact: true))
                    }
                }
            }
        }
    }
}

/// Daniel's face, for now his initial on the app's teal.
struct FounderAvatar: View {
    let size: CGFloat

    var body: some View {
        Text("D")
            .font(.system(size: size * 0.46, weight: .semibold, design: .serif))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [Color(nsColor: Paper.hex(0x2FA08F)), Paper.accent], startPoint: .top, endPoint: .bottom),
                        in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5))
            .accessibilityLabel("Daniel")
    }
}
