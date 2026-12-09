//
//  SetupView.swift
//  DailyCheck
//
//  Created by neda khalajnejad on 2026-12-09.
//

import SwiftUI
struct SetupView: View {
    let viewModel: CheckInViewModel
    @State private var name = ""
    @State private var email = ""
    @State private var deadline = Date()
    private var canStart: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && viewModel.isValidEmail(email)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Check in once a day. If you forget, the people you choose get an email.")
                        .foregroundStyle(.secondary)
                }
                Section("Your name") {
                    TextField("Your name", text: $name)
                        .textContentType(.name)
                }
                Section {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("One contact")
                } footer: {
                    Text("You can add up to 3 later in Settings.")
                }
                Section {
                    DatePicker("Check in before", selection: $deadline,
                               displayedComponents: .hourAndMinute)
                }
                Section {
                    Button("Start") {
                        viewModel.completeSetup(name: name, contact: email, deadline: deadline)
                    }
                    .disabled(!canStart)
                }
            }
            .navigationTitle("Welcome")
            .onAppear {
                deadline = viewModel.deadlineDate
            }
        }
    }
}
#Preview {
    SetupView(viewModel: CheckInViewModel())
}
