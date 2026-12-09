//
//  ContentView.swift
//  DailyCheck
//
//  Created by neda khalajnejad on 2026-11-13.
//

import SwiftUI
struct ContentView: View {
    @State private var viewModel = CheckInViewModel()
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        Group {
            if viewModel.needsSetup {
                SetupView(viewModel: viewModel)
            } else {
                mainScreen
            }
        }
        .tint(.green)
        .task {
            await viewModel.setUp()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.refresh()
            }
        }
    }
    // MARK: - Main screen
    private var mainScreen: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 24) {
                        header
                        Spacer(minLength: 0)
                        checkInButton
                        Spacer(minLength: 0)
                        statusCard
                        if viewModel.hasNoContacts {
                            noContactsWarning
                        }
                    }
                    .padding()
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(background)
            .toolbar {
                NavigationLink {
                    SettingsView(viewModel: viewModel)
                } label: {
                    Image(systemName: "gearshape")
                }
            }
        }
    }

    // MARK: - Parts
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.greeting)
                .font(.largeTitle.bold())
            Text(viewModel.hasCheckedInToday
                 ? "All good for today. See you tomorrow."
                 : "Tap the button before \(viewModel.deadlineText).")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private var checkInButton: some View {
        Button {
            viewModel.checkIn()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: viewModel.hasCheckedInToday ? "checkmark" : "hand.wave.fill")
                    .font(.system(size: 44, weight: .bold))
                    .symbolEffect(.bounce, value: viewModel.hasCheckedInToday)
                Text(viewModel.hasCheckedInToday ? "Done for today" : "I'm okay")
                    .font(.title2.bold())
            }
            .foregroundStyle(viewModel.hasCheckedInToday ? Color.green : Color.white)
            .frame(width: 220, height: 220)
            .background {
                Circle()
                    .fill(LinearGradient(colors: [.green, .mint],
                                         startPoint: .topLeading,
                                         endPoint: .bottomTrailing))
                    .opacity(viewModel.hasCheckedInToday ? 0.15 : 1)
                    .shadow(color: .green.opacity(viewModel.hasCheckedInToday ? 0 : 0.4),
                            radius: 20, y: 10)
            }
            .overlay {
                Circle()
                    .stroke(Color.green.opacity(0.25), lineWidth: 10)
                    .padding(-12)
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 12)
        .animation(.easeInOut, value: viewModel.hasCheckedInToday)
        .sensoryFeedback(.success, trigger: viewModel.hasCheckedInToday)
    }
    private var statusCard: some View {
        VStack(spacing: 12) {
            statusRow(icon: "clock", title: "Last check-in", value: viewModel.lastCheckInText)
            Divider()
            statusRow(icon: "bell", title: "Deadline", value: viewModel.deadlineText)
            Divider()
            statusRow(icon: "person.2", title: "Contacts", value: viewModel.contactsText)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
    private func statusRow(icon: String, title: String, value: String) -> some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .bold()
        }
    }
    private var noContactsWarning: some View {
        NavigationLink {
            SettingsView(viewModel: viewModel)
        } label: {
            Label("No contacts yet. Nobody will be alerted. Tap to add one.",
                  systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.orange)
                .padding()
                .background(Color.orange.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
    private var background: some View {
        LinearGradient(colors: [Color.green.opacity(0.25), Color(.systemBackground)],
                       startPoint: .top,
                       endPoint: .center)
            .ignoresSafeArea()
    }
}
#Preview {
    ContentView()
}
