//
//  SettingsView.swift
//  DailyCheck
//
//  Created by neda khalajnejad on 2026-11-13.
//

import SwiftUI

struct SettingsView: View {
    let viewModel: CheckInViewModel
    
    @State private var newEmail = ""
    @State private var nameText = ""
    @State private var showDeleteConfirm = false
    
    
    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Your name", text: $nameText)
                        .textContentType(.name)
                    
                    Button("Save") {
                        viewModel.updateName(nameText)
                    }
                    .disabled(nameText.trimmingCharacters(in: .whitespaces).isEmpty
                              || nameText == viewModel.userName)
                }
            } header: {
                Text("Your name")
            } footer: {
                Text("Your contacts see this name in the alert email.")
            }
            
            Section {
                DatePicker("Check in before", selection: deadlineBinding, displayedComponents: .hourAndMinute)
            } footer: {
                Text("If you have not checked in by this time, your contacts get an email.")
            }
            
            Section {
                ForEach(viewModel.contacts, id: \.self) { email in
                    Text(email)
                }
                .onDelete { offsets in
                    let emails = offsets.map { viewModel.contacts[$0] }
                    viewModel.removeContacts(emails)
                }
                
                if viewModel.contacts.count < 3 {
                    HStack {
                        TextField("Email", text: $newEmail)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        
                        Button("Add") {
                            viewModel.addContact(newEmail)
                            newEmail = ""
                        }
                        .disabled(!viewModel.isValidEmail(newEmail))
                    }
                }
                
            } header: {
                Text("Contacts")
            } footer: {
                Text("Up to 3 people. Swipe left to delete.")
            }
            
            Section("About") {
                Link(destination: Self.privacyURL) {
                    Label("Privacy policy", systemImage: "hand.raised")
                }
            }
            Section {
                Button("Delete my data", role: .destructive) {
                    showDeleteConfirm = true
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Deletes your name, deadline, check-ins and contacts from this phone and from our server.")
                    Text("Deleting the app does not stop alerts. Tap Delete my data first.")
                        .bold()
                }
            }
        }
        .navigationTitle("Settings")
        .onAppear {
            nameText = viewModel.userName
        }
        .confirmationDialog("Delete all your data?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task {
                    await viewModel.deleteMyData()
                    nameText = ""
                }
            }
        }
    }
    //DatePicker needs a Date, but we save an Int.
    // This binding converts between them in both directions.
    private var deadlineBinding: Binding<Date> {
        Binding(
            get: { viewModel.deadlineDate },
            set: { viewModel.updateDeadline(from: $0) }
        )
    }
    
    private static let privacyURL = URL(string: "https://nedakhalaj.github.io/DailyCheck/privacy.html")!
}

#Preview {
    NavigationStack {
        SettingsView(viewModel: CheckInViewModel())
    }
}
